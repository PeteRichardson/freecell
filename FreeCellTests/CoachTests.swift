import Testing
@testable import FreeCell

@MainActor
struct CoachTests {
    /// Taps on these cards lose deal 1 with the last tap.
    static let losingTaps = ["9 of clubs", "8 of spades", "10 of diamonds"]

    private func coachedGame() async -> GameModel {
        let game = GameModel(dealNumber: 1)
        game.isCoachOn = true
        await game.coach?.waitForStatus()
        return game
    }

    private func tap(_ name: String, in game: GameModel) async {
        let column = game.board.cascades.firstIndex { $0.last?.description == name }!
        game.autoMove(from: .cascade(column), index: game.board.cascades[column].count - 1)
        await game.waitForAutoplay()
        await game.coach?.waitForStatus()
    }

    private func lostGame() async -> GameModel {
        let game = await coachedGame()
        for name in Self.losingTaps { await tap(name, in: game) }
        return game
    }

    @Test func theCoachIsOffAtFirst() {
        #expect(GameModel(dealNumber: 1).coach == nil)
    }

    @Test func warnsOnlyAfterTheLosingMove() async throws {
        let game = await coachedGame()
        #expect(game.coach?.status == .winnable)
        for name in Self.losingTaps.dropLast() {
            await tap(name, in: game)
            #expect(game.coach?.status == .winnable)
            #expect(game.coach?.losingMove == nil)
        }
        let last = try #require(Self.losingTaps.last)
        await tap(last, in: game)
        #expect(game.coach?.status == .lost)
        #expect(game.coach?.losingMove?.cards.map(\.description) == [last])
    }

    @Test func undoOfTheLosingMoveMakesTheGameWinnableAgain() async {
        let game = await lostGame()
        game.undo()
        #expect(game.coach?.losingMove == nil)
        await game.coach?.waitForStatus()
        #expect(game.coach?.status == .winnable)
    }

    @Test func aMoveAfterTheLosingMoveDoesNotWarnAgain() async throws {
        let game = await lostGame()
        let board = game.board
        let move = try #require((0..<8).lazy.compactMap { board.bestMove(from: .cascade($0), count: 1) }.first)
        game.perform(move)
        await game.waitForAutoplay()
        await game.coach?.waitForStatus()
        #expect(game.coach?.status == .lost)
        #expect(game.coach?.losingMove == nil)
    }

    @Test func dismissHidesOnlyTheWarning() async {
        let game = await lostGame()
        game.coach?.dismiss()
        #expect(game.coach?.losingMove == nil)
        #expect(game.coach?.status == .lost)
    }

    @Test func turnOnDuringALostGameWarnsAboutTheLastMove() async {
        let game = await lostGame()
        game.isCoachOn = false
        #expect(game.coach == nil)
        game.isCoachOn = true
        await game.coach?.waitForStatus()
        #expect(game.coach?.losingMove != nil)
    }

    @Test func aNewGameStartsAgain() async {
        let game = await lostGame()
        game.newGame(number: 617)
        await game.coach?.waitForStatus()
        #expect(game.coach?.status == .winnable)
        #expect(game.coach?.losingMove == nil)
    }

    @Test func aSmallLimitGivesUnknown() async {
        let coach = Coach()
        coach.examine(positions: [Deal.board(number: 617)], moves: [], limit: 10)
        await coach.waitForStatus()
        #expect(coach.status == .unknown)
        #expect(coach.losingMove == nil)
    }
}
