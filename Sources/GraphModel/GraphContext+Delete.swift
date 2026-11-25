import OrderedCollections

public extension GraphContext {
    /// Deletes a model and applies the delete rules of its relationships.
    ///
    /// The deletion is atomic: when a `deny` rule or a required incoming
    /// relationship blocks any part of it, nothing changes. Deleting a
    /// detached model does nothing.
    func delete<Model: GraphModelProtocol>(_ model: Model) throws {
        guard let owner = model._graphState.context else { return }
        guard owner === self else {
            let (modelName, id) = describe(model)
            throw GraphError.contextMismatch(modelName: modelName, id: id)
        }
        try atomically {
            try deleteNodes([model._graphState.node])
        }
    }

    /// Deletes every model of a type that matches `predicate`.
    func delete<Model: GraphModelProtocol>(model _: Model.Type, where predicate: ((Model) -> Bool)? = nil) throws {
        let models = fetch(GraphFetchDescriptor<Model>(predicate: predicate))
        try atomically {
            try deleteNodes(models.map(\._graphState.node))
        }
    }
}

extension GraphContext {
    func deleteNodes(_ roots: [GraphNodeID]) throws {
        let doomed = cascade(from: roots)
        try checkDeleteRules(of: doomed)
        for node in doomed {
            detachEdges(of: node, doomed: doomed)
        }
        for node in doomed {
            guard let model = models[node.rawValue] else { continue }
            unbind(node)
            record(.unbound(node, model))
        }
    }

    /// The roots plus everything reachable through `cascade` relationships.
    private func cascade(from roots: [GraphNodeID]) -> OrderedSet<GraphNodeID> {
        var doomed = OrderedSet(roots.filter { models[$0.rawValue] != nil })
        var cursor = 0
        while cursor < doomed.count {
            let node = doomed[cursor]
            cursor += 1
            for relation in entity(of: node).relations where relation.deleteRule == .cascade {
                for target in nodes[node.rawValue].slots[relation.index].targets
                    where models[target.rawValue] != nil
                {
                    doomed.append(target)
                }
            }
        }
        return doomed
    }

    private func checkDeleteRules(of doomed: OrderedSet<GraphNodeID>) throws(GraphError) {
        for node in doomed {
            for relation in entity(of: node).relations where relation.deleteRule == .deny {
                let blocking = nodes[node.rawValue].slots[relation.index].targets.contains { target in
                    !doomed.contains(target) && models[target.rawValue] != nil
                }
                if blocking { throw deleteDenied(node, by: "\(entity(of: node).name).\(relation.name)") }
            }
            for edge in nodes[node.rawValue].incoming
                where !doomed.contains(edge.source) && models[edge.source.rawValue] != nil
                && !leavesDangling(edge, target: node)
            {
                let relation = relation(edge.relation, of: edge.source)
                guard relation.minimumModelCount > 0 || (!relation.isToMany && !relation.isOptional) else { continue }
                let remaining = nodes[edge.source.rawValue].slots[edge.relation].targets.count(where: { !doomed.contains($0) })
                if relation.isRequired(remaining: remaining) {
                    throw deleteDenied(node, by: "\(entity(of: edge.source).name).\(relation.name)")
                }
            }
        }
    }

    /// Removes every edge into and out of `node`, except inverse edges that a
    /// `noAction` rule leaves pointing at the deleted model.
    private func detachEdges(of node: GraphNodeID, doomed: OrderedSet<GraphNodeID>) {
        for relation in entity(of: node).relations {
            let slot = nodes[node.rawValue].slots[relation.index]
            guard !slot.isEmpty else { continue }
            if let inverse = relation.inverse, relation.deleteRule != .noAction {
                for target in slot.targets where !doomed.contains(target) {
                    rawUnlink(target, inverse, node)
                }
            }
            rawReplaceSlot(node, relation.index, with: GraphEdgeSlot())
        }
        for edge in Array(nodes[node.rawValue].incoming)
            where !doomed.contains(edge.source) && !leavesDangling(edge, target: node)
        {
            rawUnlink(edge.source, edge.relation, node)
        }
    }

    /// Whether `edge` is the inverse of a `noAction` relationship of `target`.
    private func leavesDangling(_ edge: GraphEdgeRef, target: GraphNodeID) -> Bool {
        guard let inverse = relation(edge.relation, of: edge.source).inverse else { return false }
        return relation(inverse, of: target).deleteRule == .noAction
    }

    private func deleteDenied(_ node: GraphNodeID, by relation: String) -> GraphError {
        let (modelName, id) = describe(node)
        return .deleteDenied(modelName: modelName, id: id, relation: relation)
    }
}
