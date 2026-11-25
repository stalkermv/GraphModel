import SwiftSyntax

extension AttributeSyntax {
    var labeledArguments: LabeledExprListSyntax {
        arguments?.as(LabeledExprListSyntax.self) ?? []
    }

    /// Whether `@Attribute` lists `.unique`.
    var hasUniqueOption: Bool {
        labeledArguments.contains { argument in
            argument.label == nil && argument.expression.trimmedDescription.hasSuffix("unique")
        }
    }

    /// `@Relationship` arguments rewritten for `GraphField(...)`.
    var relationshipArguments: [String] {
        get throws {
            try labeledArguments.compactMap { argument -> String? in
                guard let label = argument.label?.text else { return nil }
                switch label {
                case "deleteRule", "minimumModelCount", "maximumModelCount":
                    return "\(label): \(argument.expression.trimmedDescription)"
                case "inverse":
                    return try "inverse: \(inverseSource(argument.expression))"
                default:
                    throw GraphMacroDiagnostic("Unknown @Relationship argument '\(label)'", at: argument)
                }
            }
        }
    }

    private func inverseSource(_ expression: ExprSyntax) throws -> String {
        guard let keyPath = expression.as(KeyPathExprSyntax.self),
              keyPath.components.count == 1,
              let property = keyPath.components.first?.component.as(KeyPathPropertyComponentSyntax.self)
        else {
            throw GraphMacroDiagnostic("The inverse must be a key path to a property, such as \\Team.members", at: expression)
        }
        guard let root = keyPath.root else {
            throw GraphMacroDiagnostic("The inverse key path must name its type, such as \\Team.members", at: expression)
        }
        return "GraphInverse(\(root.trimmedDescription).self, \(literal(property.declName.baseName.text)))"
    }
}
