# Whether a search printed over a portion of a library searches that library

- **Question**: Assemble the Team says "search the top third of your library".
  Is that a search of the library, for an ability that triggers on one, a
  prohibition of one, or a replacement of one? And Phyrexian Portal's "Search
  the other pile", a pile of its top ten?
- **Rules**: CR 701.23a, 701.23f, 700.3c; CR of 2026-11-06. Assemble the Team
  is digital-only and has no ruling; Phyrexian Portal's one ruling is silent.
- **Decision**: Yes. Ob Nixilis, Unshackled triggers, Leonin Arbiter stops it,
  Aven Mindcensor replaces it, and Panglacial Wurm may be cast from the
  portion. Likewise for Phyrexian Portal's pile.
- **Rejected**: No, the portion being no zone: CR 701.23f keeps a search
  replaced with one of a portion a search of the library, and a printed
  portion is the same look at the same cards. A pile is no exception: its
  cards never leave the library (CR 700.3c).
- **Site**: `Parun.Engine.Resolve.Arms.Damage.search`'s `printedTop` and
  `printedAmong`, which narrow `portion` and nothing else. Proved by the
  scenarios
  `assemble-the-team-s-search-of-a-top-third-is-a-search-of-the-library` and
  `phyrexian-portal-s-search-of-a-pile-is-a-search-of-the-library`.
- **Issue**: #7326, #13572.
