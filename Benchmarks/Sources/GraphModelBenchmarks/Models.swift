import GraphModel

@GraphModel
final class BenchLeaf {
    let id: Int
    var value: Int = 0
    var owner: BenchRoot?

    init(id: Int) {
        self.id = id
    }
}

@GraphModel
final class BenchRoot {
    let id: Int
    var intValue: Int = 0
    var stringValue: String = "x"
    var child: BenchLeaf?

    @Relationship(inverse: \BenchLeaf.owner)
    var items: [BenchLeaf] = []

    init(id: Int) {
        self.id = id
    }
}
