import Foundation
import GraphModel
import Testing

@Suite("Insert")
struct InsertTests {
    @Test("Inserts the whole detached graph and empties detached storage")
    func recursive() throws {
        let context = try GraphContext.make()
        let team = Team(name: "Core")
        let ada = Member(name: "Ada")
        team.members = [ada]
        team.lead = ada
        try context.insert(team)
        #expect(ada.graphContext === context)
        #expect(team.lead === ada)
        #expect(ada.team === team)
        #expect(context.fetch(Member.self).map(\.name) == ["Ada"])
        #expect(context.hasChanges)
    }

    @Test("Assigning an inserted model to a detached one inserts the detached one")
    func insertThroughAssignment() throws {
        let context = try GraphContext.make()
        let team = try context.insert(Team(name: "Core"))
        let bob = Member(name: "Bob")
        bob.team = team
        #expect(bob.graphContext === context)
        #expect(team.members.map(\.name) == ["Bob"])
    }

    @Test("A duplicate identity follows the insert policy", arguments: [
        GraphInsertPolicy.merge, .replace, .keepExisting,
    ])
    func policies(policy: GraphInsertPolicy) throws {
        let context = try GraphContext.make()
        let id = UUID()
        let original = Team(id: id, name: "Old")
        original.members = [Member(name: "Ada")]
        try context.insert(original)

        let update = Team(id: id, name: "New")
        let canonical = try context.insert(update, policy: policy)

        #expect(canonical === original)
        #expect(update.graphContext == nil)
        switch policy {
        case .merge:
            #expect(original.name == "New")
            #expect(original.members.count == 1)
        case .replace:
            #expect(original.name == "New")
            #expect(original.members.isEmpty)
        case .keepExisting:
            #expect(original.name == "Old")
            #expect(original.members.count == 1)
        case .error:
            Issue.record("not an argument")
        }
    }

    @Test("A merge keeps edges the new instance leaves empty")
    func mergeKeepsEdgesOnEmptyValues() throws {
        let context = try GraphContext.make()
        let id = UUID()
        let ada = Member(name: "Ada")
        let original = Team(id: id, name: "Old")
        original.members = [ada]
        original.lead = ada
        try context.insert(original)

        let update = Team(id: id, name: "New")
        update.members = []
        update.lead = nil
        try context.insert(update, policy: .merge)

        #expect(original.name == "New")
        #expect(original.members.map(\.name) == ["Ada"])
        #expect(original.lead === ada)
    }

    @Test("Replacing a placeholder clears the edges the new instance leaves empty")
    func replaceClearsPlaceholderEdges() throws {
        let context = try GraphContext.make()
        let id = UUID()
        let ada = try context.insert(Member(name: "Ada"))
        try ada.$team.replace(withID: id)

        let update = Team(id: id, name: "New")
        update.members = []
        let team = try context.insert(update, policy: .replace)

        #expect(team === update)
        #expect(team.members.isEmpty)
    }

    @Test("Merging into a placeholder keeps the edges the new instance leaves empty")
    func mergeKeepsPlaceholderEdges() throws {
        let context = try GraphContext.make()
        let id = UUID()
        let ada = try context.insert(Member(name: "Ada"))
        try ada.$team.replace(withID: id)

        let update = Team(id: id, name: "New")
        update.members = []
        let team = try context.insert(update, policy: .merge)

        #expect(team === update)
        #expect(team.members.map(\.name) == ["Ada"])
    }

    @Test("The error policy rejects a duplicate identity")
    func errorPolicy() throws {
        let context = try GraphContext.make()
        let id = UUID()
        try context.insert(Team(id: id, name: "A"))
        #expect(throws: GraphError.self) {
            try context.insert(Team(id: id, name: "B", slug: "b"), policy: .error)
        }
    }

    @Test("Inserting a referenced identity resolves the placeholder")
    func placeholderResolution() throws {
        let context = try GraphContext.make()
        let team = try context.insert(Team(name: "Core"))
        let id = UUID()
        try team.$members.append(ids: [id])
        #expect(team.members.isEmpty)
        #expect(team.$members.count == 1)
        #expect(team.$members.items.first?.isResolved == false)

        let member = try context.insert(Member(id: id, name: "Ada"))
        #expect(team.members.first === member)
        #expect(member.team === team)
        #expect(context.model(for: id, as: Member.self) === member)
    }

    @Test("A unique conflict rejects the whole insert")
    func uniqueConflict() throws {
        let context = try GraphContext.make()
        try context.insert(Team(name: "Core", slug: "core"))
        let duplicate = Team(name: "Other", slug: "core")
        duplicate.members = [Member(name: "Ada")]
        #expect(throws: GraphError.uniqueConstraintViolation(modelName: "Team", field: "slug", value: "core")) {
            try context.insert(duplicate)
        }
        #expect(context.fetch(Team.self).count == 1)
        #expect(context.fetch(Member.self).isEmpty)
        #expect(duplicate.graphContext == nil)
        #expect(duplicate.members.map(\.name) == ["Ada"])
    }

    @Test("A model from another context is rejected")
    func contextMismatch() throws {
        let container = try GraphContainer(for: Team.self, Member.self)
        let first = GraphContext(container)
        let second = GraphContext(container)
        let team = try first.insert(Team(name: "Core"))
        #expect(throws: GraphError.self) { try second.insert(team) }
        let member = try second.insert(Member(name: "Ada"))
        #expect(throws: GraphError.self) { try team.$members.append(member) }
    }

    @Test("A model type outside the container is rejected")
    func unregistered() throws {
        let context = try GraphContext(GraphContainer(for: Course.self, Student.self))
        #expect(throws: GraphError.modelNotRegistered(modelName: "Person")) {
            try context.insert(Person(id: 1, name: "Ada"))
        }
    }

    @Test("Transient properties stay out of merges")
    func transient() throws {
        let context = try GraphContext.make()
        let id = UUID()
        let team = try context.insert(Team(id: id, name: "Core"))
        team.isExpanded = true
        let update = Team(id: id, name: "Core 2")
        try context.insert(update)
        #expect(team.isExpanded)
        #expect(team.name == "Core 2")
    }
}
