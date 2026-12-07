import PhotosUI
import SwiftData
import SwiftUI
import UIKit

struct EntryEditorView: View {
    private enum Field: Hashable {
        case imageNumber
        case cosplay
        case name
        case instagramName
        case instagramLink
        case facebookName
        case facebookLink
    }

    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss

    @Query(sort: \Convention.dateCreated, order: .reverse)
    private var conventions: [Convention]

    let entry: CosplayEntry?
    let initialConvention: Convention?

    @State private var selectedConventionID: UUID?
    @State private var imageNumber: String = ""
    @State private var cosplay: String = ""
    @State private var name: String = ""
    @State private var instagramName: String = ""
    @State private var instagramLink: String = ""
    @State private var facebookName: String = ""
    @State private var facebookLink: String = ""
    @State private var referenceImageData: Data?

    @State private var instagramLinkManuallyEdited = false
    @State private var selectedPhotoItem: PhotosPickerItem?
    @State private var showCameraPicker = false
    @State private var showCameraUnavailableAlert = false
    @State private var showNewConventionAlert = false
    @State private var newConventionName = ""

    @FocusState private var focusedField: Field?

    init(entry: CosplayEntry? = nil, initialConvention: Convention? = nil) {
        self.entry = entry
        self.initialConvention = initialConvention
    }

    private var sortedConventions: [Convention] {
        conventions.sorted { lhs, rhs in
            if lhs.isDefaultFallback != rhs.isDefaultFallback {
                return !lhs.isDefaultFallback
            }
            return lhs.dateCreated > rhs.dateCreated
        }
    }

    var body: some View {
        NavigationStack {
            Form {
                conventionSection
                photoSection
                cameraFrameSection
                cosplayerSection
                instagramSection
                facebookSection
            }
            .scrollContentBackground(.hidden)
            .background(VulpesTheme.background)
            .navigationTitle(entry == nil ? "New Cosplay Entry" : "Edit Entry")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") {
                        dismiss()
                    }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        saveEntry()
                    }
                    .fontWeight(.semibold)
                }
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button("Done") {
                        focusedField = nil
                    }
                    .fontWeight(.semibold)
                }
            }
            .onAppear {
                loadInitialState()
            }
            .onChange(of: selectedPhotoItem) { _, newItem in
                guard let newItem else { return }
                Task {
                    if let rawData = try? await newItem.loadTransferable(type: Data.self),
                       let compressed = ImageCompressor.compressData(rawData) {
                        await MainActor.run {
                            self.referenceImageData = compressed
                        }
                    }
                }
            }
            .sheet(isPresented: $showCameraPicker) {
                CameraPickerView { image in
                    if let compressed = ImageCompressor.compress(image) {
                        referenceImageData = compressed
                    }
                }
                .ignoresSafeArea()
            }
            .alert("Camera Unavailable", isPresented: $showCameraUnavailableAlert) {
                Button("OK", role: .cancel) {}
            } message: {
                Text("This device does not have an available camera. You can still choose a photo from your library.")
            }
            .alert("New Convention", isPresented: $showNewConventionAlert) {
                TextField("e.g. Kami-Con 2027", text: $newConventionName)
                Button("Cancel", role: .cancel) {
                    newConventionName = ""
                }
                Button("Create") {
                    createInlineConvention()
                }
            } message: {
                Text("Create a convention to group this entry under.")
            }
        }
    }

    private var conventionSection: some View {
        Section("Convention") {
            Picker("Convention", selection: $selectedConventionID) {
                ForEach(sortedConventions) { convention in
                    Text(convention.name)
                        .tag(Optional(convention.id))
                }
            }

            Button {
                newConventionName = ""
                showNewConventionAlert = true
            } label: {
                Label("New Convention", systemImage: "plus.circle.fill")
                    .foregroundStyle(VulpesTheme.accent)
            }
        }
        .listRowBackground(VulpesTheme.cardBackground)
    }

    private var photoSection: some View {
        Section("Reference Photo") {
            if let data = referenceImageData, let uiImage = UIImage(data: data) {
                HStack {
                    Spacer()
                    Image(uiImage: uiImage)
                        .resizable()
                        .scaledToFill()
                        .frame(width: 160, height: 160)
                        .clipShape(RoundedRectangle(cornerRadius: VulpesTheme.cornerRadius, style: .continuous))
                    Spacer()
                }
                .padding(.vertical, 6)
            }

            HStack(spacing: 12) {
                Button {
                    if UIImagePickerController.isSourceTypeAvailable(.camera) {
                        showCameraPicker = true
                    } else {
                        showCameraUnavailableAlert = true
                    }
                } label: {
                    Label("Take Photo", systemImage: "camera.fill")
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 10)
                        .background(VulpesTheme.elevatedSurface)
                        .clipShape(RoundedRectangle(cornerRadius: VulpesTheme.smallCornerRadius, style: .continuous))
                }
                .buttonStyle(.plain)

                PhotosPicker(selection: $selectedPhotoItem, matching: .images) {
                    Label("Library", systemImage: "photo.on.rectangle")
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 10)
                        .background(VulpesTheme.elevatedSurface)
                        .clipShape(RoundedRectangle(cornerRadius: VulpesTheme.smallCornerRadius, style: .continuous))
                }
                .buttonStyle(.plain)
            }

            if referenceImageData != nil {
                Button(role: .destructive) {
                    referenceImageData = nil
                    selectedPhotoItem = nil
                } label: {
                    Label("Remove Photo", systemImage: "trash")
                }
            }
        }
        .listRowBackground(VulpesTheme.cardBackground)
    }

    private var cameraFrameSection: some View {
        Section("Camera Image Number") {
            HStack {
                TextField("e.g. DSC0142 or 0142", text: $imageNumber)
                    .font(.system(.body, design: .monospaced))
                    .textInputAutocapitalization(.characters)
                    .autocorrectionDisabled()
                    .focused($focusedField, equals: .imageNumber)
                    .submitLabel(.next)
                    .onSubmit { focusedField = .cosplay }

                if !imageNumber.isEmpty {
                    Button {
                        imageNumber = ""
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundStyle(VulpesTheme.secondaryText)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .listRowBackground(VulpesTheme.cardBackground)
    }

    private var cosplayerSection: some View {
        Section("Cosplayer Details") {
            TextField("Cosplay / Character & Series", text: $cosplay)
                .focused($focusedField, equals: .cosplay)
                .submitLabel(.next)
                .onSubmit { focusedField = .name }

            TextField("Cosplayer Name / Alias", text: $name)
                .focused($focusedField, equals: .name)
                .submitLabel(.next)
                .onSubmit { focusedField = .instagramName }
        }
        .listRowBackground(VulpesTheme.cardBackground)
    }

    private var instagramSection: some View {
        Section("Instagram") {
            TextField("Instagram Handle (e.g. adamantium922)", text: $instagramName)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .focused($focusedField, equals: .instagramName)
                .submitLabel(.next)
                .onSubmit { focusedField = .instagramLink }
                .onChange(of: instagramName) { _, newValue in
                    let normalized = SocialURLHelper.normalizeInstagramHandle(newValue)
                    if !instagramLinkManuallyEdited {
                        instagramLink = SocialURLHelper.instagramWebURLString(fromHandle: normalized)
                    }
                }

            HStack(spacing: 8) {
                TextField("Instagram Link", text: $instagramLink)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .keyboardType(.URL)
                    .focused($focusedField, equals: .instagramLink)
                    .submitLabel(.next)
                    .onSubmit { focusedField = .facebookName }
                    .onChange(of: instagramLink) { _, newValue in
                        let autoGenerated = SocialURLHelper.instagramWebURLString(fromHandle: instagramName)
                        if newValue.isEmpty {
                            instagramLinkManuallyEdited = false
                        } else if newValue != autoGenerated {
                            instagramLinkManuallyEdited = true
                        }
                    }

                Button("Paste") {
                    if let clip = UIPasteboard.general.string {
                        instagramLinkManuallyEdited = true
                        instagramLink = clip.trimmingCharacters(in: .whitespacesAndNewlines)
                    }
                }
                .font(.caption.weight(.semibold))
                .foregroundStyle(VulpesTheme.accent)
                .buttonStyle(.borderless)
            }

            if !instagramName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ||
               !instagramLink.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                Button {
                    SocialURLHelper.openInstagram(handle: instagramName, link: instagramLink)
                } label: {
                    Label("Test Instagram Link", systemImage: "arrow.up.right.square")
                        .foregroundStyle(VulpesTheme.accent)
                }
            }
        }
        .listRowBackground(VulpesTheme.cardBackground)
    }

    private var facebookSection: some View {
        Section("Facebook") {
            TextField("Facebook Name", text: $facebookName)
                .focused($focusedField, equals: .facebookName)
                .submitLabel(.next)
                .onSubmit { focusedField = .facebookLink }

            HStack(spacing: 8) {
                TextField("Facebook Link", text: $facebookLink)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .keyboardType(.URL)
                    .focused($focusedField, equals: .facebookLink)
                    .submitLabel(.done)
                    .onSubmit {
                        normalizeFacebookLinkField()
                        focusedField = nil
                    }

                Button("Paste") {
                    if let clip = UIPasteboard.general.string {
                        let cleaned = clip.trimmingCharacters(in: .whitespacesAndNewlines)
                        facebookLink = SocialURLHelper.sanitizeWebURL(cleaned)?.absoluteString ?? cleaned
                    }
                }
                .font(.caption.weight(.semibold))
                .foregroundStyle(VulpesTheme.accent)
                .buttonStyle(.borderless)
            }

            if !facebookName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ||
               !facebookLink.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                Button {
                    normalizeFacebookLinkField()
                    SocialURLHelper.openFacebook(name: facebookName, link: facebookLink)
                } label: {
                    Label("Test Facebook Link", systemImage: "arrow.up.right.square")
                        .foregroundStyle(VulpesTheme.accent)
                }
            }
        }
        .listRowBackground(VulpesTheme.cardBackground)
    }

    private func loadInitialState() {
        let fallback = Convention.ensureDefaultConvention(in: modelContext)

        if let entry {
            selectedConventionID = entry.convention?.id ?? fallback.id
            imageNumber = entry.imageNumber
            cosplay = entry.cosplay
            name = entry.name
            instagramName = entry.instagramName
            instagramLink = entry.instagramLink
            facebookName = entry.facebookName
            facebookLink = entry.facebookLink
            referenceImageData = entry.referenceImageData

            let expectedAutoLink = SocialURLHelper.instagramWebURLString(fromHandle: entry.instagramName)
            instagramLinkManuallyEdited = !entry.instagramLink.isEmpty && entry.instagramLink != expectedAutoLink
        } else {
            selectedConventionID = initialConvention?.id ?? sortedConventions.first?.id ?? fallback.id
        }
    }

    private func normalizeFacebookLinkField() {
        let trimmed = facebookLink.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        if let sanitized = SocialURLHelper.sanitizeWebURL(trimmed) {
            facebookLink = sanitized.absoluteString
        }
    }

    private func createInlineConvention() {
        let trimmed = newConventionName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }

        if let existing = conventions.first(where: { $0.name.caseInsensitiveCompare(trimmed) == .orderedSame }) {
            selectedConventionID = existing.id
            newConventionName = ""
            return
        }

        let created = Convention(name: trimmed, dateCreated: Date())
        modelContext.insert(created)
        try? modelContext.save()
        selectedConventionID = created.id
        newConventionName = ""
    }

    private func saveEntry() {
        normalizeFacebookLinkField()
        let normalizedIGHandle = SocialURLHelper.normalizeInstagramHandle(instagramName)
        let resolvedConvention = conventions.first(where: { $0.id == selectedConventionID })
            ?? Convention.ensureDefaultConvention(in: modelContext)

        let sanitizedIGLink = SocialURLHelper.sanitizeWebURL(instagramLink)?.absoluteString
            ?? instagramLink.trimmingCharacters(in: .whitespacesAndNewlines)
        let sanitizedFBLink = SocialURLHelper.sanitizeWebURL(facebookLink)?.absoluteString
            ?? facebookLink.trimmingCharacters(in: .whitespacesAndNewlines)

        let now = Date()
        if let entry {
            entry.name = name.trimmingCharacters(in: .whitespacesAndNewlines)
            entry.cosplay = cosplay.trimmingCharacters(in: .whitespacesAndNewlines)
            entry.facebookName = facebookName.trimmingCharacters(in: .whitespacesAndNewlines)
            entry.facebookLink = sanitizedFBLink
            entry.instagramName = normalizedIGHandle
            entry.instagramLink = sanitizedIGLink
            entry.imageNumber = imageNumber.trimmingCharacters(in: .whitespacesAndNewlines)
            entry.referenceImageData = referenceImageData
            entry.convention = resolvedConvention
            entry.updatedAt = now
        } else {
            let newEntry = CosplayEntry(
                name: name.trimmingCharacters(in: .whitespacesAndNewlines),
                cosplay: cosplay.trimmingCharacters(in: .whitespacesAndNewlines),
                facebookName: facebookName.trimmingCharacters(in: .whitespacesAndNewlines),
                facebookLink: sanitizedFBLink,
                instagramName: normalizedIGHandle,
                instagramLink: sanitizedIGLink,
                imageNumber: imageNumber.trimmingCharacters(in: .whitespacesAndNewlines),
                referenceImageData: referenceImageData,
                createdAt: now,
                updatedAt: now,
                convention: resolvedConvention
            )
            modelContext.insert(newEntry)
        }

        try? modelContext.save()
        dismiss()
    }
}

#Preview {
    EntryEditorView()
        .modelContainer(PreviewSampleData.makeContainer())
        .preferredColorScheme(.dark)
}
