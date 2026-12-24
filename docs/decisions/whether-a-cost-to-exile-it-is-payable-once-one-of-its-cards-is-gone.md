# Whether a cost to exile "it" is payable once one of its cards is gone

- **Question**: A merged or melded creature dies, and Kinzu of the Bleak
  Coven's "you may pay 2 life and exile it" finds every card it became. Cremate
  exiles one of them in response. Can the cost still be paid?
- **Rules**: CR 731.3c, 713.8c, 400.7, 118.3; CR of 2026-11-06.
- **Decision**: Yes, by exiling every card still where the trigger found it, at
  least one. With none left the cost can't be paid (CR 118.3). How many there
  are is read once, as the payment is offered, so a card that pays another part
  of the cost (Lamplight Phoenix's evidence) leaves this part unpaid.
- **Rejected**: Exiling "it" takes every card or can't be paid at all. A token
  merged with a card ceases to exist in the graveyard (CR 111.7), so that
  reading would refuse every such creature.
- **Site**: the `x` of the pay gate in `data/cards/kinzu-of-the-bleak-coven.json`
  and `data/cards/lamplight-phoenix.json`, proved by the scenarios
  `cr-731-3c-kinzu-exiles-the-card-still-in-the-graveyard-when-the-other-has-left`,
  `cr-118-3-kinzu-is-offered-nothing-once-the-cards-have-left-the-graveyard` and
  `cr-118-3-lamplight-phoenix-s-merged-cards-are-no-evidence-for-its-own-cost`.
- **Issue**: #15612.
