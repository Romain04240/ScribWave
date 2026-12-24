// ScribWave presents an explicit, local workspace import and restore flow.
import BetterWisprCore
import Foundation
import SwiftUI
import UniformTypeIdentifiers

struct WorkspaceImportButton: View {
    let model: AppModel
    @State private var showsImport = false

    var body: some View {
        Button(L10n.tr("Import from BetterWispr…")) { showsImport = true }
            .sheet(isPresented: $showsImport) { WorkspaceImportView(model: model) }
    }
}

private struct WorkspaceImportView: View {
    let model: AppModel
    @Environment(\.dismiss) private var dismiss
    @State private var choosesFile = false
    @State private var preview: WorkspaceImportPreview?
    @State private var categories: Set<WorkspaceImportCategory> = []
    @State private var reading: Task<Void, Never>?
    @State private var confirmation: WorkspaceRestorePreview?
    @State private var confirmsRestore = false
    @State private var feedback: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text(L10n.tr("Import from BetterWispr"))
                .font(.title2.weight(.semibold))
                .accessibilityAddTraits(.isHeader)
            Text(L10n.tr("Choose a local BetterWispr workspace.json file. ScribWave will show what can be imported before changing its workspace. The BetterWispr file stays untouched."))
            if reading != nil {
                ProgressView(L10n.tr("Reading the selected workspace…"))
            }
            if let preview {
                ScrollView {
                    VStack(alignment: .leading, spacing: 14) {
                        ForEach(WorkspaceImportCategory.allCases) { category in
                            categoryRow(category, preview: preview)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .frame(height: 190)
            }
            Text(L10n.tr("This import covers dictation history, vocabulary and learned corrections, and compatible preferences at their default values. Meetings, file transcriptions, audio, models, accounts, and keys stay in BetterWispr."))
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            if let feedback {
                Text(feedback)
                    .foregroundStyle(.secondary)
                    .accessibilityAddTraits(.updatesFrequently)
                    .fixedSize(horizontal: false, vertical: true)
            }
            HStack {
                Button(L10n.tr("Choose Workspace…")) { choosesFile = true }
                    .disabled(reading != nil)
                Button(L10n.tr("Restore Before Import…"), action: prepareRestore)
                    .disabled(reading != nil)
                Spacer()
                Button(L10n.tr("Close")) { dismiss() }
                    .keyboardShortcut(.cancelAction)
                if let preview {
                    Button(L10n.tr("Import Selected")) { apply(preview) }
                        .keyboardShortcut(.defaultAction)
                        .disabled(categories.isEmpty || reading != nil)
                }
            }
        }
        .padding(24)
        .frame(width: 640)
        .fileImporter(isPresented: $choosesFile, allowedContentTypes: [.json], onCompletion: loadPreview)
        .confirmationDialog(L10n.tr("Restore ScribWave’s workspace?"), isPresented: $confirmsRestore, titleVisibility: .visible) {
            if let confirmation {
                Button(L10n.tr("Restore Workspace"), role: .destructive) { restore(confirmation) }
            }
            Button(L10n.tr("Cancel"), role: .cancel) { confirmation = nil }
        } message: {
            Text(L10n.tr("ScribWave will restore the workspace saved just before this import."))
        }
        .onDisappear { reading?.cancel() }
    }

    private func categoryRow(_ category: WorkspaceImportCategory, preview: WorkspaceImportPreview) -> some View {
        let counts = preview.counts[category] ?? WorkspaceImportCounts()
        let canApply = preview.applicableCategories.contains(category)
        let details = L10n.tr("New %@ · Already present %@ · Kept existing %@",
                             String(counts.added), String(counts.unchanged), String(counts.conflicts))
        return VStack(alignment: .leading, spacing: 3) {
            Toggle(isOn: Binding(get: { categories.contains(category) }, set: { selected in
                if selected { categories.insert(category) } else { categories.remove(category) }
            })) {
                Text(category.title)
            }
            .disabled(!canApply)
            Text(details).font(.caption).foregroundStyle(.secondary)
            if category == .history, preview.historyBlocked, counts.added > 0 {
                Text(L10n.tr("ScribWave’s history settings would discard imported dictations. Review those settings or skip history."))
                    .font(.caption)
            }
        }
    }

    private func loadPreview(_ result: Result<URL, any Error>) {
        guard case .success(let file) = result else {
            if case .failure(let error) = result, (error as NSError).code != NSUserCancelledError { report(error) }
            return
        }
        preview = nil
        categories = []
        feedback = nil
        reading = Task {
            defer { reading = nil }
            do {
                let newPreview = try await model.previewWorkspaceImport(file: file)
                try Task.checkCancellation()
                preview = newPreview
            } catch is CancellationError {
                return
            } catch {
                report(error)
            }
        }
    }

    private func apply(_ preview: WorkspaceImportPreview) {
        do {
            let imported = try model.importWorkspace(preview, categories: categories)
            self.preview = nil
            categories = []
            feedback = imported
                ? L10n.tr("Import complete. A verified backup can restore ScribWave to its previous state until the workspace changes.")
                : L10n.tr("Everything selected is already present or kept in ScribWave.")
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
            self.preview = nil
            categories = []
            feedback = L10n.tr("ScribWave’s workspace was restored.")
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
