# ``GraphModel``

An in-memory object graph in the style of SwiftData.

## Overview

Mark a final class with ``GraphModel()`` to make it a model. Register the
model types in a ``GraphContainer`` and work with them through a
``GraphContext``: insert, relate, fetch, delete, and roll back.

```swift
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
```

Models are observable with the Observation framework. A relationship change
signals the relationship property on both sides once per operation, and an
attribute change signals only that attribute.

## Topics

### Essentials

- <doc:GettingStarted>
- <doc:Relationships>
- <doc:ChangesAndValidation>

### Declaring Models

- ``GraphModel()``
- ``Attribute(_:)``
- ``Relationship(deleteRule:minimumModelCount:maximumModelCount:inverse:)``
- ``Transient()``
- ``GraphAttributeOption``
- ``GraphDeleteRule``

### Containers and Contexts

- ``GraphContainer``
- ``GraphContext``
- ``GraphInsertPolicy``

### Relationships by Identity

- ``GraphPropertyProjection``
- ``GraphRelationItem``

### Fetching

- ``GraphFetchDescriptor``
- ``GraphSortDescriptor``

### Validation and Errors

- ``GraphValidationReport``
- ``GraphValidationIssue``
- ``GraphError``

### Schema

- ``GraphModelSchema``
- ``GraphField``
- ``GraphAttribute``
- ``GraphRelationship``
- ``GraphInverse``
- ``GraphCardinality``
- ``GraphModelProtocol``
