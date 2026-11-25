public import GraphModel
public import SwiftUI

public extension EnvironmentValues {
    /// The context that ``Query`` reads from.
    var graphContext: GraphContext? {
        get { self[GraphContextKey.self] }
        set { self[GraphContextKey.self] = newValue }
    }
}

private struct GraphContextKey: EnvironmentKey {
    static var defaultValue: GraphContext? {
        nil
    }
}

public extension View {
    /// Provides the container's main context to this view hierarchy.
    func graphContainer(_ container: GraphContainer) -> some View {
        environment(\.graphContext, container.mainContext)
    }

    /// Provides a context to this view hierarchy.
    func graphContext(_ context: GraphContext) -> some View {
        environment(\.graphContext, context)
    }
}

public extension Scene {
    /// Provides the container's main context to every window of the scene.
    func graphContainer(_ container: GraphContainer) -> some Scene {
        environment(\.graphContext, container.mainContext)
    }
}
