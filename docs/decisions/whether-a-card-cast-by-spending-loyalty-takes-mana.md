# Whether a card cast by spending loyalty takes mana

- **Question**: Ashiok, Genderfear lets its controller cast cards "by spending
  loyalty from planeswalkers you control as though it were mana of any color".
  Must loyalty pay the whole cost, or may mana pay some or all of it?
- **Rules**: CR 601.2h, 609.4b; CR of 2026-11-06.
- **Decision**: Either, in any mixture. The phrase says how a cost may be paid
  and changes no cost (CR 609.4b), so the card is cast for its mana cost and
  each loyalty counter stands for one mana of it, colored or generic but not
  {C} or {S}.
- **Rejected**: A cast made only by spending loyalty, so that mana pays none of
  it: a player with one loyalty and every land untapped could cast nothing of
  mana value 2, and nothing in the text forbids mana.
- **Site**: `Parun.Engine.Cost.statedOffers`; proved by the scenarios
  ashiok-genderfear-mixes-mana-and-loyalty-in-one-payment and
  ashiok-genderfear-casts-a-deceit-card-for-mana-alone.
- **Issue**: #16877.
