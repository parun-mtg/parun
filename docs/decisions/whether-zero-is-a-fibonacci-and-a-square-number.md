# Whether zero is a Fibonacci and a square number

- **Question**: Zimone's Homework asks whether a life total is on the lazy
  caterer's sequence, a Fibonacci number or a square number. Which is 0, for a
  player who can't lose the game?
- **Rules**: None; the card says "You'll want to look these up"; CR of
  2026-11-06.
- **Decision**: 0 is a Fibonacci number (0, 1, 1, 2) and a square (0 times 0),
  and is not on the lazy caterer's sequence, whose first term is 1 piece for no
  cut. A negative total is none of the three.
- **Rejected**: A Fibonacci sequence starting from 1 and 1, as some define it.
- **Site**: `Parun.Engine.Condition.isNumber`.
- **Issue**: #16723.
