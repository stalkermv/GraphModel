import SwiftSyntax

/// The managed fields of a `@GraphModel` class and the problems found in it.
struct GraphModelDeclaration {
    let typeName: String
    private(set) var fields: [GraphFieldDeclaration] = []
    private(set) var diagnostics: [GraphMacroDiagnostic] = []

    init(_ declaration: some DeclGroupSyntax, attribute: AttributeSyntax) {
        guard let classDeclaration = declaration.as(ClassDeclSyntax.self) else {
            typeName = ""
            diagnostics.append(GraphMacroDiagnostic("@GraphModel can only be applied to a final class", at: attribute))
            return
        }
        typeName = classDeclaration.name.text
        if !classDeclaration.modifiers.contains(where: { $0.name.tokenKind == .keyword(.final) }) {
            diagnostics.append(GraphMacroDiagnostic("@GraphModel requires a final class", at: classDeclaration.name))
        }
        if classDeclaration.genericParameterClause != nil {
            diagnostics.append(GraphMacroDiagnostic("@GraphModel does not support generic classes", at: classDeclaration.name))
        }

        var hasIdentity = false
        for member in classDeclaration.memberBlock.members {
            guard let variable = member.decl.as(VariableDeclSyntax.self), variable.isStoredInstanceProperty else {
                continue
            }
            if variable.name == "id" {
                hasIdentity = true
                if variable.bindingSpecifier.tokenKind != .keyword(.let) {
                    diagnostics.append(GraphMacroDiagnostic("The identity must be declared as 'let id'", at: variable))
                }
                continue
            }
            if let problem = variable.managedFieldProblem {
                diagnostics.append(GraphMacroDiagnostic(problem, at: variable))
                continue
            }
            guard variable.isManagedField else { continue }
            do {
                try fields.append(GraphFieldDeclaration(variable, index: fields.count))
            } catch let diagnostic as GraphMacroDiagnostic {
                diagnostics.append(diagnostic)
            } catch {
                diagnostics.append(GraphMacroDiagnostic("\(error)", at: variable))
            }
        }
        if !hasIdentity {
            diagnostics.append(GraphMacroDiagnostic("@GraphModel requires an identity: 'let id: <Type>'", at: classDeclaration.name))
        }
    }

    func field(named name: String) -> GraphFieldDeclaration? {
        fields.first { $0.name == name }
    }
}

/// One managed field: its position, name, type, and marker options.
struct GraphFieldDeclaration {
    let index: Int
    let name: String
    let type: String
    let isUnique: Bool
    /// Extra arguments for `GraphField(...)` taken from `@Relationship`.
    let relationshipArguments: [String]

    init(_ variable: VariableDeclSyntax, index: Int) throws {
        guard let binding = variable.bindings.first, let type = binding.typeAnnotation?.type else {
            throw GraphMacroDiagnostic("A managed property needs an explicit type", at: variable)
        }
        self.index = index
        name = variable.name ?? ""
        self.type = type.trimmedDescription
        isUnique = variable.attribute(named: "Attribute")?.hasUniqueOption ?? false
        relationshipArguments = try variable.attribute(named: "Relationship")?.relationshipArguments ?? []
    }

    /// The `GraphField` initializer call for the generated schema.
    var schemaEntry: String {
        var arguments = ["\(literal(name))", "\(type).self"]
        if isUnique { arguments.append("unique: true") }
        arguments.append(contentsOf: relationshipArguments)
        return "GraphField(\(arguments.joined(separator: ", ")))"
    }
}

func literal(_ text: String) -> String {
    "\"\(text)\""
}

extension VariableDeclSyntax {
    var name: String? {
        bindings.first?.pattern.as(IdentifierPatternSyntax.self)?.identifier.text
    }

    var isStoredInstanceProperty: Bool {
        bindings.allSatisfy { $0.accessorBlock == nil }
            && !modifiers.contains { [.keyword(.static), .keyword(.class), .keyword(.lazy)].contains($0.name.tokenKind) }
    }

    var isManagedField: Bool {
        bindingSpecifier.tokenKind == .keyword(.var)
            && attribute(named: "Transient") == nil
            && attribute(named: "ObservationIgnored") == nil
    }

    /// Why a stored property cannot be a managed field, if it cannot.
    var managedFieldProblem: String? {
        let isTransient = attribute(named: "Transient") != nil
        if isTransient { return nil }
        if attribute(named: "ObservationIgnored") != nil, !isGenerated {
            return "Use @Transient to keep a property out of the graph; @ObservationIgnored alone is not supported"
        }
        if bindings.count > 1 {
            return "Declare one managed property per 'var'"
        }
        if bindingSpecifier.tokenKind == .keyword(.let) {
            return "Managed properties must be 'var'; mark constants with @Transient"
        }
        return nil
    }

    /// Storage and bookkeeping that the macros themselves generate.
    var isGenerated: Bool {
        guard let name else { return false }
        return name.hasPrefix("_")
    }

    func attribute(named name: String) -> AttributeSyntax? {
        attributes.lazy
            .compactMap { $0.as(AttributeSyntax.self) }
            .first { $0.attributeName.trimmedDescription.split(separator: ".").last.map(String.init) == name }
    }
}
