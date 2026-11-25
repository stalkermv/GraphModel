import Foundation
import GraphModel
import Testing

@GraphModel
final class MisplacedMarker {
    let id: Int
    @Relationship(deleteRule: .cascade) var title: String = ""

    init(id: Int) {
        self.id = id
    }
}

@GraphModel
final class WrongInverseOwner {
    let id: Int
    @Relationship(inverse: \Member.team) var others: [WrongInverseTarget] = []

    init(id: Int) {
        self.id = id
    }
}

@GraphModel
final class WrongInverseTarget {
    let id: Int

    init(id: Int) {
        self.id = id
    }
}

@GraphModel
final class InvalidLimit {
    let id: Int
    @Relationship(minimumModelCount: 3, maximumModelCount: 2) var items: [WrongInverseTarget] = []

    init(id: Int) {
        self.id = id
    }
}

@Suite("Container registration")
struct ContainerTests {
    @Test("Registers models and exposes their schema")
    func schema() throws {
        let container = try GraphContainer(for: Team.self, Member.self)
        let team = try #require(container.schemas.first)
        #expect(team.modelName == "Team")
        #expect(team.attributes.map(\.name) == ["name", "slug", "rank"])
        #expect(team.attributes.map(\.isUnique) == [false, true, false])
        #expect(team.attributes.map(\.isOptional) == [false, false, true])
        #expect(team.relationships.map(\.name) == ["members", "lead"])
        #expect(team.relationships.map(\.cardinality) == [.toMany, .toOne])
        #expect(team.relationships.first?.deleteRule == .cascade)
        #expect(team.field(named: "isExpanded") == nil)
    }

    @Test("Rejects an empty or duplicated type list")
    func duplicates() {
        #expect(throws: GraphError.self) { try GraphContainer(for: []) }
        #expect(throws: GraphError.self) { try GraphContainer(for: Member.self, Member.self, Team.self) }
    }

    @Test("Rejects a relationship to an unregistered type")
    func unregisteredTarget() {
        #expect(throws: GraphError.modelNotRegistered(modelName: "Team")) {
            try GraphContainer(for: Member.self)
        }
    }

    @Test("Rejects @Relationship on an attribute")
    func misplacedMarker() {
        #expect(throws: GraphError.self) { try GraphContainer(for: MisplacedMarker.self) }
    }

    @Test("Rejects an inverse that does not point back")
    func wrongInverse() {
        #expect(throws: GraphError.self) {
            try GraphContainer(for: WrongInverseOwner.self, WrongInverseTarget.self, Member.self, Team.self)
        }
    }

    @Test("Rejects contradictory count limits")
    func invalidLimit() {
        #expect(throws: GraphError.self) { try GraphContainer(for: InvalidLimit.self, WrongInverseTarget.self) }
    }

    @Test("Infers the inverse declared on the other side")
    func inferredInverse() throws {
        let context = try GraphContext.make()
        let course = Course(id: 1)
        let student = Student(id: 1)
        try context.insert(course)
        try course.$students.append(student)
        #expect(student.courses.map(\.id) == [1])
    }

    @Test("Main context is created once")
    @MainActor
    func mainContext() throws {
        let container = try GraphContainer(for: Team.self, Member.self)
        #expect(container.mainContext === container.mainContext)
    }
}
