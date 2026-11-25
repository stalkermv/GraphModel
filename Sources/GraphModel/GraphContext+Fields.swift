import Algorithms

// Field access for models owned by this context.

extension GraphContext {
    /// Records the attributes of `model` before the first write in the
    /// current savepoint and invalidates its unique values.
    @usableFromInline
    func attributeWillChange(_ model: some GraphModelProtocol, field: Int) {
        let node = model._graphState.node
        let entity = nodes[node.rawValue].entity
        if !uniqueIndexes[entity].isEmpty {
            uniqueIndexes[entity][field]?.markDirty(node)
        }
        guard !isRestoring, undo.needsAttributeCapture(of: node) else { return }
        undo.recordAttributes(of: node, model._graphSnapshot())
    }

    func relationIndex(of model: some GraphModelProtocol, field: Int) -> (node: GraphNodeID, relation: Int)? {
        let node = model._graphState.node
        guard let relation = entity(of: node).relationIndexByField[field] else { return nil }
        return (node, relation)
    }

    /// Resolved targets of a relationship in order; unresolved identities are skipped.
    func targets<Target: GraphModelProtocol>(
        of model: some GraphModelProtocol,
        field: Int,
        as _: Target.Type
    ) -> [Target] {
        guard let (node, relation) = relationIndex(of: model, field: field) else { return [] }
        return models.withUnsafeBufferPointer { models in
            let slot = nodes[node.rawValue].slots[relation]
            if let one = slot.one {
                return models[one.rawValue].map { [unsafeDowncast($0 as AnyObject, to: Target.self)] } ?? []
            }
            var result: [Target] = []
            result.reserveCapacity(slot.many.count)
            for target in slot.many {
                if let model = models[target.rawValue] {
                    result.append(unsafeDowncast(model as AnyObject, to: Target.self))
                }
            }
            return result
        }
    }

    /// The resolved target of a to-one relationship.
    func target<Target: GraphModelProtocol>(
        of model: some GraphModelProtocol,
        field: Int,
        as _: Target.Type
    ) -> Target? {
        guard let (node, relation) = relationIndex(of: model, field: field),
              let target = nodes[node.rawValue].slots[relation].one,
              let model = models[target.rawValue]
        else { return nil }
        return unsafeDowncast(model as AnyObject, to: Target.self)
    }

    /// Identities and models of a relationship's targets, including unresolved ones.
    func items<Target: GraphModelProtocol>(
        of model: some GraphModelProtocol,
        field: Int,
        as _: Target.Type
    ) -> [GraphRelationItem<Target>] {
        guard let (node, relation) = relationIndex(of: model, field: field) else { return [] }
        return nodes[node.rawValue].slots[relation].targets.map { target in
            guard let id = nodes[target.rawValue].id.base as? Target.ID else {
                preconditionFailure("node \(target.rawValue) does not hold a \(Target.self) identity")
            }
            let model = models[target.rawValue].map { unsafeDowncast($0 as AnyObject, to: Target.self) }
            return GraphRelationItem(id: id, model: model)
        }
    }

    func targetCount(of model: some GraphModelProtocol, field: Int) -> Int {
        guard let (node, relation) = relationIndex(of: model, field: field) else { return 0 }
        return nodes[node.rawValue].slots[relation].count
    }

    /// Applies a relationship assignment made through a property setter.
    ///
    /// A detached owner or target is inserted, as in SwiftData. Count limits
    /// and unique values are not enforced here; ``validate()`` and ``save()``
    /// report them.
    func assignRelation(of model: some GraphModelProtocol, field: Int, to targets: [any GraphModelProtocol]) {
        do {
            try atomically {
                let node = try attach(model, policy: .merge, enforcesUniqueness: false)
                guard let relation = entity(of: node).relationIndexByField[field] else { return }
                var ids: [GraphNodeID] = []
                ids.reserveCapacity(targets.count)
                for target in targets {
                    try ids.append(attach(target, policy: .merge, enforcesUniqueness: false))
                }
                replaceTargets(of: node, relation, with: Array(ids.uniqued()))
            }
        } catch {
            preconditionFailure("Cannot assign \(type(of: model)).\(type(of: model).graphSchema.fields[field].name): \(error)")
        }
    }
}
