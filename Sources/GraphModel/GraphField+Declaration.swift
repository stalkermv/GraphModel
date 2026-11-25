// Initializers called by code that `@GraphModel` generates. Overload
// resolution decides at compile time whether a field is an attribute or a
// relationship, so the schema never inspects types at run time.

protocol GraphOptionalValue {}
extension Optional: GraphOptionalValue {}

public extension GraphField {
    // MARK: Attributes

    @_disfavoredOverload
    init<Value>(_ name: String, _: Value.Type) {
        self.init(name: name, kind: .attribute(GraphAttribute(Value.self, name: name, isUnique: false)))
    }

    @_disfavoredOverload
    init<Value: Hashable>(_ name: String, _: Value.Type, unique _: Bool) {
        self.init(name: name, kind: .attribute(GraphAttribute(Value.self, name: name, isUnique: true)))
    }

    @_disfavoredOverload
    @available(*, unavailable, message: "@Attribute(.unique) requires a Hashable value")
    init<Value>(_: String, _: Value.Type, unique _: Bool) {
        fatalError("unavailable")
    }

    /// A `@Relationship` marker on a field whose type is not a model.
    /// ``GraphContainer`` rejects the schema with a descriptive error.
    @_disfavoredOverload
    init<Value>(
        _ name: String,
        _: Value.Type,
        deleteRule _: GraphDeleteRule = .nullify,
        minimumModelCount _: Int = 0,
        maximumModelCount _: Int? = nil,
        inverse _: GraphInverse? = nil
    ) {
        self.init(
            name: name,
            kind: .attribute(GraphAttribute(Value.self, name: name, isUnique: false)),
            misplacedRelationshipMarker: true
        )
    }

    // MARK: Relationships

    init<Target: GraphModelProtocol>(
        _ name: String,
        _: Target?.Type,
        deleteRule: GraphDeleteRule = .nullify,
        minimumModelCount: Int = 0,
        maximumModelCount: Int? = nil,
        inverse: GraphInverse? = nil
    ) {
        self.init(name: name, kind: .relationship(GraphRelationship(
            name: name,
            targetType: Target.self,
            cardinality: .toOne,
            isOptional: true,
            deleteRule: deleteRule,
            minimumModelCount: minimumModelCount,
            maximumModelCount: maximumModelCount,
            inverse: inverse
        )))
    }

    init<Target: GraphModelProtocol>(
        _ name: String,
        _: Target.Type,
        deleteRule: GraphDeleteRule = .nullify,
        minimumModelCount: Int = 0,
        maximumModelCount: Int? = nil,
        inverse: GraphInverse? = nil
    ) {
        self.init(name: name, kind: .relationship(GraphRelationship(
            name: name,
            targetType: Target.self,
            cardinality: .toOne,
            isOptional: false,
            deleteRule: deleteRule,
            minimumModelCount: minimumModelCount,
            maximumModelCount: maximumModelCount,
            inverse: inverse
        )))
    }

    init<Target: GraphModelProtocol>(
        _ name: String,
        _: [Target].Type,
        deleteRule: GraphDeleteRule = .nullify,
        minimumModelCount: Int = 0,
        maximumModelCount: Int? = nil,
        inverse: GraphInverse? = nil
    ) {
        self.init(name: name, kind: .relationship(GraphRelationship(
            name: name,
            targetType: Target.self,
            cardinality: .toMany,
            isOptional: false,
            deleteRule: deleteRule,
            minimumModelCount: minimumModelCount,
            maximumModelCount: maximumModelCount,
            inverse: inverse
        )))
    }

    @available(*, unavailable, message: "@Attribute(.unique) applies to attributes, not relationships")
    init<Target: GraphModelProtocol>(_: String, _: Target?.Type, unique _: Bool) {
        fatalError("unavailable")
    }

    @available(*, unavailable, message: "@Attribute(.unique) applies to attributes, not relationships")
    init<Target: GraphModelProtocol>(_: String, _: Target.Type, unique _: Bool) {
        fatalError("unavailable")
    }

    @available(*, unavailable, message: "@Attribute(.unique) applies to attributes, not relationships")
    init<Target: GraphModelProtocol>(_: String, _: [Target].Type, unique _: Bool) {
        fatalError("unavailable")
    }
}

extension GraphAttribute {
    init<Value>(_: Value.Type, name: String, isUnique: Bool) {
        self.init(
            name: name,
            valueTypeName: String(describing: Value.self),
            isOptional: Value.self is any GraphOptionalValue.Type,
            isUnique: isUnique
        )
    }
}
