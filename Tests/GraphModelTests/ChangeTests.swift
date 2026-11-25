import Foundation
import GraphModel
import Testing

private struct Abort: Error {}

@Suite("Transactions, save, and rollback")
struct ChangeTests {
    @Test("Rollback restores attributes, edges, inserts, and deletes")
    func rollback() throws {
        let context = try GraphContext.make()
        let team = try context.insert(Team(name: "Core"))
        let ada = Member(name: "Ada")
        team.members = [ada]
        try context.save()
        #expect(!context.hasChanges)

        team.name = "Renamed"
        team.name = "Renamed twice"
        let bob = Member(name: "Bob")
        team.members.append(bob)
        try context.delete(ada)
        #expect(context.hasChanges)

        context.rollback()
        #expect(!context.hasChanges)
        #expect(team.name == "Core")
        #expect(team.members.map(\.name) == ["Ada"])
        #expect(ada.team === team)
        #expect(ada.graphContext === context)
        #expect(bob.graphContext == nil)
        #expect(context.fetch(Member.self).map(\.name) == ["Ada"])
    }

    @Test("A failing transaction reverts only its own changes")
    func transaction() throws {
        let context = try GraphContext.make()
        let team = try context.insert(Team(name: "Core"))
        team.name = "Before"
        #expect(throws: Abort.self) {
            try context.transaction {
                team.name = "Inside"
                team.members = [Member(name: "Ada")]
                context.transaction {
                    team.rank = 1
                }
                throw Abort()
            }
        }
        #expect(team.name == "Before")
        #expect(team.rank == nil)
        #expect(team.members.isEmpty)
        #expect(context.fetch(Member.self).isEmpty)
        context.rollback()
        #expect(context.fetch(Team.self).isEmpty)
    }

    @Test("A committed nested transaction still rolls back with its parent")
    func nested() throws {
        let context = try GraphContext.make()
        let team = try context.insert(Team(name: "Core"))
        try context.save()
        #expect(throws: Abort.self) {
            try context.transaction {
                context.transaction { team.name = "Inner" }
                team.name = "Outer"
                throw Abort()
            }
        }
        #expect(team.name == "Core")
    }

    @Test("Save validates the graph")
    func saveValidates() throws {
        let context = try GraphContext.make()
        try context.insert(Crew(id: 1))
        #expect(throws: GraphError.self) { try context.save() }
        #expect(context.hasChanges)
    }

    @Test("Save is rejected inside a transaction")
    func saveInsideTransaction() throws {
        let context = try GraphContext.make()
        #expect(throws: GraphError.saveInsideTransaction) {
            try context.transaction { try context.save() }
        }
    }

    @Test("Validation reports required, limit, dangling, and unique issues")
    func validation() throws {
        let context = try GraphContext.make()
        let crew = try context.insert(Crew(id: 1))
        crew.pilots = [Pilot(id: 1), Pilot(id: 2), Pilot(id: 3)]
        try context.insert(Crew(id: 2))
        let team = try context.insert(Team(name: "A", slug: "same"))
        try team.$members.append(ids: [UUID()])
        let other = try context.insert(Team(name: "B", slug: "other"))
        other.slug = "same"
        let kinds = Set(context.validate().issues.map(\.kind))
        #expect(kinds == [.relationLimitExceeded, .danglingReference, .missingRequiredRelation, .uniqueConstraintViolation])
        other.slug = "other"
        #expect(!context.validate().issues.contains { $0.kind == .uniqueConstraintViolation })
    }

    @Test("Saving releases deleted identities for reuse")
    func reclaim() throws {
        let context = try GraphContext.make()
        let team = try context.insert(Team(name: "Core"))
        let members = try (0 ..< 3).map { try context.insert(Member(name: "m\($0)")) }
        team.members = members
        try context.delete(members[0])
        try context.save()
        #expect(context.model(for: members[0].id, as: Member.self) == nil)

        let again = try context.insert(Member(id: members[0].id, name: "back"))
        let fresh = try context.insert(Member(name: "fresh"))
        #expect(context.model(for: members[0].id, as: Member.self) === again)
        #expect(context.model(for: fresh.id, as: Member.self) === fresh)
        #expect(team.members.map(\.name) == ["m1", "m2"])
        #expect(context.fetch(Member.self).map(\.name) == ["m1", "m2", "back", "fresh"])
        #expect(context.validate().isValid)
    }
}
