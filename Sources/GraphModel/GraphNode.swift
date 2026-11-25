import OrderedCollections

/// The position of a node in its context's node table.
@usableFromInline
struct GraphNodeID: Hashable, Sendable {
    @usableFromInline let rawValue: Int

    @usableFromInline static let none = GraphNodeID(rawValue: -1)
}

/// The targets of one relationship of one node.
struct GraphEdgeSlot {
    var one: GraphNodeID?
    var many: OrderedSet<GraphNodeID> = []

    var count: Int {
        one == nil ? many.count : 1
    }

    var isEmpty: Bool {
        one == nil && many.isEmpty
    }

    var targets: [GraphNodeID] {
        if let one { [one] } else { Array(many) }
    }

    func contains(_ node: GraphNodeID) -> Bool {
        one == node || many.contains(node)
    }
}

/// A source node and the relationship that points at some target.
struct GraphEdgeRef: Hashable {
    let source: GraphNodeID
    let relation: Int
}

/// One identity known to a context. Its model lives in
/// ``GraphContext/models`` at the same position, so relationship reads touch
/// only that array.
///
/// A node without a model is a placeholder: it stands for an identity that is
/// referenced by an edge but not loaded, or for a model that was deleted while
/// an edge still points at it. Inserting a model with that identity fills the
/// placeholder and every edge resolves.
struct GraphNode {
    let entity: Int
    let id: AnyHashable
    var slots: ContiguousArray<GraphEdgeSlot>
    var incoming: Set<GraphEdgeRef> = []
    /// Whether the node is listed in its entity's membership list.
    var isListed = false
    /// Whether the slot is free for reuse by a new identity.
    var isFree = false

    /// Whether nothing refers to the node any more.
    var isUnreferenced: Bool {
        incoming.isEmpty && !isListed && slots.allSatisfy(\.isEmpty)
    }
}

/// Maps identities of one model type to nodes without boxing the identity in
/// `AnyHashable` on lookup.
protocol GraphIdentityIndexProtocol: AnyObject {
    func remove(_ id: AnyHashable)
}

final class GraphIdentityIndex<ID: Hashable>: GraphIdentityIndexProtocol {
    var nodes: [ID: GraphNodeID] = [:]

    func remove(_ id: AnyHashable) {
        if let id = id.base as? ID {
            nodes.removeValue(forKey: id)
        }
    }
}

extension GraphModelProtocol {
    static func makeIdentityIndex() -> any GraphIdentityIndexProtocol {
        GraphIdentityIndex<ID>()
    }
}
