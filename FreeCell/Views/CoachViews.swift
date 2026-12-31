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

/// The symbol for a status.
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
