import SwiftCompilerPlugin
import SwiftSyntaxMacros

@main
struct GraphModelPlugin: CompilerPlugin {
    let providingMacros: [any Macro.Type] = [
        GraphModelMacro.self,
        GraphFieldMacro.self,
        AttributeMacro.self,
        RelationshipMacro.self,
        TransientMacro.self,
    ]
}
