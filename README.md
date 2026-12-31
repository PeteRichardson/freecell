<p align="center">
  <a href="LICENSE"><img src="https://img.shields.io/github/license/PeteRichardson/freecell" alt="License"></a>
</p>

# FreeCell

> _Classic FreeCell solitaire for iPad, iPhone and Mac. No ads, no purchases._

<p align="center">
  <img src="docs/images/ipad-landscape.png" alt="FreeCell on an iPad in landscape, at the start of game #1, a Medium deal" width="800">
</p>

FreeCell is a SwiftUI app that plays the standard FreeCell game from
[Wikipedia](https://en.wikipedia.org/wiki/FreeCell): four free cells, four foundations and
eight columns, built down in alternate colours. It is for people who want to play FreeCell
without the ads and in-app purchases of the App Store versions. The game numbers use the
Microsoft deal algorithm, so "Game #617" is the same deal as in other FreeCell programs.
The app is not on the App Store. You build it from source and install it with Xcode.

<!-- 🖊 TODO: Set project status — delete the others:
> **Status:** Active development.
> **Status:** Stable — the game is complete; only bug fixes are planned.
> **Status:** Personal project — use at your own risk.
-->

---

## Table of Contents

- [Features](#features)
- [Prerequisites](#prerequisites)
- [Installation](#installation)
- [Quick Start](#quick-start)
- [Controls](#controls)
- [Debug launch arguments](#debug-launch-arguments)
- [Known Limitations](#known-limitations)
- [Contributing](#contributing)
- [License](#license)

---

## Features

- **Standard rules, enforced** — the app refuses an illegal move, puts the cards back, and
  shows a short message that tells why (for example, not enough free cells for the sequence).
- **Supermoves** — move a sequence as one move. The largest size is
  (empty free cells + 1) × 2^(empty columns). An empty target column does not count.
- **Safe automatic moves** — a card goes to its foundation by itself when no other card can
  need it.
- **Microsoft deal numbers** — deals 1 to 32000, without the unsolvable deal #11982.
- **Easy, Medium and Hard games** — each deal has a fixed difficulty, from how much work a
  solver needs to solve it. A new game is a random deal of the difficulty you select. The
  default is Easy, and iCloud syncs your selection to your other devices.
- **Game review** — when you are stuck, **Review** tells you if you can still win. If not, it
  shows the move that lost the game, next to a move that wins. Then you can step through the
  winning moves, and continue the game from any of them.
- **Coach** — an option that helps you on each move. A light at the top tells you if you can
  still win. When a move loses the game, the coach marks it at once and offers to undo it. If
  you need more help, **Show Moves** marks each legal move as winnable or lost. The coach is off
  by default.
- **Undo** for each move, and a confirmation before **New Game** abandons a game in progress.
- **Victory screen** with falling suit symbols.
- **Portrait and landscape** — on a wide, short screen (an iPhone in landscape), the free
  cells and foundations move to the sides, so that the columns have more height.
- **A real Mac app** — the same SwiftUI code runs as a native macOS app, with a resizable
  window and menu bar commands: **New Game** (⌘N), **Review Game** (⌘R), **Coach**,
  **Show Moves** (⌘L), **Undo** (⌘Z) and a **Difficulty** menu.
- **Traditional card art** — English-pattern court cards (CC0).

---

## Prerequisites

- **Xcode**: the project uses Swift 6 and the Xcode 16 project format. It is built and tested
  with Xcode 27.2.
- **Runs on**: iPadOS 17 or iOS 17 or later, on iPad and iPhone, and macOS 14 or later.
- **Apple ID** in Xcode, to sign the app for your own device.

---

## Installation

```sh
git clone https://github.com/PeteRichardson/freecell.git
open freecell/FreeCell.xcodeproj
```

Select the `FreeCell` scheme and your iPad, **My Mac** or a simulator, then press ⌘R.

To install on your own device, select your team under *Signing & Capabilities* for the
`FreeCell` target. The app uses the iCloud key-value store to sync the difficulty setting, so
signing needs a paid Apple Developer Program membership. With a free Apple ID, remove the
iCloud capability (the `CODE_SIGN_ENTITLEMENTS` setting) first: the setting is then kept on
the device only. On iPad and iPhone, the app then stops after 7 days.

Command line:

```sh
# iPad simulator
xcodebuild -project FreeCell.xcodeproj -scheme FreeCell -configuration Release \
  -destination 'platform=iOS Simulator,name=iPad Pro 13-inch (M5)' build

# Mac
xcodebuild -project FreeCell.xcodeproj -scheme FreeCell -configuration Release \
  -destination 'platform=macOS' -allowProvisioningUpdates build
```

---

## Quick Start

The app starts with a new random deal at the selected difficulty (Easy the first time). The
game number, its difficulty and the move count show at the top, for example
"Game #617 · Hard".
The four empty slots on the left are the free cells. The four slots with an "A" are the
foundations, which you build up from ace to king in one suit.

To start, tap the bottom card of a column. The app moves it to the best legal place.
To win, move all 52 cards to the foundations.

On a Mac, the game is in one window. Closing the window quits the app.

<p align="center">
  <img src="docs/images/mac.png" alt="FreeCell on a Mac, at the start of game #1, a Medium deal" width="600">
</p>

---

## Controls

On a Mac, a click is the same as a tap.

| Input | Effect |
|-------|--------|
| Tap a card | Moves the card, and the cards on it, to the best legal place: a foundation first, then a column, then a free cell |
| Drag a card or sequence | Moves it to the pile below it. A yellow frame shows a legal place to drop. An illegal drop goes back with a message |
| **New Game** (tap) | Starts a new random deal at the selected difficulty. During a game, it asks "Abandon this game?" first |
| **New Game** (touch and hold; on a Mac, the arrow) | Opens a menu to select Easy, Medium or Hard, and to turn the **Coach** on or off. The current game does not change; the next new game uses the selection |
| **Undo** | Reverses the last move. Not available during automatic moves |
| **Review** | Examines the game so far and opens the review. The current game does not change |

With the coach on:

| Light | Meaning |
|-------|---------|
| Green check mark | *Winnable*: you can still win |
| Red cross | *Lost*: no moves win from here. After the move that lost the game, a red frame shows the cards that moved, and **Undo Move** takes the move back |
| Gray question mark | *Not known*: the position is too hard to check quickly |
| Gray dots | *Checking*: the answer needs more time than usual |

On a narrow screen (iPhone, small iPad), only the symbol shows.

**Show Moves** puts the same symbols on the cards that can move, and tells you how many of the
legal moves can still win. A card has a green check mark if at least one of its moves can win.

| Input, while the marks show | Effect |
|-------|--------|
| Tap a marked card | Selects the card and the cards on it, with a blue frame, and marks each place they can go to |
| Tap a marked place | Moves the cards there. Then the marks go away |
| Drag a card | Moves it as usual, and shows the marks for that card |
| **Hide Moves** (Esc) | Removes the marks |

Empty free cells are all the same, so only the first one has a mark. The same is true for empty
columns.

In a review:

| Input | Effect |
|-------|--------|
| **Next**, **Back** (→ and ← on a keyboard) | Shows the winning moves one at a time. A solid frame shows the cards that move, and a dashed frame shows where they go. Yellow is a winning move; red is your move that lost the game |
| **Play from Here** | Continues the game from the position on the screen. **Undo** still goes back to the start |
| **Close Review** (Esc) | Goes back to the game as it was |

On a narrow screen (iPhone), the buttons show only their icons.

On a Mac, the menu bar has the same commands:

| Menu command | Shortcut |
|--------------|----------|
| File > New Game | ⌘N |
| File > Review Game | ⌘R |
| File > Coach (on or off) | — |
| File > Show Moves | ⌘L |
| Edit > Undo | ⌘Z |
| Difficulty > Easy, Medium, Hard | — |

---

## Debug launch arguments

Debug builds accept two launch arguments. Set them in the scheme, under *Run > Arguments*.

| Argument | Effect |
|----------|--------|
| `-deal 617` | Starts the given Microsoft deal |
| `-nearlyWon` | Starts a game that wins at once, to show the victory screen |

---

## Known Limitations

- **No saved game**: the app does not save the game. If the app stops, the next launch
  starts a new deal.
- **No statistics**: the app does not count wins.
- **A review can have no exact answer**: the solver stops after 500,000 positions. For a few
  hard positions, the review then gives a range of moves, or no answer. The moves it shows win,
  but they are not always the shortest solution.
- **The coach has a lower limit**: it stops after 100,000 positions, because it works after
  each move. If it shows *Not known*, a review can still find the answer.
- **No deal selection in the app**: you can choose a deal number only with the `-deal`
  launch argument in a debug build.
- **Not tested on a real iPad or iPhone**: the app is tested in the iPad and iPhone
  simulators and on a Mac.
- **No UI tests on a Mac**: the UI tests are for iPad and iPhone only. On a Mac, run the unit
  tests with `-only-testing:FreeCellTests`.
- **Small cards on iPhone**: eight columns on an iPhone screen give small cards.

<!-- 🖊 TODO: Review and expand. -->

---

## Contributing

```sh
git clone https://github.com/PeteRichardson/freecell.git
cd freecell
xcodebuild -scheme FreeCell -destination 'platform=iOS Simulator,name=iPad Pro 13-inch (M5)' test
```

Or press ⌘U in Xcode. The scheme runs the unit tests (Swift Testing) and the UI tests (XCTest).
On a Mac, run the unit tests only:

```sh
xcodebuild -scheme FreeCell -destination 'platform=macOS' -only-testing:FreeCellTests test
```

| Path | Contents |
| --- | --- |
| `FreeCell/Model/Board.swift` | The rules: legal moves, supermoves, safe automatic moves |
| `FreeCell/Model/Deal.swift` | Microsoft-numbered deals |
| `FreeCell/Model/Difficulty.swift` | The difficulty of each deal, read from `FreeCell/DealDifficulty.txt` |
| `FreeCell/Model/DifficultySetting.swift` | The selected difficulty, synced with iCloud |
| `FreeCell/Model/Solver.swift` | Finds out if a position still has a win, and the moves that win. |
| `FreeCell/Model/GameReview.swift` | Finds the move that lost a game, and steps through the winning moves |
| `FreeCell/Model/Coach.swift` | Examines the game after each move and warns about the losing move |
| `FreeCell/Model/MoveOptions.swift` | Finds the legal moves and which of them can win, for Show Moves |
| `FreeCell/Model/GameModel.swift` | Game state, undo, automatic moves |
| `FreeCell/Views/GameCommands.swift` | Menu bar commands: New Game, Review Game, Coach, Show Moves, Undo, Difficulty |
| `FreeCell/Views/BoardLayout.swift` | Card positions for each screen size and orientation |
| `FreeCell/Views/` | Other SwiftUI views: drag and drop, review, victory screen |
| `FreeCellTests/` | Unit tests of the rules, the game model and the layout |
| `FreeCellUITests/` | UI tests: tap, drag, illegal drag, New Game confirmation, landscape, review, coach, Show Moves |
| `scripts/rate_deals.sh` | Makes `FreeCell/DealDifficulty.txt` again with [Freecell Solver](https://fc-solve.shlomifish.org) (about 1 minute). See the script for its build needs |
| `scripts/make_assets.sh` | Makes the card images from the SVG files (needs `librsvg`: `brew install librsvg`) |

The words the code uses are in [GLOSSARY.md](GLOSSARY.md), and the reasons for the deal
ratings are in [docs/adr](docs/adr).

Please open an issue before you start a large change.

---

## License

The code is licensed under the **MIT License** — see [LICENSE](LICENSE) for details.

The card images are the "English pattern" playing cards by Dmitry Fomin, from
[Wikimedia Commons](https://commons.wikimedia.org/wiki/Category:SVG_English_pattern_playing_cards).
They are released under CC0 (public domain).

The deal difficulties come from [Freecell Solver](https://fc-solve.shlomifish.org) by Shlomi
Fish (MIT License), which `scripts/rate_deals.sh` runs. The app does not contain Freecell Solver.
