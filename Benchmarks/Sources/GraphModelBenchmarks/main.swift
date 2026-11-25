import Foundation
import GraphModel

nonisolated(unsafe) var sink = 0

func makeContext() throws -> GraphContext {
    try GraphContext(GraphContainer(for: [BenchLeaf.self, BenchRoot.self]))
}

@inline(never)
func bench(_ label: String, operations: Int, reps: Int = 7, _ body: () throws -> Void) rethrows {
    try body()
    var best = Double.infinity
    for _ in 0 ..< reps {
        let start = DispatchTime.now().uptimeNanoseconds
        try body()
        best = min(best, Double(DispatchTime.now().uptimeNanoseconds - start))
    }
    let perOp = best / Double(operations)
    print(label.padding(toLength: 44, withPad: " ", startingAt: 0), String(format: "%12.1f ns/op", perOp))
}

let context = try makeContext()
let root = try context.insert(BenchRoot(id: 0))
let child = try context.insert(BenchLeaf(id: -1))
root.child = child
for index in 1 ... 10 {
    let leaf = try context.insert(BenchLeaf(id: index))
    leaf.owner = root
}

let loop = 100_000
bench("attribute get (attached)", operations: loop) {
    for _ in 0 ..< loop {
        sink &+= root.intValue
    }
}

bench("attribute set Int (attached)", operations: loop) {
    for index in 0 ..< loop {
        root.intValue = index
    }
}

bench("attribute set String (attached)", operations: loop) {
    for index in 0 ..< loop {
        root.stringValue = index & 1 == 0 ? "a" : "b"
    }
}

bench("to-one read", operations: loop) {
    for _ in 0 ..< loop {
        sink &+= root.child?.value ?? 0
    }
}

bench("to-many read, 10 targets", operations: loop) {
    for _ in 0 ..< loop {
        sink &+= root.items.count
    }
}

bench("$relation.count, 10 targets", operations: loop) {
    for _ in 0 ..< loop {
        sink &+= root.$items.count
    }
}

let bulk = 10_000
try bench("insert model", operations: bulk, reps: 5) {
    let fresh = try makeContext()
    for index in 0 ..< bulk {
        try fresh.insert(BenchLeaf(id: index))
    }
}

try bench("append to relation (setter), 1k targets", operations: 1_000, reps: 5) {
    let fresh = try makeContext()
    let owner = try fresh.insert(BenchRoot(id: 0))
    for index in 0 ..< 1_000 {
        let leaf = try fresh.insert(BenchLeaf(id: index))
        leaf.owner = owner
    }
}

let big = try makeContext()
for index in 0 ..< bulk {
    let leaf = try big.insert(BenchLeaf(id: index))
    leaf.value = (index * 7919) % bulk
}

let sorted = GraphFetchDescriptor<BenchLeaf>(predicate: { $0.value % 2 == 0 }, sortBy: [GraphSortDescriptor(\.value)])
let firstPage = GraphFetchDescriptor<BenchLeaf>(sortBy: [GraphSortDescriptor(\.value)], fetchLimit: 20)
bench("fetch 10k, filter + sort (per fetch)", operations: 1, reps: 5) {
    sink &+= big.fetch(sorted).count
}

bench("fetch 10k, first 20 sorted (per fetch)", operations: 1, reps: 5) {
    sink &+= big.fetch(firstPage).count
}

try bench("delete model with inverse edge", operations: 1_000, reps: 3) {
    let fresh = try makeContext()
    let owner = try fresh.insert(BenchRoot(id: 0))
    var leaves: [BenchLeaf] = []
    for index in 0 ..< 1_000 {
        let leaf = try fresh.insert(BenchLeaf(id: index))
        leaf.owner = owner
        leaves.append(leaf)
    }
    for leaf in leaves {
        try fresh.delete(leaf)
    }
}

print("sink", sink)
