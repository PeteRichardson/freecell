import SwiftUI

/// The controls and the text of a game review. It takes the place of the toolbar.
struct ReviewBar: View {
    let review: GameReview
    /// True on a narrow screen, where the text needs more lines.
    let isCompact: Bool
    /// True on a short screen, where the text goes between the buttons.
    let isShort: Bool
    let close: () -> Void
    let playFromHere: () -> Void

    var body: some View {
        VStack(spacing: 6) {
            HStack {
                Button(action: close) { Label("Close Review", systemImage: "xmark") }
                    .keyboardShortcut(.cancelAction)
                if isShort { text } else { Spacer() }
                Button(action: review.goBack) { Label("Back", systemImage: "chevron.left") }
                    .keyboardShortcut(.leftArrow, modifiers: [])
                    .disabled(!review.canGoBack)
                Button(action: review.goForward) { Label("Next", systemImage: "chevron.right") }
                    .keyboardShortcut(.rightArrow, modifiers: [])
                    .disabled(!review.canGoForward)
                Button(action: playFromHere) { Label("Play from Here", systemImage: "play.fill") }
                    .disabled(review.continuation == nil)
            }
            if !isShort { text }
        }
        .buttonStyle(.bordered)
        .tint(.white)
        .foregroundStyle(.white)
        .padding(.horizontal, 16)
        .padding(.vertical, 8)
    }

    private var text: some View {
        VStack(spacing: 2) {
            HStack(spacing: 8) {
                if review.finding == nil {
                    ProgressView().controlSize(.small)
                }
                Text(review.summary)
                    .font(.headline)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
            }
            // The space for the text does not change, so the board does not move between steps.
            Text(review.detail)
                .font(.callout)
                .lineLimit(isCompact && !isShort ? 3 : 2, reservesSpace: true)
                .minimumScaleFactor(0.7)
        }
        .multilineTextAlignment(.center)
        .frame(maxWidth: .infinity)
    }
}
