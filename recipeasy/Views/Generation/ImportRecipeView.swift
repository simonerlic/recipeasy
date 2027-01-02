//
//  ImportRecipeView.swift
//  recipeasy
//
//  Created by Simon Erlic on 2024-11-20.
//


import SwiftUI
import SwiftData

struct ImportRecipeView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var colorScheme
    @AppStorage("AI_PROVIDER", store: UserDefaults(suiteName: "group.dev.serlic.recipeasy"))
    private var selectedProvider: String = AIProviderType.openai.rawValue
    @StateObject private var subscriptionService = SubscriptionService.shared
    @StateObject private var userAPIKeyStore = UserAPIKeyStore.shared
    
    @State private var url = ""
    @State private var isLoading = false
    @State private var error: Error?
    @State private var showingError = false
    @State private var showingSubscription = false
    @State private var showingSettings = false
    @State private var showingPasteConfirmation = false
    
    private var providerType: AIProviderType {
        AIProviderType(rawValue: selectedProvider) ?? .openai
    }

    private var needsSetup: Bool {
        APIAccess.needsOpenAISetup(
            provider: providerType,
            isSubscribed: subscriptionService.hasActiveSubscription,
            userAPIKey: userAPIKeyStore.apiKey
        )
    }
    
    let initialURL: URL?
        
    init(initialURL: URL? = nil) {
        self.initialURL = initialURL
        _url = State(initialValue: initialURL?.absoluteString ?? "")
    }
    
    var body: some View {
        NavigationStack {
            if needsSetup {
                APISetupView(
                    showingSettings: $showingSettings,
                    showingSubscription: $showingSubscription
                )
                .navigationTitle("Unlock AI")
                .navigationBarTitleDisplayMode(.inline)
            } else {
                ScrollView {
                    VStack(spacing: 24) {
                        // Header section with icon and description
                        VStack(spacing: 16) {
                            Image(systemName: "link")
                                .font(.system(size: 40))
                                .foregroundStyle(.blue)
                                .padding()
                                .background(Color.blue.opacity(0.1))
                                .clipShape(Circle())
                            
                        }
                        .padding(.top)
                        
                        // URL input section
                        VStack(spacing: 12) {
                            HStack {
                                TextField("Paste a link", text: $url)
                                    .padding(8)
                                    .padding(.leading, 8)
                                    .background(Color(.secondarySystemBackground))
                                    .clipShape(Capsule())
                                    .autocorrectionDisabled()
                                    .textInputAutocapitalization(.never)
                                    .disabled(isLoading)
                                
                                Button(action: pasteFromClipboard) {
                                    Label("Paste", systemImage: "doc.on.clipboard")
                                        .labelStyle(.iconOnly)
                                        .padding(8)
                                        .background(Color(.secondarySystemBackground))
                                        .clipShape(Circle())
                                }
                            }
                            .padding(.horizontal)
                            
                            if isLoading {
                                ProgressView("Importing...")
                                    .padding(.top)
                            }
                        }
                        
                        // Supported websites section
                        VStack(alignment: .leading, spacing: 12) {
                            Text("Works with")
                                .font(.headline)
                            
                            LazyVGrid(columns: [
                                GridItem(.flexible()),
                                GridItem(.flexible())
                            ], spacing: 12) {
                                SupportedWebsiteLabel(name: "AllRecipes")
                                SupportedWebsiteLabel(name: "Food Network")
                                SupportedWebsiteLabel(name: "Epicurious")
                                SupportedWebsiteLabel(name: "BBC Good Food")
                                SupportedWebsiteLabel(name: "Simply Recipes")
                                SupportedWebsiteLabel(name: "Tasty")
                            }
                        }
                        .padding()
                        .background(colorScheme == .dark ? Color(.secondarySystemBackground) : .white)
                        .clipShape(RoundedRectangle(cornerRadius: 12))
                        .shadow(color: Color.black.opacity(0.1), radius: 10)
                        .padding(.horizontal)
                    }
                    .padding(.vertical)
                }
            }
        }
        .navigationTitle(needsSetup ? "Unlock AI" : "Import Recipe")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .navigationBarLeading) {
                Button("Cancel") {
                    dismiss()
                }
            }
            
            ToolbarItem(placement: .navigationBarTrailing) {
                Button("Import") {
                    Task {
                        await importRecipe()
                    }
                }
                .disabled(url.isEmpty || isLoading || needsSetup)
            }
        }
        .sheet(isPresented: $showingSubscription) {
            NavigationStack {
                SubscriptionView()
            }
        }
        .sheet(isPresented: $showingSettings) {
            NavigationStack {
                SettingsView()
            }
        }
        .alert("Couldn't import", isPresented: $showingError) {
            Button("OK", role: .cancel) { }
        } message: {
            Text(error?.localizedDescription ?? "Something went wrong. Try again.")
        }
        .alert("Paste this link?", isPresented: $showingPasteConfirmation) {
            Button("Paste") {
                url = UIPasteboard.general.string ?? ""
            }
            Button("Cancel", role: .cancel) { }
        } message: {
            Text(UIPasteboard.general.string ?? "")
        }
    }
    
    private func pasteFromClipboard() {
        guard let clipboardString = UIPasteboard.general.string, !clipboardString.isEmpty else { return }
        
        if clipboardString.contains("http") {
            showingPasteConfirmation = true
        } else {
            url = clipboardString
        }
    }
    
    private func importRecipe() async {
        guard let url = URL(string: url) else {
            error = URLRecipeError.invalidURL
            showingError = true
            return
        }
        
        isLoading = true
        defer { isLoading = false }
        
        do {
            // Fetch HTML
            let (data, _) = try await URLSession.shared.data(from: url)
            guard let html = String(data: data, encoding: .utf8) else {
                throw URLRecipeError.parsingError
            }

            await subscriptionService.updateSubscriptionStatus()

            // Create the appropriate AI provider
            let provider: AIProvider
            switch providerType {
            case .openai:
                let proof = subscriptionService.hasActiveSubscription
                    ? await subscriptionService.currentSubscriptionProof()
                    : nil
                provider = APIAccess.makeOpenAIProvider(
                    isSubscribed: subscriptionService.hasActiveSubscription,
                    userAPIKey: userAPIKeyStore.apiKey,
                    transactionProof: proof
                )
            case .appleIntelligence:
                provider = AppleIntelligenceProvider()
            }

            // Parse with AI provider
            let service = ParseWebRecipeService(provider: provider)
            let recipe = try await service.parseRecipeFromHTML(html)

            // Save recipe
            modelContext.insert(recipe)
            dismiss()
        } catch {
            self.error = error
            showingError = true
        }
    }
}

struct SupportedWebsiteLabel: View {
    let name: String
    
    var body: some View {
        Text(name)
            .font(.caption)
            .padding(.horizontal, 12)
            .padding(.vertical, 6)
            .background(Color.blue.opacity(0.1))
            .foregroundStyle(.blue)
            .clipShape(Capsule())
    }
}

enum URLRecipeError: LocalizedError {
    case invalidURL
    case networkError(Error)
    case parsingError
    case unsupportedWebsite
    
    var errorDescription: String? {
        switch self {
        case .invalidURL:
            return "That link doesn't look right."
        case .networkError(let error):
            return "Network error: \(error.localizedDescription)"
        case .parsingError:
            return "Couldn't read a recipe on that page."
        case .unsupportedWebsite:
            return "This website isn't supported yet."
        }
    }
}

#Preview {
    ImportRecipeView()
}
