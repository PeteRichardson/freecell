# FreeCell

A solitaire game played on Microsoft-numbered deals with the standard Wikipedia rules.

## Language

**Deal**:
A numbered start layout of the 52 cards, from 1 to 32000, as in the Microsoft FreeCell numbering.
_Avoid_: Board (for the start layout), seed, puzzle

**Game**:
One play of a deal, from the start layout to a win or until the player abandons it.
_Avoid_: Round, session, hand

**Solver effort**:
The number of positions a fixed FreeCell solver examines before it finds a solution to a deal.
_Avoid_: Iterations, difficulty score

**Winnable position**:
A position from which at least one series of legal moves wins the game.
_Avoid_: Alive, solvable (use that for a deal)

**Lost position**:
A position from which no series of legal moves wins the game, although legal moves can remain.
_Avoid_: Dead, stuck (a player can be stuck in a winnable position)

**Review**:
An examination of the player's game that finds the losing move and shows moves that win.
_Avoid_: Analysis, replay, hint

**Coach**:
An option that examines the game after each move, tells the player if the position is winnable or lost, and warns after the losing move. When the player asks (Show Moves), it also marks each legal move as winnable or lost.
_Avoid_: Hint, tutor, assistant

**Losing move**:
The move that changed a winnable position into a lost position. A game has at most one.
_Avoid_: Mistake, blunder

**Difficulty**:
How hard a deal is, as one of Easy, Medium or Hard: the third of the deals, sorted by solver effort, that contains the deal. Every deal has one fixed difficulty, and the player's setting selects the difficulty of the next deal.
_Avoid_: Level, mode, band
