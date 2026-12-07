import SwiftData
import UIKit
import XCTest
@testable import VulpesCos

@MainActor
final class VulpesCosTests: XCTestCase {
    func testNormalizeInstagramHandle() {
        XCTAssertEqual(SocialURLHelper.normalizeInstagramHandle("@adamantium922"), "adamantium922")
        XCTAssertEqual(SocialURLHelper.normalizeInstagramHandle("  @@kira_cos/ "), "kira_cos")
        XCTAssertEqual(
            SocialURLHelper.normalizeInstagramHandle("https://www.instagram.com/foxmask_studio/"),
            "foxmask_studio"
        )
        XCTAssertEqual(SocialURLHelper.normalizeInstagramHandle(""), "")
    }

    func testSanitizeWebURL() {
        XCTAssertEqual(
            SocialURLHelper.sanitizeWebURL("instagram.com/adamantium922")?.absoluteString,
            "https://instagram.com/adamantium922"
        )
        XCTAssertEqual(
            SocialURLHelper.sanitizeWebURL("  https://www.facebook.com/kiravance ")?.absoluteString,
            "https://www.facebook.com/kiravance"
        )
        XCTAssertNil(SocialURLHelper.sanitizeWebURL("   "))
    }

    func testInstagramAndFacebookURLTargets() {
        let igTargets = SocialURLHelper.instagramURLs(handle: "@ahri_cos", link: "")
        XCTAssertEqual(igTargets.appURL?.absoluteString, "instagram://user?username=ahri_cos")
        XCTAssertEqual(igTargets.webURL?.absoluteString, "https://www.instagram.com/ahri_cos/")

        let fbTargets = SocialURLHelper.facebookURLs(name: "Kira Vance", link: "facebook.com/kiravance")
        XCTAssertEqual(fbTargets.webURL?.absoluteString, "https://facebook.com/kiravance")
        XCTAssertTrue(fbTargets.appURL?.absoluteString.hasPrefix("fb://facewebmodal/f?href=") == true)
    }

    func testImageCompressorDownsamplesLargeImage() {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1.0
        let renderer = UIGraphicsImageRenderer(size: CGSize(width: 2048, height: 1024), format: format)
        let largeImage = renderer.image { ctx in
            UIColor.orange.setFill()
            ctx.fill(CGRect(x: 0, y: 0, width: 2048, height: 1024))
        }

        let compressedData = ImageCompressor.compress(largeImage)
        XCTAssertNotNil(compressedData)

        if let compressedData, let decoded = UIImage(data: compressedData) {
            XCTAssertLessThanOrEqual(max(decoded.size.width, decoded.size.height), 1024)
        } else {
            XCTFail("Failed to decode compressed JPEG data")
        }
    }

    func testSwiftDataSearchAndExportImportRoundTrip() throws {
        let schema = Schema([Convention.self, CosplayEntry.self])
        let config = ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)
        let container = try ModelContainer(for: schema, configurations: [config])
        let context = container.mainContext

        let fallback = Convention.ensureDefaultConvention(in: context)
        XCTAssertEqual(fallback.name, Convention.defaultConventionName)

        let kamiCon = Convention(name: "Kami-Con 2027")
        context.insert(kamiCon)

        let entry = CosplayEntry(
            name: "Kira Vance",
            cosplay: "Ahri",
            facebookName: "Kira Cosplay",
            facebookLink: "https://facebook.com/kiracosplay",
            instagramName: "kira_cos",
            instagramLink: "https://www.instagram.com/kira_cos/",
            imageNumber: "DSC0142",
            convention: kamiCon
        )
        context.insert(entry)
        try context.save()

        XCTAssertTrue(entry.matches(searchText: "DSC0142"))
        XCTAssertTrue(entry.matches(searchText: "kami-con"))
        XCTAssertTrue(entry.matches(searchText: "kira_cos"))
        XCTAssertFalse(entry.matches(searchText: "nonexistent"))

        let jsonData = try ExportManager.exportJSONData(conventions: [kamiCon, fallback])

        // Import into a fresh in-memory container
        let targetContainer = try ModelContainer(for: schema, configurations: [config])
        let targetContext = targetContainer.mainContext

        let summary = try ExportManager.importJSONData(jsonData, into: targetContext)
        XCTAssertEqual(summary.conventionsAdded, 2)
        XCTAssertEqual(summary.entriesAdded, 1)
        XCTAssertEqual(summary.entriesSkipped, 0)

        // Re-importing the same backup should skip duplicate entries
        let secondSummary = try ExportManager.importJSONData(jsonData, into: targetContext)
        XCTAssertEqual(secondSummary.entriesAdded, 0)
        XCTAssertEqual(secondSummary.entriesSkipped, 1)
    }
}
