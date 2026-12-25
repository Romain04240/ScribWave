// SPDX-License-Identifier: GPL-3.0-only
import AppKit
import BetterWisprCore
import SwiftUI
import UniformTypeIdentifiers

struct WorkspaceImportButton: View {
    let model: AppModel
    @Binding var result: WorkspaceImportResult?
    var showsImportAction = true
    var detailed = false
    @State private var showsImport = false

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            if showsImportAction {
                if detailed {
                    Button {
                        showsImport = true
                    } label: {
                        ScribWaveActionLabel(title: L10n.tr("Import from BetterWispr…"),
                                             detail: L10n.tr("Bring over history, vocabulary and compatible settings."),
                                             symbol: "tray.and.arrow.down")
                    }
                    .buttonStyle(ScribWaveActionButtonStyle())
                } else {
                    Button(L10n.tr("Import from BetterWispr…")) { showsImport = true }
                }
            }
            if let result {
                Label(result.title, systemImage: "checkmark.circle.fill")
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.updatesFrequently)
                if case .imported(let counts) = result {
                    let added = counts.values.reduce(0) { $0 + $1.added }
                    let skipped = counts.values.reduce(0) { $0 + $1.unchanged + $1.conflicts }
                    Text(L10n.tr("Added %@ · Skipped %@", String(added), String(skipped)))
                        .font(.callout)
                        .foregroundStyle(.secondary)
                    Button(L10n.tr("Import report and restore…")) { showsImport = true }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .sheet(isPresented: $showsImport) { WorkspaceImportView(model: model, result: $result) }
    }
}

enum WorkspaceImportResult {
    case imported([WorkspaceImportCategory: WorkspaceImportCounts])
    case restored

    var title: String {
        switch self {
        case .imported: L10n.tr("Import complete")
        case .restored: L10n.tr("ScribWave’s workspace was restored.")
        }
    }
}

struct WorkspaceImportView: View {
    let model: AppModel
    @Binding var result: WorkspaceImportResult?
    @Environment(\.dismiss) private var dismiss
    @State private var discovery: WorkspaceImportDiscovery?
    @State private var filePanel: NSOpenPanel?
    @State private var selection: (file: URL, preview: WorkspaceImportPreview)?
    @State private var categories: Set<WorkspaceImportCategory> = []
    @State private var reading: Task<Void, Never>?
    @State private var confirmation: WorkspaceRestorePreview?
    @State private var confirmsRestore = false
    @State private var feedback: String?

    init(model: AppModel, result: Binding<WorkspaceImportResult?>, discovery: WorkspaceImportDiscovery? = nil) {
        self.model = model
        _result = result
        _discovery = State(initialValue: discovery)
    }

    var body: some View {
        VStack(spacing: 0) {
            ScrollViewReader { scroll in
                ScrollView {
                    VStack(alignment: .leading, spacing: 18) {
                        title
                        if let result, selection == nil {
                            previousResult(result)
                        }
                        sources
                        if reading != nil {
                            ProgressView(L10n.tr("Reading the selected workspace…"))
                        }
                        if let feedback {
                            Text(feedback)
                                .foregroundStyle(.secondary)
                                .accessibilityAddTraits(.updatesFrequently)
                                .id("workspace-feedback")
                        }
                        if let selection {
                            preview(for: selection.file, result: selection.preview)
                                .id("workspace-preview")
                        }
                        Text(L10n.tr("This import covers dictation history, vocabulary and learned corrections, and compatible preferences at their default values. Meetings, file transcriptions, audio, models, accounts, and keys stay in BetterWispr."))
                            .font(.callout)
                            .foregroundStyle(.secondary)
                    }
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(24)
                }
                .onChange(of: selection != nil) { _, showPreview in
                    if showPreview { scroll.scrollTo("workspace-preview", anchor: .top) }
                }
                .onChange(of: feedback) { _, message in
                    if message != nil { scroll.scrollTo("workspace-feedback") }
                }
            }
            Divider()
            footer
        }
        .frame(minWidth: 340, idealWidth: 580, maxWidth: 640, minHeight: 290,
               idealHeight: selection == nil ? 440 : 525, maxHeight: 570)
        .task {
            guard discovery == nil else { return }
            // File metadata only. The reader starts after a preview or file selection.
            let task = Task.detached(priority: .utility) { WorkspaceMigration.discoverSources() }
            let found = await task.value
            if !Task.isCancelled { discovery = found }
        }
        .confirmationDialog(L10n.tr("Restore ScribWave’s workspace?"), isPresented: $confirmsRestore, titleVisibility: .visible) {
            if let confirmation {
                Button(L10n.tr("Restore Workspace"), role: .destructive) { restore(confirmation) }
            }
            Button(L10n.tr("Cancel"), role: .cancel) { confirmation = nil }
        } message: {
            Text(L10n.tr("ScribWave will restore the workspace saved just before this import."))
        }
        .onDisappear {
            reading?.cancel()
            let panel = filePanel
            filePanel = nil
            panel?.cancel(nil)
        }
    }

    private var title: some View {
        HStack(alignment: .top, spacing: 12) {
            ScribWaveIcon(symbol: "tray.and.arrow.down", size: 42)
            VStack(alignment: .leading, spacing: 5) {
                Text(L10n.tr("Import from BetterWispr"))
                    .font(.system(.title2, design: .rounded).weight(.semibold))
                    .accessibilityAddTraits(.isHeader)
                Text(L10n.tr("Preview a workspace to see what can be imported. BetterWispr’s file stays untouched."))
                    .foregroundStyle(.secondary)
            }
        }
    }

    private var sources: some View {
        VStack(alignment: .leading, spacing: 12) {
            if let discovery {
                if discovery.candidates.isEmpty {
                    Text(L10n.tr("No workspace was found in BetterWispr’s usual location."))
                        .foregroundStyle(.secondary)
                } else {
                    Text(discovery.candidates.count == 1
                         ? L10n.tr("BetterWispr workspace found") : L10n.tr("BetterWispr workspaces found"))
                        .font(.headline)
                        .accessibilityAddTraits(.isHeader)
                    ForEach(discovery.candidates, id: \.self) { file in
                        sourceCard(file)
                    }
                }
            }
            Button(L10n.tr("Choose a workspace.json file…"), systemImage: "folder", action: chooseFile)
                .buttonStyle(.borderless)
            if result == nil || selection != nil { restoreAction }
        }
        .disabled(reading != nil)
    }

    private func sourceCard(_ file: URL) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 10) {
                ScribWaveIcon(symbol: selection?.file == file ? "checkmark" : "doc.text")
                VStack(alignment: .leading, spacing: 3) {
                    Text(verbatim: file.lastPathComponent)
                        .font(.body.weight(.semibold))
                    if discovery?.candidates.count == 1 {
                        DisclosureGroup(L10n.tr("Workspace location")) {
                            pathLabel(file.deletingLastPathComponent())
                        }
                        .font(.caption)
                    } else {
                        pathLabel(file.deletingLastPathComponent())
                    }
                }
            }
            Button(L10n.tr("Preview")) { loadPreview(file) }
                .buttonStyle(ScribWavePrimaryButtonStyle())
                .accessibilityLabel(L10n.tr("Preview workspace at %@", displayPath(file)))
        }
        .padding(13)
        .frame(maxWidth: .infinity, alignment: .leading)
        .modifier(ScribWavePanel(highlighted: selection?.file == file))
    }

    private var restoreAction: some View {
        Button(L10n.tr("Restore Before Import…"), systemImage: "arrow.uturn.backward", action: prepareRestore)
            .buttonStyle(.borderless)
    }

    private var footer: some View {
        HStack(spacing: 12) {
            Spacer()
            Button(L10n.tr("Close")) { dismiss() }
                .keyboardShortcut(.cancelAction)
            if let selection {
                Button(L10n.tr("Import Selected")) { apply(selection.preview) }
                    .buttonStyle(ScribWavePrimaryButtonStyle())
                    .keyboardShortcut(.defaultAction)
                    .disabled(categories.isEmpty || reading != nil)
            }
        }
        .padding(.horizontal, 24)
        .padding(.vertical, 14)
    }

    private func previousResult(_ result: WorkspaceImportResult) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Label(result.title, systemImage: "checkmark.circle.fill")
                .font(.headline)
                .accessibilityAddTraits(.isHeader)
            if case .imported(let counts) = result {
                ForEach(WorkspaceImportCategory.allCases) { category in
                    if let count = counts[category] {
                        Text(category.title).font(.subheadline.weight(.semibold))
                        Text(L10n.tr("Added %@ · Already present %@ · Kept existing %@",
                                    String(count.added), String(count.unchanged), String(count.conflicts)))
                            .font(.callout).foregroundStyle(.secondary)
                    }
                }
                Text(L10n.tr("You can restore this import after continuing setup. New dictations, vocabulary edits or changes to other settings can make the backup unavailable."))
                    .font(.callout)
                    .foregroundStyle(.secondary)
            }
            restoreAction
                .disabled(reading != nil)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .modifier(ScribWavePanel(highlighted: true))
    }

    private func preview(for file: URL, result: WorkspaceImportPreview) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(L10n.tr("Choose what to import"))
                .font(.headline)
                .accessibilityAddTraits(.isHeader)
            if discovery?.candidates.contains(file) != true { pathLabel(file) }
            ForEach(WorkspaceImportCategory.allCases) { category in
                categoryRow(category, preview: result)
            }
        }
    }

    private func categoryRow(_ category: WorkspaceImportCategory, preview: WorkspaceImportPreview) -> some View {
        let counts = preview.counts[category] ?? WorkspaceImportCounts()
        return VStack(alignment: .leading, spacing: 4) {
            Toggle(isOn: Binding(get: { categories.contains(category) }, set: { selected in
                if selected { categories.insert(category) } else { categories.remove(category) }
            })) { Text(category.title) }
                .disabled(!preview.applicableCategories.contains(category))
            Text(countDetails(counts)).font(.caption).foregroundStyle(.secondary)
            if category == .history, preview.historyBlocked, counts.added > 0 {
                Text(L10n.tr("ScribWave’s history settings would discard imported dictations. Review those settings or skip history."))
                    .font(.caption)
            }
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .modifier(ScribWavePanel(highlighted: categories.contains(category)))
    }

    private func pathLabel(_ file: URL) -> some View {
        let path = displayPath(file)
        return Text(path)
            .font(.caption.monospaced())
            .foregroundStyle(.secondary)
            .lineLimit(1)
            .truncationMode(.middle)
            .help(path)
            .accessibilityLabel(path)
    }

    private func displayPath(_ file: URL) -> String {
        (file.path as NSString).abbreviatingWithTildeInPath
    }

    private func countDetails(_ counts: WorkspaceImportCounts) -> String {
        L10n.tr("New %@ · Already present %@ · Kept existing %@",
                String(counts.added), String(counts.unchanged), String(counts.conflicts))
    }

    private func chooseFile() {
        guard filePanel == nil, reading == nil else { return }
        let panel = NSOpenPanel()
        panel.directoryURL = discovery?.initialDirectory
        panel.allowedContentTypes = [.json]
        panel.canChooseDirectories = false
        panel.allowsMultipleSelection = false
        panel.resolvesAliases = false
        panel.prompt = L10n.tr("Preview")
        panel.message = L10n.tr("Choose the BetterWispr workspace.json file.")
        filePanel = panel
        let completion: @MainActor (NSApplication.ModalResponse) -> Void = { response in
            guard filePanel === panel else { return }
            filePanel = nil
            if response == .OK, let file = panel.url { loadPreview(file) }
        }
        if let window = NSApp.keyWindow {
            panel.beginSheetModal(for: window, completionHandler: completion)
        } else {
            panel.begin(completionHandler: completion)
        }
    }

    private func loadPreview(_ file: URL) {
        guard reading == nil else { return }
        selection = nil
        categories = []
        feedback = nil
        reading = Task {
            defer { reading = nil }
            do {
                let preview = try await model.previewWorkspaceImport(file: file)
                try Task.checkCancellation()
                selection = (file, preview)
            } catch {
                if !Task.isCancelled { report(error) }
            }
        }
    }

    private func apply(_ preview: WorkspaceImportPreview) {
        do {
            guard try model.importWorkspace(preview, categories: categories) else {
                feedback = L10n.tr("Everything selected is already present or kept in ScribWave.")
                return
            }
            result = .imported(preview.counts.filter { categories.contains($0.key) })
            dismiss()
        } catch {
            report(error)
        }
    }

    private func prepareRestore() {
        do {
            guard let available = try model.workspaceRestorePreview() else { throw WorkspaceMigrationError.noBackup }
            feedback = nil
            confirmation = available
            confirmsRestore = true
        } catch {
            report(error)
        }
    }

    private func restore(_ preview: WorkspaceRestorePreview) {
        defer { confirmation = nil }
        do {
            try model.restoreWorkspace(preview)
            result = .restored
            dismiss()
        } catch {
            report(error)
        }
    }

    private func report(_ error: any Error) {
        feedback = (error as? WorkspaceMigrationError)?.errorDescription
            ?? L10n.tr("ScribWave could not access or write the workspace. No import or restore was completed.")
    }
}

private extension WorkspaceImportCategory {
    var title: String {
        switch self {
        case .vocabulary: L10n.tr("Vocabulary and learned corrections")
        case .history: L10n.tr("Dictation history")
        case .preferences: L10n.tr("Compatible preferences")
        }
    }
}
