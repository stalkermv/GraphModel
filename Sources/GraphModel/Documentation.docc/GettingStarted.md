# Getting Started

Declare models, create a context, and build a graph.

## Declare Models

A model is a `final class` marked with ``GraphModel()``. It needs an identity
declared as `let id`; any `Hashable` type works.

```swift
@GraphModel
final class Team {
    let id: UUID
    var name: String
    @Attribute(.unique) var slug: String

    @Relationship(deleteRule: .cascade, inverse: \Member.team)
    var members: [Member] = []

    @Transient var isExpanded = false

    init(id: UUID = UUID(), name: String, slug: String) {
        self.id = id
        self.name = name
        self.slug = slug
    }
}
```

Every other stored `var` is managed. The type decides what it is:

- `Model`, `Model?`, and `[Model]` are relationships.
- Any other type is an attribute.

Managed properties need an explicit type. ``Transient()`` keeps a property out
of the graph; it is not copied on merge or restored on rollback, but it stays
observable.

## Create a Context

Register every model type, including every relationship target, in one
``GraphContainer``. The container validates the schema: inverses must point
back, count limits must make sense, and targets must be registered.

```swift
let container = try GraphContainer(for: Team.self, Member.self)
let context = GraphContext(container)
```

Use ``GraphContainer/mainContext`` on the main actor. Each context holds an
independent graph and is used from one isolation domain.

## Insert Models

``GraphContext/insert(_:policy:)`` inserts a model and every detached model
reachable through its relationships. Assigning a context-owned model to a
relationship of a detached model inserts the detached one too.

```swift
let team = try context.insert(Team(name: "Core", slug: "core"))
let ada = Member(name: "Ada")
ada.team = team
```

When the identity is already present, the ``GraphInsertPolicy`` decides what
happens. The default, ``GraphInsertPolicy/merge``, copies the attributes and
the relationships of the new instance that hold targets. An empty relationship
never erases edges; clear them with ``GraphInsertPolicy/replace`` or by
assigning on the inserted model.

## Fetch Models

```swift
let page = context.fetch(GraphFetchDescriptor<Member>(
    predicate: { $0.name.hasPrefix("A") },
    sortBy: [GraphSortDescriptor(\.name)],
    fetchLimit: 20
))
```

Predicates and sort keys are plain Swift and run in memory. Each sort key is
read once per model. With a limit, only the requested prefix is sorted.
