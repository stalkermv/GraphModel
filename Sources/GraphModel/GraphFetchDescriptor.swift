public import Foundation

/// Which models of one type to fetch, in what order, and how many.
///
/// Predicates and sort keys run in memory against live models, so any
/// Swift expression works. When a fetch runs inside Observation tracking,
/// the properties the predicate and sort keys read are tracked too.
public struct GraphFetchDescriptor<Model: GraphModelProtocol> {
    public var predicate: ((Model) -> Bool)?
    public var sortBy: [GraphSortDescriptor<Model>]
    public var fetchOffset: Int
    public var fetchLimit: Int?

    public init(
        predicate: ((Model) -> Bool)? = nil,
        sortBy: [GraphSortDescriptor<Model>] = [],
        fetchOffset: Int = 0,
        fetchLimit: Int? = nil
    ) {
        self.predicate = predicate
        self.sortBy = sortBy
        self.fetchOffset = max(0, fetchOffset)
        self.fetchLimit = fetchLimit.map { max(0, $0) }
    }

    /// Creates a descriptor from a Foundation predicate, as built by `#Predicate`.
    /// A predicate that throws while evaluating excludes the model.
    public init(
        predicate: Predicate<Model>,
        sortBy: [GraphSortDescriptor<Model>] = [],
        fetchOffset: Int = 0,
        fetchLimit: Int? = nil
    ) {
        self.init(
            predicate: { (try? predicate.evaluate($0)) ?? false },
            sortBy: sortBy,
            fetchOffset: fetchOffset,
            fetchLimit: fetchLimit
        )
    }
}

/// One sort key of a fetch.
///
/// A fetch reads each key once per model and then sorts the keys, so a key
/// path is never evaluated inside the comparison loop.
public struct GraphSortDescriptor<Model> {
    /// Reads the keys of the given models and returns a comparison by position.
    @usableFromInline let makeComparator: ([Model]) -> (Int, Int) -> ComparisonResult

    @inlinable
    public init<Value: Comparable>(_ keyPath: KeyPath<Model, Value>, order: SortOrder = .forward) {
        makeComparator = { models in
            let keys = models.map { $0[keyPath: keyPath] }
            return { lhs, rhs in Self.compare(keys[lhs], keys[rhs], order: order) }
        }
    }

    /// Sorts `nil` before any value in forward order.
    @inlinable
    public init<Value: Comparable>(_ keyPath: KeyPath<Model, Value?>, order: SortOrder = .forward) {
        makeComparator = { models in
            let keys = models.map { $0[keyPath: keyPath] }
            return { lhs, rhs in
                switch (keys[lhs], keys[rhs]) {
                case let (left?, right?): Self.compare(left, right, order: order)
                case (nil, nil): .orderedSame
                case (nil, _): order == .forward ? .orderedAscending : .orderedDescending
                case (_, nil): order == .forward ? .orderedDescending : .orderedAscending
                }
            }
        }
    }

    /// Sorts with a custom comparison.
    public init(_ compare: @escaping (Model, Model) -> ComparisonResult) {
        makeComparator = { models in
            { lhs, rhs in compare(models[lhs], models[rhs]) }
        }
    }

    @inlinable
    static func compare<Value: Comparable>(_ lhs: Value, _ rhs: Value, order: SortOrder) -> ComparisonResult {
        if lhs == rhs { return .orderedSame }
        return (lhs < rhs) == (order == .forward) ? .orderedAscending : .orderedDescending
    }
}
