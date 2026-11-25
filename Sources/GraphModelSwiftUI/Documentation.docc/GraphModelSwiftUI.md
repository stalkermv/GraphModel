# ``GraphModelSwiftUI``

Show GraphModel data in SwiftUI.

## Overview

Provide a context with ``SwiftUICore/View/graphContainer(_:)`` or
``SwiftUICore/View/graphContext(_:)``, then read models with ``Query``.

```swift
struct TeamListView: View {
    @Query(sort: \Team.name) private var teams: [Team]

    var body: some View {
        List(teams) { team in
            TeamRowView(team: team)
        }
    }
}
```

A query keeps its result until something it read changes: a model of its type
is inserted or deleted, or a property read by its filter or sort keys
changes. Changes to other properties update only the views that read them,
so editing one row does not rebuild the list.

When the filter depends on a value that changes, pass the value as `id`. The
query is rebuilt whenever the value changes:

```swift
init(search: String) {
    _members = Query(filter: { $0.name.contains(search) }, sort: \Member.name, id: search)
}
```

## Topics

### Fetching

- ``Query``

### Environment

- ``SwiftUICore/EnvironmentValues/graphContext``
