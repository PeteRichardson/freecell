import Testing
@testable import FreeCell

@MainActor
struct GameReviewTests {
    /// The first legal move of one card to a free cell, a column or a foundation.
    private func firstLegalMove(on board: Board) -> Move? {
        let sources = (0..<8).map(Pile.cascade) + (0..<4).map(Pile.freeCell)
        let targets = (0..<4).map(Pile.freeCell) + (0..<8).map(Pile.cascade) + (0..<4).map(Pile.foundation)
        return sources.flatMap { from in targets.map { Move(from: from, to: $0) } }
            .first { board.validate($0) == nil }
    }

    /// Plays deal 1 with the first legal move each time, until there is no win. Such a player loses soon.
    private func lostGame() async -> GameModel {
        let game = GameModel(dealNumber: 1)
        await game.waitForAutoplay()
        while Solver.solve(game.board).verdict != .lost {
            guard game.moveCount < 50, let move = firstLegalMove(on: game.board) else { break }
            game.perform(move)
            await game.waitForAutoplay()
        }
        return game
    }

    @Test func findsTheMoveThatLostTheGame() async throws {
        let game = await lostGame()
        // The game stopped at the first lost position. One more move does not change the answer.
        let lostAt = game.moveCount
        game.perform(try #require(firstLegalMove(on: game.board)))
        await game.waitForAutoplay()

        let review = game.makeReview()
        #expect(review.finding == nil)
        #expect(review.board == game.board)
        await review.waitForFinding()

        #expect(review.finding?.outcome == .lostAt(move: lostAt))
        #expect(review.finding?.lastWinnable == lostAt - 1)
        #expect(review.losingMove != nil)
        #expect(review.winningMove != nil)
        #expect(review.winningMove != review.losingMove)
    }

    @Test func stepsThroughTheSolutionToAWin() async {
        let game = GameModel(dealNumber: 1)
        await game.waitForAutoplay()
        let review = game.makeReview()
        await review.waitForFinding()
        #expect(review.finding?.outcome == .stillWinnable)
        #expect(review.losingMove == nil)
        #expect(!review.canGoBack)

        let start = review.board
        review.goForward()
        #expect(review.board != start)
        review.goBack()
        #expect(review.board == start)

        while review.canGoForward { review.goForward() }
        #expect(review.board.isWon)
        #expect(review.continuation == nil)
        // The review does not change the game.
        #expect(game.board == start)
    }

    @Test func playFromHereContinuesTheGameAndKeepsUndo() async {
        let game = await lostGame()
        let lostAt = game.moveCount
        let review = game.makeReview()
        await review.waitForFinding()
        let lastWinnable = review.board
        review.goForward()
        review.goForward()

        game.play(from: review)
        #expect(game.board == review.board)
        #expect(game.moveCount == lostAt + 1)
        game.undo()
        game.undo()
        #expect(game.board == lastWinnable)
        #expect(game.moveCount == lostAt - 1)
        while game.canUndo { game.undo() }
        #expect(game.board == Deal.board(number: 1))
    }

    @Test func theUnsolvableDealHasNoSolution() {
        let finding = ReviewFinding.find(in: [Deal.board(number: Deal.unsolvable)])
        #expect(finding == ReviewFinding(outcome: .unsolvableDeal))
    }

    @Test func aSmallLimitGivesNoAnswer() {
        let finding = ReviewFinding.find(in: [Deal.board(number: 617)], limit: 10)
        #expect(finding == ReviewFinding(outcome: .undecided))
    }

    @Test func movesInWords() {
        var board = Board()
        board.cascades[0] = [Card(rank: 8, suit: .spades)]
        board.cascades[1] = [Card(rank: 7, suit: .hearts), Card(rank: 6, suit: .clubs)]
        #expect(board.description(of: Move(from: .cascade(1), to: .cascade(0), count: 2))
            == "7 of hearts and 1 more onto the 8 of spades")
        #expect(board.description(of: Move(from: .cascade(1), to: .cascade(2))) == "6 of clubs to an empty column")
        #expect(board.description(of: Move(from: .cascade(1), to: .freeCell(0))) == "6 of clubs to a free cell")
    }
}
