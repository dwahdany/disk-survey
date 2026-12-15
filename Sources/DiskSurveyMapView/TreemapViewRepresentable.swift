import SwiftUI
import DiskSurveyCore
import DiskSurveyTreemap

/// SwiftUI wrapper around ``TreemapView``.
///
/// It holds no state of its own: every input is a plain value that the owner keeps in its
/// model, and user actions come back through the delegate, which the owner (a long-lived
/// model object) implements. Assigning unchanged values on every SwiftUI update is free.
public struct TreemapViewRepresentable: NSViewRepresentable {
    public var tree: FileTree?
    public var rootNode: NodeID
    public var selection: Set<NodeID>
    public var primarySelection: NodeID?
    public var highlight: TreemapHighlight
    public var colorMode: TreemapColorMode
    public var mapStyle: TreemapMapStyle
    public var sizeMetric: TreemapLayoutOptions.SizeMetric
    public var packagesAsLeaves: Bool
    public var showsLabels: Bool
    public var showsTooltip: Bool
    public var isScanning: Bool
    /// See ``TreemapView/cushionStrength`` and ``TreemapView/showsTileBorders``.
    public var cushionStrength: Float = 1
    public var showsTileBorders: Bool = true
    /// See ``TreemapView/maxDepth``.
    public var maxDepth: Int?
    /// The owner's generation of node ids: when given, a new tree with the same value as the
    /// previous one keeps the ids of the tree before (see ``TreemapView/setTree(_:nodeIDsStable:)``).
    /// Without it the view guesses from the trees' revisions, which a tree shown with fewer
    /// items hidden than before (a lower revision, the same ids) defeats.
    public var nodeIDEpoch: Int?
    /// Held weakly by the view.
    public var delegate: (any TreemapViewDelegate)?
    /// Called once with the new view, for owners that want to send it commands (zoom, focus).
    public var onCreate: (@MainActor (TreemapView) -> Void)?

    public init(
        tree: FileTree?, rootNode: NodeID = 0, selection: Set<NodeID> = [], primarySelection: NodeID? = nil,
        highlight: TreemapHighlight = .none, colorMode: TreemapColorMode = .kind, mapStyle: TreemapMapStyle = .adaptive,
        sizeMetric: TreemapLayoutOptions.SizeMetric = .allocated, packagesAsLeaves: Bool = false,
        showsLabels: Bool = true, showsTooltip: Bool = true, isScanning: Bool = false,
        delegate: (any TreemapViewDelegate)? = nil, onCreate: (@MainActor (TreemapView) -> Void)? = nil
    ) {
        self.tree = tree
        self.rootNode = rootNode
        self.selection = selection
        self.primarySelection = primarySelection
        self.highlight = highlight
        self.colorMode = colorMode
        self.mapStyle = mapStyle
        self.sizeMetric = sizeMetric
        self.packagesAsLeaves = packagesAsLeaves
        self.showsLabels = showsLabels
        self.showsTooltip = showsTooltip
        self.isScanning = isScanning
        self.delegate = delegate
        self.onCreate = onCreate
    }

    /// Remembers the id generation of the tree last handed to the view.
    public final class Coordinator {
        var nodeIDEpoch: Int?
    }

    public func makeCoordinator() -> Coordinator { Coordinator() }

    public func makeNSView(context: Context) -> TreemapView {
        let view = TreemapView(frame: .zero)
        apply(to: view, coordinator: context.coordinator)
        onCreate?(view)
        return view
    }

    public func updateNSView(_ view: TreemapView, context: Context) {
        apply(to: view, coordinator: context.coordinator)
    }

    private func apply(to view: TreemapView, coordinator: Coordinator) {
        view.delegate = delegate
        view.isScanning = isScanning
        view.mapStyle = mapStyle
        view.sizeMetric = sizeMetric
        view.packagesAsLeaves = packagesAsLeaves
        view.colorMode = colorMode
        view.showsLabels = showsLabels
        view.showsTooltip = showsTooltip
        view.cushionStrength = cushionStrength
        view.showsTileBorders = showsTileBorders
        view.maxDepth = maxDepth
        // Tree first: root and selection ids refer to it.
        if let nodeIDEpoch {
            view.setTree(tree, nodeIDsStable: coordinator.nodeIDEpoch == nodeIDEpoch)
            coordinator.nodeIDEpoch = nodeIDEpoch
        } else {
            view.tree = tree
        }
        view.rootNode = rootNode
        view.highlight = highlight
        view.selection = selection
        if let primarySelection { view.primarySelection = primarySelection }
    }
}
