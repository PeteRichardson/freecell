import Foundation

/// Finds out if a position still has a win, and a list of moves that wins.
///
/// The search is best-first: it always continues from the position that looks nearest to a win.
/// Positions that differ only in the order of the columns or the free cells count as one position.
/// It uses only the moves that `Board.validate` allows, and after each move it does the same safe
/// automatic moves as the game. The solution wins, but it is not always the shortest one.
struct Solver {
    enum Verdict: Equatable, Sendable {
        /// The player's moves that win. The automatic moves between them are not in the list.
        case winnable([Move])
        /// The solver examined every position that the player can reach, and none is a win.
        case lost
        /// The solver reached its limit, or its task was cancelled, before it found an answer.
        case unknown
    }

    struct Result: Sendable {
        var verdict: Verdict
        var positionsExamined: Int
    }

    static let defaultLimit = 500_000

    /// Examines at most `limit` positions. This can take seconds, so do not call it on the main actor.
    /// `board` must hold all 52 cards.
    static func solve(_ board: Board, limit: Int = defaultLimit) -> Result {
        var search = Search(limit: limit)
        return search.run(from: board)
    }
}

/// A position in a form that is fast to change. A card is its `Card.id`, 0...51.
private struct Position {
    /// 64 bytes: the 4 free cells, the 8 column lengths, then the cards of the columns in order.
    typealias Packed = SIMD64<UInt8>

    static let noCard: UInt8 = 255
    /// The longest column: 6 cards that never moved below a king, then queen to ace.
    static let columnStride = 20

    /// The free cells, then the columns, `columnStride` bytes each.
    var cards = [UInt8](repeating: noCard, count: 4 + 8 * columnStride)
    var lengths = [Int](repeating: 0, count: 8)
    /// The rank on top of the foundation of each suit.
    var foundation = [Int](repeating: 0, count: 4)

    static func rank(_ card: UInt8) -> Int { Int(card) % 13 + 1 }
    static func suit(_ card: UInt8) -> Int { Int(card) / 13 }
    static func isRed(_ card: UInt8) -> Bool { card >= 13 && card < 39 }
    static func canStack(_ card: UInt8, on other: UInt8) -> Bool {
        rank(card) == rank(other) - 1 && isRed(card) != isRed(other)
    }

    init(_ board: Board) {
        for (i, card) in board.freeCells.enumerated() {
            if let card { cards[i] = UInt8(card.id) }
        }
        for (i, column) in board.cascades.enumerated() {
            lengths[i] = column.count
            for (j, card) in column.enumerated() { cards[Self.start(i) + j] = UInt8(card.id) }
        }
        for suit in Suit.allCases { foundation[suit.rawValue] = board.foundationRank(of: suit) }
    }

    static func start(_ column: Int) -> Int { 4 + column * columnStride }

    func top(_ column: Int) -> UInt8 {
        lengths[column] == 0 ? Self.noCard : cards[Self.start(column) + lengths[column] - 1]
    }

    var isWon: Bool { foundation[0] + foundation[1] + foundation[2] + foundation[3] == 52 }

    var packed: Packed {
        var result = Packed(repeating: Self.noCard)
        for i in 0..<4 { result[i] = cards[i] }
        var next = 12
        for column in 0..<8 {
            result[4 + column] = UInt8(lengths[column])
            let start = Self.start(column)
            for i in start..<(start + lengths[column]) {
                result[next] = cards[i]
                next += 1
            }
        }
        return result
    }

    mutating func unpack(_ packed: Packed) {
        for suit in 0..<4 { foundation[suit] = 13 }
        for i in 0..<4 {
            cards[i] = packed[i]
            if packed[i] != Self.noCard { foundation[Self.suit(packed[i])] -= 1 }
        }
        var next = 12
        for column in 0..<8 {
            lengths[column] = Int(packed[4 + column])
            let start = Self.start(column)
            for i in start..<(start + lengths[column]) {
                cards[i] = packed[next]
                foundation[Self.suit(packed[next])] -= 1
                next += 1
            }
        }
    }

    // MARK: - Moves

    /// Piles 0...3 are the free cells, 4...11 the columns, and 12 all the foundations.
    struct Step {
        var from: UInt8
        var to: UInt8
        var count: UInt8 = 1
        static let foundation: UInt8 = 12
    }

    mutating func apply(_ step: Step) {
        let to = Int(step.to), from = Int(step.from), count = Int(step.count)
        let source: Int
        if from < 4 {
            source = from
        } else {
            lengths[from - 4] -= count
            source = Self.start(from - 4) + lengths[from - 4]
        }
        if to == 12 {
            foundation[Self.suit(cards[source])] += 1
        } else if to < 4 {
            cards[to] = cards[source]
        } else {
            let target = Self.start(to - 4) + lengths[to - 4]
            for i in 0..<count { cards[target + i] = cards[source + i] }
            lengths[to - 4] += count
        }
        if from < 4 { cards[from] = Self.noCard }
    }

    /// Does the same automatic moves as `Board.safeAutoplayMove`.
    mutating func autoplay() {
        var didMove = true
        while didMove {
            didMove = false
            for pile in 0..<12 {
                let card = pile < 4 ? cards[pile] : top(pile - 4)
                guard card != Self.noCard else { continue }
                let rank = Self.rank(card)
                guard foundation[Self.suit(card)] == rank - 1 else { continue }
                let opposite = Self.isRed(card) ? min(foundation[0], foundation[3]) : min(foundation[1], foundation[2])
                if rank <= 2 || opposite >= rank - 1 {
                    apply(Step(from: UInt8(pile), to: Step.foundation))
                    didMove = true
                }
            }
        }
    }

    /// Writes all legal moves to `steps`. It leaves out only moves that give the same position
    /// as another move, or as no move.
    func findSteps(_ steps: inout [Step]) {
        steps.removeAll(keepingCapacity: true)
        var emptyCell: Int?
        var emptyCellCount = 0
        for i in 0..<4 where cards[i] == Self.noCard {
            emptyCellCount += 1
            if emptyCell == nil { emptyCell = i }
        }
        var emptyColumn: Int?
        var emptyColumnCount = 0
        for i in 0..<8 where lengths[i] == 0 {
            emptyColumnCount += 1
            if emptyColumn == nil { emptyColumn = i }
        }

        for pile in 0..<12 {
            let card = pile < 4 ? cards[pile] : top(pile - 4)
            guard card != Self.noCard else { continue }
            let from = UInt8(pile)

            if foundation[Self.suit(card)] == Self.rank(card) - 1 {
                steps.append(Step(from: from, to: Step.foundation))
            }

            var sequence = 1
            if pile >= 4 {
                let last = Self.start(pile - 4) + lengths[pile - 4] - 1
                while sequence < lengths[pile - 4], Self.canStack(cards[last - sequence + 1], on: cards[last - sequence]) {
                    sequence += 1
                }
            }

            let limit = (emptyCellCount + 1) << emptyColumnCount
            for column in 0..<8 where column != pile - 4 && lengths[column] > 0 {
                let target = top(column)
                // Only one length of the sequence can fit on the target.
                let count = Self.rank(target) - Self.rank(card)
                guard count >= 1, count <= min(sequence, limit) else { continue }
                let moving = pile < 4 ? card : cards[Self.start(pile - 4) + lengths[pile - 4] - count]
                if Self.canStack(moving, on: target) {
                    steps.append(Step(from: from, to: UInt8(column + 4), count: UInt8(count)))
                }
            }

            if let emptyColumn {
                let limit = (emptyCellCount + 1) << (emptyColumnCount - 1)
                for count in 1...min(sequence, limit) where pile < 4 || count < lengths[pile - 4] {
                    steps.append(Step(from: from, to: UInt8(emptyColumn + 4), count: UInt8(count)))
                }
            }

            if pile >= 4, let emptyCell {
                steps.append(Step(from: from, to: UInt8(emptyCell)))
            }
        }
    }

    // MARK: - Hash and estimate

    /// A random number for each pair of a card and what it lies on: a card, the table or a free cell.
    /// The XOR of the pairs does not depend on the order of the columns or the free cells.
    private static let hashKeys: [UInt64] = {
        var state: UInt64 = 0x9E37_79B9_7F4A_7C15
        return (0..<(52 * 54)).map { _ in
            state &+= 0x9E37_79B9_7F4A_7C15
            var z = state
            z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
            z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
            return z ^ (z >> 31)
        }
    }()

    var hash: UInt64 {
        var hash: UInt64 = 0
        let keys = Self.hashKeys
        for i in 0..<4 where cards[i] != Self.noCard { hash ^= keys[Int(cards[i]) * 54 + 53] }
        for column in 0..<8 {
            var below = 52
            let start = Self.start(column)
            for i in start..<(start + lengths[column]) {
                hash ^= keys[Int(cards[i]) * 54 + below]
                below = Int(cards[i])
            }
        }
        return hash
    }

    /// An estimate of the work that is left. Lower is better.
    var estimate: Int {
        var result = Weight.card * (52 - foundation[0] - foundation[1] - foundation[2] - foundation[3])
        for i in 0..<4 where cards[i] != Self.noCard { result += Weight.cell }
        for column in 0..<8 {
            let length = lengths[column]
            if length == 0 { result -= Weight.emptyColumn; continue }
            let start = Self.start(column)
            var lowest = 14
            for i in 0..<length {
                let card = cards[start + i]
                let rank = Self.rank(card)
                // A card above a lower card must move before the lower card can go to a foundation.
                if rank > lowest { result += Weight.blocker }
                lowest = min(lowest, rank)
                // The cards on the next card of each suit are the most urgent ones.
                if foundation[Self.suit(card)] == rank - 1 { result += Weight.depth * (length - 1 - i) }
                if i > 0, !Self.canStack(card, on: cards[start + i - 1]) { result += Weight.breakInSequence }
            }
        }
        return result
    }
}

/// How much each part of the estimate counts. These values gave the smallest worst case for
/// deals 1-32000. A higher `move` gives shorter solutions, but the search takes longer.
private enum Weight {
    static let move = 4
    static let card = 4
    static let cell = 4
    static let emptyColumn = 8
    static let blocker = 4
    static let depth = 2
    static let breakInSequence = 2
}

private struct Search {
    private struct Node {
        var parent: Int32
        /// The next node in the same bucket of the queue.
        var next: Int32
        var step: Position.Step
        var depth: UInt16
    }

    let limit: Int
    private var nodes: [Node] = []
    /// The position of each node. It is not in `Node`, because its alignment would double the size.
    private var positions: [Position.Packed] = []
    /// The queue. Bucket n is a linked list of the nodes with priority n, newest first.
    private var buckets = [Int32](repeating: -1, count: 4096)
    private var firstBucket = 0
    private var seen: Set<UInt64> = []

    init(limit: Int) { self.limit = limit }

    mutating func run(from board: Board) -> Solver.Result {
        var position = Position(board)
        position.autoplay()
        if position.isWon { return .init(verdict: .winnable([]), positionsExamined: 0) }
        seen.insert(position.hash)
        push(position, parent: -1, step: .init(from: 0, to: 0), depth: 0)

        var steps: [Position.Step] = []
        var examined = 0
        while let index = pop() {
            if examined >= limit || (examined % 1024 == 0 && Task.isCancelled) {
                return .init(verdict: .unknown, positionsExamined: examined)
            }
            examined += 1
            let packed = positions[index]
            let depth = nodes[index].depth + 1
            position.unpack(packed)
            position.findSteps(&steps)
            for (i, step) in steps.enumerated() {
                if i > 0 { position.unpack(packed) }
                position.apply(step)
                position.autoplay()
                if position.isWon {
                    return .init(verdict: .winnable(moves(to: index, then: step, from: board)), positionsExamined: examined)
                }
                if seen.insert(position.hash).inserted {
                    push(position, parent: Int32(index), step: step, depth: depth)
                }
            }
        }
        return .init(verdict: .lost, positionsExamined: examined)
    }

    private mutating func push(_ position: Position, parent: Int32, step: Position.Step, depth: UInt16) {
        let priority = min(max(position.estimate + Weight.move * Int(depth) + 64, 0), buckets.count - 1)
        nodes.append(Node(parent: parent, next: buckets[priority], step: step, depth: depth))
        positions.append(position.packed)
        buckets[priority] = Int32(nodes.count - 1)
        firstBucket = min(firstBucket, priority)
    }

    private mutating func pop() -> Int? {
        while firstBucket < buckets.count {
            let index = buckets[firstBucket]
            if index >= 0 {
                buckets[firstBucket] = nodes[Int(index)].next
                return Int(index)
            }
            firstBucket += 1
        }
        return nil
    }

    /// The moves from the start to node `index`, then `last`, as moves on `board`.
    private func moves(to index: Int, then last: Position.Step, from board: Board) -> [Move] {
        var steps = [last]
        var index = index
        while nodes[index].parent >= 0 {
            steps.append(nodes[index].step)
            index = Int(nodes[index].parent)
        }
        // Play the steps on a real board, because it decides which foundation each suit uses.
        var board = board
        board.autoplay()
        return steps.reversed().map { step in
            let from = pile(step.from)
            let to = step.to == Position.Step.foundation
                ? Pile.foundation(board.foundationIndex(accepting: board.cards(in: from).last!)!)
                : pile(step.to)
            let move = Move(from: from, to: to, count: Int(step.count))
            board.apply(move)
            board.autoplay()
            return move
        }
    }

    private func pile(_ number: UInt8) -> Pile {
        number < 4 ? .freeCell(Int(number)) : .cascade(Int(number) - 4)
    }
}

extension Board {
    /// Does all the safe automatic moves to the foundations at once.
    mutating func autoplay() {
        while let move = safeAutoplayMove() { apply(move) }
    }
}
