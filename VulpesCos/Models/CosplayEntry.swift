import Foundation
import SwiftData

@Model
final class CosplayEntry {
    var id: UUID = UUID()
    var name: String = ""
    var cosplay: String = ""
    var facebookName: String = ""
    var facebookLink: String = ""
    var instagramName: String = ""
    var instagramLink: String = ""
    var imageNumber: String = ""

    @Attribute(.externalStorage)
    var referenceImageData: Data?

    var createdAt: Date = Date()
    var updatedAt: Date = Date()

    var convention: Convention?

    init(
        id: UUID = UUID(),
        name: String = "",
        cosplay: String = "",
        facebookName: String = "",
        facebookLink: String = "",
        instagramName: String = "",
        instagramLink: String = "",
        imageNumber: String = "",
        referenceImageData: Data? = nil,
        createdAt: Date = Date(),
        updatedAt: Date = Date(),
        convention: Convention? = nil
    ) {
        self.id = id
        self.name = name
        self.cosplay = cosplay
        self.facebookName = facebookName
        self.facebookLink = facebookLink
        self.instagramName = instagramName
        self.instagramLink = instagramLink
        self.imageNumber = imageNumber
        self.referenceImageData = referenceImageData
        self.createdAt = createdAt
        self.updatedAt = updatedAt
        self.convention = convention
    }

    var displayTitle: String {
        let trimmedCosplay = cosplay.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmedCosplay.isEmpty {
            return trimmedCosplay
        }
        let trimmedName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmedName.isEmpty {
            return trimmedName
        }
        let trimmedImage = imageNumber.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmedImage.isEmpty {
            return "Frame #\(trimmedImage)"
        }
        return "Untitled Entry"
    }

    var displaySubtitle: String? {
        let trimmedCosplay = cosplay.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmedCosplay.isEmpty && !trimmedName.isEmpty {
            return trimmedName
        }
        return nil
    }

    var formattedImageNumber: String? {
        let trimmed = imageNumber.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        return trimmed.hasPrefix("#") ? trimmed : "#\(trimmed)"
    }

    var hasInstagram: Bool {
        !instagramName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ||
        !instagramLink.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    var hasFacebook: Bool {
        !facebookName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ||
        !facebookLink.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    func matches(searchText: String) -> Bool {
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else { return true }
        let fields = [
            name,
            cosplay,
            instagramName,
            facebookName,
            imageNumber,
            convention?.name ?? ""
        ]
        return fields.contains { $0.localizedCaseInsensitiveContains(query) }
    }
}
