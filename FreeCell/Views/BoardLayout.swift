import CoreGraphics

/// Where each pile and card goes on a board of a given size.
struct BoardLayout {
    /// Where the free cells and foundations go.
    enum Arrangement {
        /// In one row above the columns. Good for tall screens.
        case topRow
        /// In a stack on each side of the columns, so that the columns use the full height.
        /// The piles in a stack overlap, so that only the corner of a covered pile shows.
        /// Good for wide, short screens, such as an iPhone in landscape.
        case sides
    }

    static let cardAspect: CGFloat = 1.5
    /// The part of a covered card that shows, as a fraction of card height. It shows the corner index.
    static let preferredOverlap: CGFloat = 0.26
    static let minimumOverlap: CGFloat = 0.1
    /// The longest possible column: seven dealt cards, then a king down to a two.
    static let longestColumn = 19

    let size: CGSize
    let arrangement: Arrangement
    let cardSize: CGSize
    let gap: CGFloat
    private let originX: CGFloat
    private let topY: CGFloat
    private let cascadeY: CGFloat

    init(size: CGSize) {
        self.size = size
        let columns = CGFloat(Board.cascadeCount)
        // A column needs room for the first seven cards at the preferred overlap,
        // and for the longest column at the minimum overlap. The value is in card heights.
        let columnHeight = max(1 + 6 * Self.preferredOverlap, 1 + CGFloat(Self.longestColumn - 1) * Self.minimumOverlap)

        let topRowGap = max(4, min(16, size.width * 0.012))
        let topRowWidth = min(
            (size.width - topRowGap * (columns + 1)) / columns,
            (size.height - topRowGap * 3.5) / (Self.cardAspect * (1 + columnHeight))
        )
        // One stack of four piles on each side, with two gaps between a stack and the columns.
        // A short screen gets small gaps, because the width sets the card size.
        let sidesGap = max(4, min(16, size.height * 0.0125))
        let sidesWidth = min(
            (size.width - sidesGap * (columns + 3)) / (columns + 2),
            (size.height - sidesGap * 2) / (Self.cardAspect * columnHeight),
            (size.height - sidesGap * 2) / (Self.cardAspect * Self.stackHeight)
        )
        arrangement = sidesWidth > topRowWidth ? .sides : .topRow
        gap = arrangement == .sides ? sidesGap : topRowGap

        let width = max(10, arrangement == .sides ? sidesWidth : topRowWidth)
        cardSize = CGSize(width: width, height: width * Self.cardAspect)
        topY = gap
        switch arrangement {
        case .topRow:
            originX = (size.width - (width * columns + gap * (columns - 1))) / 2
            cascadeY = topY + cardSize.height + gap * 1.5
        case .sides:
            originX = (size.width - (width * (columns + 2) + gap * (columns + 3))) / 2
            cascadeY = topY
        }
    }

    /// The height of a side stack, in card heights: three covered piles and one full pile.
    static let stackHeight: CGFloat = 1 + CGFloat(Board.freeCellCount - 1) * preferredOverlap

    var cornerRadius: CGFloat { cardSize.width * 0.06 }

    private func columnX(_ column: Int) -> CGFloat {
        originX + CGFloat(column) * (cardSize.width + gap)
    }

    /// The position of a free cell or foundation in its side stack, from the top. Nil for the top row.
    func stackPosition(_ pile: Pile) -> Int? {
        guard arrangement == .sides else { return nil }
        switch pile {
        case .freeCell(let i), .foundation(let i): return i
        case .cascade: return nil
        }
    }

    /// The rectangle of the empty pile, or of its first card.
    func slotRect(_ pile: Pile) -> CGRect {
        switch (arrangement, pile) {
        case (.topRow, .freeCell(let i)):
            rect(x: columnX(i), y: topY)
        case (.topRow, .foundation(let i)):
            rect(x: columnX(Board.freeCellCount + i), y: topY)
        case (.topRow, .cascade(let i)):
            rect(x: columnX(i), y: cascadeY)
        case (.sides, .freeCell(let i)):
            rect(x: originX, y: stackY(i))
        case (.sides, .foundation(let i)):
            rect(x: sidesCascadeX(Board.cascadeCount - 1) + cardSize.width + gap * 2, y: stackY(i))
        case (.sides, .cascade(let i)):
            rect(x: sidesCascadeX(i), y: cascadeY)
        }
    }

    /// The part of a pile that the player sees. In a side stack, the next pile covers all but the top band.
    func visibleRect(_ pile: Pile) -> CGRect {
        let slot = slotRect(pile)
        guard let position = stackPosition(pile), position < Board.freeCellCount - 1 else { return slot }
        return CGRect(x: slot.minX, y: slot.minY, width: slot.width, height: cardSize.height * Self.preferredOverlap)
    }

    private func sidesCascadeX(_ column: Int) -> CGFloat {
        originX + cardSize.width + gap * 2 + CGFloat(column) * (cardSize.width + gap)
    }

    private func stackY(_ position: Int) -> CGFloat {
        topY + CGFloat(position) * cardSize.height * Self.preferredOverlap
    }

    private func rect(x: CGFloat, y: CGFloat) -> CGRect {
        CGRect(origin: CGPoint(x: x, y: y), size: cardSize)
    }

    /// The distance between cards in a column. Long columns get closer together so that they fit.
    func overlap(cardCount: Int) -> CGFloat {
        guard cardCount > 1 else { return 0 }
        let room = (size.height - gap - cascadeY - cardSize.height) / CGFloat(cardCount - 1)
        return max(cardSize.height * Self.minimumOverlap, min(cardSize.height * Self.preferredOverlap, room))
    }

    func cardRect(cascade column: Int, index: Int, count: Int) -> CGRect {
        slotRect(.cascade(column)).offsetBy(dx: 0, dy: CGFloat(index) * overlap(cardCount: count))
    }

    /// The pile under a dragged card: the one whose area overlaps the card most.
    func dropTarget(for frame: CGRect) -> Pile? {
        var zones: [(Pile, CGRect)] = []
        for i in 0..<Board.freeCellCount { zones.append((.freeCell(i), visibleRect(.freeCell(i)))) }
        for i in 0..<Board.foundationCount { zones.append((.foundation(i), visibleRect(.foundation(i)))) }
        for i in 0..<Board.cascadeCount {
            let top = slotRect(.cascade(i))
            zones.append((.cascade(i), CGRect(x: top.minX, y: top.minY, width: top.width, height: size.height - top.minY)))
        }

        var best: (pile: Pile, area: CGFloat)?
        for (pile, zone) in zones {
            let overlap = frame.intersection(zone.insetBy(dx: -gap / 2, dy: -gap / 2))
            guard !overlap.isNull else { continue }
            let area = overlap.width * overlap.height
            if area > (best?.area ?? 0) { best = (pile, area) }
        }
        return best?.pile
    }
}
