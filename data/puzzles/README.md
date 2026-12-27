# Puzzles

Each `.json` file here is a board to play out to a goal: "win this turn",
"survive until turn 3". It is a scenario file (`data/scenarios/README.md`) with
two more keys, both required:

- **`goal`** --- `{ "WinBy": 1 }`, met by winning before turn 1 ends, or
  `{ "SurviveTo": 3 }`, met as turn 3 begins, or by winning first. Any other
  result fails either, a draw included. The number is a turn number of the
  game, so an extra turn counts as one.
- **`brief`** --- what the player is told besides the goal, `""` for nothing.

Of a scenario's keys, `description` is the title, `timeline` is one full
solution, the opponent's decisions included, and `note` says why the
opponent's other defences fail too.

`parun scenario data/puzzles/NAME.json` tries a solution: the runner ignores
the two extra keys. It does not judge the goal; `Parun.PuzzleSpec` does, and
checks that neither passing nor casting and attacking with everything meets it
against the default bot.

The web client lists them on its Replays screen's Puzzles tab;
`?puzzle=NAME&at=0&branch` plays one, and without `branch` shows its solution.

## Writing one

- An original board, from real cards already in `data/cards/`: none synthetic,
  none with a random effect, none that searches, draws or shuffles. At most
  about eight nonland permanents a side.
- A `board` with exactly two seats, the solver first, and enough cards in each
  library that nobody decks before the goal's turn. Mark a creature that may
  attack `"ready": true`.
- The player sees only what their seat sees, so `brief` says anything hidden
  they need, the opponent's hand above all. It calls the other seat "your
  opponent": the client gives seats names of its own.
- No solution needs the opponent to err. Work their alternatives by hand and
  write them in `note`; beating the bot is evidence, not proof.
- A `SurviveTo` solution ends with a `check` at the goal's turn, which carries
  the run there.
