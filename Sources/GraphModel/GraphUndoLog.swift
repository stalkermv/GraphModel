/// One directed edge: `source.relation` contains `target`.
struct GraphEdge {
    let source: GraphNodeID
    let relation: Int
    let target: GraphNodeID
}

/// One reversible step recorded since the last save.
enum GraphUndoEntry {
    /// The attribute values of a model before its first change in a savepoint.
    case attributes(GraphAttributeSnapshot)
    /// An edge was added at `position` of the source slot.
    case linked(GraphEdge, position: Int)
    /// An edge was removed from `position` of the source slot.
    case unlinked(GraphEdge, position: Int)
    /// A slot was cleared or reordered as a whole.
    case slotReplaced(GraphNodeID, relation: Int, previous: GraphEdgeSlot)
    /// Detached relationship storage was cleared after insertion.
    case relationStorage(any GraphModelProtocol, GraphAttributeSnapshot, assignedFields: Set<Int>)
    /// A model was bound to a node.
    case bound(GraphNodeID)
    /// A model was removed from a node.
    case unbound(GraphNodeID, any GraphModelProtocol)
}

/// A position in the undo log that a transaction can return to.
struct GraphSavepoint {
    let entryCount: Int
}

/// Changes since the last save, grouped into nested savepoints.
///
/// Attribute changes are captured once per model and savepoint, so a loop of
/// writes to one model costs one snapshot.
struct GraphUndoLog {
    private(set) var entries: [GraphUndoEntry] = []
    /// Models whose attributes are captured at each savepoint level.
    private var captured: [Set<GraphNodeID>] = [[]]

    var isInsideSavepoint: Bool {
        captured.count > 1
    }

    mutating func record(_ entry: GraphUndoEntry) {
        entries.append(entry)
    }

    func needsAttributeCapture(of node: GraphNodeID) -> Bool {
        !captured[captured.count - 1].contains(node)
    }

    mutating func recordAttributes(of node: GraphNodeID, _ snapshot: GraphAttributeSnapshot) {
        captured[captured.count - 1].insert(node)
        entries.append(.attributes(snapshot))
    }

    mutating func beginSavepoint() -> GraphSavepoint {
        captured.append([])
        return GraphSavepoint(entryCount: entries.count)
    }

    /// Keeps the savepoint's entries as part of the enclosing level.
    mutating func commit(_: GraphSavepoint) {
        let inner = captured.removeLast()
        captured[captured.count - 1].formUnion(inner)
    }

    /// Removes and returns the savepoint's entries, newest first.
    mutating func discard(_ savepoint: GraphSavepoint) -> [GraphUndoEntry] {
        captured.removeLast()
        let discarded = entries[savepoint.entryCount...].reversed()
        entries.removeSubrange(savepoint.entryCount...)
        return Array(discarded)
    }

    /// Removes and returns every entry, newest first.
    mutating func discardAll() -> [GraphUndoEntry] {
        let discarded = Array(entries.reversed())
        reset()
        return discarded
    }

    mutating func reset() {
        entries.removeAll()
        captured = [[]]
    }
}
