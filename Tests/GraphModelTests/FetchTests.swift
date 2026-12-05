import Foundation
import GraphModel
import Testing

@Suite("Fetch")
struct FetchTests {
    private func seeded() throws -> GraphContext {
        let context = try GraphContext.make()
        let rows: [(String, Int?)] = [("delta", 2), ("alpha", nil), ("charlie", 2), ("bravo", 1), ("echo", nil)]
        for (name, rank) in rows {
            try context.insert(Team(name: name, rank: rank))
        }
        return context
    }

    @Test("Returns models in insertion order without sort keys")
    func insertionOrder() throws {
        let context = try seeded()
        #expect(context.fetch(Team.self).map(\.name) == ["delta", "alpha", "charlie", "bravo", "echo"])
    }

    @Test("Filters and sorts by several stable keys")
    func filterAndSort() throws {
        let context = try seeded()
        let descriptor = GraphFetchDescriptor<Team>(
            predicate: { $0.name != "echo" },
            sortBy: [GraphSortDescriptor(\.rank, order: .reverse), GraphSortDescriptor(\.name)]
        )
        #expect(context.fetch(descriptor).map(\.name) == ["charlie", "delta", "bravo", "alpha"])
    }

    @Test("Offset and limit match a full sort", arguments: [(0, 1), (1, 2), (3, 10), (5, 1)])
    func page(offset: Int, limit: Int) throws {
        let context = try GraphContext.make()
        for index in 0 ..< 200 {
            try context.insert(Member(name: String(format: "%03d", (index * 37) % 200)))
        }
        let sort = [GraphSortDescriptor<Member>(\.name)]
        let all = context.fetch(GraphFetchDescriptor(sortBy: sort)).map(\.name)
        let page = context.fetch(GraphFetchDescriptor(sortBy: sort, fetchOffset: offset, fetchLimit: limit))
        #expect(page.map(\.name) == Array(all.dropFirst(offset).prefix(limit)))
        let count = context.fetchCount(GraphFetchDescriptor<Member>(fetchOffset: offset, fetchLimit: limit))
        #expect(count == min(limit, max(0, 200 - offset)))
    }

    @Test("Counts with and without a predicate")
    func count() throws {
        let context = try seeded()
        #expect(context.fetchCount(GraphFetchDescriptor<Team>()) == 5)
        #expect(context.fetchCount(GraphFetchDescriptor<Team>(predicate: { $0.rank == 2 })) == 2)
    }

    @Test("Accepts a Foundation predicate")
    func foundationPredicate() throws {
        let context = try seeded()
        let descriptor = GraphFetchDescriptor<Team>(predicate: #Predicate { $0.name.starts(with: "c") })
        #expect(context.fetch(descriptor).map(\.name) == ["charlie"])
    }

    @Test("Deleted models disappear and keep order after rollback")
    func deletedAndRestored() throws {
        let context = try seeded()
        try context.save()
        let alpha = try #require(context.fetch(Team.self).first { $0.name == "alpha" })
        try context.delete(alpha)
        #expect(context.fetch(Team.self).count == 4)
        context.rollback()
        #expect(context.fetch(Team.self).map(\.name) == ["delta", "alpha", "charlie", "bravo", "echo"])
    }

    @Test("A predicate that throws while evaluating excludes the model")
    func throwingPredicate() throws {
        let context = try seeded()
        // Force unwrapping a missing rank makes the evaluation throw.
        let descriptor = GraphFetchDescriptor<Team>(predicate: #Predicate<Team> { $0.rank! > 1 })

        #expect(context.fetch(descriptor).map(\.name) == ["delta", "charlie"])
    }
}
