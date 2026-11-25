import SwiftSyntax
import SwiftSyntaxBuilder
import SwiftSyntaxMacros

/// Generates the storage, accessors, and `$` projection of one managed field.
///
/// ```swift
/// @_GraphField(0) var name: String
/// // becomes
/// var name: String {
///     @storageRestrictions(initializes: _name) init(initialValue) { _name = initialValue }
///     get { _graphGet(field: 0, keyPath: \.name, storage: _name) }
///     set { _graphSet(field: 0, keyPath: \.name, storage: \._name, newValue) }
/// }
/// @ObservationIgnored private var _name: String
/// var $name: GraphPropertyProjection<Model, String> { ... }
/// ```
public struct GraphFieldMacro: AccessorMacro, PeerMacro {
    public static func expansion(
        of node: AttributeSyntax,
        providingAccessorsOf declaration: some DeclSyntaxProtocol,
        in _: some MacroExpansionContext
    ) throws -> [AccessorDeclSyntax] {
        guard let field = Field(node, declaration) else { return [] }
        return [
            """
            @storageRestrictions(initializes: _\(raw: field.name))
            init(initialValue) {
                _\(raw: field.name) = initialValue
            }
            """,
            """
            get {
                _graphGet(field: \(raw: field.index), keyPath: \\.\(raw: field.name), storage: _\(raw: field.name))
            }
            """,
            """
            set {
                _graphSet(field: \(raw: field.index), keyPath: \\.\(raw: field.name), storage: \\._\(raw: field.name), newValue)
            }
            """,
        ]
    }

    public static func expansion(
        of node: AttributeSyntax,
        providingPeersOf declaration: some DeclSyntaxProtocol,
        in context: some MacroExpansionContext
    ) throws -> [DeclSyntax] {
        guard let field = Field(node, declaration), let owner = context.enclosingTypeName else { return [] }
        let initializer = field.binding.initializer.map { " \($0.trimmedDescription)" } ?? ""
        return [
            "@ObservationIgnored private var _\(raw: field.name): \(raw: field.type)\(raw: initializer)",
            """
            \(raw: field.projectionAccess)var $\(raw: field.name): GraphPropertyProjection<\(raw: owner), \(raw: field.type)> {
                GraphPropertyProjection(_owner: self, field: \(raw: field.index), keyPath: \\.\(raw: field.name))
            }
            """,
        ]
    }
}

private struct Field {
    let index: String
    let name: String
    let type: String
    let binding: PatternBindingSyntax
    let projectionAccess: String

    init?(_ node: AttributeSyntax, _ declaration: some DeclSyntaxProtocol) {
        guard let variable = declaration.as(VariableDeclSyntax.self),
              let binding = variable.bindings.first,
              let name = variable.name,
              let type = binding.typeAnnotation?.type,
              let index = node.labeledArguments.first?.expression.trimmedDescription
        else { return nil }
        self.index = index
        self.name = name
        self.type = type.trimmedDescription
        self.binding = binding
        projectionAccess = variable.projectionAccess
    }
}

private extension VariableDeclSyntax {
    /// The access level of the property's getter, applied to its projection.
    var projectionAccess: String {
        let levels: [Keyword] = [.open, .public, .package, .internal, .fileprivate, .private]
        guard let modifier = modifiers.first(where: { modifier in
            levels.contains { modifier.name.tokenKind == .keyword($0) } && modifier.detail == nil
        }) else { return "" }
        let name = modifier.name.text
        return name == "open" ? "public " : "\(name) "
    }
}

private extension MacroExpansionContext {
    var enclosingTypeName: String? {
        lexicalContext.lazy.compactMap { $0.as(ClassDeclSyntax.self)?.name.text }.first
    }
}
