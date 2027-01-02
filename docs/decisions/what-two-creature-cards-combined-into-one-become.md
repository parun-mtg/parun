# What two creature cards combined into one become

- **Question**: Monster Mash-Up and Grusilda, Monster Masher put two creature
  cards onto the battlefield as one creature, and It Came from Planet Glurg
  copies X creatures at once. What are that creature's characteristics, and
  what happens when a card is missing?
- **Rules**: None: the CR combines cards only by melding and merging (CR of
  2026-11-06). The cards' reminder text says it has their total power and
  toughness, and their names, mana costs, types and text boxes. Grusilda's
  rulings (2018-01-19) cover cards with augment and what counts as combined;
  Glurg's (2022-10-07) say it has every name, and copies only copiable values.
  CR 731 is the nearest shape for one permanent of several cards.
- **Decision**: Copiable values. Power and toughness are totals. Names, colors,
  supertypes, card types and subtypes are unions; mana costs are joined symbol
  by symbol, so mana values add. Every ability of each is kept, each side's
  linked to its own. A characteristic-defining power or toughness is worked out
  on its own and then added, and losing it leaves the other card's number; one
  that defines color, devoid among them, defines the whole creature's. Loyalty
  is the first card's that has any. The creature flips, or transforms, with
  every card that can. A card with augment combined with a host becomes what
  augment makes of them.
  One permanent enters. Its owner is the owner of the card that was put into
  its graveyard first. If one card can't enter, or is no longer a legal target,
  the other enters alone. Each card goes to its own owner's zone as it leaves.
  Glurg copies as many creatures as there are where X is more, and none if its
  controller declines or X is 0; its own mana cost is no part of the total.
- **Rejected**: Freezing a defined power or toughness as the cards combine,
  since the ability is in the text box that is kept. One card's values alone,
  as a merge has (CR 731.2a), against the reminder text. Glurg copying nothing
  where there are fewer than X, since an instruction is followed as far as it
  can be (CR 609.3).
- **Site**: `Parun.Engine.Projection.View.withTotal` and `withCombined`,
  `Parun.Engine.Event.Meld.combine`, `Parun.Engine.Event.Copy.becomeCopyAs`;
  proved by data/scenarios/combined-creatures.
- **Issue**: #16847.
