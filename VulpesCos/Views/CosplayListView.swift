import SwiftData
import SwiftUI
import UniformTypeIdentifiers

enum ViewMode: String, CaseIterable {
    case grouped
    case flat
}

struct CosplayListView: View {
    private struct EditorContext: Identifiable {
        let id = UUID()
        let entry: CosplayEntry?
        let initialConvention: Convention?
    }

    private struct ExportItem: Identifiable {
        let id = UUID()
        let url: URL
    }

    @Environment(\.modelContext) private var modelContext

    @Query(sort: \Convention.dateCreated, order: .reverse)
    private var conventions: [Convention]

    @Query(sort: \CosplayEntry.createdAt, order: .reverse)
    private var allEntries: [CosplayEntry]

    @AppStorage("viewMode") private var viewMode: ViewMode = .grouped

    @State private var searchText = ""
    @State private var collapsedConventionIDs: Set<UUID> = []

    @State private var showQRSheet = false
    @State private var editorContext: EditorContext?
    @State private var exportItem: ExportItem?
    @State private var showFileImporter = false

    @State private var showNewConventionAlert = false
    @State private var newConventionName = ""

    @State private var entryPendingDelete: CosplayEntry?
    @State private var statusAlertTitle = ""
    @State private var statusAlertMessage = ""
    @State private var showStatusAlert = false

    private var sortedConventions: [Convention] {
        conventions.sorted { lhs, rhs in
            if lhs.isDefaultFallback != rhs.isDefaultFallback {
                return !lhs.isDefaultFallback
            }
            return lhs.dateCreated > rhs.dateCreated
        }
    }

    private var filteredEntries: [CosplayEntry] {
        allEntries.filter { $0.matches(searchText: searchText) }
    }

    var body: some View {
        NavigationStack {
            ZStack(alignment: .bottomTrailing) {
                VulpesTheme.background.ignoresSafeArea()

                Group {
                    if allEntries.isEmpty {
                        emptyStateView
                    } else if filteredEntries.isEmpty {
                        ContentUnavailableView.search(text: searchText)
                    } else {
                        mainListContent
                    }
                }

                floatingAddButton
            }
            .navigationTitle("VulpesCos")
            .searchable(
                text: $searchText,
                placement: .navigationBarDrawer(displayMode: .always),
                prompt: "Search cosplay, name, @handle, #frame, or con"
            )
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button {
                        showQRSheet = true
                    } label: {
                        Image(systemName: "qrcode")
                            .font(.title3)
                    }
                    .accessibilityLabel("My Instagram QR Code")
                }

                ToolbarItemGroup(placement: .topBarTrailing) {
                    Button {
                        withAnimation(.snappy) {
                            viewMode = viewMode == .grouped ? .flat : .grouped
                        }
                    } label: {
                        Image(systemName: viewMode == .grouped ? "rectangle.grid.1x2" : "list.bullet")
                    }
                    .accessibilityLabel(viewMode == .grouped ? "Switch to Flat List" : "Switch to Grouped View")

                    Menu {
                        Picker("View Mode", selection: $viewMode) {
                            Label("Grouped by Convention", systemImage: "rectangle.grid.1x2")
                                .tag(ViewMode.grouped)
                            Label("Full Flat List", systemImage: "list.bullet")
                                .tag(ViewMode.flat)
                        }

                        Divider()

                        Button {
                            newConventionName = ""
                            showNewConventionAlert = true
                        } label: {
                            Label("Add Convention", systemImage: "folder.badge.plus")
                        }

                        Button {
                            exportJSONBackup()
                        } label: {
                            Label("Export JSON Backup", systemImage: "square.and.arrow.up")
                        }

                        Button {
                            showFileImporter = true
                        } label: {
                            Label("Import JSON Backup", systemImage: "square.and.arrow.down")
                        }
                    } label: {
                        Image(systemName: "ellipsis.circle")
                            .font(.title3)
                    }
                }
            }
            .sheet(isPresented: $showQRSheet) {
                InstagramQRView()
            }
            .sheet(item: $editorContext) { context in
                EntryEditorView(entry: context.entry, initialConvention: context.initialConvention)
            }
            .sheet(item: $exportItem) { item in
                ShareSheet(activityItems: [item.url])
            }
            .fileImporter(
                isPresented: $showFileImporter,
                allowedContentTypes: [.json],
                allowsMultipleSelection: false
            ) { result in
                handleImportResult(result)
            }
            .alert("New Convention", isPresented: $showNewConventionAlert) {
                TextField("e.g. Kami-Con 2027", text: $newConventionName)
                Button("Cancel", role: .cancel) {
                    newConventionName = ""
                }
                Button("Create") {
                    createConvention()
                }
            } message: {
                Text("Add a convention to organize your cosplay shoots.")
            }
            .alert("Delete Entry?", isPresented: Binding(
                get: { entryPendingDelete != nil },
                set: { if !$0 { entryPendingDelete = nil } }
            )) {
                Button("Cancel", role: .cancel) {
                    entryPendingDelete = nil
                }
                Button("Delete", role: .destructive) {
                    if let target = entryPendingDelete {
                        modelContext.delete(target)
                        try? modelContext.save()
                        entryPendingDelete = nil
                    }
                }
            } message: {
                Text("This will permanently remove \"\(entryPendingDelete?.displayTitle ?? "this entry")\".")
            }
            .alert(statusAlertTitle, isPresented: $showStatusAlert) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(statusAlertMessage)
            }
        }
    }

    private var mainListContent: some View {
        List {
            if viewMode == .grouped {
                ForEach(sortedConventions) { convention in
                    let matchingEntries = convention.entries
                        .filter { $0.matches(searchText: searchText) }
                        .sorted { $0.createdAt > $1.createdAt }

                    if !matchingEntries.isEmpty || searchText.isEmpty && !convention.isDefaultFallback {
                        Section {
                            if !collapsedConventionIDs.contains(convention.id) {
                                ForEach(matchingEntries) { entry in
                                    entryRowButton(entry: entry, showConventionBadge: false)
                                }
                            }
                        } header: {
                            conventionHeader(convention: convention, count: matchingEntries.count)
                        }
                    }
                }
            } else {
                ForEach(filteredEntries) { entry in
                    entryRowButton(entry: entry, showConventionBadge: true)
                }
            }

            // Bottom spacer so the FAB doesn't obscure the last card's social buttons
            Color.clear
                .frame(height: 76)
                .listRowBackground(Color.clear)
                .listRowSeparator(.hidden)
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
    }

    private func entryRowButton(entry: CosplayEntry, showConventionBadge: Bool) -> some View {
        CosplayRowView(entry: entry, showConventionBadge: showConventionBadge)
            .contentShape(Rectangle())
            .onTapGesture {
                editorContext = EditorContext(entry: entry, initialConvention: nil)
            }
            .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                Button(role: .destructive) {
                    entryPendingDelete = entry
                } label: {
                    Label("Delete", systemImage: "trash")
                }
            }
            .listRowInsets(EdgeInsets(top: 6, leading: 16, bottom: 6, trailing: 16))
            .listRowBackground(Color.clear)
            .listRowSeparator(.hidden)
    }

    private func conventionHeader(convention: Convention, count: Int) -> some View {
        let isCollapsed = collapsedConventionIDs.contains(convention.id)
        return HStack(spacing: 10) {
            Button {
                withAnimation(.snappy) {
                    if isCollapsed {
                        collapsedConventionIDs.remove(convention.id)
                    } else {
                        collapsedConventionIDs.insert(convention.id)
                    }
                }
            } label: {
                HStack(spacing: 8) {
                    Image(systemName: isCollapsed ? "chevron.right" : "chevron.down")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(VulpesTheme.accent)
                        .frame(width: 14)

                    Text(convention.name)
                        .font(.headline)
                        .fontWeight(.bold)
                        .foregroundStyle(.white)
                        .lineLimit(1)

                    Text("\(count)")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(VulpesTheme.accent)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 2)
                        .background(VulpesTheme.accent.opacity(0.18))
                        .clipShape(Capsule())
                }
            }
            .buttonStyle(.plain)

            Spacer()

            Button {
                editorContext = EditorContext(entry: nil, initialConvention: convention)
            } label: {
                Image(systemName: "plus.circle.fill")
                    .font(.title3)
                    .foregroundStyle(VulpesTheme.accent)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Add entry to \(convention.name)")
        }
        .padding(.vertical, 6)
        .textCase(nil)
    }

    private var emptyStateView: some View {
        VStack(spacing: 18) {
            Image(systemName: "camera.shutter.button.fill")
                .font(.system(size: 56))
                .foregroundStyle(VulpesTheme.accent)

            Text("Ready for the Con Floor")
                .font(.title2.weight(.bold))
                .foregroundStyle(.white)

            Text("Tap + to log a cosplayer's handle, character, reference photo, and camera frame number — 100% offline.")
                .font(.subheadline)
                .foregroundStyle(VulpesTheme.secondaryText)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 32)

            Button {
                editorContext = EditorContext(entry: nil, initialConvention: sortedConventions.first)
            } label: {
                Label("Log First Cosplayer", systemImage: "plus")
                    .font(.headline)
                    .foregroundStyle(.white)
                    .padding(.horizontal, 22)
                    .padding(.vertical, 12)
                    .background(VulpesTheme.accent)
                    .clipShape(Capsule())
            }
            .padding(.top, 4)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var floatingAddButton: some View {
        Button {
            editorContext = EditorContext(entry: nil, initialConvention: sortedConventions.first)
        } label: {
            Image(systemName: "plus")
                .font(.title2.weight(.bold))
                .foregroundStyle(.white)
                .frame(width: 58, height: 58)
                .background(VulpesTheme.accent)
                .clipShape(Circle())
                .shadow(color: VulpesTheme.accent.opacity(0.45), radius: 10, y: 4)
        }
        .padding(.trailing, 20)
        .padding(.bottom, 20)
        .accessibilityLabel("Add New Cosplay Entry")
    }

    private func createConvention() {
        let trimmed = newConventionName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }

        if conventions.contains(where: { $0.name.caseInsensitiveCompare(trimmed) == .orderedSame }) {
            statusAlertTitle = "Convention Exists"
            statusAlertMessage = "\"\(trimmed)\" is already in your conventions list."
            showStatusAlert = true
            newConventionName = ""
            return
        }

        let created = Convention(name: trimmed, dateCreated: Date())
        modelContext.insert(created)
        try? modelContext.save()
        newConventionName = ""
    }

    private func exportJSONBackup() {
        do {
            let url = try ExportManager.writeExportFile(conventions: conventions, includeImageBase64: true)
            exportItem = ExportItem(url: url)
        } catch {
            statusAlertTitle = "Export Failed"
            statusAlertMessage = error.localizedDescription
            showStatusAlert = true
        }
    }

    private func handleImportResult(_ result: Result<[URL], Error>) {
        switch result {
        case .failure(let error):
            statusAlertTitle = "Import Failed"
            statusAlertMessage = error.localizedDescription
            showStatusAlert = true
        case .success(let urls):
            guard let url = urls.first else { return }
            let didAccess = url.startAccessingSecurityScopedResource()
            defer {
                if didAccess {
                    url.stopAccessingSecurityScopedResource()
                }
            }

            do {
                let data = try Data(contentsOf: url)
                let summary = try ExportManager.importJSONData(data, into: modelContext)
                statusAlertTitle = "Backup Imported"
                statusAlertMessage = "Added \(summary.conventionsAdded) convention(s) and \(summary.entriesAdded) entry/entries (\(summary.entriesSkipped) duplicate(s) skipped)."
                showStatusAlert = true
            } catch {
                statusAlertTitle = "Import Failed"
                statusAlertMessage = error.localizedDescription
                showStatusAlert = true
            }
        }
    }
}

#Preview {
    CosplayListView()
        .modelContainer(PreviewSampleData.makeContainer())
        .preferredColorScheme(.dark)
}
