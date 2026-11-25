// MARK: - Optional to-one

public extension GraphPropertyProjection where Value: _GraphOptionalRelation {
    /// The target identity, resolved or not. Loads no model.
    var id: Value._Target.ID? {
        item?.id
    }

    /// The target, including an unresolved one.
    var item: GraphRelationItem<Value._Target>? {
        guard let context else {
            return owner[keyPath: keyPath]._graphTarget.map { GraphRelationItem(id: $0.id, model: $0) }
        }
        return context.items(of: owner, field: field, as: Value._Target.self).first
    }

    func replace(with model: Value._Target?) throws {
        guard owner._graphState.context != nil else {
            owner[keyPath: keyPath] = Value(_graphTarget: model)
            return
        }
        try edit { context, node, relation in
            try context.setTargets(context.nodes(for: model.map { [$0] } ?? []), of: node, relation)
        }
    }

    /// Points the relationship at an identity. An unknown identity stays
    /// unresolved until a model with that identity is inserted.
    func replace(withID id: Value._Target.ID?) throws {
        try edit { context, node, relation in
            let targets = try id.map { try [context.node(for: $0, as: Value._Target.self)] } ?? []
            try context.setTargets(targets, of: node, relation)
        }
    }
}

// MARK: - Required to-one

public extension GraphPropertyProjection where Value: GraphModelProtocol {
    /// The target identity, resolved or not. Loads no model.
    var id: Value.ID {
        item.id
    }

    /// The target, including an unresolved one.
    var item: GraphRelationItem<Value> {
        guard let context,
              let item = context.items(of: owner, field: field, as: Value.self).first
        else {
            let model = owner[keyPath: keyPath]
            return GraphRelationItem(id: model.id, model: model)
        }
        return item
    }

    /// The target model.
    /// - Throws: ``GraphError/requiredRelationMissing(modelName:relation:)``
    ///   while the target identity is unresolved.
    func resolve() throws -> Value {
        guard let model = item.model else {
            throw GraphError.requiredRelationMissing(
                modelName: String(describing: Owner.self),
                relation: Owner.graphSchema.fields[field].name
            )
        }
        return model
    }

    func replace(with model: Value) throws {
        guard owner._graphState.context != nil else {
            owner[keyPath: keyPath] = model
            return
        }
        try edit { context, node, relation in
            try context.setTargets(context.nodes(for: [model]), of: node, relation)
        }
    }

    /// Points the relationship at an identity. An unknown identity stays
    /// unresolved until a model with that identity is inserted.
    func replace(withID id: Value.ID) throws {
        try edit { context, node, relation in
            try context.setTargets([context.node(for: id, as: Value.self)], of: node, relation)
        }
    }
}
