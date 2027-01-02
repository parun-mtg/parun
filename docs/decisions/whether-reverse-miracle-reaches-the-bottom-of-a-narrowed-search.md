# Whether reverse miracle reaches the bottom of a narrowed search

- **Question**: Aven Mindcensor has an opponent search only the top four cards
  of their library. May they cast the Sunimret on the bottom for its reverse
  miracle cost?
- **Rules**: CR 701.23a, 701.23f; Sunimret's ruling of 2019-11-12, "as you
  begin to search your library ... look at the bottom card"; Aven Mindcensor's
  of 2021-03-19, the other cards can't be looked at; CR of 2026-11-06.
- **Decision**: Yes. A search of the top four is still a search of that
  library, and reverse miracle looks at the bottom card on its own account as
  the search begins.
- **Rejected**: Only where the bottom card is among those searched, as
  `docs/decisions/whether-a-card-outside-a-narrowed-search-can-be-cast-while-searching.md`
  has it for Panglacial Wurm, which has no look of its own.
- **Site**: `Parun.Engine.Resolve.Effect.whileSearching`. Proved by the scenario
  `sunimret-on-the-bottom-is-cast-though-aven-mindcensor-narrows-the-search`.
- **Issue**: #16842.
