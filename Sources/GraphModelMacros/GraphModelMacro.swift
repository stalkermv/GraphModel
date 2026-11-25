import SwiftSyntax
import SwiftSyntaxBuilder
import SwiftSyntaxMacros

public struct GraphModelMacro: MemberMacro, MemberAttributeMacro, ExtensionMacro {
    public static func expansion(
        of node: AttributeSyntax,
        providingMembersOf declaration: some DeclGroupSyntax,
        conformingTo _: [TypeSyntax],
        in context: some MacroExpansionContext
    ) throws -> [DeclSyntax] {
        let model = GraphModelDeclaration(declaration, attribute: node)
        guard model.diagnostics.isEmpty else {
            model.diagnostics.forEach { context.diagnose($0.diagnostic) }
            return []
        }
        return GraphModelMembers(model).declarations
    }

    public static func expansion(
        of node: AttributeSyntax,
        attachedTo declaration: some DeclGroupSyntax,
        providingAttributesFor member: some DeclSyntaxProtocol,
        in _: some MacroExpansionContext
    ) throws -> [AttributeSyntax] {
        guard let variable = member.as(VariableDeclSyntax.self),
              variable.isStoredInstanceProperty,
              let name = variable.name
        else { return [] }

        if variable.attribute(named: "Transient") != nil {
            guard variable.attribute(named: "ObservationIgnored") == nil,
                  variable.bindingSpecifier.tokenKind == .keyword(.var)
            else { return [] }
            return ["@ObservationTracked"]
        }
        let model = GraphModelDeclaration(declaration, attribute: node)
        guard model.diagnostics.isEmpty, let field = model.field(named: name) else { return [] }
        return ["@_GraphField(\(raw: field.index))"]
    }

    public static func expansion(
        of node: AttributeSyntax,
        attachedTo declaration: some DeclGroupSyntax,
        providingExtensionsOf type: some TypeSyntaxProtocol,
        conformingTo _: [TypeSyntax],
        in _: some MacroExpansionContext
    ) throws -> [ExtensionDeclSyntax] {
        guard GraphModelDeclaration(declaration, attribute: node).diagnostics.isEmpty else { return [] }
        return try [ExtensionDeclSyntax("extension \(type.trimmed): GraphModelProtocol {}")]
    }
}
