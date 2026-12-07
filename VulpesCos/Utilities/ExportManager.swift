import Foundation
import SwiftData

enum ExportManager {
    struct ExportPayload: Codable, Sendable {
        let exportedAt: Date
        let appVersion: String
        let totalConventions: Int
        let totalEntries: Int
        let conventions: [ExportConvention]
    }

    struct ExportConvention: Codable, Sendable {
        let id: UUID
        let name: String
        let dateCreated: Date
        let entries: [ExportEntry]
    }

    struct ExportEntry: Codable, Sendable {
        let id: UUID
        let conventionName: String
        let name: String
        let cosplay: String
        let facebookName: String
        let facebookLink: String
        let instagramName: String
        let instagramLink: String
        let imageNumber: String
        let hasReferenceImage: Bool
        let referenceImageBase64: String?
        let createdAt: Date
        let updatedAt: Date
    }

    struct ImportSummary: Sendable {
        let conventionsAdded: Int
        let entriesAdded: Int
        let entriesSkipped: Int
    }

    enum ExportError: LocalizedError {
        case invalidBackupFile

        var errorDescription: String? {
            switch self {
            case .invalidBackupFile:
                return "The selected file is not a valid VulpesCos JSON backup."
            }
        }
    }

    static func appVersionString() -> String {
        let short = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0.0"
        let build = Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "1"
        return "\(short) (\(build))"
    }

    static func makeExportFilename(date: Date = Date()) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM-dd"
        return "VulpesCos_Export_\(formatter.string(from: date)).json"
    }

    @MainActor
    static func buildPayload(
        conventions: [Convention],
        includeImageBase64: Bool = true
    ) -> ExportPayload {
        let sortedConventions = conventions.sorted { lhs, rhs in
            if lhs.isDefaultFallback != rhs.isDefaultFallback {
                return !lhs.isDefaultFallback
            }
            return lhs.dateCreated > rhs.dateCreated
        }

        var totalEntryCount = 0
        let exportConventions: [ExportConvention] = sortedConventions.map { convention in
            let sortedEntries = convention.entries.sorted { $0.createdAt > $1.createdAt }
            totalEntryCount += sortedEntries.count
            let mappedEntries = sortedEntries.map { entry in
                let base64: String? = if includeImageBase64, let data = entry.referenceImageData {
                    data.base64EncodedString()
                } else {
                    nil
                }
                return ExportEntry(
                    id: entry.id,
                    conventionName: convention.name,
                    name: entry.name,
                    cosplay: entry.cosplay,
                    facebookName: entry.facebookName,
                    facebookLink: entry.facebookLink,
                    instagramName: entry.instagramName,
                    instagramLink: entry.instagramLink,
                    imageNumber: entry.imageNumber,
                    hasReferenceImage: entry.referenceImageData != nil,
                    referenceImageBase64: base64,
                    createdAt: entry.createdAt,
                    updatedAt: entry.updatedAt
                )
            }
            return ExportConvention(
                id: convention.id,
                name: convention.name,
                dateCreated: convention.dateCreated,
                entries: mappedEntries
            )
        }

        return ExportPayload(
            exportedAt: Date(),
            appVersion: appVersionString(),
            totalConventions: exportConventions.count,
            totalEntries: totalEntryCount,
            conventions: exportConventions
        )
    }

    @MainActor
    static func exportJSONData(
        conventions: [Convention],
        includeImageBase64: Bool = true
    ) throws -> Data {
        let payload = buildPayload(conventions: conventions, includeImageBase64: includeImageBase64)
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        return try encoder.encode(payload)
    }

    @MainActor
    static func writeExportFile(
        conventions: [Convention],
        includeImageBase64: Bool = true
    ) throws -> URL {
        let data = try exportJSONData(conventions: conventions, includeImageBase64: includeImageBase64)
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(makeExportFilename())
        try data.write(to: url, options: .atomic)
        return url
    }

    @MainActor
    static func importJSONData(_ data: Data, into context: ModelContext) throws -> ImportSummary {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        guard let payload = try? decoder.decode(ExportPayload.self, from: data) else {
            throw ExportError.invalidBackupFile
        }

        let existingConventions = (try? context.fetch(FetchDescriptor<Convention>())) ?? []
        let existingEntries = (try? context.fetch(FetchDescriptor<CosplayEntry>())) ?? []

        var conventionByID = Dictionary(uniqueKeysWithValues: existingConventions.map { ($0.id, $0) })
        var conventionByName = Dictionary(uniqueKeysWithValues: existingConventions.map { ($0.name.lowercased(), $0) })
        var existingEntryIDs = Set(existingEntries.map(\.id))

        var conventionsAdded = 0
        var entriesAdded = 0
        var entriesSkipped = 0

        for exportedConv in payload.conventions {
            let targetConvention: Convention
            if let byID = conventionByID[exportedConv.id] {
                targetConvention = byID
            } else if let byName = conventionByName[exportedConv.name.lowercased()] {
                targetConvention = byName
            } else {
                let created = Convention(
                    id: exportedConv.id,
                    name: exportedConv.name,
                    dateCreated: exportedConv.dateCreated
                )
                context.insert(created)
                conventionByID[created.id] = created
                conventionByName[created.name.lowercased()] = created
                targetConvention = created
                conventionsAdded += 1
            }

            for exportedEntry in exportedConv.entries {
                if existingEntryIDs.contains(exportedEntry.id) {
                    entriesSkipped += 1
                    continue
                }

                let imageData: Data? = exportedEntry.referenceImageBase64.flatMap {
                    Data(base64Encoded: $0)
                }

                let entry = CosplayEntry(
                    id: exportedEntry.id,
                    name: exportedEntry.name,
                    cosplay: exportedEntry.cosplay,
                    facebookName: exportedEntry.facebookName,
                    facebookLink: exportedEntry.facebookLink,
                    instagramName: exportedEntry.instagramName,
                    instagramLink: exportedEntry.instagramLink,
                    imageNumber: exportedEntry.imageNumber,
                    referenceImageData: imageData,
                    createdAt: exportedEntry.createdAt,
                    updatedAt: exportedEntry.updatedAt,
                    convention: targetConvention
                )
                context.insert(entry)
                existingEntryIDs.insert(entry.id)
                entriesAdded += 1
            }
        }

        try context.save()
        return ImportSummary(
            conventionsAdded: conventionsAdded,
            entriesAdded: entriesAdded,
            entriesSkipped: entriesSkipped
        )
    }
}
