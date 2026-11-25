/// Collects the Observation signals of one graph operation.
///
/// An operation such as an append can touch the same relationship of the
/// same model many times. The batch sends `willSet` the first time a field is
/// touched and one `didSet` per field when the outermost operation ends, so
/// observers see one change per field.
final class GraphChangeBatch {
    private struct FieldKey: Hashable {
        let node: GraphNodeID
        let field: Int
    }

    private var depth = 0
    private var touchedFields: [(model: any GraphModelProtocol, field: Int)] = []
    private var seenFields: Set<FieldKey> = []
    private var touchedEntities: [Int] = []

    func begin() {
        depth += 1
    }

    /// Ends one nesting level and returns the pending signals when the
    /// outermost level ends.
    func end() -> GraphPendingSignals? {
        depth -= 1
        guard depth == 0, !touchedFields.isEmpty || !touchedEntities.isEmpty else { return nil }
        defer {
            touchedFields.removeAll(keepingCapacity: true)
            seenFields.removeAll(keepingCapacity: true)
            touchedEntities.removeAll(keepingCapacity: true)
        }
        return GraphPendingSignals(fields: touchedFields, entities: touchedEntities)
    }

    func willChange(_ node: GraphNodeID, relation: Int, in context: GraphContext) {
        guard let model = context.models[node.rawValue] else { return }
        let field = context.entity(of: node).relations[relation].field
        guard seenFields.insert(FieldKey(node: node, field: field)).inserted else { return }
        model._graphWillSet(field: field)
        touchedFields.append((model, field))
    }

    func willChangeMembership(of entity: Int, in context: GraphContext) {
        guard !touchedEntities.contains(entity) else { return }
        context.membershipObservers[entity].willChange()
        touchedEntities.append(entity)
    }
}

struct GraphPendingSignals {
    let fields: [(model: any GraphModelProtocol, field: Int)]
    let entities: [Int]

    func send(in context: GraphContext) {
        for (model, field) in fields {
            model._graphDidSet(field: field)
        }
        for entity in entities {
            context.membershipObservers[entity].didChange()
        }
    }
}

extension GraphContext {
    /// Runs a graph operation inside one Observation batch.
    func withChangeBatch<Result>(_ body: () throws -> Result) rethrows -> Result {
        batch.begin()
        defer { batch.end()?.send(in: self) }
        return try body()
    }
}

/// Observable stand-in for "the set of models of one type", read by fetches.
final class GraphMembershipObserver: Observable {
    private let registrar = ObservationRegistrar()
    private var revision = 0

    func access() {
        registrar.access(self, keyPath: \.revision)
    }

    func willChange() {
        registrar.willSet(self, keyPath: \.revision)
    }

    func didChange() {
        revision &+= 1
        registrar.didSet(self, keyPath: \.revision)
    }
}
