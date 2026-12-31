import SwiftUI

/// Tells the player after each move if the game still has a win, and warns when a move loses it.
/// It shows which moves win only when the player asks for it.
@MainActor @Observable
final class Coach {
    enum Status: Equatable {
        /// The solver needs more time than usual.
        case checking
        case winnable
        case lost
        /// The solver reached its limit.
        case unknown
    }

    /// The losing move, and the cards it moved.
    struct LosingMove: Equatable {
        var move: Move
        var cards: [Card]
    }

    /// The solver needs a few thousand positions after a usual move. This limit is lower than the
    /// limit of a review, because the coach works after each move.
    nonisolated static let limit = 100_000

    private(set) var status = Status.checking
    /// The player's last move, if it lost the game. Nil after a later move, or after `dismiss()`.
    private(set) var losingMove: LosingMove?
    /// The marked moves, while the player looks at them. Nil after each change of the game.
    private(set) var options: MoveOptions?

    @ObservationIgnored private var task: Task<Void, Never>?

    /// Examines the game after a change. `positions[n]` is the board after the first n of `moves`.
    /// The old status stays until the new one is there, or until the solver is slow.
    func examine(positions: [Board], moves: [Move], limit: Int = Coach.limit) {
        task?.cancel()
        dismiss()
        hideMoves()
        task = Task { [weak self] in
            let search = Task.detached(priority: .userInitiated) { ReviewFinding.find(in: positions, limit: limit) }
            let slow = Task { [weak self] in
                try await Task.sleep(for: .milliseconds(300))
                if Task.isCancelled { return }
                self?.status = .checking
            }
            let finding = await withTaskCancellationHandler { await search.value } onCancel: {
                search.cancel()
                slow.cancel()
            }
            slow.cancel()
            if !Task.isCancelled { self?.show(finding, positions: positions, moves: moves) }
        }
    }

    /// Hides the warning about the losing move. The status does not change.
    func dismiss() {
        if losingMove != nil { withAnimation { losingMove = nil } }
    }

    /// Marks the legal moves on `board`, which must be the board of the last `examine`.
    func showMoves(on board: Board) {
        dismiss()
        options?.cancel()
        withAnimation { options = MoveOptions(board: board) }
    }

    func hideMoves() {
        options?.cancel()
        if options != nil { withAnimation { options = nil } }
    }

    /// Stops the solver.
    func cancel() {
        task?.cancel()
        options?.cancel()
    }

    /// Waits until the status is up to date. For tests.
    func waitForStatus() async { await task?.value }

    private func show(_ finding: ReviewFinding, positions: [Board], moves: [Move]) {
        status = switch finding.outcome {
        case .stillWinnable: .winnable
        case .lostAt, .lostBetween, .unsolvableDeal: .lost
        case .undecided: .unknown
        }
        if finding.outcome == .lostAt(move: moves.count), let move = moves.last {
            let cards = positions[moves.count - 1].cards(in: move.from).suffix(move.count)
            withAnimation { losingMove = LosingMove(move: move, cards: Array(cards)) }
        }
    }
}
