import Foundation
import Testing
@testable import DiskSurveyCore

/// A startup disk in miniature: system folders next to the user's.
private func startupDisk(rootPath: String = "/") -> FileTree {
    FileTree.make(rootPath: rootPath, [
        .dir("System", [.dir("Library", [.file("kernel", 50_000_000)]), .dir("Volumes", [.dir("VM", [.file("swapfile0", 1_000_000_000)])])]),
        .dir("Library", [.dir("Caches", [.file("cache.db", 3_000_000)])]),
        .dir("private", [.dir("var", [.file("log", 2_000_000)])]),
        .dir("usr", [.dir("bin", [.file("swift", 70_000_000)])]),
        .dir("bin", [.file("ls", 100_000)]),
        .dir("sbin", [.file("mount", 80_000)]),
        .dir(".fseventsd", [.file("0001", 40_000)]),
        .file(".file", 0),
        .file("etc", 0, flags: .symlink),
        .dir("opt", [.dir("homebrew", [.file("brew", 9_000_000)])]),
        .dir("Applications", [.dir("Big.app", [.file("Big", 400_000_000)])]),
        .dir("Users", [.dir("me", [
            .dir("Library", [.file("Mail.db", 5_000_000)]),
            .dir("Movies", [.file("film.mov", 2_000_000_000)]),
            .dir("System", [.file("notes.txt", 4_000)]),
        ])]),
    ])
}

@Suite struct ViewFilterTests {
    @Test func systemFoldersAreTheTopLevelOfTheStartupDiskOnly() {
        let tree = startupDisk()
        let names = Set(SystemFolders.nodes(in: tree).map { tree.name(of: $0) })
        #expect(names == ["System", "Library", "private", "usr", "bin", "sbin", ".fseventsd", ".file", "etc"])

        // The user's own folders stay, including ones that happen to share a system name.
        let shown = TreeViewFilter(hidesSystemFolders: true).apply(to: tree)
        #expect(shown.childNames(0) == ["Users", "Applications", "opt"])
        #expect(shown.node(atPath: "/Users/me/Library/Mail.db") != nil)
        #expect(shown.node(atPath: "/Users/me/System/notes.txt") != nil)
        #expect(shown.size(of: 0) == 2_000_000_000 + 400_000_000 + 9_000_000 + 5_000_000 + 4_000)
        #expect(invariantViolations(shown).isEmpty)

        // The Data volume spelled out has the same top level.
        #expect(SystemFolders.nodes(in: startupDisk(rootPath: "/System/Volumes/Data")).count == 9)
        // Anywhere else nothing is a system folder.
        #expect(SystemFolders.nodes(in: startupDisk(rootPath: "/Volumes/Backup")).isEmpty)
        #expect(SystemFolders.nodes(in: startupDisk(rootPath: "/Users/me")).isEmpty)
    }

    @Test func filteringKeepsIdsAndLeavesTheScannedTreeAlone() {
        let tree = startupDisk()
        let film = tree.node(atPath: "/Users/me/Movies/film.mov")!
        let movies = tree.node(atPath: "/Users/me/Movies")!
        let me = tree.node(atPath: "/Users/me")!
        let filter = TreeViewFilter(hiddenPaths: ["/Users/me/Movies"])
        #expect(filter.hiddenNodes(in: tree) == [movies])

        let shown = filter.apply(to: tree)
        #expect(shown.isRemoved(movies) && shown.isRemoved(film))
        #expect(shown.size(of: me) == tree.size(of: me) - 2_000_000_000)
        #expect(shown.size(of: 0) == tree.size(of: 0) - 2_000_000_000)
        #expect(shown.count == tree.count)
        #expect(shown.name(of: me) == "me" && shown.node(atPath: "/Users/me") == me)
        #expect(invariantViolations(shown).isEmpty)
        // The value it came from is untouched.
        #expect(!tree.isRemoved(movies) && tree.size(of: movies) == 2_000_000_000)
    }

    @Test func nothingToHideGivesTheSameTree() {
        let tree = startupDisk(rootPath: "/Volumes/Backup")
        let filter = TreeViewFilter(hidesSystemFolders: true, hiddenPaths: ["/elsewhere/x", "/Volumes/Backup/missing", "/Volumes/Backup"])
        #expect(filter.hiddenNodes(in: tree).isEmpty)
        let shown = filter.apply(to: tree)
        #expect(shown.revision == tree.revision)
        #expect(shown.size(of: 0) == tree.size(of: 0))
        #expect(TreeViewFilter.none.apply(to: tree).revision == tree.revision)
    }

    @Test func overlappingHiddenItemsAreCountedOnce() {
        let tree = startupDisk()
        let filter = TreeViewFilter(hidesSystemFolders: true, hiddenPaths: ["/System/Volumes/VM", "/Users/me", "/Users/me/Movies", "/Users/me"])
        let nodes = filter.hiddenNodes(in: tree)
        #expect(nodes.count == Set(nodes).count)
        let shown = filter.apply(to: tree)
        #expect(shown.childNames(0) == ["Applications", "opt", "Users"])
        #expect(shown.size(of: 0) == 400_000_000 + 9_000_000)
        #expect(invariantViolations(shown).isEmpty)
    }
}
