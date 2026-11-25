# Relationships

Connect models, keep inverses in sync, and refer to models that are not loaded.

## Inverses

Name the inverse on one side with a rooted key path. The other side is
inferred.

```swift
@Relationship(inverse: \Member.team)
var members: [Member] = []
```

Every change keeps both sides in sync. Assigning `member.team = other` removes
the member from the previous team. In a one-to-one relationship, assigning a
target that belongs to another owner moves it.

## Order

To-many relationships are ordered and hold each target once. Use the `$`
projection to insert at a position or move targets, for example from
`List.onMove`:

```swift
try team.$members.insert(ada, at: 0)
try team.$members.move(fromOffsets: offsets, toOffset: destination)
```

## Identities That Are Not Loaded

A relationship can point at an identity before a model with that identity is
in the context. The property returns resolved models only; the projection
shows every identity.

```swift
try team.$members.append(ids: [id])
team.$members.items.first?.isResolved   // false
try context.insert(Member(id: id, name: "Ada"))
team.members.first?.name                // "Ada"
```

Inserting the model resolves every relationship that points at its identity,
and observers of those relationships are signalled.

## Delete Rules

``GraphContext/delete(_:)`` applies the ``GraphDeleteRule`` of each
relationship of the deleted model:

- ``GraphDeleteRule/nullify`` removes the model from the inverse.
- ``GraphDeleteRule/cascade`` deletes the targets too.
- ``GraphDeleteRule/deny`` throws while targets exist.
- ``GraphDeleteRule/noAction`` leaves the inverse pointing at the deleted
  identity; it becomes unresolved and resolves again if the identity returns.

A required relationship of another model that points at the deleted model
also blocks the deletion. A deletion is all or nothing.

## Count Limits

`minimumModelCount` and `maximumModelCount` limit a relationship. Projection
edits throw ``GraphError/relationLimitExceeded(modelName:relation:maximum:)``
before changing anything. Property setters never throw; ``GraphContext/validate()``
and ``GraphContext/save()`` report the violation instead.
