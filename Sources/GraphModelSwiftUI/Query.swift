public import Foundation
public import GraphModel
public import SwiftUI

/// Fetches models from the environment's `GraphContext` and
/// keeps the result current.
///
/// The view updates when a model of the type is inserted or deleted, or when
/// a property read by the filter or a sort key changes. Changes to other
/// properties of the fetched models update only the views that read them.
///
/// ```swift
/// @Query(sort: \Team.name) private var teams: [Team]
/// ```
///
/// When the filter depends on a value that changes, pass that value as `id`;
/// the query is rebuilt whenever it changes:
///
/// ```swift
/// init(search: String) {
///     _teams = Query(filter: { $0.name.contains(search) }, id: search)
/// }
/// ```
@MainActor
@propertyWrapper
public struct Query<Model: GraphModelProtocol>: @preconcurrency DynamicProperty {
    @Environment(\.graphContext) private var context
    @State private var store = GraphQueryStore<Model>()
    private let descriptor: GraphFetchDescriptor<Model>
    private let id: AnyHashable?

    public init(_ descriptor: GraphFetchDescriptor<Model> = GraphFetchDescriptor(), id: AnyHashable? = nil) {
        self.descriptor = descriptor
        self.id = id
    }

    public init(
        filter: ((Model) -> Bool)? = nil,
        sort: [GraphSortDescriptor<Model>] = [],
        fetchLimit: Int? = nil,
        id: AnyHashable? = nil
    ) {
        self.init(GraphFetchDescriptor(predicate: filter, sortBy: sort, fetchLimit: fetchLimit), id: id)
    }

    public init<Value: Comparable>(
        filter: ((Model) -> Bool)? = nil,
        sort keyPath: KeyPath<Model, Value>,
        order: SortOrder = .forward,
        fetchLimit: Int? = nil,
        id: AnyHashable? = nil
    ) {
        self.init(filter: filter, sort: [GraphSortDescriptor(keyPath, order: order)], fetchLimit: fetchLimit, id: id)
    }

    public var wrappedValue: [Model] {
        store.results
    }

    public func update() {
        store.update(context: context, descriptor: descriptor, id: id)
    }
}
