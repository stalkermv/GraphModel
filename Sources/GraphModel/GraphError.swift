/// Errors thrown while registering, changing, or saving a graph.
public enum GraphError: Error, Equatable, Sendable, CustomStringConvertible {
    /// A model declaration or relationship configuration is invalid.
    case invalidModelDeclaration(String)
    /// A model type is used but not registered in the container.
    case modelNotRegistered(modelName: String)
    /// A model with the same identity is already in the context and the
    /// insert policy is ``GraphInsertPolicy/error``.
    case duplicateIdentity(modelName: String, id: String)
    /// A model belongs to another context.
    case contextMismatch(modelName: String, id: String)
    /// The operation needs the model to be inserted into a context first.
    case modelNotAttached(modelName: String, id: String)
    /// A required to-one relationship has no resolved target.
    case requiredRelationMissing(modelName: String, relation: String)
    /// A change would exceed a relationship's `maximumModelCount`.
    case relationLimitExceeded(modelName: String, relation: String, maximum: Int)
    /// A delete rule or a required incoming relationship blocks a deletion.
    case deleteDenied(modelName: String, id: String, relation: String)
    /// Another model of the same type already holds the unique value.
    case uniqueConstraintViolation(modelName: String, field: String, value: String)
    /// ``GraphContext/save()`` was called inside ``GraphContext/transaction(_:)``.
    case saveInsideTransaction
    /// ``GraphContext/save()`` found structural issues.
    case validationFailed([GraphValidationIssue])

    public var description: String {
        switch self {
        case let .invalidModelDeclaration(message):
            "Invalid model declaration: \(message)"
        case let .modelNotRegistered(modelName):
            "\(modelName) is not registered in the container"
        case let .duplicateIdentity(modelName, id):
            "\(modelName)(\(id)) is already in the context"
        case let .contextMismatch(modelName, id):
            "\(modelName)(\(id)) belongs to another context"
        case let .modelNotAttached(modelName, id):
            "\(modelName)(\(id)) is not inserted into a context"
        case let .requiredRelationMissing(modelName, relation):
            "\(modelName).\(relation) has no resolved target"
        case let .relationLimitExceeded(modelName, relation, maximum):
            "\(modelName).\(relation) cannot hold more than \(maximum) targets"
        case let .deleteDenied(modelName, id, relation):
            "Deleting \(modelName)(\(id)) is denied by \(relation)"
        case let .uniqueConstraintViolation(modelName, field, value):
            "\(modelName).\(field) already holds \(value)"
        case .saveInsideTransaction:
            "save() cannot be called inside a transaction"
        case let .validationFailed(issues):
            "Validation failed: " + issues.map(\.description).joined(separator: "; ")
        }
    }
}

/// One structural problem reported by ``GraphContext/validate()``.
public struct GraphValidationIssue: Hashable, Sendable, CustomStringConvertible {
    public enum Kind: Sendable, Hashable {
        /// A required relationship has no target or fewer than its minimum.
        case missingRequiredRelation
        /// A relationship points at an identity with no model in the context.
        case danglingReference
        /// A relationship holds more targets than its maximum.
        case relationLimitExceeded
        /// Two models share a unique value.
        case uniqueConstraintViolation
    }

    public let kind: Kind
    public let modelName: String
    public let modelID: String
    /// The relationship or attribute the issue is about.
    public let field: String

    public var description: String {
        "\(kind) at \(modelName)(\(modelID)).\(field)"
    }
}

/// The result of ``GraphContext/validate()``.
public struct GraphValidationReport: Sendable, CustomStringConvertible {
    public let issues: [GraphValidationIssue]

    public var isValid: Bool {
        issues.isEmpty
    }

    public var description: String {
        isValid ? "valid" : issues.map(\.description).joined(separator: "\n")
    }
}
