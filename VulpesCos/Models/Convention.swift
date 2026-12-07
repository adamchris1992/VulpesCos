import Foundation
import SwiftData

@Model
final class Convention {
    static let defaultConventionName = "General / Unassigned"

    var id: UUID = UUID()
    var name: String = ""
    var dateCreated: Date = Date()

    @Relationship(deleteRule: .cascade, inverse: \CosplayEntry.convention)
    var entries: [CosplayEntry] = []

    init(
        id: UUID = UUID(),
        name: String,
        dateCreated: Date = Date()
    ) {
        self.id = id
        self.name = name
        self.dateCreated = dateCreated
    }

    var isDefaultFallback: Bool {
        name == Self.defaultConventionName
    }

    /// Ensures the default fallback convention exists and returns it.
    @MainActor
    static func ensureDefaultConvention(in context: ModelContext) -> Convention {
        let fallbackName = Self.defaultConventionName
        let descriptor = FetchDescriptor<Convention>(
            predicate: #Predicate<Convention> { $0.name == fallbackName }
        )
        if let existing = try? context.fetch(descriptor).first {
            return existing
        }
        let fallback = Convention(name: fallbackName, dateCreated: .distantPast)
        context.insert(fallback)
        try? context.save()
        return fallback
    }
}
