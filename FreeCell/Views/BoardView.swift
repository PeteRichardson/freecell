import SwiftUI

/// The free cells, foundations and cascades. All 52 cards are in one ZStack, so a card that
/// changes pile moves smoothly to its new place.
struct BoardView: View {
    let game: GameModel
    /// If there is a review, the view shows its board, and the cards do not accept input.
    var review: GameReview?
    @State private var drag: DragState?

    private struct DragState {
        var source: Pile
        var count: Int
        var cardIDs: Set<Int>
        /// False when the touched cards cannot move together. Then they stay in place.
        var isValid: Bool
        var translation: CGSize = .zero
        var target: Pile?
        var targetIsLegal = false
    }

    private struct PlacedCard: Identifiable {
        let card: Card
        let pile: Pile
        let index: Int
        let frame: CGRect
        var id: Int { card.id }
    }

    private var board: Board { review?.board ?? game.board }
    private var lastMovedCardIDs: Set<Int> { review?.lastMovedCardIDs ?? game.lastMovedCardIDs }

    private var options: MoveOptions? { review == nil ? game.coach?.options : nil }

    private static let space = "board"

    var body: some View {
        GeometryReader { geometry in
            let layout = BoardLayout(size: geometry.size)
            ZStack(alignment: .topLeading) {
                slots(layout)
                ForEach(placedCards(layout)) { placed in
                    card(placed, layout: layout)
                }
                targetHighlight(layout)
                if let review {
                    // The red frame is around the yellow one, so both show if the moves use the same card or pile.
                    if let move = review.losingMove { moveHighlight(move, color: .red, ring: 2, layout: layout) }
                    if let move = review.winningMove { moveHighlight(move, color: .yellow, ring: 1, layout: layout) }
                } else if let losing = game.coach?.losingMove {
                    losingMoveHighlight(losing, layout: layout)
                } else if let options {
                    selectionMarks(options, layout: layout)
                }
            }
            .frame(width: geometry.size.width, height: geometry.size.height, alignment: .topLeading)
            .coordinateSpace(.named(Self.space))
            .allowsHitTesting(review == nil && !game.isAutoplaying && !game.isWon)
        }
    }

    // MARK: - Drawing

    private func slots(_ layout: BoardLayout) -> some View {
        let piles = (0..<Board.freeCellCount).map(Pile.freeCell)
            + (0..<Board.foundationCount).map(Pile.foundation)
            + (0..<Board.cascadeCount).map(Pile.cascade)
        return ForEach(piles, id: \.self) { pile in
            let rect = layout.slotRect(pile)
            let position = layout.stackPosition(pile)
            // In a side stack, the slot is opaque and above the pile before it, so an empty
            // pile does not seem to hold the card of the pile before it.
            let fill: AnyShapeStyle = position == nil
                ? AnyShapeStyle(.black.opacity(0.15))
                : AnyShapeStyle(Color(red: 0.0425, green: 0.34, blue: 0.17)) // Felt.color with 15% black
            // The "A" goes in the part of the slot that shows.
            let markHeight = layout.visibleRect(pile).height
            RoundedRectangle(cornerRadius: layout.cornerRadius)
                .fill(fill)
                .strokeBorder(.white.opacity(0.3), lineWidth: 1.5)
                .overlay(alignment: .top) {
                    if case .foundation = pile {
                        Text("A")
                            .font(.system(size: min(layout.cardSize.width * 0.4, markHeight * 0.7),
                                          weight: .semibold, design: .serif))
                            .foregroundStyle(.white.opacity(0.25))
                            .frame(height: markHeight)
                    }
                }
                .frame(width: rect.width, height: rect.height)
                .position(x: rect.midX, y: rect.midY)
                .zIndex(position.map { 300 + Double($0) * 20 - 0.5 } ?? -1)
        }
    }

    private func card(_ placed: PlacedCard, layout: BoardLayout) -> some View {
        let isDragged = drag?.isValid == true && drag?.cardIDs.contains(placed.card.id) == true
        let offset = isDragged ? drag!.translation : .zero
        var z = Double(placed.index)
        if let position = layout.stackPosition(placed.pile) {
            // In a side stack, each pile is above the pile before it, and above all columns.
            // A card that moved last does not go higher, because it would cover the next pile.
            z += 300 + Double(position) * 20
        } else if lastMovedCardIDs.contains(placed.card.id) {
            z += 100
        }
        if isDragged { z += 1000 }

        // While cards are selected, only the places they can go to have marks.
        let status = options?.selection == nil ? options?.status(of: source(placed)) : nil

        return CardView(card: placed.card, cornerRadius: layout.cornerRadius)
            .accessibilityValue(status.map { "Can move: \($0.name)" } ?? "")
            .frame(width: layout.cardSize.width, height: layout.cardSize.height)
            .overlay(alignment: .topTrailing) {
                if let status {
                    // The mark fits in the part of a covered card that shows.
                    let size = min(layout.cardSize.width * 0.36, stripHeight(placed, layout: layout) * 0.9)
                    StatusSymbol(status: status)
                        .font(.system(size: size * 0.85))
                        .frame(width: size, height: size)
                        .padding(.trailing, layout.cardSize.width * 0.04)
                        .accessibilityHidden(true)
                }
            }
            .shadow(color: .black.opacity(isDragged ? 0.45 : 0.25), radius: isDragged ? 8 : 1.5, y: isDragged ? 4 : 1)
            .contentShape(RoundedRectangle(cornerRadius: layout.cornerRadius))
            .onTapGesture {
                if let options { options.toggle(source(placed)) } else { game.autoMove(from: placed.pile, index: placed.index) }
            }
            .gesture(dragGesture(for: placed, layout: layout))
            .position(x: placed.frame.midX + offset.width, y: placed.frame.midY + offset.height)
            .zIndex(z)
    }

    /// The card and the cards on it.
    private func source(_ placed: PlacedCard) -> MoveOptions.Source {
        .init(pile: placed.pile, count: board.cards(in: placed.pile).count - placed.index)
    }

    /// The height of the part of a card that shows.
    private func stripHeight(_ placed: PlacedCard, layout: BoardLayout) -> CGFloat {
        guard case .cascade(let column) = placed.pile else { return layout.visibleRect(placed.pile).height }
        let count = board.cascades[column].count
        return placed.index == count - 1 ? layout.cardSize.height : layout.overlap(cardCount: count)
    }

    /// A blue frame around the selected cards, and a mark on each place they can go to.
    /// A tap on a marked place does the move.
    @ViewBuilder
    private func selectionMarks(_ options: MoveOptions, layout: BoardLayout) -> some View {
        if let selection = options.selection {
            let lineWidth = highlightLineWidth(layout)
            cardFrame(ofLast: selection.count, in: selection.pile, color: .blue, layout: layout)
            ForEach(options.selectedOptions, id: \.move) { option in
                let target = targetRect(option.move.to, layout: layout)
                RoundedRectangle(cornerRadius: layout.cornerRadius)
                    .strokeBorder(option.status.color, lineWidth: lineWidth)
                    .overlay {
                        StatusSymbol(status: option.status)
                            .font(.system(size: min(layout.cardSize.width * 0.45, target.height * 0.8)))
                    }
                    .contentShape(Rectangle())
                    .frame(width: target.width, height: target.height)
                    .onTapGesture { game.perform(option.move) }
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("\(board.description(of: option.move)): \(option.status.name)")
                    .accessibilityAddTraits(.isButton)
                    .position(x: target.midX, y: target.midY)
                    .zIndex(901)
            }
        }
    }

    @ViewBuilder
    private func targetHighlight(_ layout: BoardLayout) -> some View {
        if let drag, drag.targetIsLegal, let target = drag.target {
            let rect = targetRect(target, layout: layout)
            RoundedRectangle(cornerRadius: layout.cornerRadius)
                .strokeBorder(.yellow, lineWidth: 3)
                .frame(width: rect.width, height: rect.height)
                .position(x: rect.midX, y: rect.midY)
                .zIndex(900)
                .allowsHitTesting(false)
        }
    }

    /// A frame around the cards that move, and a dashed frame around the place they go to.
    /// The frames are outside the cards, so they do not cover the ranks. Ring 1 touches the card.
    private func moveHighlight(_ move: Move, color: Color, ring: CGFloat, layout: BoardLayout) -> some View {
        let lineWidth = highlightLineWidth(layout)
        let inset = -ring * lineWidth
        let shape = RoundedRectangle(cornerRadius: layout.cornerRadius - inset)
        let source = rect(ofLast: move.count, in: move.from, layout: layout).insetBy(dx: inset, dy: inset)
        let target = targetRect(move.to, layout: layout).insetBy(dx: inset, dy: inset)
        return ZStack(alignment: .topLeading) {
            shape.strokeBorder(color, lineWidth: lineWidth)
                .frame(width: source.width, height: source.height)
                .position(x: source.midX, y: source.midY)
            shape.strokeBorder(color, style: StrokeStyle(lineWidth: lineWidth, dash: [lineWidth * 2, lineWidth * 1.3]))
                .frame(width: target.width, height: target.height)
                .position(x: target.midX, y: target.midY)
        }
        .zIndex(900)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    /// A red frame around the cards of the losing move, in their new place. There is no frame if
    /// they went on to a foundation by themselves.
    @ViewBuilder
    private func losingMoveHighlight(_ losing: Coach.LosingMove, layout: BoardLayout) -> some View {
        let pile = losing.move.to
        if board.cards(in: pile).suffix(losing.cards.count) == losing.cards[...] {
            cardFrame(ofLast: losing.cards.count, in: pile, color: .red, layout: layout)
        }
    }

    /// A frame on the outside of the last `cardCount` cards of `pile`.
    private func cardFrame(ofLast cardCount: Int, in pile: Pile, color: Color, layout: BoardLayout) -> some View {
        let lineWidth = highlightLineWidth(layout)
        let rect = rect(ofLast: cardCount, in: pile, layout: layout).insetBy(dx: -lineWidth, dy: -lineWidth)
        return RoundedRectangle(cornerRadius: layout.cornerRadius + lineWidth)
            .strokeBorder(color, lineWidth: lineWidth)
            .frame(width: rect.width, height: rect.height)
            .position(x: rect.midX, y: rect.midY)
            .zIndex(900)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }

    private func highlightLineWidth(_ layout: BoardLayout) -> CGFloat {
        max(2, min(4, layout.cardSize.width * 0.04))
    }

    /// The rectangle around the last `cardCount` cards of `pile`.
    private func rect(ofLast cardCount: Int, in pile: Pile, layout: BoardLayout) -> CGRect {
        guard case .cascade(let column) = pile else { return layout.visibleRect(pile) }
        let count = board.cascades[column].count
        return layout.cardRect(cascade: column, index: max(0, count - cardCount), count: count)
            .union(layout.cardRect(cascade: column, index: max(0, count - 1), count: count))
    }

    /// The rectangle of the card that the dragged cards will go on, or of the empty pile.
    private func targetRect(_ pile: Pile, layout: BoardLayout) -> CGRect {
        guard case .cascade(let column) = pile else { return layout.visibleRect(pile) }
        let count = board.cascades[column].count
        return layout.cardRect(cascade: column, index: max(0, count - 1), count: count)
    }

    private func placedCards(_ layout: BoardLayout) -> [PlacedCard] {
        var result: [PlacedCard] = []
        for (i, card) in board.freeCells.enumerated() {
            if let card {
                result.append(PlacedCard(card: card, pile: .freeCell(i), index: 0, frame: layout.slotRect(.freeCell(i))))
            }
        }
        for (i, pile) in board.foundations.enumerated() {
            for (j, card) in pile.enumerated() {
                result.append(PlacedCard(card: card, pile: .foundation(i), index: j, frame: layout.slotRect(.foundation(i))))
            }
        }
        for (i, column) in board.cascades.enumerated() {
            for (j, card) in column.enumerated() {
                let frame = layout.cardRect(cascade: i, index: j, count: column.count)
                result.append(PlacedCard(card: card, pile: .cascade(i), index: j, frame: frame))
            }
        }
        return result
    }

    // MARK: - Dragging

    private func dragGesture(for placed: PlacedCard, layout: BoardLayout) -> some Gesture {
        DragGesture(minimumDistance: 4, coordinateSpace: .named(Self.space))
            .onChanged { value in
                if drag == nil {
                    drag = startDrag(placed)
                    options?.select(source(placed))
                }
                guard var state = drag, state.isValid else { return }
                state.translation = value.translation
                let frame = placed.frame.offsetBy(dx: value.translation.width, dy: value.translation.height)
                let target = layout.dropTarget(for: frame).flatMap { $0 == state.source ? nil : $0 }
                state.target = target
                state.targetIsLegal = target.map {
                    game.board.validate(Move(from: state.source, to: $0, count: state.count)) == nil
                } ?? false
                drag = state
            }
            .onEnded { _ in
                guard let state = drag else { return }
                if state.isValid, let target = state.target,
                   game.perform(Move(from: state.source, to: target, count: state.count)) {
                    withAnimation(GameModel.moveAnimation) { drag = nil }
                } else {
                    withAnimation(.spring(duration: 0.3)) { drag = nil }
                }
            }
    }

    private func startDrag(_ placed: PlacedCard) -> DragState {
        let cards = game.board.cards(in: placed.pile)
        let count = cards.count - placed.index
        let ids = Set(cards.suffix(count).map(\.id))
        var isValid = true
        switch placed.pile {
        case .foundation:
            isValid = false
        case .cascade(let column):
            if !game.board.isSequence(cascade: column, from: placed.index) {
                isValid = false
                game.refuse(.notASequence)
            }
        case .freeCell:
            break
        }
        return DragState(source: placed.pile, count: count, cardIDs: ids, isValid: isValid)
    }
}
