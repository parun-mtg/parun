# A guess at a secret number offers only the numbers it could be

- **Question**: The Toymaker's Trap has you secretly choose a number between 1
  and 5 "that hasn't been chosen", then "an opponent guesses which number you
  chose". May the opponent guess a number an earlier upkeep already revealed,
  known to be wrong, to lose less life?
- **Rules**: CR 608.2d; CR of 2026-11-06. The card's rulings (2023-10-13) say
  how to choose secretly and that a Trap that returns has no memory, and
  nothing of the guess.
- **Decision**: No. The guess offers the numbers that could have been chosen:
  those from 1 to 5 not chosen for that Trap before. With one left, nothing is
  asked and the guess is right.
- **Rejected**: Any number from 1 to 5. The card bounds the choice and never
  the guess, so what keeps a guess of 0 out, which would cost nothing, is CR
  608.2d's bar on an impossible option, and that bars a number already chosen
  alike.
- **Site**: `Parun.Engine.Resolve.Arms.Zones`'s `guess`, proved by the scenario
  `the-toymakers-trap-drains-a-wrong-guesser-the-number-they-guessed`.
- **Issue**: #14118.
