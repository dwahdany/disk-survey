import Foundation

/// The folders macOS keeps for itself at the top of the startup disk.
///
/// "System" cannot be told from anything a scan records (the Data-volume folders `/Library` and
/// `/private` arrive through firmlinks under their plain names, unflagged), so it is a fixed list
/// of names, applied to the direct children of the startup disk's root (`/`) or of its Data
/// volume's root (`/System/Volumes/Data`) and nowhere else: a folder called `Library` in a home
/// folder or on an external disk is not a system folder.
public enum SystemFolders {
    /// Roots whose top level these names describe.
    public static let volumeRoots: Set<String> = ["/", "/System/Volumes/Data"]

    /// Top-level names that belong to macOS rather than to the user. `Users`, `Applications`,
    /// `Volumes`, `opt` (Homebrew) and other additions stay visible.
    public static let names: Set<String> = [
        "System", "Library", "private", "usr", "bin", "sbin", "cores", "dev", "AppleInternal",
        // Symlinks into /private and the automounter's stubs.
        "etc", "tmp", "var", "home", "run",
    ]

    /// Whether `name` is a system entry at the top of the startup disk. Every hidden entry
    /// there (`.vol`, `.fseventsd`, `.Spotlight-V100`, `.DocumentRevisions-V100`, …) belongs to
    /// the system as well.
    public static func isSystemName(_ name: String) -> Bool {
        names.contains(name) || name.hasPrefix(".")
    }

    /// The system folders of `tree`: the matching children of its root when the root is the
    /// startup disk or its Data volume, otherwise none.
    public static func nodes(in tree: FileTree) -> [NodeID] {
        guard volumeRoots.contains(tree.rootPath) else { return [] }
        return tree.children(of: tree.root).filter { isSystemName(tree.name(of: $0)) }
    }
}

/// What a window leaves out of the tree it shows, without scanning again: the system folders
/// (View › Hide System Folders) and items the user hid from this scan.
///
/// The window keeps the scanned tree and shows ``apply(to:)`` of it: a copy with the hidden
/// items removed (``FileTree/remove(_:)``), so node ids stay valid in both, sizes of the folders
/// above a hidden item shrink by it, and showing the item again needs no rescan.
public struct TreeViewFilter: Sendable, Hashable {
    public var hidesSystemFolders: Bool
    /// Absolute paths, as ``FileTree/path(of:)`` spells them.
    public var hiddenPaths: [String]

    public init(hidesSystemFolders: Bool = false, hiddenPaths: [String] = []) {
        self.hidesSystemFolders = hidesSystemFolders
        self.hiddenPaths = hiddenPaths
    }

    public static let none = TreeViewFilter()

    /// The live nodes of `tree` this filter hides, never the root. A path that is not in the tree
    /// (not scanned, gone since, outside the scanned folder) hides nothing.
    public func hiddenNodes(in tree: FileTree) -> [NodeID] {
        var nodes: [NodeID] = []
        if hidesSystemFolders { nodes = SystemFolders.nodes(in: tree) }
        for path in hiddenPaths {
            if let node = tree.node(atPath: path), node != tree.root, !nodes.contains(node) { nodes.append(node) }
        }
        return nodes
    }

    /// `tree` without the hidden items, or `tree` itself when nothing in it is hidden.
    public func apply(to tree: FileTree) -> FileTree {
        let nodes = hiddenNodes(in: tree)
        guard !nodes.isEmpty else { return tree }
        var shown = tree
        shown.remove(nodes)
        return shown
    }
}
