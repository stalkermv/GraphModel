import Foundation
import GraphModel
import Testing

/// What happens to a model before its context goes away.
enum ModelHistory: String, CaseIterable, Sendable {
    case inserted, saved, deletionRolledBack, deletionPending, deletionSaved

    func apply(to team: Team, in context: GraphContext) throws {
        try context.insert(team)
        switch self {
        case .inserted:
            break
        case .saved:
            try context.save()
        case .deletionRolledBack:
            try context.save()
            try context.delete(team)
            context.rollback()
        case .deletionPending:
            try context.save()
            try context.delete(team)
        case .deletionSaved:
            try context.delete(team)
            try context.save()
        }
    }
}

@Suite("Context lifetime")
struct ContextLifetimeTests {
    /// The back-reference is `unowned(unsafe)`, so it must be cleared before the context goes.
    @Test("A model that outlives its context reports no context", arguments: ModelHistory.allCases)
    func modelOutlivesContext(history: ModelHistory) throws {
        let team = Team(name: "alpha")
        weak var released: GraphContext?
        do {
            let context = try GraphContext.make()
            released = context
            try history.apply(to: team, in: context)
        }

        #expect(released == nil)
        #expect(team.graphContext == nil)
        #expect(team.name == "alpha")
    }

    @Test("A model that outlived its context can join another one")
    func reinsert() throws {
        let team = Team(name: "alpha")
        do {
            let context = try GraphContext.make()
            try context.insert(team)
        }

        let context = try GraphContext.make()
        try context.insert(team)

        #expect(team.graphContext === context)
        #expect(context.fetch(Team.self).map(\.name) == ["alpha"])
    }
}
