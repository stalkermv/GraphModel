public extension GraphContext {
    /// Runs `body` as one unit: when it throws, every change it made is
    /// reverted and the error is rethrown. Transactions nest.
    func transaction<Result>(_ body: () throws -> Result) rethrows -> Result {
        try atomically(body)
    }

    /// Validates the graph and makes the current state the new rollback point.
    ///
    /// - Throws: ``GraphError/validationFailed(_:)`` with the issues of
    ///   ``validate()``, or ``GraphError/saveInsideTransaction``.
    func save() throws {
        guard !undo.isInsideSavepoint else { throw GraphError.saveInsideTransaction }
        let report = validate()
        guard report.isValid else { throw GraphError.validationFailed(report.issues) }
        undo.reset()
        compactMemberLists()
        reclaimNodes()
    }

    /// Reverts every change since the last ``save()``.
    ///
    /// Inserted models become detached again, deleted models return, and
    /// attribute and relationship values are restored.
    func rollback() {
        precondition(!undo.isInsideSavepoint, "rollback() cannot be called inside a transaction")
        withChangeBatch {
            revert(undo.discardAll())
        }
        compactMemberLists()
        reclaimNodes()
    }

    /// Checks required relationships, count limits, dangling references, and
    /// unique values. Does not change the graph.
    func validate() -> GraphValidationReport {
        var issues: [GraphValidationIssue] = []
        for entity in container.entities {
            for node in memberLists[entity.index] where models[node.rawValue] != nil {
                for relation in entity.relations {
                    issues.append(contentsOf: relationIssues(of: node, relation))
                }
            }
        }
        issues.append(contentsOf: uniqueIssues())
        return GraphValidationReport(issues: issues)
    }
}

extension GraphContext {
    private func relationIssues(of node: GraphNodeID, _ relation: GraphRelationInfo) -> [GraphValidationIssue] {
        let slot = nodes[node.rawValue].slots[relation.index]
        var kinds: [GraphValidationIssue.Kind] = []
        if relation.isRequired(remaining: slot.count) {
            kinds.append(.missingRequiredRelation)
        }
        if let maximum = relation.maximumModelCount, slot.count > maximum {
            kinds.append(.relationLimitExceeded)
        }
        if slot.targets.contains(where: { models[$0.rawValue] == nil }) {
            kinds.append(.danglingReference)
        }
        let (modelName, id) = describe(node)
        return kinds.map {
            GraphValidationIssue(kind: $0, modelName: modelName, modelID: id, field: relation.name)
        }
    }
}
