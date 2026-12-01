import Algorithms

/// How ``GraphContext/insert(_:policy:)`` treats a model whose identity is
/// already in the context.
public enum GraphInsertPolicy: Sendable, Hashable {
    /// Copies the attributes and the relationships of the new instance that
    /// hold targets. An empty relationship never erases edges; clear them with
    /// `.replace` or by assigning on the inserted model.
    case merge
    /// Copies the attributes and every relationship of the new instance into
    /// the existing model.
    case replace
    /// Keeps the existing model unchanged.
    case keepExisting
    /// Throws ``GraphError/duplicateIdentity(modelName:id:)``.
    case error
}

public extension GraphContext {
    /// Inserts a model and every detached model reachable through its
    /// relationships.
    ///
    /// Relationship targets referenced by identity resolve when a model with
    /// that identity is inserted.
    ///
    /// - Returns: The model the context now holds for this identity. It is a
    ///   different instance when the identity was already present.
    @discardableResult
    func insert<Model: GraphModelProtocol>(_ model: Model, policy: GraphInsertPolicy = .merge) throws -> Model {
        try atomically {
            let node = try attach(model, policy: policy)
            guard let canonical = models[node.rawValue] as? Model else {
                preconditionFailure("node \(node.rawValue) holds no \(Model.self)")
            }
            return canonical
        }
    }
}

extension GraphContext {
    func attach<Model: GraphModelProtocol>(
        _ model: Model,
        policy: GraphInsertPolicy,
        enforcesUniqueness: Bool = true
    ) throws -> GraphNodeID {
        let state = model._graphState
        if let owner = state.context {
            guard owner === self else {
                let (modelName, id) = describe(model)
                throw GraphError.contextMismatch(modelName: modelName, id: id)
            }
            return state.node
        }
        let entity = try entityIndex(of: Model.self)
        let index = identityIndex(Model.self, entity: entity)

        if let existing = index.nodes[model.id] {
            if let canonical = models[existing.rawValue] {
                return try merge(model, into: canonical, node: existing, policy: policy, enforcesUniqueness: enforcesUniqueness)
            }
            bindRecording(model, to: existing)
            if enforcesUniqueness { try checkUniqueValues(of: existing) }
            try adoptRelationStorage(of: model, into: existing, includeUnassigned: policy == .replace, enforcesUniqueness: enforcesUniqueness)
            return existing
        }

        let node = appendNode(entity: entity, id: AnyHashable(model.id))
        index.nodes[model.id] = node
        bindRecording(model, to: node)
        if enforcesUniqueness { try checkUniqueValues(of: node) }
        try adoptRelationStorage(of: model, into: node, includeUnassigned: false, enforcesUniqueness: enforcesUniqueness)
        return node
    }

    private func bindRecording(_ model: some GraphModelProtocol, to node: GraphNodeID) {
        bind(model, to: node)
        record(.bound(node))
    }

    private func merge<Model: GraphModelProtocol>(
        _ model: Model,
        into canonical: any GraphModelProtocol,
        node: GraphNodeID,
        policy: GraphInsertPolicy,
        enforcesUniqueness: Bool
    ) throws -> GraphNodeID {
        guard let canonical = canonical as? Model else {
            preconditionFailure("node \(node.rawValue) holds no \(Model.self)")
        }
        switch policy {
        case .keepExisting:
            return node
        case .error:
            let (modelName, id) = describe(model)
            throw GraphError.duplicateIdentity(modelName: modelName, id: id)
        case .merge, .replace:
            canonical._graphAdoptAttributes(of: model)
            if enforcesUniqueness { try checkUniqueValues(of: node) }
            try adoptRelationStorage(
                of: model,
                into: node,
                includeUnassigned: policy == .replace,
                enforcesUniqueness: enforcesUniqueness
            )
            return node
        }
    }

    /// Copies detached relationship storage of `model` into the edges of
    /// `node`, inserting detached targets on the way.
    ///
    /// With `includeUnassigned` every field is copied; otherwise only fields
    /// that hold targets are, so an empty value never erases edges a
    /// placeholder or an existing model already has.
    private func adoptRelationStorage(
        of model: some GraphModelProtocol,
        into node: GraphNodeID,
        includeUnassigned: Bool,
        enforcesUniqueness: Bool
    ) throws {
        let entity = entity(of: node)
        let assigned = model._graphState.assignedFields
        var pending: [(relation: Int, targets: [any GraphModelProtocol])] = []
        model._graphVisitRelationStorage { field, targets in
            guard let relation = entity.relationIndexByField[field] else { return }
            if includeUnassigned || !targets.isEmpty {
                pending.append((relation, targets))
            }
        }
        if model._graphState.context === self {
            let restore = model._graphResetRelationStorage()
            record(.relationStorage(model, restore, assignedFields: assigned))
            model._graphState.assignedFields = []
        }
        for (relation, targets) in pending {
            var ids: [GraphNodeID] = []
            ids.reserveCapacity(targets.count)
            for target in targets {
                try ids.append(attach(target, policy: .merge, enforcesUniqueness: enforcesUniqueness))
            }
            replaceTargets(of: node, relation, with: Array(ids.uniqued()))
        }
    }

    /// Runs `body` as one undoable step: on error every change is reverted.
    func atomically<Result>(_ body: () throws -> Result) rethrows -> Result {
        try withChangeBatch {
            let savepoint = undo.beginSavepoint()
            do {
                let result = try body()
                undo.commit(savepoint)
                return result
            } catch {
                revert(undo.discard(savepoint))
                throw error
            }
        }
    }

    func revert(_ entries: [GraphUndoEntry]) {
        let wasRestoring = isRestoring
        isRestoring = true
        defer { isRestoring = wasRestoring }
        for entry in entries {
            revert(entry)
        }
    }
}
