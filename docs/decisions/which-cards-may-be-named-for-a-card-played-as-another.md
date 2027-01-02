# Which cards may be named for a card played as another

- **Question**: Richard Garfield, Ph.D. and Fourth Stage of Magic Design let a
  player play a card as another "of your choice with the same mana cost", none
  twice. Which cards may be named, by which name, and for a card lying where?
- **Rules**: CR 108.1, 201.4, 201.4b, 202.1b, 601.3, 608.2g, 709.3b, 712.8b,
  716.3a; Garfield's rulings of 2020-02-29, which limit a player to the format's
  cards "by default" and leave the rest to the playgroup; CR of 2026-11-06.
- **Decision**:
  - Any card of the reference, since no format is known inside a game.
  - By a face's name: a half, a back face or an Adventure is compared by its own
    mana cost and is the only face played. Every face of a card named counts as
    chosen, "the same card" being the card.
  - For a card its player could play from where it lies as itself. The card named
    must be one they could play from there too.
  - Only where the player has priority: a cast a resolving effect offers is of
    the card it names (CR 608.2g), as under Form of the Mulldrifter.
  - A name whose card can't then be played is an illegal action, reversed (CR
    734.1), and is not chosen.
- **Rejected**: The combined cost of a split card, which CR 201.4b's reading of a
  name rules out. Offering a graveyard or library card no permission reaches as
  itself, in case the card named had flashback or were a creature card: "play
  cards" speaks of cards the player may play.
- **Site**: `Parun.Engine.Cast.namedCopyOffers` and `castAsAnother`, proved by the
  scenarios `richard-garfield-ph-d-plays-a-card-as-the-one-face-named`,
  `richard-garfield-ph-d-counts-both-halves-of-a-split-card-as-one-card-chosen`,
  `richard-garfield-ph-d-plays-the-top-card-of-a-library-as-another` and
  `fourth-stage-of-magic-design-casts-one-nonland-card-a-turn-as-another-of-its-mana-cost`.
- **Issue**: #16904.
