import SwiftUI

/// The light in the toolbar that tells if the game still has a win. The symbols are different, so
/// that the meaning does not depend on the color.
struct CoachLight: View {
    let status: Coach.Status

    var body: some View {
        Label {
            Text(status.name)
        } icon: {
            StatusSymbol(status: status)
        }
        .font(.headline)
        .lineLimit(1)
        .help(status.name)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Coach: \(status.name)")
        .accessibilityAddTraits(.isStaticText)
    }
}

/// The symbol for a status, in the toolbar and on the board.
struct StatusSymbol: View {
    let status: Coach.Status

    var body: some View {
        Image(systemName: status.symbol)
            .symbolRenderingMode(.palette)
            .foregroundStyle(.white, status.color)
    }
}

extension Coach.Status {
    var name: String {
        switch self {
        case .checking: "Checking"
        case .winnable: "Winnable"
        case .lost: "Lost"
        case .unknown: "Not known"
        }
    }

    var symbol: String {
        switch self {
        case .checking: "ellipsis.circle.fill"
        case .winnable: "checkmark.circle.fill"
        case .lost: "xmark.octagon.fill"
        case .unknown: "questionmark.circle.fill"
        }
    }

    var color: Color {
        switch self {
        case .checking, .unknown: .gray
        case .winnable: .green
        case .lost: .red
        }
    }
}

/// The text while the legal moves have marks.
struct MoveOptionsBanner: View {
    let options: MoveOptions
    let close: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            VStack(spacing: 0) {
                Text(options.summary)
                    .font(.callout.weight(.medium))
                if options.options?.isEmpty == false {
                    Text(options.selection == nil ? "Tap a marked card to see where it can go." : "Tap a marked place to move there.")
                        .font(.caption)
                }
            }
            .lineLimit(1)
            .minimumScaleFactor(0.7)
            Button(action: close) {
                Label("Hide Moves", systemImage: "xmark").labelStyle(.iconOnly)
            }
            .buttonStyle(.borderless)
            .tint(.primary)
            .keyboardShortcut(.cancelAction)
            // The button in the toolbar has the same name.
            .accessibilityHidden(true)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 8)
        .background(.regularMaterial, in: Capsule())
    }
}

/// The warning after the move that lost the game.
struct LosingMoveBanner: View {
    let canUndo: Bool
    let undo: () -> Void
    let dismiss: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            Text("That move lost the game.")
                .font(.callout.weight(.medium))
            Button("Undo Move", action: undo)
                .buttonStyle(.borderedProminent)
                .tint(.red)
                .disabled(!canUndo)
            Button(action: dismiss) {
                Label("Dismiss", systemImage: "xmark").labelStyle(.iconOnly)
            }
            .buttonStyle(.borderless)
            .tint(.primary)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 6)
        .background(.regularMaterial, in: Capsule())
    }
}
