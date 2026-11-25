import Algorithms
import Foundation

public extension GraphContext {
    /// Models matching the descriptor.
    ///
    /// Inside Observation tracking the result is invalidated when a model of
    /// this type is inserted or deleted, or when a property read by the
    /// predicate or sort keys changes.
    func fetch<Model: GraphModelProtocol>(_ descriptor: GraphFetchDescriptor<Model>) -> [Model] {
        let matches = models(of: Model.self, matching: descriptor.predicate)
        let start = min(descriptor.fetchOffset, matches.count)
        let end = min(descriptor.fetchLimit.map { descriptor.fetchOffset + $0 } ?? matches.count, matches.count)
        guard !descriptor.sortBy.isEmpty else {
            return start == 0 && end == matches.count ? matches : Array(matches[start ..< end])
        }
        let comparators = descriptor.sortBy.map { $0.makeComparator(matches) }
        let isOrderedBefore: (Int, Int) -> Bool = { lhs, rhs in
            for comparator in comparators {
                switch comparator(lhs, rhs) {
                case .orderedAscending: return true
                case .orderedDescending: return false
                case .orderedSame: continue
                }
            }
            return false
        }
        let order = end < matches.count
            ? matches.indices.min(count: end, sortedBy: isOrderedBefore)
            : matches.indices.sorted(by: isOrderedBefore)
        return order[start ..< end].map { matches[$0] }
    }

    /// Every model of a type in insertion order.
    func fetch<Model: GraphModelProtocol>(_: Model.Type) -> [Model] {
        models(of: Model.self, matching: nil)
    }

    /// The number of models matching the descriptor, ignoring sort keys.
    func fetchCount<Model: GraphModelProtocol>(_ descriptor: GraphFetchDescriptor<Model>) -> Int {
        guard descriptor.predicate != nil || descriptor.fetchOffset > 0 || descriptor.fetchLimit != nil else {
            let entity = registeredEntity(of: Model.self)
            membershipObservers[entity].access()
            return liveCounts[entity]
        }
        let count = models(of: Model.self, matching: descriptor.predicate).count
        let available = max(0, count - descriptor.fetchOffset)
        return descriptor.fetchLimit.map { min($0, available) } ?? available
    }
}

extension GraphContext {
    func models<Model: GraphModelProtocol>(of _: Model.Type, matching predicate: ((Model) -> Bool)?) -> [Model] {
        let entity = registeredEntity(of: Model.self)
        membershipObservers[entity].access()
        var result: [Model] = []
        result.reserveCapacity(liveCounts[entity])
        for node in memberLists[entity] {
            guard let model = models[node.rawValue] else { continue }
            let typed = unsafeDowncast(model as AnyObject, to: Model.self)
            if predicate?(typed) ?? true {
                result.append(typed)
            }
        }
        return result
    }

    func registeredEntity<Model: GraphModelProtocol>(of _: Model.Type) -> Int {
        guard let entity = container.entityIndex(of: Model.self) else {
            preconditionFailure("\(Model.self) is not registered in the container")
        }
        return entity
    }
}
