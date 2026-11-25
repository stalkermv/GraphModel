/// An in-memory graph of models: the identity map, the relationship edges,
/// and the unsaved changes.
///
/// A context is not thread-safe; use it from one isolation domain, like
/// `ModelContext` in SwiftData. ``GraphContainer/mainContext`` is the context
/// for the main actor.
public final class GraphContext {
    public let container: GraphContainer

    var nodes: ContiguousArray<GraphNode> = []
    /// The model of each node; `nil` for placeholders.
    var models: ContiguousArray<(any GraphModelProtocol)?> = []
    /// Node positions released by ``save()`` for reuse.
    var freeNodes: [GraphNodeID] = []
    let identityIndexes: [any GraphIdentityIndexProtocol]
    /// Nodes of each entity in insertion order. Deleted nodes stay listed
    /// until ``save()`` so a rollback restores the original order.
    var memberLists: [[GraphNodeID]]
    var liveCounts: [Int]
    var uniqueIndexes: [[Int: GraphUniqueIndex]]
    let membershipObservers: [GraphMembershipObserver]
    var undo = GraphUndoLog()
    let batch = GraphChangeBatch()
    /// Set while undo entries are replayed, so replay records nothing new.
    var isRestoring = false

    public init(_ container: GraphContainer) {
        self.container = container
        let entities = container.entities
        identityIndexes = entities.map { $0.type.makeIdentityIndex() }
        memberLists = Array(repeating: [], count: entities.count)
        liveCounts = Array(repeating: 0, count: entities.count)
        uniqueIndexes = entities.map { entity in
            Dictionary(uniqueKeysWithValues: entity.uniqueFields.map { ($0, GraphUniqueIndex()) })
        }
        membershipObservers = entities.map { _ in GraphMembershipObserver() }
    }

    deinit {
        for model in models {
            model?._graphState.context = nil
            model?._graphState.node = .none
        }
    }

    /// Whether the context has changes that were not saved or rolled back.
    public var hasChanges: Bool {
        !undo.entries.isEmpty
    }

    /// The model with the given identity, if the context holds it.
    public func model<Model: GraphModelProtocol>(for id: Model.ID, as _: Model.Type = Model.self) -> Model? {
        guard let entity = container.entityIndex(of: Model.self),
              let node = identityIndex(Model.self, entity: entity).nodes[id]
        else { return nil }
        return models[node.rawValue] as? Model
    }
}

// MARK: - Node table

extension GraphContext {
    func entity(of node: GraphNodeID) -> GraphEntity {
        container.entities[nodes[node.rawValue].entity]
    }

    func relation(_ relation: Int, of node: GraphNodeID) -> GraphRelationInfo {
        container.entities[nodes[node.rawValue].entity].relations[relation]
    }

    func identityIndex<Model: GraphModelProtocol>(
        _: Model.Type,
        entity: Int
    ) -> GraphIdentityIndex<Model.ID> {
        unsafeDowncast(identityIndexes[entity], to: GraphIdentityIndex<Model.ID>.self)
    }

    func entityIndex<Model: GraphModelProtocol>(of _: Model.Type) throws(GraphError) -> Int {
        guard let entity = container.entityIndex(of: Model.self) else {
            throw .modelNotRegistered(modelName: String(describing: Model.self))
        }
        return entity
    }

    /// The node for an identity, creating a placeholder when it is unknown.
    func node<Target: GraphModelProtocol>(for id: Target.ID, as _: Target.Type) throws(GraphError) -> GraphNodeID {
        let entity = try entityIndex(of: Target.self)
        let index = identityIndex(Target.self, entity: entity)
        if let node = index.nodes[id] { return node }
        let node = appendNode(entity: entity, id: AnyHashable(id))
        index.nodes[id] = node
        return node
    }

    func appendNode(entity: Int, id: AnyHashable) -> GraphNodeID {
        let slotCount = container.entities[entity].relations.count
        let node = GraphNode(entity: entity, id: id, slots: ContiguousArray(repeating: GraphEdgeSlot(), count: slotCount))
        if let free = freeNodes.popLast() {
            nodes[free.rawValue] = node
            return free
        }
        models.append(nil)
        nodes.append(node)
        return GraphNodeID(rawValue: nodes.count - 1)
    }

    /// Puts a model into a node and makes the context its owner.
    func bind(_ model: any GraphModelProtocol, to node: GraphNodeID) {
        let entity = nodes[node.rawValue].entity
        batch.willChangeMembership(of: entity, in: self)
        notifyIncomingSources(of: node)
        models[node.rawValue] = model
        model._graphState.context = self
        model._graphState.node = node
        if !nodes[node.rawValue].isListed {
            nodes[node.rawValue].isListed = true
            memberLists[entity].append(node)
        }
        liveCounts[entity] += 1
        markUniqueValuesDirty(of: node)
    }

    /// Empties a node. Edges stay so a dangling reference can resolve again.
    func unbind(_ node: GraphNodeID) {
        guard let model = models[node.rawValue] else { return }
        let entity = nodes[node.rawValue].entity
        batch.willChangeMembership(of: entity, in: self)
        notifyIncomingSources(of: node)
        markUniqueValuesDirty(of: node)
        models[node.rawValue] = nil
        model._graphState.context = nil
        model._graphState.node = .none
        liveCounts[entity] -= 1
    }

    /// Relationship getters of every model pointing at `node` change when the
    /// node gains or loses its model.
    func notifyIncomingSources(of node: GraphNodeID) {
        for edge in nodes[node.rawValue].incoming {
            batch.willChange(edge.source, relation: edge.relation, in: self)
        }
    }

    /// Drops deleted nodes from membership lists once nothing can restore them.
    func compactMemberLists() {
        for entity in memberLists.indices where memberLists[entity].count != liveCounts[entity] {
            memberLists[entity].removeAll { node in
                let isDeleted = models[node.rawValue] == nil
                if isDeleted { nodes[node.rawValue].isListed = false }
                return isDeleted
            }
        }
    }

    /// Releases nodes that have no model and no edges, so a long-lived
    /// context does not grow with every deleted or unresolved identity.
    /// Runs only when the undo log is empty.
    func reclaimNodes() {
        for entity in uniqueIndexes.indices {
            for field in container.entities[entity].uniqueFields {
                uniqueIndexes[entity][field]?.refresh(field: field, in: self)
            }
        }
        for index in nodes.indices where models[index] == nil && !nodes[index].isFree && nodes[index].isUnreferenced {
            identityIndexes[nodes[index].entity].remove(nodes[index].id)
            nodes[index].isFree = true
            nodes[index].slots = []
            freeNodes.append(GraphNodeID(rawValue: index))
        }
    }

    func describe(_ node: GraphNodeID) -> (modelName: String, id: String) {
        (entity(of: node).name, String(describing: nodes[node.rawValue].id.base))
    }

    func describe(_ model: some GraphModelProtocol) -> (modelName: String, id: String) {
        (String(describing: type(of: model)), String(describing: model.id))
    }
}
