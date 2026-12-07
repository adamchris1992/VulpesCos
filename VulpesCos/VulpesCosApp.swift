import SwiftData
import SwiftUI

@main
struct VulpesCosApp: App {
    private let sharedModelContainer: ModelContainer

    init() {
        let isRunningTests = ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] != nil
        let schema = Schema([Convention.self, CosplayEntry.self])
        let configuration = ModelConfiguration(
            schema: schema,
            isStoredInMemoryOnly: isRunningTests
        )

        do {
            sharedModelContainer = try ModelContainer(for: schema, configurations: [configuration])
        } catch {
            fatalError("Could not create ModelContainer: \(error)")
        }

        if !isRunningTests {
            let context = sharedModelContainer.mainContext
            _ = Convention.ensureDefaultConvention(in: context)
        }
    }

    var body: some Scene {
        WindowGroup {
            CosplayListView()
                .preferredColorScheme(.dark)
                .tint(VulpesTheme.accent)
        }
        .modelContainer(sharedModelContainer)
    }
}
