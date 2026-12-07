import Foundation
import SwiftData

enum PreviewSampleData {
    @MainActor
    static func makeContainer() -> ModelContainer {
        let schema = Schema([Convention.self, CosplayEntry.self])
        let configuration = ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)
        do {
            let container = try ModelContainer(for: schema, configurations: [configuration])
            seed(into: container.mainContext)
            return container
        } catch {
            fatalError("Failed to create preview ModelContainer: \(error)")
        }
    }

    @MainActor
    static func seed(into context: ModelContext) {
        let kamiCon = Convention(name: "Kami-Con 2027", dateCreated: Date())
        let dragonCon = Convention(name: "Dragon Con 2026", dateCreated: Date().addingTimeInterval(-86400 * 120))
        let general = Convention(name: Convention.defaultConventionName, dateCreated: .distantPast)

        context.insert(kamiCon)
        context.insert(dragonCon)
        context.insert(general)

        let entries = [
            CosplayEntry(
                name: "Kira Vance",
                cosplay: "Ahri (Spirit Blossom) — League of Legends",
                facebookName: "Kira Vance Cosplay",
                facebookLink: "https://www.facebook.com/kiravancecosplay",
                instagramName: "kiravance.cos",
                instagramLink: "https://www.instagram.com/kiravance.cos/",
                imageNumber: "DSC0142",
                convention: kamiCon
            ),
            CosplayEntry(
                name: "Soren Sato",
                cosplay: "Gojo Satoru — Jujutsu Kaisen",
                instagramName: "soren_props",
                instagramLink: "https://www.instagram.com/soren_props/",
                imageNumber: "0418",
                convention: kamiCon
            ),
            CosplayEntry(
                name: "Mina Ashido",
                cosplay: "2B — NieR:Automata",
                facebookName: "MinaCreates",
                facebookLink: "https://www.facebook.com/minacreates",
                imageNumber: "IMG_2089",
                convention: dragonCon
            ),
            CosplayEntry(
                name: "FoxMask Studio",
                cosplay: "Kitsune Original Armor",
                instagramName: "foxmask_studio",
                instagramLink: "https://www.instagram.com/foxmask_studio/",
                imageNumber: "DSC0991",
                convention: general
            )
        ]

        entries.forEach { context.insert($0) }
        try? context.save()
    }
}
