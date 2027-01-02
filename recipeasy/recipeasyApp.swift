//
//  recipeasyApp.swift
//  recipeasy
//
//  Created by Simon Erlic on 2024-11-16.
//

import SwiftUI
import SwiftData
import WhatsNewKit

@main
struct recipeasyApp: App {
    let sharedModelContainer: ModelContainer
    @StateObject private var deepLinkHandler = DeepLinkHandler()

    init() {
        if ProcessInfo.processInfo.arguments.contains("-UITestResetAPIKey") {
            KeychainAPIKeyStore.delete()
            SharedDefaults.apiKey = ""
            SharedDefaults.groupDefaults?.synchronize()
            UserDefaults.standard.set("", forKey: SharedDefaults.apiKeyKey)
            UserDefaults.standard.removeObject(forKey: SharedDefaults.apiKeyKey)
            UserDefaults.standard.synchronize()
            UserDefaults(suiteName: "group.dev.serlic.recipeasy")?.set(AIProviderType.openai.rawValue, forKey: "AI_PROVIDER")
        } else {
            UserAPIKeyStore.migrateLegacyDefaultsIfNeeded()
        }

        do {
            // Use versioned schema to prevent data loss on future updates
            let schema = Schema(versionedSchema: RecipeSchemaV3.self)
            let modelConfiguration = ModelConfiguration(schema: schema)

            self.sharedModelContainer = try Self.makeModelContainer(
                schema: schema,
                configuration: modelConfiguration
            )
        } catch {
            // Log the error for debugging
            print("❌ ModelContainer initialization failed: \(error)")

            // Attempt recovery by creating a fresh container
            // This should only happen in extreme cases
            do {
                print("⚠️ Attempting to create fresh ModelContainer...")
                let schema = Schema(versionedSchema: RecipeSchemaV3.self)
                let modelConfiguration = ModelConfiguration(schema: schema)

                self.sharedModelContainer = try Self.makeModelContainer(
                    schema: schema,
                    configuration: modelConfiguration
                )
                print("✅ Fresh ModelContainer created successfully")
            } catch {
                // If this fails, the app cannot continue
                fatalError("Could not initialize ModelContainer: \(error)")
            }
        }

        SampleRecipeSeeder.seedIfNeeded(in: sharedModelContainer.mainContext)

        Task {
            await SubscriptionService.shared.updateSubscriptionStatus()
        }
    }

    /// Opens the versioned store, preferring the lightweight V2 → V3 plan.
    /// Stores created before a migration plan existed can still migrate
    /// automatically when reopened with the current schema.
    private static func makeModelContainer(
        schema: Schema,
        configuration: ModelConfiguration
    ) throws -> ModelContainer {
        do {
            return try ModelContainer(
                for: schema,
                migrationPlan: RecipeMigrationPlan.self,
                configurations: configuration
            )
        } catch {
            print("⚠️ Staged migration unavailable (\(error)); opening with lightweight schema migration")
            return try ModelContainer(
                for: schema,
                configurations: configuration
            )
        }
    }
    
    var body: some Scene {
        WindowGroup {
            ContentView()
                .modelContainer(sharedModelContainer)
                .environmentObject(deepLinkHandler)
                .environment(
                    \.whatsNew,
                     .init(
                        versionStore: UserDefaultsWhatsNewVersionStore(),
                        defaultLayout: WhatsNew.Layout(
                            featureListSpacing: 45
                        ),
                        whatsNewCollection: self
                    )
                )
                .onOpenURL { url in
                    guard url.scheme == "recipeasy" else {
                        return
                    }
                    
                    // Handle recipe deep links
                    if url.host == "recipe",
                       let recipeId = UUID(uuidString: url.lastPathComponent) {
                        deepLinkHandler.selectedRecipeId = recipeId
                    }
                    print("Handling URL: \(url)")
                    // Pass URL to handler for additional processing
                    deepLinkHandler.handleURL(url)
                }

        }
    }
}

// MARK: - App+WhatsNewCollectionProvider

extension recipeasyApp: WhatsNewCollectionProvider {
    
    /// A WhatsNewCollection
    var whatsNewCollection: WhatsNewCollection {
        WhatsNew(
            version: "1.1.0",
            title: "What's New",
            features: [
                .init(
                    image: .init(
                        systemName: "clock.circle",
                        foregroundColor: .cyan
                    ),
                    title: "Widgets",
                    subtitle: "A random recipe on your Home Screen."
                ),
                .init(
                    image: .init(
                        systemName: "printer.fill",
                        foregroundColor: .cyan
                    ),
                    title: "Print recipes",
                    subtitle: "Make a PDF to share."
                ),
                .init(
                    image: .init(
                        systemName: "wand.and.stars",
                        foregroundColor: .cyan
                    ),
                    title: "Better generation",
                    subtitle: "More consistent recipes."
                )
            ],
            primaryAction: .init(
                hapticFeedback: {
                    #if os(iOS)
                    .notification(.success)
                    #else
                    nil
                    #endif
                }()
            )
        )
        WhatsNew(
            version: "1.3.0",
            title: "What's New",
            features: [
                .init(
                    image: .init(
                        systemName: "folder",
                        foregroundColor: .cyan
                    ),
                    title: "Collections",
                    subtitle: "Group recipes your way."
                ),
                .init(
                    image: .init(
                        systemName: "magnifyingglass",
                        foregroundColor: .cyan
                    ),
                    title: "Search",
                    subtitle: "Find recipes by name or ingredient."
                ),
                .init(
                    image: .init(
                        systemName: "square.and.arrow.down",
                        foregroundColor: .cyan
                    ),
                    title: "Import PDFs",
                    subtitle: "Add a recipe from a PDF."
                )
            ],
            primaryAction: .init(
                hapticFeedback: {
                    #if os(iOS)
                    .notification(.success)
                    #else
                    nil
                    #endif
                }()
            )
        )
        WhatsNew(
            version: "1.4.0",
            title: "What's New",
            features: [
                .init(
                    image: .init(
                        systemName: "cpu.fill",
                        foregroundColor: .cyan
                    ),
                    title: "AI provider",
                    subtitle: "Pick OpenAI or Apple Intelligence."
                ),
                .init(
                    image: .init(
                        systemName: "shield.checkered",
                        foregroundColor: .cyan
                    ),
                    title: "Safer updates",
                    subtitle: "Recipes stay put when the app updates."
                ),
                .init(
                    image: .init(
                        systemName: "sparkles",
                        foregroundColor: .cyan
                    ),
                    title: "Clearer design",
                    subtitle: "Easier to read in light mode."
                )
            ],
            primaryAction: .init(
                hapticFeedback: {
                    #if os(iOS)
                    .notification(.success)
                    #else
                    nil
                    #endif
                }()
            )
        )
        WhatsNew(
            version: "1.5.0",
            title: "What's New",
            features: [
                .init(
                    image: .init(
                        systemName: "sparkles",
                        foregroundColor: .cyan
                    ),
                    title: "Smarter recipes",
                    subtitle: "Powered by a newer AI model."
                ),
                .init(
                    image: .init(
                        systemName: "person.2",
                        foregroundColor: .cyan
                    ),
                    title: "Servings",
                    subtitle: "Scale any recipe up or down."
                ),
                .init(
                    image: .init(
                        systemName: "cart",
                        foregroundColor: .cyan
                    ),
                    title: "Grocery list",
                    subtitle: "Turn recipes into one shopping list."
                ),
                .init(
                    image: .init(
                        systemName: "flame",
                        foregroundColor: .cyan
                    ),
                    title: "Cook mode",
                    subtitle: "Step by step, with tap-to-start timers."
                )
            ],
            primaryAction: .init(
                hapticFeedback: {
                    #if os(iOS)
                    .notification(.success)
                    #else
                    nil
                    #endif
                }()
            )
        )
    }

}

private extension AttributeContainer {
    
    /// A AttributeContainer with a given foreground color
    /// - Parameter color: The foreground color
    static func foregroundColor(
        _ color: Color
    ) -> Self {
        var container = Self()
        container.foregroundColor = color
        return container
    }
    
}

class DeepLinkHandler: ObservableObject {
    @Published var selectedRecipeId: UUID?
    @Published var showingImportURL: URL?
    @Published var showingImportModal = false
    
    func handleURL(_ url: URL) {
        guard let components = URLComponents(url: url, resolvingAgainstBaseURL: true) else { return }
        
        switch components.host {
        case "import":
            print("importing!")
            if let urlString = components.queryItems?.first(where: { $0.name == "url" })?.value,
               let importURL = URL(string: urlString) {
                showingImportURL = importURL
                showingImportModal = true
            }
        default:
            break
        }
    }
}
