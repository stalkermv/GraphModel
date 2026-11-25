import Algorithms
import OrderedCollections

// Checked relationship edits behind the `$field` projections. Unlike property
// setters, these throw on count limits, foreign models, and unique conflicts.

extension GraphContext {
    func requireRelation(of model: some GraphModelProtocol, field: Int) throws(GraphError) -> (GraphNodeID, Int) {
        guard model._graphState.context === self, let location = relationIndex(of: model, field: field) else {
            let (modelName, id) = describe(model)
            throw .modelNotAttached(modelName: modelName, id: id)
        }
        return location
    }

    func nodes(for models: [some GraphModelProtocol]) throws -> [GraphNodeID] {
        try models.map { try attach($0, policy: .merge) }
    }

    func nodes<Target: GraphModelProtocol>(forIDs ids: [Target.ID], as _: Target.Type) throws(GraphError) -> [GraphNodeID] {
        var result: [GraphNodeID] = []
        result.reserveCapacity(ids.count)
        for id in ids {
            try result.append(node(for: id, as: Target.self))
        }
        return result
    }

    /// Nodes of identities the context already knows; unknown ones are skipped.
    func existingNodes<Target: GraphModelProtocol>(forIDs ids: [Target.ID], as _: Target.Type) -> [GraphNodeID] {
        guard let entity = container.entityIndex(of: Target.self) else { return [] }
        let index = identityIndex(Target.self, entity: entity)
        return ids.compactMap { index.nodes[$0] }
    }

    /// Adds targets in order, at `position` or at the end. Targets already in
    /// the relationship move to the requested position.
    func insertTargets(_ targets: [GraphNodeID], into node: GraphNodeID, _ relation: Int, at position: Int?) throws {
        let targets = Array(targets.uniqued())
        let info = self.relation(relation, of: node)
        let slot = nodes[node.rawValue].slots[relation]
        if !info.isToMany {
            precondition(targets.count <= 1, "a to-one relationship takes at most one target")
            try checkInverseLimits(adding: targets, to: node, info)
            replaceTargets(of: node, relation, with: targets)
            return
        }
        let added = targets.filter { !slot.many.contains($0) }
        if let maximum = info.maximumModelCount, slot.many.count + added.count > maximum {
            throw limitError(node, info, maximum)
        }
        try checkInverseLimits(adding: added, to: node, info)
        guard let position else {
            for target in added {
                link(node, relation, target)
            }
            return
        }
        var order = Array(nodes[node.rawValue].slots[relation].many)
        let moving = Set(targets)
        let insertion = order[..<min(position, order.count)].count(where: { !moving.contains($0) })
        order.removeAll { moving.contains($0) }
        order.insert(contentsOf: targets, at: insertion)
        for target in added {
            link(node, relation, target)
        }
        rawReorder(node, relation, to: order)
    }

    func removeTargets(_ targets: [GraphNodeID], from node: GraphNodeID, _ relation: Int) {
        for target in targets {
            unlink(node, relation, target)
        }
    }

    func setTargets(_ targets: [GraphNodeID], of node: GraphNodeID, _ relation: Int) throws {
        let targets = Array(targets.uniqued())
        let info = self.relation(relation, of: node)
        if let maximum = info.maximumModelCount, targets.count > maximum {
            throw limitError(node, info, maximum)
        }
        let current = Set(nodes[node.rawValue].slots[relation].targets)
        try checkInverseLimits(adding: targets.filter { !current.contains($0) }, to: node, info)
        replaceTargets(of: node, relation, with: targets)
    }

    func moveTargets(of node: GraphNodeID, _ relation: Int, fromOffsets offsets: [Int], toOffset destination: Int) {
        var order = Array(nodes[node.rawValue].slots[relation].many)
        let moving = offsets.sorted().map { order[$0] }
        let before = offsets.count(where: { $0 < destination })
        for offset in offsets.sorted(by: >) {
            order.remove(at: offset)
        }
        order.insert(contentsOf: moving, at: destination - before)
        rawReorder(node, relation, to: order)
    }

    private func rawReorder(_ node: GraphNodeID, _ relation: Int, to order: [GraphNodeID]) {
        guard !nodes[node.rawValue].slots[relation].many.elementsEqual(order) else { return }
        rawReplaceSlot(node, relation, with: GraphEdgeSlot(many: OrderedSet(order)))
    }

    /// Adding `node` to a target's to-many inverse must respect its maximum.
    private func checkInverseLimits(adding targets: [GraphNodeID], to node: GraphNodeID, _ info: GraphRelationInfo) throws {
        guard let inverse = info.inverse else { return }
        for target in targets {
            let inverseInfo = relation(inverse, of: target)
            guard inverseInfo.isToMany, let maximum = inverseInfo.maximumModelCount else { continue }
            let slot = nodes[target.rawValue].slots[inverse]
            if !slot.many.contains(node), slot.many.count + 1 > maximum {
                throw limitError(target, inverseInfo, maximum)
            }
        }
    }

    private func limitError(_ node: GraphNodeID, _ info: GraphRelationInfo, _ maximum: Int) -> GraphError {
        .relationLimitExceeded(modelName: entity(of: node).name, relation: info.name, maximum: maximum)
    }
}
