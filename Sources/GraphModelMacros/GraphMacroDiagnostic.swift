import SwiftDiagnostics
import SwiftSyntax

/// An error reported at a specific node of the model declaration.
struct GraphMacroDiagnostic: Error, DiagnosticMessage {
    let node: Syntax
    let message: String

    init(_ message: String, at node: some SyntaxProtocol) {
        self.node = Syntax(node)
        self.message = message
    }

    var severity: DiagnosticSeverity {
        .error
    }

    var diagnosticID: MessageID {
        MessageID(domain: "GraphModelMacros", id: "GraphModel")
    }

    var diagnostic: Diagnostic {
        Diagnostic(node: node, message: self)
    }
}
