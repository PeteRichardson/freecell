import Testing
@testable import FreeCell

struct SolverTests {
    /// Plays `moves` with the rules of the game. Returns the last board, or nil if a move is not legal.
    private func play(_ moves: [Move], on start: Board) -> Board? {
        var board = start
        board.autoplay()
        for move in moves {
            guard board.validate(move) == nil else { return nil }
            board.apply(move)
            board.autoplay()
        }
        return board
    }

    /// The kings fill the free cells, and the columns end in the queens and the tens, so there is no legal move.
    private func stuckBoard() -> Board {
        var board = Board()
        board.freeCells = Suit.allCases.map { Card(rank: 13, suit: $0) }
        let others = Suit.allCases.flatMap { suit in
            [1, 2, 3, 4, 5, 6, 7, 8, 9, 11].map { Card(rank: $0, suit: suit) }
        }
        for (i, card) in others.enumerated() { board.cascades[i % 8].append(card) }
        for suit in Suit.allCases {
            board.cascades[suit.rawValue].append(Card(rank: 12, suit: suit))
            board.cascades[suit.rawValue + 4].append(Card(rank: 10, suit: suit))
        }
        return board
    }

    @Test(arguments: [1, 617, 1941, 2217, 32000])
    func solutionWinsWithTheRulesOfTheGame(deal: Int) throws {
        let board = Deal.board(number: deal)
        guard case .winnable(let moves) = Solver.solve(board).verdict else {
            Issue.record("No solution for deal \(deal)")
            return
        }
        #expect(play(moves, on: board)?.isWon == true)
    }

    @Test func solvesAPositionInTheMiddleOfAGame() throws {
        let start = Deal.board(number: 617)
        guard case .winnable(let moves) = Solver.solve(start).verdict else {
            Issue.record("No solution for deal 617")
            return
        }
        let middle = try #require(play(Array(moves.prefix(moves.count / 2)), on: start))
        #expect(!middle.isWon)
        guard case .winnable(let rest) = Solver.solve(middle).verdict else {
            Issue.record("No solution from the middle")
            return
        }
        #expect(play(rest, on: middle)?.isWon == true)
    }

    @Test func theUnsolvableDealIsLost() {
        #expect(Solver.solve(Deal.board(number: Deal.unsolvable)).verdict == .lost)
    }

    @Test func aBoardWithNoLegalMoveIsLost() {
        let result = Solver.solve(stuckBoard())
        #expect(result.verdict == .lost)
        #expect(result.positionsExamined == 1)
    }

    @Test func aBoardThatWinsByItselfNeedsNoMoves() {
        var board = Board()
        board.foundations = Suit.allCases.map { suit in (1...12).map { Card(rank: $0, suit: suit) } }
        board.freeCells = Suit.allCases.map { Card(rank: 13, suit: $0) }
        #expect(Solver.solve(board).verdict == .winnable([]))
    }

    @Test func theLimitGivesUnknown() {
        let result = Solver.solve(Deal.board(number: 617), limit: 10)
        #expect(result.verdict == .unknown)
        #expect(result.positionsExamined == 10)
    }

    @Test func aCancelledTaskGivesUnknown() async {
        let task = Task.detached {
            withUnsafeCurrentTask { $0?.cancel() }
            return Solver.solve(Deal.board(number: 617)).verdict
        }
        #expect(await task.value == .unknown)
    }
}
