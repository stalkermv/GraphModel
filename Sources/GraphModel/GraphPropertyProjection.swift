/// The `$field` projection that `@GraphModel` generates for each managed field.
///
/// For relationships it exposes target identities without loading models,
/// unresolved targets, ordered edits, and throwing variants of edits that
/// can fail. For attributes it has no members.
public struct GraphPropertyProjection<Owner: GraphModelProtocol, Value> {
    let owner: Owner
    let field: Int
    let keyPath: ReferenceWritableKeyPath<Owner, Value>

    public init(_owner owner: Owner, field: Int, keyPath: ReferenceWritableKeyPath<Owner, Value>) {
        self.owner = owner
        self.field = field
        self.keyPath = keyPath
    }

    var context: GraphContext? {
        owner._graphRegistrar.access(owner, keyPath: keyPath)
        return owner._graphState.context
    }

    func edit(_ body: (GraphContext, GraphNodeID, Int) throws -> Void) throws {
        guard let context = owner._graphState.context else {
            throw GraphError.modelNotAttached(
                modelName: String(describing: Owner.self),
                id: String(describing: owner.id)
            )
        }
        let (node, relation) = try context.requireRelation(of: owner, field: field)
        try context.atomically {
            try body(context, node, relation)
        }
    }
}

// MARK: - To-many

public extension GraphPropertyProjection where Value: _GraphToManyRelation {
    /// The value of the property while the owner is detached.
    private var stored: [Value._Target] {
        get { owner[keyPath: keyPath]._graphTargets }
        nonmutating set { owner[keyPath: keyPath] = Value(_graphTargets: newValue) }
    }

    /// Value._Target identities in order, including unresolved ones. Loads no models.
    var ids: [Value._Target.ID] {
        items.map(\.id)
    }

    /// Targets in order, including unresolved ones.
    var items: [GraphRelationItem<Value._Target>] {
        guard let context else {
            return stored.map { GraphRelationItem(id: $0.id, model: $0) }
        }
        return context.items(of: owner, field: field, as: Value._Target.self)
    }

    /// The number of targets, including unresolved ones. O(1).
    var count: Int {
        guard let context else { return stored.count }
        return context.targetCount(of: owner, field: field)
    }

    var isEmpty: Bool {
        count == 0
    }

    subscript(position: Int) -> GraphRelationItem<Value._Target> {
        items[position]
    }

    func append(_ model: Value._Target) throws {
        try append(contentsOf: [model])
    }

    /// Appends models that are not targets yet, inserting detached ones.
    func append(contentsOf models: [Value._Target]) throws {
        guard owner._graphState.context != nil else {
            let current = stored
            stored = current + models.filter { model in !current.contains { $0 === model } }
            return
        }
        try edit { context, node, relation in
            try context.insertTargets(context.nodes(for: models), into: node, relation, at: nil)
        }
    }

    /// Appends targets by identity. Unknown identities stay unresolved until
    /// a model with that identity is inserted.
    func append(ids: [Value._Target.ID]) throws {
        try edit { context, node, relation in
            try context.insertTargets(context.nodes(forIDs: ids, as: Value._Target.self), into: node, relation, at: nil)
        }
    }

    /// Inserts a model at `index`, or moves it there when it is already a target.
    func insert(_ model: Value._Target, at index: Int) throws {
        guard owner._graphState.context != nil else {
            var current = stored
            current.removeAll { $0 === model }
            current.insert(model, at: min(index, current.count))
            stored = current
            return
        }
        try edit { context, node, relation in
            try context.insertTargets(context.nodes(for: [model]), into: node, relation, at: index)
        }
    }

    /// Moves targets the way `List.onMove` reports it.
    func move(fromOffsets offsets: some Sequence<Int>, toOffset destination: Int) throws {
        try edit { context, node, relation in
            context.moveTargets(of: node, relation, fromOffsets: Array(offsets), toOffset: destination)
        }
    }

    func remove(_ model: Value._Target) throws {
        try remove(contentsOf: [model])
    }

    func remove(contentsOf models: [Value._Target]) throws {
        guard owner._graphState.context != nil else {
            stored.removeAll { model in models.contains { $0 === model } }
            return
        }
        try remove(ids: models.map(\.id))
    }

    func remove(ids: [Value._Target.ID]) throws {
        try edit { context, node, relation in
            context.removeTargets(context.existingNodes(forIDs: ids, as: Value._Target.self), from: node, relation)
        }
    }

    func removeAll() throws {
        try replace(with: [])
    }

    func replace(with models: [Value._Target]) throws {
        guard owner._graphState.context != nil else {
            stored = models
            return
        }
        try edit { context, node, relation in
            try context.setTargets(context.nodes(for: models), of: node, relation)
        }
    }

    func replace(withIDs ids: [Value._Target.ID]) throws {
        try edit { context, node, relation in
            try context.setTargets(context.nodes(forIDs: ids, as: Value._Target.self), of: node, relation)
        }
    }
}
