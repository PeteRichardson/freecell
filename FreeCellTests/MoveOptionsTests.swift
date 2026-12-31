import Testing
@testable import FreeCell

@MainActor
struct MoveOptionsTests {
    /// Deal 1, one move before the third of `CoachTests.losingTaps` loses it.
    private func board() -> Board {
        var board = Deal.board(number: 1)
        for name in CoachTests.losingTaps.dropLast() {
            let column = board.cascades.firstIndex { $0.last?.description == name }!
            board.apply(board.bestMove(from: .cascade(column), count: 1)!)
            board.autoplay()
        }
        return board
    }

    @Test func givesTheResultOfEachMove() async throws {
        let board = board()
        let options = MoveOptions(board: board)
        #expect(options.options == nil)
        await options.waitForOptions()

        let found = try #require(options.options)
        #expect(found.map(\.move) == board.distinctMoves())
        for option in found {
            var after = board
            after.apply(option.move)
            let expected: Coach.Status = Solver.solve(after).verdict == .lost ? .lost : .winnable
            #expect(option.status == expected)
        }
        #expect(found.contains { $0.status == .winnable })
        let column = try #require(board.cascades.firstIndex { $0.last?.description == "10 of diamonds" })
        #expect(found.contains { $0.move.from == .cascade(column) && $0.move.to.isFreeCell && $0.status == .lost })
    }

    @Test func selectsOnlyCardsThatCanMove() async throws {
        let options = MoveOptions(board: board())
        await options.waitForOptions()
        let move = try #require(options.options?.first?.move)
        let source = MoveOptions.Source(pile: move.from, count: move.count)
        options.toggle(source)
        #expect(options.selection == source)
        #expect(options.selectedOptions.contains { $0.move == move })
        options.toggle(source)
        #expect(options.selection == nil)
        options.toggle(.init(pile: .cascade(0), count: 5))
        #expect(options.selection == nil)
    }

    @Test func aSmallLimitGivesUnknown() async {
        let options = MoveOptions(board: Deal.board(number: 617), limit: 10)
        await options.waitForOptions()
        #expect(options.options?.allSatisfy { $0.status == .unknown } == true)
    }

    @Test func distinctMovesUseOneOfTheEqualPiles() {
        var board = Board()
        board.freeCells[1] = Card(rank: 9, suit: .hearts)
        board.cascades[0] = [Card(rank: 8, suit: .spades), Card(rank: 7, suit: .hearts)]
        board.cascades[1] = [Card(rank: 8, suit: .clubs)]
        #expect(Set(board.distinctMoves()) == [
            Move(from: .freeCell(1), to: .cascade(2)),
            Move(from: .cascade(0), to: .cascade(1)),
            Move(from: .cascade(0), to: .cascade(2)),
            Move(from: .cascade(0), to: .freeCell(0)),
            Move(from: .cascade(1), to: .freeCell(0)),
        ])
    }

    @Test func theMarksGoAwayAfterAMove() async throws {
        let game = GameModel(dealNumber: 1)
        #expect(!game.canShowMoves)
        game.isCoachOn = true
        await game.waitForAutoplay()
        game.toggleMoves()
        #expect(game.isShowingMoves)
        game.toggleMoves()
        #expect(!game.isShowingMoves)

        game.toggleMoves()
        let options = try #require(game.coach?.options)
        await options.waitForOptions()
        game.perform(try #require(options.options?.first?.move))
        #expect(!game.isShowingMoves)
    }
}
