// SPDX-License-Identifier: GPL-3.0-only
import SwiftUI
import BetterWisprCore

struct PastePermissionGuide: View {
    let openSettings: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Label(L10n.tr("Automatic paste across apps"), systemImage: "doc.on.clipboard")
                .font(.headline)
                .accessibilityAddTraits(.isHeader)
            Text(L10n.tr("ScribWave uses this permission to find the active text field and paste your dictation. macOS grants broader control and data access with this option. You can skip it and copy your dictations manually."))
                .foregroundStyle(.secondary)
            VStack(alignment: .leading, spacing: 8) {
                instruction("lock.shield", L10n.tr("Find the permission"),
                            L10n.tr("In Privacy & Security, open System & App Protection Override. Click + and choose ScribWave from Applications."))
                instruction("macwindow", L10n.tr("Choose access across apps"),
                            L10n.tr("Select Override System Protections. Choose Apps limits access to individual apps and can prompt again."))
                instruction("checkmark.shield", L10n.tr("Review and confirm"),
                            L10n.tr("Scroll through all five macOS warnings and acknowledge each one if you agree. Click Allow System & App Protection Override and authenticate with your Mac password."))
            }
            Text(L10n.tr("Already added ScribWave with Choose Apps? Remove only its entry with − and add it again. This replaces the per-app choices."))
                .font(.callout)
                .foregroundStyle(.secondary)
            Button(L10n.tr("Open Privacy & Security"), action: openSettings)
            Link(L10n.tr("View Apple’s illustrated guide"), destination: Self.appleGuideURL)
                .font(.callout)
        }
        .fixedSize(horizontal: false, vertical: true)
    }

    private func instruction(_ icon: String, _ title: String, _ detail: String) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: icon)
                .font(.body.weight(.semibold))
                .frame(width: 24)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 4) {
                Text(title).font(.subheadline.weight(.semibold))
                Text(detail).font(.callout).foregroundStyle(.secondary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(10)
        .background(.quaternary.opacity(0.35), in: RoundedRectangle(cornerRadius: 9))
    }

    private static let appleGuideURL = Locale.preferredLanguages.first?.hasPrefix("fr") == true
        ? URL(string: "https://support.apple.com/fr-fr/149699")!
        : URL(string: "https://support.apple.com/en-us/149699")!
}
