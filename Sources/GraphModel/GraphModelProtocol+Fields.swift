// Entry points of the accessors that `@GraphModel` generates for each managed
// field. Overload resolution picks the relationship variants for model-typed
// fields and the attribute variants for everything else.

public extension GraphModelProtocol {
    // MARK: Attributes

    @inlinable
    @_disfavoredOverload
    func _graphGet<Value>(field _: Int, keyPath: KeyPath<Self, Value>, storage: Value) -> Value {
        _graphRegistrar.access(self, keyPath: keyPath)
        return storage
    }

    @inlinable
    @_disfavoredOverload
    func _graphSet<Value>(
        field: Int,
        keyPath: KeyPath<Self, Value>,
        storage: ReferenceWritableKeyPath<Self, Value>,
        _ newValue: Value
    ) {
        _graphState.context?.attributeWillChange(self, field: field)
        _graphRegistrar.withMutation(of: self, keyPath: keyPath) {
            self[keyPath: storage] = newValue
        }
    }

    @inlinable
    @_disfavoredOverload
    func _graphSet<Value: Equatable>(
        field: Int,
        keyPath: KeyPath<Self, Value>,
        storage: ReferenceWritableKeyPath<Self, Value>,
        _ newValue: Value
    ) {
        guard self[keyPath: storage] != newValue else { return }
        _graphState.context?.attributeWillChange(self, field: field)
        _graphRegistrar.withMutation(of: self, keyPath: keyPath) {
            self[keyPath: storage] = newValue
        }
    }

    // MARK: Relationships

    func _graphGet<Target: GraphModelProtocol>(
        field: Int,
        keyPath: KeyPath<Self, Target?>,
        storage: Target?
    ) -> Target? {
        _graphRegistrar.access(self, keyPath: keyPath)
        guard let context = _graphState.context else { return storage }
        return context.target(of: self, field: field, as: Target.self)
    }

    func _graphGet<Target: GraphModelProtocol>(
        field: Int,
        keyPath: KeyPath<Self, Target>,
        storage: Target
    ) -> Target {
        _graphRegistrar.access(self, keyPath: keyPath)
        guard let context = _graphState.context else { return storage }
        return context.target(of: self, field: field, as: Target.self) ?? storage
    }

    func _graphGet<Target: GraphModelProtocol>(
        field: Int,
        keyPath: KeyPath<Self, [Target]>,
        storage: [Target]
    ) -> [Target] {
        _graphRegistrar.access(self, keyPath: keyPath)
        guard let context = _graphState.context else { return storage }
        return context.targets(of: self, field: field, as: Target.self)
    }

    func _graphSet<Target: GraphModelProtocol>(
        field: Int,
        keyPath: KeyPath<Self, Target?>,
        storage: ReferenceWritableKeyPath<Self, Target?>,
        _ newValue: Target?
    ) {
        _graphSetRelation(field: field, keyPath: keyPath, storage: storage, newValue, targets: newValue.map { [$0] } ?? [])
    }

    func _graphSet<Target: GraphModelProtocol>(
        field: Int,
        keyPath: KeyPath<Self, Target>,
        storage: ReferenceWritableKeyPath<Self, Target>,
        _ newValue: Target
    ) {
        _graphSetRelation(field: field, keyPath: keyPath, storage: storage, newValue, targets: [newValue])
    }

    func _graphSet<Target: GraphModelProtocol>(
        field: Int,
        keyPath: KeyPath<Self, [Target]>,
        storage: ReferenceWritableKeyPath<Self, [Target]>,
        _ newValue: [Target]
    ) {
        _graphSetRelation(field: field, keyPath: keyPath, storage: storage, newValue, targets: newValue)
    }

    // MARK: Generated helpers

    /// Writes an attribute through its setter; relationships are skipped.
    @inlinable
    @_disfavoredOverload
    func _graphAssignAttribute<Value>(
        field: Int,
        keyPath: KeyPath<Self, Value>,
        storage: ReferenceWritableKeyPath<Self, Value>,
        _ value: Value
    ) {
        _graphSet(field: field, keyPath: keyPath, storage: storage, value)
    }

    @inlinable
    @_disfavoredOverload
    func _graphAssignAttribute<Value: Equatable>(
        field: Int,
        keyPath: KeyPath<Self, Value>,
        storage: ReferenceWritableKeyPath<Self, Value>,
        _ value: Value
    ) {
        _graphSet(field: field, keyPath: keyPath, storage: storage, value)
    }

    func _graphAssignAttribute<Target: GraphModelProtocol>(
        field _: Int, keyPath _: KeyPath<Self, Target?>, storage _: ReferenceWritableKeyPath<Self, Target?>, _: Target?
    ) {}

    func _graphAssignAttribute<Target: GraphModelProtocol>(
        field _: Int, keyPath _: KeyPath<Self, Target>, storage _: ReferenceWritableKeyPath<Self, Target>, _: Target
    ) {}

    func _graphAssignAttribute<Target: GraphModelProtocol>(
        field _: Int, keyPath _: KeyPath<Self, [Target]>, storage _: ReferenceWritableKeyPath<Self, [Target]>, _: [Target]
    ) {}

    /// The targets held in detached storage, or `nil` for an attribute.
    @_disfavoredOverload
    func _graphRelationTargets<Value>(_: Value) -> [any GraphModelProtocol]? {
        nil
    }

    func _graphRelationTargets<Target: GraphModelProtocol>(_ value: Target?) -> [any GraphModelProtocol]? {
        value.map { [$0] } ?? []
    }

    func _graphRelationTargets<Target: GraphModelProtocol>(_ value: Target) -> [any GraphModelProtocol]? {
        [value]
    }

    func _graphRelationTargets<Target: GraphModelProtocol>(_ value: [Target]) -> [any GraphModelProtocol]? {
        value
    }

    /// Empty relationship storage; attributes and required targets are kept.
    @_disfavoredOverload
    func _graphClearedStorage<Value>(_ value: Value) -> Value {
        value
    }

    func _graphClearedStorage<Target: GraphModelProtocol>(_: Target?) -> Target? {
        nil
    }

    func _graphClearedStorage<Target: GraphModelProtocol>(_: [Target]) -> [Target] {
        []
    }

    /// Relationship storage worth saving before a reset; `nil` for attributes.
    @_disfavoredOverload
    func _graphSavedStorage<Value>(_: Value) -> Value? {
        nil
    }

    func _graphSavedStorage<Target: GraphModelProtocol>(_ value: Target?) -> Target?? {
        value
    }

    func _graphSavedStorage<Target: GraphModelProtocol>(_ value: [Target]) -> [Target]? {
        value
    }

    /// Required targets are never cleared, so there is nothing to save.
    func _graphSavedStorage<Target: GraphModelProtocol>(_: Target) -> Target? {
        nil
    }

    func _graphUniqueKey<Value: Hashable>(_ value: Value) -> AnyHashable? {
        AnyHashable(value)
    }

    func _graphUniqueKey<Value: Hashable>(_ value: Value?) -> AnyHashable? {
        value.map { AnyHashable($0) }
    }
}

extension GraphModelProtocol {
    func _graphSetRelation<Value>(
        field: Int,
        keyPath: KeyPath<Self, Value>,
        storage: ReferenceWritableKeyPath<Self, Value>,
        _ newValue: Value,
        targets: [any GraphModelProtocol]
    ) {
        if let context = _graphState.context ?? targets.lazy.compactMap(\._graphState.context).first {
            context.assignRelation(of: self, field: field, to: targets)
        } else {
            _graphState.assignedFields.insert(field)
            _graphRegistrar.withMutation(of: self, keyPath: keyPath) {
                self[keyPath: storage] = newValue
            }
        }
    }
}
