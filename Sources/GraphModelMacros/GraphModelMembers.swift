import SwiftSyntax

/// The members `@GraphModel` adds to a model class.
struct GraphModelMembers {
    private let model: GraphModelDeclaration

    init(_ model: GraphModelDeclaration) {
        self.model = model
    }

    var declarations: [DeclSyntax] {
        let source = [
            state,
            observation,
            schema,
            fieldSignals,
            snapshot,
            adoptAttributes,
            relationStorage,
            uniqueValue,
            identity,
        ].joined(separator: "\n\n")
        let container = DeclSyntax(stringLiteral: "final class GraphModelMembers {\n\(source)\n}")
        return container.as(ClassDeclSyntax.self)?.memberBlock.members.map(\.decl) ?? []
    }

    private var fields: [GraphFieldDeclaration] {
        model.fields
    }

    private func perField(_ line: (GraphFieldDeclaration) -> String) -> String {
        fields.map(line).joined(separator: "\n")
    }

    /// A snapshot closure; a model without fields captures nothing.
    private func snapshotClosure(_ body: String) -> String {
        fields.isEmpty ? "GraphAttributeSnapshot {}" : "GraphAttributeSnapshot { [self] in\n\(body)\n}"
    }

    private var state: String {
        """
        @ObservationIgnored public let _graphState = GraphModelState()
        """
    }

    private var observation: String {
        """
        @ObservationIgnored private let _$observationRegistrar = Observation.ObservationRegistrar()

        public var _graphRegistrar: Observation.ObservationRegistrar {
            _$observationRegistrar
        }

        internal nonisolated func access<_GraphValue>(keyPath: KeyPath<\(model.typeName), _GraphValue>) {
            _$observationRegistrar.access(self, keyPath: keyPath)
        }

        internal nonisolated func withMutation<_GraphValue, _GraphResult>(
            keyPath: KeyPath<\(model.typeName), _GraphValue>,
            _ mutation: () throws -> _GraphResult
        ) rethrows -> _GraphResult {
            try _$observationRegistrar.withMutation(of: self, keyPath: keyPath, mutation)
        }

        private nonisolated func shouldNotifyObservers<_GraphValue>(_ lhs: _GraphValue, _ rhs: _GraphValue) -> Bool {
            true
        }

        private nonisolated func shouldNotifyObservers<_GraphValue: Equatable>(_ lhs: _GraphValue, _ rhs: _GraphValue) -> Bool {
            lhs != rhs
        }

        private nonisolated func shouldNotifyObservers<_GraphValue: AnyObject>(_ lhs: _GraphValue, _ rhs: _GraphValue) -> Bool {
            lhs !== rhs
        }

        private nonisolated func shouldNotifyObservers<_GraphValue: Equatable & AnyObject>(_ lhs: _GraphValue, _ rhs: _GraphValue) -> Bool {
            lhs != rhs
        }
        """
    }

    private var schema: String {
        let entries = fields.map(\.schemaEntry).joined(separator: ",\n")
        return """
        public static let graphSchema = GraphModelSchema(modelName: \(literal(model.typeName)), fields: [
        \(entries)
        ])
        """
    }

    private var fieldSignals: String {
        let willSet = perField { "case \($0.index): _$observationRegistrar.willSet(self, keyPath: \\.\($0.name))" }
        let didSet = perField { "case \($0.index): _$observationRegistrar.didSet(self, keyPath: \\.\($0.name))" }
        return """
        public func _graphWillSet(field: Int) {
            switch field {
            \(willSet)
            default: break
            }
        }

        public func _graphDidSet(field: Int) {
            switch field {
            \(didSet)
            default: break
            }
        }
        """
    }

    private var snapshot: String {
        let captures = perField { "let value\($0.index) = _\($0.name)" }
        let restores = perField {
            "self._graphAssignAttribute(field: \($0.index), keyPath: \\.\($0.name), storage: \\._\($0.name), value\($0.index))"
        }
        return """
        public func _graphSnapshot() -> GraphAttributeSnapshot {
            \(captures)
            return \(snapshotClosure(restores))
        }
        """
    }

    private var adoptAttributes: String {
        let assignments = perField {
            "_graphAssignAttribute(field: \($0.index), keyPath: \\.\($0.name), storage: \\._\($0.name), other._\($0.name))"
        }
        return """
        public func _graphAdoptAttributes(of other: \(model.typeName)) {
            \(assignments)
        }
        """
    }

    private var relationStorage: String {
        let visits = perField { "if let targets = _graphRelationTargets(_\($0.name)) { visit(\($0.index), targets) }" }
        let saves = perField { "let saved\($0.index) = _graphSavedStorage(_\($0.name))" }
        let resets = perField { "_\($0.name) = _graphClearedStorage(_\($0.name))" }
        let restores = perField { "if let saved\($0.index) { self._\($0.name) = saved\($0.index) }" }
        return """
        public func _graphVisitRelationStorage(_ visit: (_ field: Int, _ targets: [any GraphModelProtocol]) -> Void) {
            \(visits)
        }

        public func _graphResetRelationStorage() -> GraphAttributeSnapshot {
            \(saves)
            \(resets)
            return \(snapshotClosure(restores))
        }
        """
    }

    private var uniqueValue: String {
        let cases = fields.filter(\.isUnique).map { "case \($0.index): _graphUniqueKey(_\($0.name))" }
        return """
        public func _graphUniqueValue(field: Int) -> AnyHashable? {
            switch field {
            \(cases.joined(separator: "\n"))
            default: nil
            }
        }
        """
    }

    private var identity: String {
        """
        public static func == (lhs: \(model.typeName), rhs: \(model.typeName)) -> Bool {
            lhs.id == rhs.id
        }

        public func hash(into hasher: inout Hasher) {
            hasher.combine(id)
        }
        """
    }
}
