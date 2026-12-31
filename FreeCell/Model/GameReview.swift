import SwiftUI

/// What a review found out about a game.
struct ReviewFinding: Equatable, Sendable {
    enum Outcome: Equatable, Sendable {
        /// The last position still has a win.
        case stillWinnable
        /// Move `move` (1 is the first move) changed a winnable position into a lost one.
        case lostAt(move: Int)
        /// The game was lost in one of these moves, but the solver cannot tell which.
        case lostBetween(ClosedRange<Int>)
        /// The solver cannot tell if the last position has a win.
        case undecided
        /// The deal has no win at all.
        case unsolvableDeal
    }

    var outcome: Outcome
    /// The number of the player's moves before the last position that is known to have a win.
    /// Nil if there is no such position.
    var lastWinnable: Int?
    /// The moves that win from that position.
    var solution: [Move] = []

    /// Examines a game. `positions[n]` is the board after n moves.
    ///
    /// If a position has a win, all positions before it have one too. So a binary search finds the
    /// losing move, and it examines only a few of the positions.
    static func find(in positions: [Board], limit: Int = Solver.defaultLimit) -> ReviewFinding {
        var winnable: (index: Int, solution: [Move])?
        var firstLost: Int?
        /// Every position from this one on is lost, or the solver cannot decide it.
        var end = positions.count

        func examine(_ index: Int) {
            switch Solver.solve(positions[index], limit: limit).verdict {
            case .winnable(let moves): winnable = (index, moves)
            case .lost: (end, firstLost) = (index, index)
            case .unknown: end = index
            }
        }

        examine(positions.count - 1)
        if end < positions.count, end > 0 { examine(0) }
        while let low = winnable?.index, end - low > 1, !Task.isCancelled {
            examine((low + end) / 2)
        }

        let outcome: Outcome = switch (winnable?.index, firstLost) {
        case (positions.count - 1, _): .stillWinnable
        case (_, 0): .unsolvableDeal
        case (_, nil): .undecided
        case (let low?, let lost?) where low + 1 == lost: .lostAt(move: lost)
        case (let low, let lost?): .lostBetween(((low ?? 0) + 1)...lost)
        }
        return ReviewFinding(outcome: outcome, lastWinnable: winnable?.index, solution: winnable?.solution ?? [])
    }
}

/// A review of the player's game: what went wrong, and the moves that win.
/// It shows its own board and does not change the game.
@MainActor @Observable
final class GameReview {
    /// Nil while the solver works.
    private(set) var finding: ReviewFinding?
    /// The number of moves of the solution that the board shows.
    private(set) var step = 0
    /// The cards that moved last. The view draws them above other cards while they fly.
    private(set) var lastMovedCardIDs: Set<Int> = []

    private let positions: [Board]
    private let moves: [Move]
    /// The boards of the solution. Board n is after n moves. Before the finding, only the player's last board.
    private var boards: [Board]
    @ObservationIgnored private var task: Task<Void, Never>?

    /// `positions[n]` is the board after the first n of `moves`.
    init(positions: [Board], moves: [Move]) {
        self.positions = positions
        self.moves = moves
        boards = [positions.last!]
        task = Task { [weak self] in
            let search = Task.detached(priority: .userInitiated) { ReviewFinding.find(in: positions) }
            let finding = await withTaskCancellationHandler { await search.value } onCancel: { search.cancel() }
            if !Task.isCancelled { self?.show(finding) }
        }
    }

    /// Stops the solver.
    func cancel() { task?.cancel() }

    /// Waits until the finding is there. For tests.
    func waitForFinding() async { await task?.value }

    var board: Board { boards[step] }
    var solution: [Move] { finding?.solution ?? [] }
    var canGoBack: Bool { step > 0 }
    var canGoForward: Bool { step < solution.count }
    /// The next move that wins, from the board that shows.
    var winningMove: Move? { canGoForward ? solution[step] : nil }

    /// The player's move that lost the game, while its board shows.
    var losingMove: Move? {
        guard step == 0, case .lostAt(let number) = finding?.outcome else { return nil }
        return moves[number - 1]
    }

    /// The moves and boards of a game that continues from the board that shows. Nil if there is nothing to play.
    var continuation: (positions: [Board], moves: [Move])? {
        guard let start = finding?.lastWinnable, !board.isWon else { return nil }
        return (Array(positions[..<start] + boards[...step]), Array(moves[..<start] + solution[..<step]))
    }

    func goForward() {
        guard canGoForward else { return }
        go(to: step + 1)
    }

    func goBack() {
        guard canGoBack else { return }
        go(to: step - 1)
    }

    /// Goes to the next or the previous step.
    private func go(to newStep: Int) {
        let first = min(step, newStep)
        let before = boards[first], after = boards[first + 1]
        let move = solution[first]
        let onFoundations = Set(after.foundations.joined()).subtracting(before.foundations.joined())
        withAnimation(GameModel.moveAnimation) {
            lastMovedCardIDs = Set((before.cards(in: move.from).suffix(move.count) + onFoundations).map(\.id))
            step = newStep
        }
    }

    private func show(_ finding: ReviewFinding) {
        var boards = [positions[finding.lastWinnable ?? positions.count - 1]]
        boards[0].autoplay()
        for move in finding.solution {
            var board = boards.last!
            board.apply(move)
            board.autoplay()
            boards.append(board)
        }
        withAnimation(.easeInOut(duration: 0.4)) {
            self.boards = boards
            self.finding = finding
        }
    }

    // MARK: - Text

    /// What the review found, for the player.
    var summary: String {
        guard let finding else { return "Checking your game…" }
        switch finding.outcome {
        case .stillWinnable:
            return "You can still win from here."
        case .lostAt(let move):
            return "Move \(move) lost the game."
        case .lostBetween(let range):
            return range.count == 1
                ? "Move \(range.lowerBound) lost the game."
                : "You lost the game between moves \(range.lowerBound) and \(range.upperBound)."
        case .undecided:
            guard let start = finding.lastWinnable else { return "This game is too hard to check." }
            return "It is not clear if you can still win. You could win after move \(start)."
        case .unsolvableDeal:
            return "This deal has no solution."
        }
    }

    /// The moves that the board marks, for the player.
    var detail: String {
        guard let winningMove else {
            return solution.isEmpty ? "" : "The solution is complete."
        }
        let winning = "\(board.description(of: winningMove))."
        if let losingMove {
            return "Your move (red): \(board.description(of: losingMove)). A move that wins (yellow): \(winning)"
        }
        return "Winning move \(step + 1) of \(solution.count): \(winning)"
    }
}

extension Board {
    /// A move in words, for example "7 of hearts onto the 8 of spades".
    func description(of move: Move) -> String {
        let moving = cards(in: move.from).suffix(move.count)
        guard let first = moving.first else { return "" }
        let what = moving.count == 1 ? first.description : "\(first) and \(moving.count - 1) more"
        switch move.to {
        case .freeCell: return "\(what) to a free cell"
        case .foundation: return "\(what) to the foundation"
        case .cascade(let i): return cascades[i].last.map { "\(what) onto the \($0)" } ?? "\(what) to an empty column"
        }
    }
}
