import SwiftUI

struct GameView: View {
    @State private var setting: DifficultySetting
    @State private var game: GameModel
    @AppStorage("coach") private var isCoachOn = false
    @State private var isConfirmingNewGame = false
    /// The review of the current game, while it is open.
    @State private var review: GameReview?
    #if os(iOS)
    @Environment(\.horizontalSizeClass) private var sizeClass
    /// A narrow screen, such as an iPhone in portrait.
    private var isCompact: Bool { sizeClass == .compact }
    @Environment(\.verticalSizeClass) private var verticalSizeClass
    /// A short screen, such as an iPhone in landscape.
    private var isShort: Bool { verticalSizeClass == .compact }
    #else
    private let isCompact = false
    private let isShort = false
    #endif

    init() {
        let setting = DifficultySetting()
        _setting = State(initialValue: setting)
        _game = State(initialValue: GameModel.forLaunch(difficulty: setting.difficulty))
    }

    var body: some View {
        VStack(spacing: 0) {
            toolbar
            BoardView(game: game, review: review)
                .padding(.horizontal, 8)
                .padding(.bottom, 4)
        }
        .background(Felt().ignoresSafeArea())
        .overlay(alignment: .bottom) { messageBanner }
        // On a short screen, the columns go down to the bottom, so the warning covers the title and no cards.
        .overlay(alignment: isShort ? .top : .bottom) { coachBanner }
        .overlay {
            if game.isWon {
                VictoryView(dealNumber: game.dealNumber, difficulty: game.difficulty, moveCount: game.moveCount) {
                    startNewGame()
                }
                .transition(.opacity)
            }
        }
        .animation(.easeInOut(duration: 0.5).delay(game.isWon ? 0.4 : 0), value: game.isWon)
        .sensoryFeedback(.error, trigger: game.refusedMoveCount)
        .sensoryFeedback(.warning, trigger: game.coach?.losingMove) { _, losing in losing != nil }
        .sensoryFeedback(.success, trigger: game.isWon) { _, won in won }
        .onChange(of: isCoachOn, initial: true) { game.isCoachOn = isCoachOn }
        .alert("Abandon this game?", isPresented: $isConfirmingNewGame) {
            Button("New Game", role: .destructive, action: startNewGame)
            Button("Keep Playing", role: .cancel) {}
        } message: {
            Text("This game is not finished. If you start a new game, you lose your progress.")
        }
        .focusedSceneValue(\.gameActions, GameActions(
            canUndo: review == nil && game.canUndo,
            canReview: review == nil && game.canReview,
            difficulty: $setting.difficulty,
            isCoachOn: $isCoachOn,
            canShowMoves: review == nil && game.canShowMoves,
            isShowingMoves: game.isShowingMoves,
            newGame: requestNewGame,
            undo: game.undo,
            review: startReview,
            toggleMoves: game.toggleMoves
        ))
    }

    @ViewBuilder
    private var toolbar: some View {
        // A narrow screen (iPhone) has room for the button icons only.
        if let review {
            let bar = ReviewBar(review: review, isCompact: isCompact, isShort: isShort, close: closeReview) {
                game.play(from: review)
                closeReview()
            }
            if isCompact || isShort { bar.labelStyle(.iconOnly) } else { bar }
        } else if isCompact {
            toolbarContent.labelStyle(.iconOnly)
        } else {
            // On a small iPad or in a small window, the text of the buttons does not always fit.
            ViewThatFits(in: .horizontal) {
                toolbarContent
                toolbarContent.labelStyle(.iconOnly)
            }
        }
    }

    private var toolbarContent: some View {
        HStack {
            newGameMenu
            Spacer()
            // On a narrow screen, the buttons of the coach need the space next to the title.
            let isStacked = isCompact && !isShort && game.isCoachOn
            let layout = isStacked ? AnyLayout(VStackLayout(spacing: 0)) : AnyLayout(HStackLayout())
            layout {
                // On a narrow screen, the title becomes smaller before it is cut.
                Text(title)
                    .font(.headline)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                HStack {
                    Text("Moves: \(game.moveCount)")
                        .font(.headline.monospacedDigit())
                        .lineLimit(1)
                    if let coach = game.coach {
                        // The width does not change with the text, so the title does not move.
                        CoachLight(status: coach.status)
                            .frame(minWidth: isCompact ? nil : 120, alignment: .leading)
                            .padding(.leading, isCompact ? 0 : 16)
                    }
                }
                .padding(.leading, isStacked ? 0 : isCompact ? 8 : 16)
            }
            // On a short screen, the banner of the coach takes the place of the title.
            .opacity(isShort && hasCoachBanner ? 0 : 1)
            Spacer()
            if game.isCoachOn {
                Button(action: game.toggleMoves) {
                    Label(game.isShowingMoves ? "Hide Moves" : "Show Moves", systemImage: game.isShowingMoves ? "eye.slash" : "eye")
                }
                .disabled(!game.canShowMoves)
            }
            Button(action: startReview) {
                Label("Review", systemImage: "magnifyingglass")
            }
            .disabled(!game.canReview)
            Button(action: game.undo) {
                Label("Undo", systemImage: "arrow.uturn.backward")
            }
            .disabled(!game.canUndo)
        }
        .buttonStyle(.bordered)
        .tint(.white)
        .foregroundStyle(.white)
        .padding(.horizontal, 16)
        .padding(.vertical, 8)
    }

    /// A tap starts a new game. A long press opens the menu, where the player selects the
    /// difficulty of the next new game, and turns the coach on or off. A change of difficulty does
    /// not change the current game.
    private var newGameMenu: some View {
        Menu {
            Picker("Difficulty", selection: $setting.difficulty) {
                ForEach(Difficulty.allCases) { difficulty in
                    Text(difficulty.name).tag(difficulty)
                }
            }
            Button(action: requestNewGame) {
                Label("New \(setting.difficulty.name) Game", systemImage: "rectangle.stack.badge.plus")
            }
            Divider()
            Toggle("Coach", isOn: $isCoachOn)
        } label: {
            Label("New Game", systemImage: "rectangle.stack.badge.plus")
        } primaryAction: {
            requestNewGame()
        }
    }

    /// The deal number and its difficulty, for example "Game #617 · Hard".
    private var title: String {
        let number = "Game #\(String(game.dealNumber))"
        guard let difficulty = game.difficulty else { return number }
        return "\(number) · \(difficulty.name)"
    }

    private var hasCoachBanner: Bool { game.coach?.losingMove != nil || game.isShowingMoves }

    @ViewBuilder
    private var coachBanner: some View {
        if review == nil, let coach = game.coach {
            Group {
                if coach.losingMove != nil {
                    LosingMoveBanner(canUndo: game.canUndo, undo: game.undo, dismiss: coach.dismiss)
                } else if let options = coach.options {
                    MoveOptionsBanner(options: options, close: coach.hideMoves)
                }
            }
            // Above the place of the message banner, because both can show.
            .padding(.bottom, isShort ? 0 : 72)
            .padding(.top, isShort ? 4 : 0)
            .transition(.move(edge: isShort ? .top : .bottom).combined(with: .opacity))
        }
    }

    @ViewBuilder
    private var messageBanner: some View {
        if let message = game.message {
            Text(message)
                .font(.callout.weight(.medium))
                .padding(.horizontal, 16)
                .padding(.vertical, 10)
                .background(.thinMaterial, in: Capsule())
                .padding(.bottom, 24)
                .transition(.move(edge: .bottom).combined(with: .opacity))
                .allowsHitTesting(false)
        }
    }

    private func requestNewGame() {
        if game.isInProgress {
            isConfirmingNewGame = true
        } else {
            startNewGame()
        }
    }

    private func startReview() {
        guard review == nil, game.canReview else { return }
        game.coach?.hideMoves()
        review = game.makeReview()
    }

    private func closeReview() {
        review?.cancel()
        withAnimation(GameModel.moveAnimation) { review = nil }
    }

    private func startNewGame() {
        closeReview()
        game.newGame(difficulty: setting.difficulty)
    }
}

/// The green cloth of a card table.
struct Felt: View {
    static let color = Color(red: 0.05, green: 0.40, blue: 0.20)

    var body: some View {
        RadialGradient(
            colors: [Color(red: 0.09, green: 0.52, blue: 0.27), Self.color, Color(red: 0.02, green: 0.25, blue: 0.12)],
            center: .center, startRadius: 50, endRadius: 1100
        )
    }
}

#Preview {
    GameView()
}
