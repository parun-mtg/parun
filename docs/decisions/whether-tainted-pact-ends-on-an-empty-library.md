# Whether Tainted Pact ends on an empty library

- **Question**: Tainted Pact repeats "until you put a card into your hand or
  you exile two cards with the same name". A player who declines every card
  of a library with no repeated name runs it out with neither having
  happened. Does the process end, or is the game a draw?
- **Rules**: CR 608.2c, 609.3, 104.4b, 701.57b; CR of 2026-11-06. The card has no
  ruling on an empty library.
- **Decision**: The process ends. A run that exiles nothing does only as much
  as possible (CR 609.3), and a process that can no longer do anything is not
  repeated.
- **Rejected**: Repeating the empty process forever, a mandatory loop and so a
  draw (CR 104.4b): it reads the stopping conditions as the only way out,
  where CR 701.57b completes a discover whose "exile until" ran the library
  out.
- **Site**: `data/cards/tainted-pact.json`'s repeat condition, which asks for
  an exiled card this run. Proved by the scenario
  `tainted-pact-ends-when-it-exiles-the-last-card-of-your-library`.
- **Issue**: #12998.
