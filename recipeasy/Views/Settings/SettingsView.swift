//
//  SettingsView.swift
//  recipeasy
//
//  Created by Simon Erlic on 2024-11-18.
//

import SwiftUI
import StoreKit

struct SettingsView: View {
    @Environment(\.dismiss) private var dismiss
    @AppStorage("AI_PROVIDER", store: UserDefaults(suiteName: "group.dev.serlic.recipeasy"))
    private var selectedProvider: String = AIProviderType.openai.rawValue

    @State private var showingApiKey = false
    @State private var showingSubscription = false
    @StateObject private var subscriptionService = SubscriptionService.shared
    @StateObject private var userAPIKeyStore = UserAPIKeyStore.shared
    
    var body: some View {
        NavigationStack {
            Form {
                // Subscription Section
                Section {
                    if !subscriptionService.hasActiveSubscription {
                        Button(action: { showingSubscription = true }) {
                            HStack(spacing: 16) {
                                Image(systemName: "wand.and.stars")
                                    .font(.system(size: 24))
                                    .foregroundStyle(.purple)
                                    .frame(width: 48, height: 48)
                                    .background(.purple.opacity(0.1))
                                    .clipShape(Circle())
                                
                                VStack(alignment: .leading, spacing: 4) {
                                    Text("Recipeasy Pro")
                                        .font(.headline)
                                    Text("Unlimited AI recipes")
                                        .font(.subheadline)
                                        .foregroundStyle(.secondary)
                                }
                                
                                Spacer()
                                
                                Image(systemName: "chevron.right")
                                    .font(.system(size: 14, weight: .semibold))
                                    .foregroundStyle(.secondary)
                            }
                        }
                    } else {
                        HStack(spacing: 16) {
                            Image(systemName: "checkmark.circle.fill")
                                .font(.system(size: 24))
                                .foregroundStyle(.green)
                                .frame(width: 48, height: 48)
                                .background(.green.opacity(0.1))
                                .clipShape(Circle())
                            
                            VStack(alignment: .leading, spacing: 4) {
                                Text("Pro is on")
                                    .font(.headline)
                                Text("Thanks for supporting Recipeasy.")
                                    .font(.subheadline)
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                } footer: {
                    if subscriptionService.hasActiveSubscription {
                        Text("Manage in the App Store")
                            .font(.caption)
                            .foregroundColor(.gray)
                    }
                }

                // AI Provider Selection
                Section {
                    Picker("AI Provider", selection: Binding(
                        get: { AIProviderType(rawValue: selectedProvider) ?? .appleIntelligence },
                        set: { selectedProvider = $0.rawValue }
                    )) {
                        ForEach(AIProviderType.allCases, id: \.self) { provider in
                            VStack(alignment: .leading) {
                                Text(provider.displayName)
                                    .tag(provider)
                            }
                        }
                    }
                    .pickerStyle(.menu)

                    if selectedProvider == AIProviderType.appleIntelligence.rawValue {
                        #if canImport(FoundationModels)
                        if #available(iOS 26.0, *) {
                            Text("Runs on this iPhone. No API key.")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        } else {
                            appleIntelligenceUnavailableWarning
                        }
                        #else
                        appleIntelligenceUnavailableWarning
                        #endif
                    }
                } header: {
                    Text("AI")
                }

                if !subscriptionService.hasActiveSubscription && selectedProvider == AIProviderType.openai.rawValue {
                    Section {
                        VStack(alignment: .leading, spacing: 12) {
                            HStack(spacing: 8) {
                                Group {
                                    if showingApiKey {
                                        TextField("OpenAI API Key", text: $userAPIKeyStore.apiKey)
                                            .textInputAutocapitalization(.never)
                                            .autocorrectionDisabled()
                                    } else {
                                        SecureField("OpenAI API Key", text: $userAPIKeyStore.apiKey)
                                            .textInputAutocapitalization(.never)
                                            .autocorrectionDisabled()
                                    }
                                }
                                
                                Button(action: { showingApiKey.toggle() }) {
                                    Image(systemName: showingApiKey ? "eye.fill" : "eye.slash.fill")
                                        .foregroundStyle(.blue)
                                        .frame(width: 24, height: 24)
                                }
                                .buttonStyle(.plain)
                            }
                            .padding(.vertical, 8)
                            .padding(.horizontal, 12)
                            .background(Color(uiColor: .tertiarySystemFill))
                            .cornerRadius(8)
                            
                            Link(destination: URL(string: "https://platform.openai.com/api-keys")!) {
                                Text("Get an API key")
                                    .font(.subheadline)
                            }
                        }
                    } header: {
                        Text("OpenAI key")
                    } footer: {
                        Text("Needed for OpenAI if you are not subscribed. The key stays in the Keychain on this device.")
                    }
                }
                
                // Legal Section
                Section {
                    ForEach([
                        ("Terms of Service", "doc.text", "https://www.apple.com/legal/internet-services/itunes/dev/stdeula/"),
                        ("Privacy Policy", "hand.raised.fill", "https://www.freeprivacypolicy.com/live/e16560bd-109e-4dc2-a9d0-0fd8b28077ea")
                    ], id: \.0) { title, icon, urlString in
                        Link(destination: URL(string: urlString)!) {
                            HStack {
                                Label(title, systemImage: icon)
                                Spacer()
                                Image(systemName: "arrow.up.right")
                                    .font(.footnote)
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                }
                
                
                
                // Version info section
                Section {
                    VStack(alignment: .center, spacing: 4) {
                        Text("Version 1.5.0")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                        Text("Made with ❤️ by Simon")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity)
                    .listRowBackground(Color.clear)
                }
            }
            .navigationTitle("Settings")
            .sheet(isPresented: $showingSubscription) {
                SubscriptionView()
            }
        }
    }

    private var appleIntelligenceUnavailableWarning: some View {
        HStack(spacing: 8) {
            Image(systemName: "exclamationmark.triangle.fill")
                .foregroundStyle(.orange)
            Text("Needs iOS 26. Choose OpenAI for now.")
                .font(.caption)
                .foregroundStyle(.orange)
        }
    }
}

#Preview {
    SettingsView()
}
