@_exported public import Observation

/// Turns a final class into a graph model.
///
/// The class must declare `let id` as its identity. Every other stored `var`
/// becomes a managed field: a property whose type is a model, an optional
/// model, or an array of models is a relationship; any other type is an
/// attribute. Mark a property with ``Transient()`` to keep it out of the graph.
///
/// ```swift
/// @GraphModel
/// final class Team {
///     let id: UUID
///     var name: String
///
///     @Relationship(deleteRule: .cascade, inverse: \Member.team)
///     var members: [Member] = []
///
///     init(id: UUID = UUID(), name: String) {
///         self.id = id
///         self.name = name
///     }
/// }
/// ```
@attached(member, names: named(_graphState), named(_graphRegistrar), named(_$observationRegistrar),
          named(access), named(withMutation), named(shouldNotifyObservers), named(graphSchema),
          named(_graphWillSet), named(_graphDidSet), named(_graphSnapshot), named(_graphAdoptAttributes),
          named(_graphVisitRelationStorage), named(_graphResetRelationStorage), named(_graphUniqueValue),
          named(==), named(hash))
@attached(memberAttribute)
@attached(extension, conformances: GraphModelProtocol)
public macro GraphModel() = #externalMacro(module: "GraphModelMacros", type: "GraphModelMacro")

/// Configures an attribute of a graph model.
///
/// Attributes do not need this marker. Use it to declare options such as
/// ``GraphAttributeOption/unique``.
@attached(peer)
public macro Attribute(_ options: GraphAttributeOption...) = #externalMacro(
    module: "GraphModelMacros",
    type: "AttributeMacro"
)

/// Configures a relationship of a graph model.
///
/// Relationships do not need this marker. Use it to set a delete rule, a
/// count limit, or the inverse relationship. Declare the inverse on one
/// side only; the other side is inferred.
@attached(peer)
public macro Relationship(
    deleteRule: GraphDeleteRule = .nullify,
    minimumModelCount: Int = 0,
    maximumModelCount: Int? = nil,
    inverse: AnyKeyPath? = nil
) = #externalMacro(module: "GraphModelMacros", type: "RelationshipMacro")

/// Keeps a stored property out of the graph. The property stays observable
/// unless it is also marked `@ObservationIgnored`.
@attached(peer)
public macro Transient() = #externalMacro(module: "GraphModelMacros", type: "TransientMacro")

/// Generates the accessors of one managed field. Applied by ``GraphModel()``.
@attached(accessor, names: named(init), named(get), named(set))
@attached(peer, names: prefixed(_), prefixed(`$`))
public macro _GraphField(_ index: Int) = #externalMacro(module: "GraphModelMacros", type: "GraphFieldMacro")
