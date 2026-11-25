/// Value-to-node index of one unique attribute.
///
/// Writes only mark a node dirty; the index catches up the next time it is
/// read, so a burst of writes costs one refresh per node.
struct GraphUniqueIndex {
    private(set) var nodesByValue: [AnyHashable: [GraphNodeID]] = [:]
    private var valueByNode: [GraphNodeID: AnyHashable] = [:]
    private var dirty: Set<GraphNodeID> = []

    mutating func markDirty(_ node: GraphNodeID) {
        dirty.insert(node)
    }

    /// Re-reads the value of every dirty node.
    mutating func refresh(field: Int, in context: GraphContext) {
        guard !dirty.isEmpty else { return }
        for node in dirty {
            if let old = valueByNode.removeValue(forKey: node) {
                nodesByValue[old]?.removeAll { $0 == node }
                if nodesByValue[old]?.isEmpty == true { nodesByValue[old] = nil }
            }
            if let model = context.models[node.rawValue],
               let value = model._graphUniqueValue(field: field)
            {
                valueByNode[node] = value
                nodesByValue[value, default: []].append(node)
            }
        }
        dirty.removeAll(keepingCapacity: true)
    }

    /// A node other than `node` that already holds `value`.
    func conflict(for value: AnyHashable, excluding node: GraphNodeID) -> GraphNodeID? {
        nodesByValue[value]?.first { $0 != node }
    }
}

extension GraphContext {
    func markUniqueValuesDirty(of node: GraphNodeID) {
        let entity = nodes[node.rawValue].entity
        guard !uniqueIndexes[entity].isEmpty else { return }
        for field in uniqueIndexes[entity].keys {
            uniqueIndexes[entity][field]?.markDirty(node)
        }
    }

    /// Throws when a newly bound node shares a unique value with another node.
    func checkUniqueValues(of node: GraphNodeID) throws(GraphError) {
        let entity = nodes[node.rawValue].entity
        for field in container.entities[entity].uniqueFields {
            uniqueIndexes[entity][field]?.refresh(field: field, in: self)
            guard let model = models[node.rawValue],
                  let value = model._graphUniqueValue(field: field),
                  uniqueIndexes[entity][field]?.conflict(for: value, excluding: node) != nil
            else { continue }
            throw .uniqueConstraintViolation(
                modelName: container.entities[entity].name,
                field: container.entities[entity].schema.fields[field].name,
                value: String(describing: value.base)
            )
        }
    }

    /// Unique values shared by more than one live model.
    func uniqueIssues() -> [GraphValidationIssue] {
        var issues: [GraphValidationIssue] = []
        for entity in uniqueIndexes.indices {
            for field in container.entities[entity].uniqueFields {
                uniqueIndexes[entity][field]?.refresh(field: field, in: self)
                guard let index = uniqueIndexes[entity][field] else { continue }
                for (_, holders) in index.nodesByValue where holders.count > 1 {
                    for node in holders {
                        let (modelName, id) = describe(node)
                        issues.append(GraphValidationIssue(
                            kind: .uniqueConstraintViolation,
                            modelName: modelName,
                            modelID: id,
                            field: container.entities[entity].schema.fields[field].name
                        ))
                    }
                }
            }
        }
        return issues
    }
}
