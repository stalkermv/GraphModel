# GraphModel

[![Tests](https://github.com/stalkermv/GraphModel/actions/workflows/tests.yml/badge.svg)](https://github.com/stalkermv/GraphModel/actions/workflows/tests.yml)
[![Swift 6.2+](https://img.shields.io/badge/Swift-6.2+-orange.svg)](https://swift.org)
[![Platform](https://img.shields.io/badge/platform-iOS%2017%2B%20%7C%20macOS%2014%2B%20%7C%20tvOS%2017%2B%20%7C%20watchOS%2010%2B%20%7C%20visionOS%201%2B-lightgrey.svg)](https://developer.apple.com/swift/)
[![License: MIT](https://img.shields.io/badge/License-MIT-blue.svg)](LICENSE)

An in-memory object graph in the style of SwiftData. Declare models with macros, connect them with relationships that keep their inverse in sync, and observe changes with the standard Observation framework.

- Declare models with `@GraphModel`, `@Attribute`, `@Relationship`, and `@Transient`
- Keep both sides of one-to-one, one-to-many, many-to-many, and self relationships in sync
- Point relationships at identities that are not loaded yet; they resolve on insert
- Apply `nullify`, `cascade`, `deny`, and `noAction` delete rules
- Undo with `rollback()` and atomic `transaction { }` blocks
- Fetch with predicates, multi-key sorts, offsets, and limits
- Show results in SwiftUI with `@Query`; only views that read a changed property update

## Requirements

- Swift 6.2 or later (Xcode 26 or later)
- iOS 17, macOS 14, tvOS 17, watchOS 10, or visionOS 1 and later

## Installation

Add GraphModel to your `Package.swift`:

```swift
dependencies: [
    .package(url: "https://github.com/stalkermv/GraphModel.git", .upToNextMinor(from: "0.1.0"))
],
targets: [
    .target(
        name: "YourApp",
        dependencies: [
            .product(name: "GraphModel", package: "GraphModel"),
            .product(name: "GraphModelSwiftUI", package: "GraphModel")
        ]
    )
]
```

`GraphModelSwiftUI` is optional. It adds `@Query` and the environment modifiers.

## Quick Start

```swift
import GraphModel

@GraphModel
final class Team {
    let id: UUID
    var name: String
    @Attribute(.unique) var slug: String

    @Relationship(deleteRule: .cascade, inverse: \Member.team)
    var members: [Member] = []

    init(id: UUID = UUID(), name: String, slug: String) {
        self.id = id
        self.name = name
        self.slug = slug
    }
}

@GraphModel
final class Member {
    let id: UUID
    var name: String
    var team: Team? = nil

    init(id: UUID = UUID(), name: String) {
        self.id = id
        self.name = name
    }
}

let container = try GraphContainer(for: Team.self, Member.self)
let context = GraphContext(container)

let team = try context.insert(Team(name: "Core", slug: "core"))
let ada = Member(name: "Ada")
ada.team = team               // inserts Ada and updates team.members

print(team.members.map(\.name)) // ["Ada"]

let sorted = context.fetch(GraphFetchDescriptor<Member>(
    predicate: { $0.name.hasPrefix("A") },
    sortBy: [GraphSortDescriptor(\.name)]
))
```

A model is a `final class` with a `let id`. Every other stored `var` is managed: a property whose type is a model, an optional model, or an array of models is a relationship, and any other type is an attribute. Mark a property with `@Transient` to keep it out of the graph; it stays observable.

Name the inverse of a relationship on one side only, with a key path such as `\Member.team`. The other side is inferred.

## Relationships by Identity

Each relationship also has a `$` projection. It reads identities without loading models and offers throwing, ordered edits:

```swift
try team.$members.append(ids: [laterID])   // laterID is not in the context yet
team.$members.count                        // 2, includes the unresolved identity
team.members                               // resolved models only

let bob = try context.insert(Member(id: laterID, name: "Bob"))
team.members                               // Ada and Bob

try team.$members.insert(bob, at: 0)
try team.$members.move(fromOffsets: [1], toOffset: 0)
```

Property setters never throw. They insert detached models and report count limits and unique conflicts through `context.validate()` and `context.save()`. The `$` projection checks them up front and throws `GraphError`.

## Changes

`rollback()` reverts everything since the last `save()`: attribute values, edges, inserts, and deletes. `transaction { }` reverts its own changes when it throws, and transactions nest. `save()` validates required relationships, count limits, dangling references, and unique values, then makes the current state the new rollback point. GraphModel keeps data in memory only; `save()` does not write anywhere.

## SwiftUI

```swift
import GraphModelSwiftUI

@main
struct TeamsApp: App {
    let container = try! GraphContainer(for: Team.self, Member.self)

    var body: some Scene {
        WindowGroup {
            TeamListView()
        }
        .graphContainer(container)
    }
}

struct TeamListView: View {
    @Query(sort: \Team.name) private var teams: [Team]

    var body: some View {
        List(teams) { team in
            Text(team.name)
        }
    }
}
```

A query updates when a model of its type is inserted or deleted, or when a property read by its filter or sort keys changes. A change to any other property updates only the views that read it. When the filter depends on a changing value, pass it as `id`: `Query(filter: { $0.name.contains(search) }, id: search)`.

## Performance

Release build, Apple Silicon, minimum of 5–7 runs. "Before" is the previous implementation of this package.

| Operation | Before | Now |
| --- | ---: | ---: |
| Read an attribute | 407 ns | 7 ns |
| Write an attribute | 3,013 ns | 47 ns |
| Read a to-one relationship | 958 ns | 53 ns |
| Read a to-many relationship, 10 targets | 4,203 ns | 314 ns |
| `$relation.count` | 800 ns | 49 ns |
| Insert a model | 26,451 ns | 805 ns |
| Add a target to a relationship with 1,000 targets | 98,070 ns | 1,914 ns |
| Delete a model with an inverse edge | 786,664 ns | 2,660 ns |
| Fetch 10,000 models, filter and sort | 110 ms | 0.93 ms |
| Fetch the first 20 of 10,000 sorted models | 223 ms | 0.27 ms |

The benchmark lives in [Benchmarks](Benchmarks).

## Documentation

The DocC catalogs are in `Sources/GraphModel/Documentation.docc` and `Sources/GraphModelSwiftUI/Documentation.docc`. They cover getting started, relationships, changes and validation, and SwiftUI. The `Documentation` workflow publishes them to GitHub Pages when the repository is public.

## Coverage

GraphModel is pre-1.0. The API can change between minor releases.

- ✅ Implemented: model macros, attributes, unique attributes, relationships with inverses, identity placeholders, delete rules, count limits, insert policies, transactions, rollback, validation, fetching, Observation, and SwiftUI `@Query`.
- ❌ Not in this library: persistence to disk or to a server, migrations, model inheritance, generic models, and contexts shared across threads. A context belongs to one isolation domain, like `ModelContext`.

## Development

```bash
swift build -Xswiftc -strict-concurrency=complete
swift test --parallel -Xswiftc -strict-concurrency=complete
swiftformat --lint .
```

## Contributing

See [CONTRIBUTING.md](CONTRIBUTING.md) and [CHANGELOG.md](CHANGELOG.md). Releases are plain version tags such as `0.1.0`; see [RELEASING.md](RELEASING.md).

## License

GraphModel is available under the MIT license. See [LICENSE](LICENSE).
