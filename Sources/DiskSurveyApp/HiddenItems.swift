import SwiftUI
import DiskSurveyCore

/// A scanned tree together with what the window shows of it (see `TreeViewFilter`).
struct ShownTree: Sendable {
    /// Everything the scan found.
    var full: FileTree
    /// `full` without the hidden items; the same value as `full` when nothing is hidden.
    var shown: FileTree
    var filter: TreeViewFilter
    var hidden: [HiddenItem] = []
    /// What the hidden items take together (hard links counted once).
    var hiddenTotals = FileTree.Totals.zero
}

/// One item left out of the map.
struct HiddenItem: Hashable, Sendable, Identifiable {
    var path: String
    var name: String
    var isDirectory: Bool
    var totals: FileTree.Totals
    /// Hidden as one of the startup disk's system folders (View › Hide System Folders).
    var isSystem: Bool
    var id: String { path }
}

/// Status bar popover: what the map leaves out, and the way to bring it back.
struct HiddenItemsPopover: View {
    let model: WindowModel

    var body: some View {
        let items = model.hiddenItems
        let system = items.filter(\.isSystem)
        let excluded = items.filter { !$0.isSystem }
        let excludedInSettings = Set(model.preferences.excludedPaths)
        VStack(alignment: .leading, spacing: 10) {
            Text("\(Format.bytes(size(model.hiddenTotals))) left out of the map")
                .font(.headline)
            Text("Hidden items are still on disk and still counted by the volume. Showing them again needs no new scan; folders excluded from all scans stay in Settings until you remove them there.")
                .font(.callout)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            if !system.isEmpty {
                HStack(alignment: .firstTextBaseline) {
                    VStack(alignment: .leading, spacing: 1) {
                        Text("System folders")
                        Text(system.map(\.name).joined(separator: ", "))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .lineLimit(2)
                    }
                    Spacer()
                    Text(Format.bytes(system.reduce(0) { $0 &+ size($1.totals) }))
                        .monospacedDigit()
                        .foregroundStyle(.secondary)
                    Button("Show") { model.preferences.hidesSystemFolders = false }
                        .accessibilityLabel("Show system folders")
                }
                .help("View › Hide System Folders")
            }
            if !excluded.isEmpty {
                List(excluded) { item in
                    HStack {
                        Image(systemName: item.isDirectory ? "folder" : "doc")
                            .foregroundStyle(.secondary)
                        VStack(alignment: .leading, spacing: 1) {
                            Text(item.name).lineLimit(1)
                            Text(excludedInSettings.contains(item.path) ? "\(item.path) — excluded from all scans" : item.path)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                                .truncationMode(.middle)
                        }
                        Spacer()
                        Text(Format.bytes(size(item.totals)))
                            .monospacedDigit()
                            .foregroundStyle(.secondary)
                        // Back in this map only: an entry in Settings stays until removed there.
                        Button("Show") { model.showAgain([item.path]) }
                        .accessibilityLabel("Show \(item.name) again")
                    }
                    .help(item.path)
                }
                .listStyle(.bordered)
                .frame(height: min(240, CGFloat(excluded.count) * 40 + 12))
            }
            HStack {
                Button("Show All") { model.showAllHidden() }
                Spacer()
                Button("Excluded Folders…") {
                    model.app.settingsState.tab = .scanning
                    model.app.openSettings?()
                }
                .help("Folders that every scan leaves out (Settings › Scanning)")
            }
        }
        .padding(16)
        .frame(width: 420)
    }

    private func size(_ totals: FileTree.Totals) -> UInt64 {
        model.sizeMode == .allocated ? totals.allocated : totals.logical
    }
}
