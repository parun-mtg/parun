# What the lowest collector number is

- **Question**: First Come, First Served gives first strike to the creature in
  combat with the lowest collector number. How do `64★`, `12a`, The List's
  `10E-5` and a number of letters alone compare?
- **Rules**: CR 109.3, 213.1a (CR of 2026-11-06): a collector number is a
  number printed below the text box. The card has no ruling.
- **Decision**: By the last run of digits: 64, 12 and 5. One with no digit, and
  a creature with no printing, has no number, which is never the lowest. Each
  creature tied for the lowest has first strike.
- **Rejected**: The whole text in alphabetical order, which puts 100 before 12.
  No number as the lowest of all: nothing is printed to compare. The first run
  for `10E-5`: that is the set's code.
- **Site**: `Parun.Types.PrintingIdentity.numeral`. Proved by
  `Parun.PrintingSpec`'s "a collector number is its last run of digits, and none
  without one" and the scenario
  `first-come-first-served-gives-first-strike-to-the-lowest-collector-numbers-in-combat`.
- **Issue**: #16879.
