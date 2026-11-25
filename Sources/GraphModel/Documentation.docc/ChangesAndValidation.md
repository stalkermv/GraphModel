# Changes and Validation

Roll back, group changes into transactions, and check the graph.

## Rollback

A context records every change since the last ``GraphContext/save()``.
``GraphContext/rollback()`` reverts attribute values, edges, inserts, and
deletes, and signals observers of the restored properties. Inserted models
become detached again.

Attribute writes are recorded once per model, so a loop that writes the same
model many times costs one snapshot.

## Transactions

``GraphContext/transaction(_:)`` runs a closure as one unit. When the closure
throws, its changes are reverted and the error is rethrown. Transactions
nest; an inner transaction that succeeds is reverted if the outer one throws.

```swift
try context.transaction {
    try team.$members.append(contentsOf: newMembers)
    try context.delete(oldTeam)
}
```

## Validation

``GraphContext/validate()`` reports, without changing anything:

- required relationships without a target, or with fewer than the minimum
- relationships with more targets than the maximum
- relationships that point at identities with no model
- unique attributes that two models share

``GraphContext/save()`` throws ``GraphError/validationFailed(_:)`` when the
report has issues, and otherwise makes the current state the new rollback
point. GraphModel keeps data in memory only.
