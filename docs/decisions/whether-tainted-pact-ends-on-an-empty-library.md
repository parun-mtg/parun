# Whether Tainted Pact ends on an empty library

- **Question**: Tainted Pact repeats "until you put a card into your hand or
  you exile two cards with the same name". A player who declines every card
  of a library with no repeated name runs it out with neither having
  happened. Does the process end, or is the game a draw? Helm of Obedience
  raises the same question where every milled card is exiled instead.
- **Rules**: CR 608.2c, 609.3, 104.4b, 701.57b; CR of 2026-11-06. The card has no
  ruling on an empty library. Helm of Obedience's 2008-10-01 ruling says its
  process "will never stop" and the entire library is exiled, and calls
  nothing a draw.
- **Decision**: The process ends. A run that exiles nothing does only as much
  as possible (CR 609.3), and a process that can no longer do anything is not
  repeated.
- **Rejected**: Repeating the empty process forever, a mandatory loop and so a
  draw (CR 104.4b): it reads the stopping conditions as the only way out,
  where CR 701.57b completes a discover whose "exile until" ran the library
  out.
- **Site**: `data/cards/tainted-pact.json`'s repeat condition, which asks for
  an exiled card this run. Proved by the scenario
  `tainted-pact-ends-when-it-exiles-the-last-card-of-your-library`. And
  `data/cards/helm-of-obedience.json`'s, which asks for a card in the library,
  proved by `helm-of-obedience-exiles-the-whole-library-under-rest-in-peace`.
- **Issue**: #12998, #14719.
