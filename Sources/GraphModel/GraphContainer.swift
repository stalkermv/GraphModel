/// The registered model types of a graph and their resolved relationships.
///
/// A container is immutable after creation and can be shared across
/// concurrency domains. Each ``GraphContext`` created from it holds its own
/// independent graph.
public final class GraphContainer: Sendable {
    /// The registered model types in registration order.
    public let modelTypes: [any GraphModelProtocol.Type]
    let entities: ContiguousArray<GraphEntity>
    private let entityIndex: [ObjectIdentifier: Int]
    private let mainContextStorage = MainContextStorage()

    /// Registers model types and validates their relationships.
    ///
    /// Every type that appears as a relationship target must be registered.
    /// - Throws: ``GraphError`` when a declaration or inverse is invalid.
    public init(for modelTypes: [any GraphModelProtocol.Type]) throws(GraphError) {
        guard !modelTypes.isEmpty else {
            throw .invalidModelDeclaration("a container needs at least one model type")
        }
        var entityIndex: [ObjectIdentifier: Int] = [:]
        for (index, type) in modelTypes.enumerated() {
            guard entityIndex.updateValue(index, forKey: ObjectIdentifier(type)) == nil else {
                throw .invalidModelDeclaration("\(type) is registered twice")
            }
        }
        var drafts: [GraphEntityDraft] = []
        for (index, type) in modelTypes.enumerated() {
            try drafts.append(GraphEntityDraft(index: index, type: type, entityIndex: entityIndex))
        }
        try Self.pairInverses(in: &drafts, entityIndex: entityIndex)

        self.modelTypes = modelTypes
        entities = ContiguousArray(drafts.map { GraphEntity($0, relations: $0.relations) })
        self.entityIndex = entityIndex
    }

    /// Registers model types and validates their relationships.
    public convenience init(for modelTypes: any GraphModelProtocol.Type...) throws(GraphError) {
        try self.init(for: modelTypes)
    }

    /// The context bound to the main actor, created on first use.
    @MainActor
    public var mainContext: GraphContext {
        if let context = mainContextStorage.context {
            return context
        }
        let context = GraphContext(self)
        mainContextStorage.context = context
        return context
    }

    /// The schema of every registered model type.
    public var schemas: [GraphModelSchema] {
        entities.map(\.schema)
    }

    func entityIndex(of type: any GraphModelProtocol.Type) -> Int? {
        entityIndex[ObjectIdentifier(type)]
    }
}

@MainActor
private final class MainContextStorage {
    var context: GraphContext?

    nonisolated init() {}
}

private extension GraphContainer {
    static func pairInverses(
        in entities: inout [GraphEntityDraft],
        entityIndex: [ObjectIdentifier: Int]
    ) throws(GraphError) {
        for owner in entities.indices {
            for relation in entities[owner].relations {
                let field = entities[owner].schema.fields[relation.field]
                guard let inverse = field.relationship?.inverse else { continue }
                let endpoint = "\(entities[owner].name).\(relation.name)"
                guard entityIndex[ObjectIdentifier(inverse.modelType)] == relation.target,
                      let partner = entities[relation.target].relation(named: inverse.name),
                      partner.target == owner
                else {
                    throw .invalidModelDeclaration(
                        "the inverse of \(endpoint) must be a relationship of \(entities[relation.target].name) "
                            + "that points back to \(entities[owner].name)"
                    )
                }
                try link(owner: owner, relation: relation.index, partner: partner.index, in: &entities)
            }
        }
    }

    static func link(owner: Int, relation: Int, partner: Int, in entities: inout [GraphEntityDraft]) throws(GraphError) {
        let target = entities[owner].relations[relation].target
        let current = entities[owner].relations[relation].inverse
        let partnerCurrent = entities[target].relations[partner].inverse
        guard current ?? partner == partner, partnerCurrent ?? relation == relation else {
            let name = "\(entities[owner].name).\(entities[owner].relations[relation].name)"
            throw .invalidModelDeclaration("\(name) has more than one inverse")
        }
        entities[owner].relations[relation].inverse = partner
        entities[target].relations[partner].inverse = relation
    }
}
