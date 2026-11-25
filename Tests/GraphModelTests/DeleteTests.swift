import Foundation
import GraphModel
import Testing

@Suite("Delete rules")
struct DeleteTests {
    @Test("Nullify removes the model from inverse relationships")
    func nullify() throws {
        let context = try GraphContext.make()
        let team = try context.insert(Team(name: "Core"))
        let ada = Member(name: "Ada")
        team.members = [ada]
        team.lead = ada
        try context.delete(ada)
        #expect(team.members.isEmpty)
        #expect(team.lead == nil)
        #expect(ada.graphContext == nil)
        #expect(context.model(for: ada.id, as: Member.self) == nil)
    }

    @Test("Cascade deletes targets recursively")
    func cascade() throws {
        let context = try GraphContext.make()
        let root = try context.insert(TreeNode(id: 1))
        let child = TreeNode(id: 2)
        child.children = [TreeNode(id: 3)]
        root.children = [child]
        let survivor = try context.insert(TreeNode(id: 4))
        try context.delete(child)
        #expect(root.children.isEmpty)
        #expect(context.fetch(TreeNode.self).map(\.id) == [1, 4])
        #expect(survivor.parent == nil)
        try context.delete(root)
        #expect(context.fetch(TreeNode.self).map(\.id) == [4])
    }

    @Test("Deny blocks deletion while targets exist")
    func deny() throws {
        let context = try GraphContext.make()
        let author = Author(id: 1)
        let book = try context.insert(Book(id: 1, author: author))
        #expect(throws: GraphError.self) { try context.delete(author) }
        #expect(author.graphContext === context)
        try context.delete(book)
        try context.delete(author)
        #expect(context.fetch(Author.self).isEmpty)
    }

    @Test("A required incoming relationship blocks deletion of its target")
    func requiredIncoming() throws {
        let context = try GraphContext.make()
        let crew = try context.insert(Crew(id: 1))
        let pilot = Pilot(id: 1)
        crew.pilots = [pilot]
        #expect(throws: GraphError.deleteDenied(modelName: "Pilot", id: "1", relation: "Crew.pilots")) {
            try context.delete(pilot)
        }
        crew.pilots.append(Pilot(id: 2))
        try context.delete(pilot)
        #expect(crew.pilots.map(\.id) == [2])
    }

    @Test("No action leaves inverse references dangling")
    func noAction() throws {
        let context = try GraphContext.make()
        let folder = try context.insert(Folder(id: 1))
        let file = File(id: 1)
        folder.files = [file]
        try context.delete(folder)
        #expect(file.folder == nil)
        #expect(file.$folder.id == 1)
        #expect(file.$folder.item?.isResolved == false)
        #expect(context.validate().issues.map(\.kind) == [.danglingReference])
        let restored = try context.insert(Folder(id: 1))
        #expect(file.folder === restored)
    }

    @Test("Deleting a detached model does nothing")
    func detached() throws {
        let context = try GraphContext.make()
        try context.delete(Member(name: "Ada"))
        #expect(!context.hasChanges)
    }

    @Test("Delete by predicate")
    func deleteWhere() throws {
        let context = try GraphContext.make()
        for index in 0 ..< 5 {
            try context.insert(Member(name: "m\(index)"))
        }
        try context.delete(model: Member.self) { $0.name < "m2" }
        #expect(context.fetch(Member.self).map(\.name) == ["m2", "m3", "m4"])
    }
}
