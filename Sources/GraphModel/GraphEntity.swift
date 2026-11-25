/// Resolved metadata of one registered model type. A class, so hot paths
/// read it without copying its arrays.
final class GraphEntity: Sendable {
    let index: Int
    let type: any GraphModelProtocol.Type
    let schema: GraphModelSchema
    let relations: ContiguousArray<GraphRelationInfo>
    /// Relation index for each field index, `nil` for attributes.
    let relationIndexByField: ContiguousArray<Int?>
    /// Field indexes of unique attributes.
    let uniqueFields: [Int]

    init(_ draft: GraphEntityDraft, relations: [GraphRelationInfo]) {
        index = draft.index
        type = draft.type
        schema = draft.schema
        self.relations = ContiguousArray(relations)
        relationIndexByField = ContiguousArray(draft.relationIndexByField)
        uniqueFields = draft.uniqueFields
    }

    var name: String {
        schema.modelName
    }

    func relation(named name: String) -> GraphRelationInfo? {
        relations.first { $0.name == name }
    }
}

/// Entity metadata before inverses are paired.
struct GraphEntityDraft {
    let index: Int
    let type: any GraphModelProtocol.Type
    let schema: GraphModelSchema
    var relations: [GraphRelationInfo]
    let relationIndexByField: [Int?]
    let uniqueFields: [Int]

    var name: String {
        schema.modelName
    }

    func relation(named name: String) -> GraphRelationInfo? {
        relations.first { $0.name == name }
    }
}

/// Resolved metadata of one relationship.
struct GraphRelationInfo: Sendable {
    let index: Int
    let field: Int
    let name: String
    let target: Int
    let cardinality: GraphCardinality
    let isOptional: Bool
    let deleteRule: GraphDeleteRule
    let minimumModelCount: Int
    let maximumModelCount: Int?
    /// The relation index of the inverse on the target entity.
    var inverse: Int?

    var isToMany: Bool {
        cardinality == .toMany
    }

    /// Whether removing a target leaves the owner without a required target.
    func isRequired(remaining: Int) -> Bool {
        if cardinality == .toOne, !isOptional { return remaining == 0 }
        return remaining < minimumModelCount
    }
}

extension GraphEntityDraft {
    init(
        index: Int,
        type: any GraphModelProtocol.Type,
        entityIndex: [ObjectIdentifier: Int]
    ) throws(GraphError) {
        let schema = type.graphSchema
        var relations: [GraphRelationInfo] = []
        var relationIndexByField: [Int?] = []
        var uniqueFields: [Int] = []

        for field in schema.fields {
            if field.misplacedRelationshipMarker {
                throw .invalidModelDeclaration(
                    "\(schema.modelName).\(field.name) is marked @Relationship but its type is not a model"
                )
            }
            switch field.kind {
            case let .attribute(attribute):
                relationIndexByField.append(nil)
                if attribute.isUnique { uniqueFields.append(field.index) }
            case let .relationship(relationship):
                guard let target = entityIndex[ObjectIdentifier(relationship.targetType)] else {
                    throw .modelNotRegistered(modelName: relationship.targetModelName)
                }
                try relationship.validateCounts(owner: schema.modelName)
                relationIndexByField.append(relations.count)
                relations.append(GraphRelationInfo(
                    index: relations.count,
                    field: field.index,
                    name: field.name,
                    target: target,
                    cardinality: relationship.cardinality,
                    isOptional: relationship.isOptional,
                    deleteRule: relationship.deleteRule,
                    minimumModelCount: relationship.minimumModelCount,
                    maximumModelCount: relationship.maximumModelCount
                ))
            }
        }

        self.init(
            index: index,
            type: type,
            schema: schema,
            relations: relations,
            relationIndexByField: relationIndexByField,
            uniqueFields: uniqueFields
        )
    }
}

extension GraphRelationship {
    func validateCounts(owner: String) throws(GraphError) {
        let endpoint = "\(owner).\(name)"
        if minimumModelCount < 0 {
            throw .invalidModelDeclaration("\(endpoint) has a negative minimumModelCount")
        }
        if let maximumModelCount, maximumModelCount < max(minimumModelCount, 1) {
            throw .invalidModelDeclaration("\(endpoint) has a maximumModelCount below its minimum")
        }
        if cardinality == .toOne, minimumModelCount > 1 || (maximumModelCount ?? 1) > 1 {
            throw .invalidModelDeclaration("\(endpoint) is to-one and cannot hold more than one target")
        }
    }
}
