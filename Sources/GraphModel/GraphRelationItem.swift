/// One target of a relationship: its identity and, when the context holds a
/// model with that identity, the model.
public struct GraphRelationItem<Model: GraphModelProtocol> {
    public let id: Model.ID
    /// The target model, or `nil` while the identity is unresolved.
    public let model: Model?

    public init(id: Model.ID, model: Model?) {
        self.id = id
        self.model = model
    }

    public var isResolved: Bool {
        model != nil
    }
}

extension GraphRelationItem: Identifiable {}

extension GraphRelationItem: Equatable {
    public static func == (lhs: Self, rhs: Self) -> Bool {
        lhs.id == rhs.id && lhs.model === rhs.model
    }
}

/// Relationship value shapes the `$field` projection specializes for.
/// Implementation detail of ``GraphPropertyProjection``.
public protocol _GraphOptionalRelation {
    associatedtype _Target: GraphModelProtocol
    init(_graphTarget: _Target?)
    var _graphTarget: _Target? { get }
}

extension Optional: _GraphOptionalRelation where Wrapped: GraphModelProtocol {
    public typealias _Target = Wrapped

    public init(_graphTarget target: Wrapped?) {
        self = target
    }

    public var _graphTarget: Wrapped? {
        self
    }
}

/// Implementation detail of ``GraphPropertyProjection``.
public protocol _GraphToManyRelation {
    associatedtype _Target: GraphModelProtocol
    init(_graphTargets: [_Target])
    var _graphTargets: [_Target] { get }
}

extension Array: _GraphToManyRelation where Element: GraphModelProtocol {
    public typealias _Target = Element

    public init(_graphTargets targets: [Element]) {
        self = targets
    }

    public var _graphTargets: [Element] {
        self
    }
}
