import Foundation
import GraphModel
import Testing

@Suite("Relationships")
struct RelationTests {
    @Test("Moving a member updates both teams")
    func oneToManyMove() throws {
        let context = try GraphContext.make()
        let red = try context.insert(Team(name: "Red"))
        let blue = try context.insert(Team(name: "Blue"))
        let ada = Member(name: "Ada")
        red.members = [ada]
        ada.team = blue
        #expect(red.members.isEmpty)
        #expect(blue.members.map(\.name) == ["Ada"])
        ada.team = nil
        #expect(blue.members.isEmpty)
    }

    @Test("One-to-one steals the target from its previous owner")
    func oneToOne() throws {
        let context = try GraphContext.make()
        let ada = try context.insert(Person(id: 1, name: "Ada"))
        let bob = try context.insert(Person(id: 2, name: "Bob"))
        let passport = Passport(id: "P1")
        ada.passport = passport
        #expect(passport.owner === ada)
        bob.passport = passport
        #expect(ada.passport == nil)
        #expect(passport.owner === bob)
        passport.owner = ada
        #expect(bob.passport == nil)
        #expect(ada.passport === passport)
    }

    @Test("Many-to-many keeps both sides in sync")
    func manyToMany() throws {
        let context = try GraphContext.make()
        let math = try context.insert(Course(id: 1))
        let art = try context.insert(Course(id: 2))
        let student = Student(id: 1)
        student.courses = [math, art]
        #expect(math.students.map(\.id) == [1])
        #expect(art.students.map(\.id) == [1])
        student.courses = [art]
        #expect(math.students.isEmpty)
        try art.$students.remove(student)
        #expect(student.courses.isEmpty)
    }

    @Test("A tree relates nodes of one type")
    func selfRelation() throws {
        let context = try GraphContext.make()
        let root = try context.insert(TreeNode(id: 1))
        let child = TreeNode(id: 2)
        child.parent = root
        #expect(root.children.map(\.id) == [2])
        try root.$children.append(TreeNode(id: 3))
        #expect(context.model(for: 3, as: TreeNode.self)?.parent === root)
    }

    @Test("Edits keep order and ignore duplicates")
    func ordering() throws {
        let context = try GraphContext.make()
        let team = try context.insert(Team(name: "Core"))
        let members = (0 ..< 4).map { Member(name: "m\($0)") }
        try team.$members.append(contentsOf: members + [members[0]])
        #expect(team.members.map(\.name) == ["m0", "m1", "m2", "m3"])
        try team.$members.insert(members[3], at: 0)
        #expect(team.members.map(\.name) == ["m3", "m0", "m1", "m2"])
        try team.$members.move(fromOffsets: [0, 1], toOffset: 4)
        #expect(team.members.map(\.name) == ["m1", "m2", "m3", "m0"])
        team.members = [members[2], members[1]]
        #expect(team.members.map(\.name) == ["m2", "m1"])
        #expect(members[0].team == nil)
    }

    @Test("Projections expose identities without loading targets")
    func projections() throws {
        let context = try GraphContext.make()
        let team = try context.insert(Team(name: "Core"))
        let ada = Member(name: "Ada")
        let missing = UUID()
        try team.$members.append(ada)
        try team.$members.append(ids: [missing])
        #expect(team.$members.ids == [ada.id, missing])
        #expect(team.$members.count == 2)
        #expect(team.$members[1].model == nil)
        #expect(team.members.count == 1)
        try team.$members.remove(ids: [missing, UUID()])
        #expect(team.$members.ids == [ada.id])
        #expect(ada.$team.id == team.id)
        try ada.$team.replace(withID: nil)
        #expect(team.members.isEmpty)
    }

    @Test("Projections edit detached storage before insertion")
    func detachedProjection() throws {
        let team = Team(name: "Core")
        let ada = Member(name: "Ada")
        try team.$members.append(ada)
        try team.$members.append(ada)
        #expect(team.$members.count == 1)
        #expect(throws: GraphError.self) { try team.$members.append(ids: [UUID()]) }
        let context = try GraphContext.make()
        try context.insert(team)
        #expect(ada.team === team)
    }

    @Test("Required to-one resolves or reports a missing target")
    func requiredToOne() throws {
        let context = try GraphContext.make()
        let author = Author(id: 1)
        let book = try context.insert(Book(id: 1, author: author))
        #expect(try book.$author.resolve() === author)
        #expect(author.books.map(\.id) == [1])
        try book.$author.replace(withID: 99)
        #expect(book.$author.id == 99)
        #expect(throws: GraphError.requiredRelationMissing(modelName: "Book", relation: "author")) {
            try book.$author.resolve()
        }
        let late = try context.insert(Author(id: 99))
        #expect(book.author === late)
    }

    @Test("Checked edits respect count limits on both sides")
    func limits() throws {
        let context = try GraphContext.make()
        let crew = try context.insert(Crew(id: 1))
        try crew.$pilots.append(contentsOf: [Pilot(id: 1), Pilot(id: 2)])
        #expect(throws: GraphError.relationLimitExceeded(modelName: "Crew", relation: "pilots", maximum: 2)) {
            try crew.$pilots.append(Pilot(id: 3))
        }
        #expect(context.fetch(Pilot.self).count == 2)
        let extra = try context.insert(Pilot(id: 4))
        #expect(throws: GraphError.self) { try extra.$crew.replace(with: crew) }
        #expect(extra.crew == nil)
    }
}
