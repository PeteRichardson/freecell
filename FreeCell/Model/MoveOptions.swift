import SwiftUI

/// The legal moves from one position, each with what it does to the game. The player opens this to
/// see which cards can move, then selects cards to see where they can go.
@MainActor @Observable
final class MoveOptions {
    /// Cards that can move together: the last `count` cards of `pile`.
    struct Source: Hashable {
        var pile: Pile
        var count: Int
    }

    struct Option: Equatable, Sendable {
        var move: Move
        /// Winnable, lost or unknown: the position after the move.
        var status: Coach.Status
    }

    /// Nil while the solver works.
    private(set) var options: [Option]?
    private(set) var selection: Source?

    @ObservationIgnored private var task: Task<Void, Never>?

    init(board: Board, limit: Int = Coach.limit) {
        task = Task { [weak self] in
            let search = Task.detached(priority: .userInitiated) { Self.examine(board, limit: limit) }
            let options = await withTaskCancellationHandler { await search.value } onCancel: { search.cancel() }
            if !Task.isCancelled { withAnimation { self?.options = options } }
        }
    }

    nonisolated private static func examine(_ board: Board, limit: Int) -> [Option] {
        board.distinctMoves().map { move in
            var after = board
            after.apply(move)
            let status: Coach.Status = switch Solver.solve(after, limit: limit).verdict {
            case .winnable: .winnable
            case .lost: .lost
            case .unknown: .unknown
            }
            return Option(move: move, status: status)
        }
    }

    /// Stops the solver.
    func cancel() { task?.cancel() }

    /// Waits until the options are there. For tests.
    func waitForOptions() async { await task?.value }

    /// The best result of the moves of these cards, or nil if they cannot move.
    func status(of source: Source) -> Coach.Status? {
        let statuses = options(from: source).map(\.status)
        return [.winnable, .unknown, .lost].first(where: statuses.contains)
    }

    /// The moves of the selected cards.
    var selectedOptions: [Option] { selection.map(options(from:)) ?? [] }

    /// Selects cards that can move. A second time, or for cards that cannot move, it selects nothing.
    func toggle(_ source: Source) {
        select(source == selection ? nil : source)
    }

    func select(_ source: Source?) {
        withAnimation(.easeInOut(duration: 0.15)) {
            selection = source.flatMap { status(of: $0) == nil ? nil : $0 }
        }
    }

    private func options(from source: Source) -> [Option] {
        (options ?? []).filter { $0.move.from == source.pile && $0.move.count == source.count }
    }

    /// The number of moves that win, for the player.
    var summary: String {
        guard let options else { return "Checking the moves…" }
        let total = options.count
        guard total > 0 else { return "There are no legal moves." }
        let winning = options.count { $0.status == .winnable }
        let unknown = options.count { $0.status == .unknown }
        let moves = total == 1 ? "1 move" : "\(total) moves"
        if unknown > 0 { return "\(winning) of \(moves) can win. Not known: \(unknown)." }
        if winning == 0 { return total == 1 ? "The only move does not win." : "None of the \(moves) can win." }
        return "\(winning) of \(moves) can win."
    }
}

extension Board {
    /// All legal moves that give different positions. The empty free cells are all the same, and so
    /// are the empty columns, so only the first of each is in the list.
    func distinctMoves() -> [Move] {
        let emptyCell = freeCells.firstIndex(of: nil).map { Pile.freeCell($0) }
        let emptyColumn = cascades.firstIndex(where: \.isEmpty).map { Pile.cascade($0) }
        let columns = cascades.indices.filter { !cascades[$0].isEmpty }.map { Pile.cascade($0) }
        let cells = freeCells.indices.filter { freeCells[$0] != nil }.map { Pile.freeCell($0) }

        var moves: [Move] = []
        for pile in cells + columns {
            let cards = cards(in: pile)
            for count in 1...cards.count {
                var targets = columns
                if count == 1, let foundation = foundationIndex(accepting: cards.last!) {
                    targets.append(.foundation(foundation))
                }
                // A whole column in another empty column, or a card in another free cell, changes nothing.
                if let emptyColumn, pile.isFreeCell || count < cards.count { targets.append(emptyColumn) }
                if let emptyCell, !pile.isFreeCell { targets.append(emptyCell) }
                moves += targets.map { Move(from: pile, to: $0, count: count) }.filter { validate($0) == nil }
            }
        }
        return moves
    }
}
