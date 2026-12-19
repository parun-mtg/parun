# What a replaced search leaves of a search printed over a portion

- **Question**: Aven Mindcensor replaces an opponent's search of a library
  with one of its top four cards. What does that opponent's Assemble the Team
  search, when the top third is more than four cards, or fewer? And
  Phyrexian Portal's search of the pile it kept, which tops the library once
  the other is exiled?
- **Rules**: CR 614.1a, 614.6, 701.23f; CR of 2026-11-06.
- **Decision**: The lesser of the two: the top four where the third is more,
  the top third where it is fewer. The same for a pile: the cards both
  reach.
- **Rejected**: Always the top four, on the replacement's own words: fewer
  than four in the top third would have Aven Mindcensor show its opponent
  more of the library. Always the top third, the search being of no whole
  library: the entry above.
- **Site**: `Parun.Engine.Resolve.Arms.Damage.search`'s `portion`. Proved by
  the scenarios
  `aven-mindcensor-narrows-assemble-the-team-s-top-third-to-the-top-four` and
  `aven-mindcensor-leaves-assemble-the-team-s-top-third-of-three-at-three`,
  and for a pile by
  `aven-mindcensor-narrows-phyrexian-portal-s-six-card-pile-to-its-top-four`
  and `aven-mindcensor-leaves-phyrexian-portal-s-two-card-pile-at-two`.
- **Issue**: #7326, #13572.
