import Foundation
import GraphModel

// One-to-many with cascade, plus a to-one without an inverse.
@GraphModel
final class Team {
    let id: UUID
    var name: String
    @Attribute(.unique) var slug: String
    var rank: Int?
    @Relationship(deleteRule: .cascade, inverse: \Member.team)
    var members: [Member] = []
    var lead: Member?
    @Transient var isExpanded = false

    init(id: UUID = UUID(), name: String, slug: String? = nil, rank: Int? = nil) {
        self.id = id
        self.name = name
        self.slug = slug ?? name.lowercased()
        self.rank = rank
    }
}

@GraphModel
final class Member {
    let id: UUID
    var name: String
    var team: Team?

    init(id: UUID = UUID(), name: String) {
        self.id = id
        self.name = name
    }
}

// One-to-one.
@GraphModel
final class Person {
    let id: Int
    var name: String
    @Relationship(inverse: \Passport.owner)
    var passport: Passport? = nil

    init(id: Int, name: String) {
        self.id = id
        self.name = name
    }
}

@GraphModel
final class Passport {
    let id: String
    var owner: Person?

    init(id: String) {
        self.id = id
    }
}

// Many-to-many.
@GraphModel
final class Student {
    let id: Int
    @Relationship(inverse: \Course.students)
    var courses: [Course] = []

    init(id: Int) {
        self.id = id
    }
}

@GraphModel
final class Course {
    let id: Int
    var students: [Student] = []

    init(id: Int) {
        self.id = id
    }
}

// Required to-one with a deny rule on the other side.
@GraphModel
final class Author {
    let id: Int
    @Relationship(deleteRule: .deny, inverse: \Book.author)
    var books: [Book] = []

    init(id: Int) {
        self.id = id
    }
}

@GraphModel
final class Book {
    let id: Int
    var author: Author

    init(id: Int, author: Author) {
        self.id = id
        self.author = author
    }
}

// No action: deleting a folder leaves its files pointing at it.
@GraphModel
final class Folder {
    let id: Int
    @Relationship(deleteRule: .noAction, inverse: \File.folder)
    var files: [File] = []

    init(id: Int) {
        self.id = id
    }
}

@GraphModel
final class File {
    let id: Int
    var folder: Folder?

    init(id: Int) {
        self.id = id
    }
}

// Count limits.
@GraphModel
final class Crew {
    let id: Int
    @Relationship(minimumModelCount: 1, maximumModelCount: 2, inverse: \Pilot.crew)
    var pilots: [Pilot] = []

    init(id: Int) {
        self.id = id
    }
}

@GraphModel
final class Pilot {
    let id: Int
    var crew: Crew?

    init(id: Int) {
        self.id = id
    }
}

// A tree: a relationship whose inverse is on the same type.
@GraphModel
final class TreeNode {
    let id: Int
    var label: String
    @Relationship(deleteRule: .cascade, inverse: \TreeNode.parent)
    var children: [TreeNode] = []
    var parent: TreeNode?

    init(id: Int, label: String = "") {
        self.id = id
        self.label = label
    }
}

extension GraphContext {
    /// A fresh context over every test model type.
    static func make() throws -> GraphContext {
        try GraphContext(GraphContainer(for: [
            Team.self, Member.self, Person.self, Passport.self, Student.self, Course.self,
            Author.self, Book.self, Folder.self, File.self, Crew.self, Pilot.self, TreeNode.self,
        ]))
    }
}
