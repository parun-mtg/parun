# What a creature that specializes keeps

- **Question**: Alchemy's "This creature perpetually specializes into that
  color" makes a creature another card. Is it a new object, and what of a copy
  effect that gave it the ability?
- **Rules**: CR 400.7, 613.7, 707.2, 731.2a; no rule names specialize, no
  ruling covers it, and its terms are those https://mtg.wiki/page/Specialize
  quotes; CR of 2026-11-06.
- **Decision**: It is the same permanent. It doesn't enter or untap, and keeps
  its damage, counters, attachments and earlier perpetual changes. Its card has
  the form's copiable values in every zone from then on. A copy effect it was
  under ends, so a Clone that specializes is the form too. Of a merged
  permanent, the component with the ability becomes the form.
- **Rejected**: A new object, which "perpetually" elsewhere never makes: it
  names a change to the card. Leaving a copy effect in place, which would hide
  the form. Making the whole merged permanent the form, which would take the
  other cards' abilities away.
- **Undone**: "It unspecializes" puts that change aside, so the card is again
  what is printed on it, a Clone that specialized being Clone. A card that never
  specialized has nothing to undo, so a Clone that was only a copy of a form
  isn't returned "if it unspecializes this way". A duplicate conjured of a card
  that specialized is that card in this too. Rejected: making every card the
  first form, which a Clone never was.
- **Site**: `Parun.Engine.Event.Specialize`, proved by the scenarios in
  `data/scenarios/specialize/`:
  `alora-specializes-and-stays-the-same-permanent`,
  `alora-keeps-a-perpetual-bonus-as-she-specializes`,
  `a-clone-of-alora-becomes-the-form-itself`,
  `a-cursed-mirror-that-specializes-as-alora-stays-the-form-next-turn`,
  `a-cubwarden-mutated-under-alora-keeps-its-place-as-she-specializes`,
  `lukamina-hawk-form-dies-and-returns-tapped-as-the-moon-druid`,
  `a-clone-of-lukaminas-hawk-form-stays-in-the-graveyard` and
  `a-clone-that-specialized-as-lukamina-unspecializes-into-clone`.
- **Issue**: #16474, #16754.
