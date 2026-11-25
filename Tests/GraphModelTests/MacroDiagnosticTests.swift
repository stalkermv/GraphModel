import GraphModelMacros
import SwiftSyntaxMacroExpansion
import SwiftSyntaxMacros
import SwiftSyntaxMacrosGenericTestSupport
import Testing

private let macros: [String: MacroSpec] = [
    "GraphModel": MacroSpec(type: GraphModelMacro.self),
    "_GraphField": MacroSpec(type: GraphFieldMacro.self),
]

private func expect(_ source: String, expands expanded: String, diagnostics: [DiagnosticSpec] = []) {
    assertMacroExpansion(
        source,
        expandedSource: expanded,
        diagnostics: diagnostics,
        macroSpecs: macros,
        failureHandler: { Issue.record(Comment(rawValue: $0.message)) }
    )
}

private struct DiagnosticCase: CustomTestStringConvertible, Sendable {
    let name: String
    let source: String
    let expanded: String
    let message: String
    let line: Int
    let column: Int

    var testDescription: String {
        name
    }
}

private let cases: [DiagnosticCase] = [
    DiagnosticCase(
        name: "not final",
        source: "@GraphModel\nclass Item {\n    let id: Int\n}",
        expanded: "class Item {\n    let id: Int\n}",
        message: "@GraphModel requires a final class",
        line: 2,
        column: 7
    ),
    DiagnosticCase(
        name: "struct",
        source: "@GraphModel\nstruct Item {\n    let id: Int\n}",
        expanded: "struct Item {\n    let id: Int\n}",
        message: "@GraphModel can only be applied to a final class",
        line: 1,
        column: 1
    ),
    DiagnosticCase(
        name: "missing identity",
        source: "@GraphModel\nfinal class Item {\n}",
        expanded: "final class Item {\n}",
        message: "@GraphModel requires an identity: 'let id: <Type>'",
        line: 2,
        column: 13
    ),
    DiagnosticCase(
        name: "mutable identity",
        source: "@GraphModel\nfinal class Item {\n    var id: Int\n}",
        expanded: "final class Item {\n    var id: Int\n}",
        message: "The identity must be declared as 'let id'",
        line: 3,
        column: 5
    ),
    DiagnosticCase(
        name: "constant field",
        source: "@GraphModel\nfinal class Item {\n    let id: Int\n    let name: String\n}",
        expanded: "final class Item {\n    let id: Int\n    let name: String\n}",
        message: "Managed properties must be 'var'; mark constants with @Transient",
        line: 4,
        column: 5
    ),
    DiagnosticCase(
        name: "untyped field",
        source: "@GraphModel\nfinal class Item {\n    let id: Int\n    var name = \"\"\n}",
        expanded: "final class Item {\n    let id: Int\n    var name = \"\"\n}",
        message: "A managed property needs an explicit type",
        line: 4,
        column: 5
    ),
    DiagnosticCase(
        name: "observation ignored",
        source: "@GraphModel\nfinal class Item {\n    let id: Int\n    @ObservationIgnored var name: String = \"\"\n}",
        expanded: "final class Item {\n    let id: Int\n    @ObservationIgnored var name: String = \"\"\n}",
        message: "Use @Transient to keep a property out of the graph; @ObservationIgnored alone is not supported",
        line: 4,
        column: 5
    ),
    DiagnosticCase(
        name: "unrooted inverse",
        source: "@GraphModel\nfinal class Item {\n    let id: Int\n    @Relationship(inverse: \\.owner) var parts: [Part] = []\n}",
        expanded: "final class Item {\n    let id: Int\n    @Relationship(inverse: \\.owner) var parts: [Part] = []\n}",
        message: "The inverse key path must name its type, such as \\Team.members",
        line: 4,
        column: 28
    ),
]

@Suite("Macro diagnostics")
struct MacroDiagnosticTests {
    @Test("Rejects unsupported declarations", arguments: cases)
    private func diagnostic(_ testCase: DiagnosticCase) {
        expect(
            testCase.source,
            expands: testCase.expanded,
            diagnostics: [DiagnosticSpec(message: testCase.message, line: testCase.line, column: testCase.column)]
        )
    }

    @Test("Expands a field into storage, accessors, and a projection")
    func field() {
        expect(
            """
            final class Item {
                @_GraphField(0) public var name: String = ""
            }
            """,
            expands: """
            final class Item {
                public var name: String {
                    @storageRestrictions(initializes: _name)
                    init(initialValue) {
                        _name = initialValue
                    }
                    get {
                        _graphGet(field: 0, keyPath: \\.name, storage: _name)
                    }
                    set {
                        _graphSet(field: 0, keyPath: \\.name, storage: \\._name, newValue)
                    }
                }

                @ObservationIgnored private var _name: String = ""

                public var $name: GraphPropertyProjection<Item, String> {
                    GraphPropertyProjection(_owner: self, field: 0, keyPath: \\.name)
                }
            }
            """
        )
    }
}
