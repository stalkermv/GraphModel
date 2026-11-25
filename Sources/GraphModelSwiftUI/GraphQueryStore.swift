import Foundation
import GraphModel
import Observation

/// Caches the result of one query and drops it when anything the fetch read
/// changes: the set of models of the type, or a property read by the
/// predicate or the sort keys.
@MainActor
final class GraphQueryStore<Model: GraphModelProtocol>: Observable {
    private let registrar = ObservationRegistrar()
    private var revision = 0
    private var cache: [Model]?
    private var context: GraphContext?
    private var descriptor: GraphFetchDescriptor<Model>?
    private var id: AnyHashable?
    private var generation = 0

    nonisolated init() {}

    /// Adopts a new context or descriptor. A descriptor replaces the current
    /// one only on first use or when `id` changes.
    func update(context: GraphContext?, descriptor: GraphFetchDescriptor<Model>, id: AnyHashable?) {
        guard context !== self.context || self.descriptor == nil || id != self.id else { return }
        self.context = context
        self.descriptor = descriptor
        self.id = id
        cache = nil
        generation += 1
    }

    var results: [Model] {
        registrar.access(self, keyPath: \.revision)
        if let cache { return cache }
        guard let context, let descriptor else { return [] }
        let generation = generation
        let fetched = withObservationTracking {
            context.fetch(descriptor)
        } onChange: { [weak self] in
            if Thread.isMainThread {
                MainActor.assumeIsolated { self?.invalidate(generation: generation) }
            } else {
                Task { @MainActor in self?.invalidate(generation: generation) }
            }
        }
        cache = fetched
        return fetched
    }

    private func invalidate(generation: Int) {
        guard generation == self.generation, cache != nil else { return }
        registrar.withMutation(of: self, keyPath: \.revision) {
            cache = nil
            revision += 1
        }
    }
}
