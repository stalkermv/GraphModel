import Foundation
import GraphModel
import Testing

@Suite("Observation")
struct ObservationTests {
    @Test("An attribute write signals only that attribute")
    func attribute() throws {
        let context = try GraphContext.make()
        let team = try context.insert(Team(name: "Core"))
        let name = ChangeCounter { _ = team.name }
        let slug = ChangeCounter { _ = team.slug }
        let members = ChangeCounter { _ = team.members }
        team.name = "Renamed"
        team.name = "Renamed"
        #expect(name.count == 1)
        #expect(slug.count == 0)
        #expect(members.count == 0)
        team.name = "Again"
        #expect(name.count == 2)
    }

    @Test("A child attribute change does not signal the parent relationship")
    func childAttribute() throws {
        let context = try GraphContext.make()
        let team = try context.insert(Team(name: "Core"))
        let ada = Member(name: "Ada")
        team.members = [ada]
        let members = ChangeCounter { _ = team.members }
        let adaName = ChangeCounter { _ = ada.name }
        ada.name = "Ada L."
        #expect(members.count == 0)
        #expect(adaName.count == 1)
    }

    @Test("Appending several children signals each touched field once")
    func batchedAppend() throws {
        let context = try GraphContext.make()
        let team = try context.insert(Team(name: "Core"))
        let bystander = try context.insert(Member(name: "Zed"))
        let children = (0 ..< 3).map { Member(name: "m\($0)") }
        try context.insert(children[0])
        let members = ChangeCounter { _ = team.members }
        let firstTeam = ChangeCounter { _ = children[0].team }
        let bystanderTeam = ChangeCounter { _ = bystander.team }
        let lead = ChangeCounter { _ = team.lead }
        try team.$members.append(contentsOf: children)
        #expect(members.count == 1)
        #expect(firstTeam.count == 1)
        #expect(bystanderTeam.count == 0)
        #expect(lead.count == 0)
    }

    @Test("Moving a child signals both parents and the child once")
    func move() throws {
        let context = try GraphContext.make()
        let red = try context.insert(Team(name: "Red"))
        let blue = try context.insert(Team(name: "Blue"))
        let ada = Member(name: "Ada")
        red.members = [ada]
        let redMembers = ChangeCounter { _ = red.members }
        let blueMembers = ChangeCounter { _ = blue.members }
        let adaTeam = ChangeCounter { _ = ada.team }
        ada.team = blue
        #expect(redMembers.count == 1)
        #expect(blueMembers.count == 1)
        #expect(adaTeam.count == 1)
    }

    @Test("Resolving a placeholder signals the relationships that point at it")
    func placeholder() throws {
        let context = try GraphContext.make()
        let team = try context.insert(Team(name: "Core"))
        let id = UUID()
        try team.$members.append(ids: [id])
        let members = ChangeCounter { _ = team.members }
        try context.insert(Member(id: id, name: "Ada"))
        #expect(members.count == 1)
    }

    @Test("A fetch is signalled by membership and by the properties it reads")
    func fetch() throws {
        let context = try GraphContext.make()
        let ada = try context.insert(Member(name: "Ada"))
        let all = ChangeCounter { _ = context.fetch(Member.self) }
        let named = ChangeCounter { _ = context.fetch(GraphFetchDescriptor<Member>(predicate: { $0.name.hasPrefix("A") })) }
        ada.name = "Adele"
        #expect(all.count == 0)
        #expect(named.count == 1)
        try context.insert(Team(name: "Core"))
        #expect(all.count == 0)
        try context.insert(Member(name: "Bob"))
        #expect(all.count == 1)
        try context.delete(ada)
        #expect(all.count == 2)
    }

    @Test("Rollback signals restored values")
    func rollback() throws {
        let context = try GraphContext.make()
        let team = try context.insert(Team(name: "Core"))
        try context.save()
        team.name = "Renamed"
        team.members = [Member(name: "Ada")]
        let name = ChangeCounter { _ = team.name }
        let members = ChangeCounter { _ = team.members }
        context.rollback()
        #expect(name.count == 1)
        #expect(members.count == 1)
        #expect(team.name == "Core")
    }

    @Test("Transient properties stay observable")
    func transient() throws {
        let team = Team(name: "Core")
        let expanded = ChangeCounter { _ = team.isExpanded }
        team.isExpanded = true
        #expect(expanded.count == 1)
    }
}
