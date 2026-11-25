#if canImport(AppKit)
    import AppKit
    import Foundation
    import GraphModel
    import GraphModelSwiftUI
    import SwiftUI
    import Testing

    /// Records which views evaluated `body`.
    @MainActor
    final class RenderLog {
        private(set) var entries: [String] = []

        func record(_ entry: String) {
            entries.append(entry)
        }

        func reset() {
            entries.removeAll()
        }
    }

    private struct TeamListView: View {
        @Query(sort: \Team.name) private var teams: [Team]
        let log: RenderLog

        var body: some View {
            let _ = log.record("list")
            VStack {
                ForEach(teams) { team in
                    TeamRowView(team: team, log: log)
                }
            }
        }
    }

    private struct TeamRowView: View {
        let team: Team
        let log: RenderLog

        var body: some View {
            let _ = log.record("team \(team.slug)")
            VStack {
                Text(team.name)
                ForEach(team.members) { member in
                    MemberRowView(member: member, log: log)
                }
            }
        }
    }

    private struct MemberRowView: View {
        let member: Member
        let log: RenderLog

        var body: some View {
            let _ = log.record("member \(member.name)")
            Text(member.name)
        }
    }

    private struct SearchView: View {
        @Query private var members: [Member]
        let log: RenderLog

        init(prefix: String, log: RenderLog) {
            _members = Query(filter: { $0.name.hasPrefix(prefix) }, sort: \Member.name, id: prefix)
            self.log = log
        }

        var body: some View {
            let _ = log.record(members.map(\.name).joined(separator: ","))
            Text("\(members.count)")
        }
    }

    @MainActor
    private final class Harness<Content: View> {
        let window: NSWindow
        let host: NSHostingView<Content>

        init(_ content: Content) {
            _ = NSApplication.shared
            host = NSHostingView(rootView: content)
            window = NSWindow(contentRect: CGRect(x: 0, y: 0, width: 400, height: 800), styleMask: [], backing: .buffered, defer: false)
            window.contentView = host
            render()
        }

        func render() {
            for _ in 0 ..< 3 {
                RunLoop.main.run(until: Date().addingTimeInterval(0.02))
                host.layoutSubtreeIfNeeded()
            }
        }
    }

    @Suite("SwiftUI rendering")
    @MainActor
    struct QueryRenderingTests {
        private func makeTree() throws -> (GraphContext, Team, Team, Member) {
            let context = try GraphContext.make()
            let red = try context.insert(Team(name: "Red", slug: "red"))
            let blue = try context.insert(Team(name: "Blue", slug: "blue"))
            let ada = Member(name: "Ada")
            red.members = [ada, Member(name: "Bob")]
            blue.members = [Member(name: "Cy")]
            return (context, red, blue, ada)
        }

        @Test("A nested attribute change re-renders only the row that shows it")
        func nestedAttribute() throws {
            let (context, _, _, ada) = try makeTree()
            let log = RenderLog()
            let harness = Harness(TeamListView(log: log).graphContext(context))
            #expect(log.entries.contains("member Ada"))
            log.reset()

            ada.name = "Ada L."
            harness.render()
            #expect(log.entries == ["member Ada L."])
        }

        @Test("A relationship change re-renders the parent row, not the list")
        func relationshipChange() throws {
            let (context, red, blue, ada) = try makeTree()
            let log = RenderLog()
            let harness = Harness(TeamListView(log: log).graphContext(context))
            log.reset()

            ada.team = blue
            harness.render()
            #expect(!log.entries.contains("list"))
            #expect(log.entries.contains("team red"))
            #expect(log.entries.contains("team blue"))
            #expect(red.members.map(\.name) == ["Bob"])
        }

        @Test("Membership and sort-key changes re-render the list")
        func listChanges() throws {
            let (context, red, _, _) = try makeTree()
            let log = RenderLog()
            let harness = Harness(TeamListView(log: log).graphContext(context))
            log.reset()

            red.rank = 3
            harness.render()
            #expect(log.entries.isEmpty)

            red.name = "Amber"
            harness.render()
            #expect(log.entries.contains("list"))
            log.reset()

            try context.insert(Team(name: "Green", slug: "green"))
            harness.render()
            #expect(log.entries.first == "list")
            #expect(log.entries.contains("team green"))
        }

        @Test("A query rebuilt with a new id fetches again")
        func dynamicQuery() throws {
            let (context, _, _, _) = try makeTree()
            let log = RenderLog()
            let harness = Harness(SearchView(prefix: "A", log: log).graphContext(context))
            #expect(log.entries.last == "Ada")
            harness.host.rootView = SearchView(prefix: "B", log: log).graphContext(context)
            harness.render()
            #expect(log.entries.last == "Bob")
            try context.insert(Member(name: "Bea"))
            harness.render()
            #expect(log.entries.last == "Bea,Bob")
        }
    }
#endif
