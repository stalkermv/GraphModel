import OrderedCollections

// Edge primitives. Every graph change goes through these functions so that
// slots, incoming references, the undo log, and Observation stay consistent.

extension GraphContext {
    // MARK: Single edges

    /// Adds `target` to `source.relation`, appending or inserting at `position`.
    func rawLink(_ source: GraphNodeID, _ relation: Int, _ target: GraphNodeID, at position: Int? = nil) {
        batch.willChange(source, relation: relation, in: self)
        let inserted: Int
        if self.relation(relation, of: source).isToMany {
            if let position {
                nodes[source.rawValue].slots[relation].many.insert(target, at: position)
                inserted = position
            } else {
                inserted = nodes[source.rawValue].slots[relation].many.append(target).index
            }
        } else {
            nodes[source.rawValue].slots[relation].one = target
            inserted = 0
        }
        nodes[target.rawValue].incoming.insert(GraphEdgeRef(source: source, relation: relation))
        record(.linked(GraphEdge(source: source, relation: relation, target: target), position: inserted))
    }

    /// Removes `target` from `source.relation`. Returns `false` when absent.
    @discardableResult
    func rawUnlink(_ source: GraphNodeID, _ relation: Int, _ target: GraphNodeID) -> Bool {
        let removed: Int
        if self.relation(relation, of: source).isToMany {
            guard let index = nodes[source.rawValue].slots[relation].many.firstIndex(of: target) else {
                return false
            }
            batch.willChange(source, relation: relation, in: self)
            nodes[source.rawValue].slots[relation].many.remove(at: index)
            removed = index
        } else {
            guard nodes[source.rawValue].slots[relation].one == target else { return false }
            batch.willChange(source, relation: relation, in: self)
            nodes[source.rawValue].slots[relation].one = nil
            removed = 0
        }
        nodes[target.rawValue].incoming.remove(GraphEdgeRef(source: source, relation: relation))
        record(.unlinked(GraphEdge(source: source, relation: relation, target: target), position: removed))
        return true
    }

    /// Replaces a whole slot. Used to clear a deleted node and to reorder.
    func rawReplaceSlot(_ source: GraphNodeID, _ relation: Int, with slot: GraphEdgeSlot) {
        batch.willChange(source, relation: relation, in: self)
        let previous = nodes[source.rawValue].slots[relation]
        let ref = GraphEdgeRef(source: source, relation: relation)
        for target in previous.targets {
            nodes[target.rawValue].incoming.remove(ref)
        }
        nodes[source.rawValue].slots[relation] = slot
        for target in slot.targets {
            nodes[target.rawValue].incoming.insert(ref)
        }
        record(.slotReplaced(source, relation: relation, previous: previous))
    }

    // MARK: Inverse-aware edges

    /// Adds `target` to `source.relation` and keeps the inverse in sync.
    ///
    /// A to-one relation drops its previous target. When the inverse is
    /// to-one, the target leaves its previous owner first.
    func link(_ source: GraphNodeID, _ relation: Int, _ target: GraphNodeID, at position: Int? = nil) {
        let info = self.relation(relation, of: source)
        let slot = nodes[source.rawValue].slots[relation]
        if info.isToMany {
            guard !slot.many.contains(target) else { return }
        } else if let current = slot.one {
            guard current != target else { return }
            unlink(source, relation, current)
        }
        if let inverse = info.inverse {
            let inverseInfo = self.relation(inverse, of: target)
            if !inverseInfo.isToMany, let previous = nodes[target.rawValue].slots[inverse].one, previous != source {
                unlink(previous, relation, target)
                rawUnlink(target, inverse, previous)
            }
            rawLink(source, relation, target, at: position)
            if !nodes[target.rawValue].slots[inverse].contains(source) {
                rawLink(target, inverse, source)
            }
        } else {
            rawLink(source, relation, target, at: position)
        }
    }

    /// Removes `target` from `source.relation` and from the inverse.
    func unlink(_ source: GraphNodeID, _ relation: Int, _ target: GraphNodeID) {
        guard rawUnlink(source, relation, target) else { return }
        if let inverse = self.relation(relation, of: source).inverse {
            rawUnlink(target, inverse, source)
        }
    }

    /// Makes `source.relation` hold exactly `targets`, in order.
    func replaceTargets(of source: GraphNodeID, _ relation: Int, with targets: [GraphNodeID]) {
        let current = nodes[source.rawValue].slots[relation].targets
        guard current != targets else { return }
        let kept = Set(targets)
        for target in current where !kept.contains(target) {
            unlink(source, relation, target)
        }
        for target in targets {
            link(source, relation, target)
        }
        let slot = nodes[source.rawValue].slots[relation]
        if slot.many.count == targets.count, !slot.many.elementsEqual(targets) {
            rawReplaceSlot(source, relation, with: GraphEdgeSlot(many: OrderedSet(targets)))
        }
    }

    // MARK: Undo replay

    func revert(_ entry: GraphUndoEntry) {
        switch entry {
        case let .attributes(snapshot):
            snapshot.restore()
        case let .linked(edge, _):
            rawUnlink(edge.source, edge.relation, edge.target)
        case let .unlinked(edge, position):
            rawLink(edge.source, edge.relation, edge.target, at: position)
        case let .slotReplaced(node, relation, previous):
            rawReplaceSlot(node, relation, with: previous)
        case let .relationStorage(model, restore, assignedFields):
            restore.restore()
            model._graphState.assignedFields = assignedFields
        case let .bound(node):
            unbind(node)
        case let .unbound(node, model):
            bind(model, to: node)
        }
    }

    func record(_ entry: GraphUndoEntry) {
        guard !isRestoring else { return }
        undo.record(entry)
    }
}
