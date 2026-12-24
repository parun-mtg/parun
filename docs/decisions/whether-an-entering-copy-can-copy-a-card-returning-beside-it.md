# Whether an entering copy can copy a card returning beside it

- **Question**: Splendid Reclamation returns Echoing Deeps ("enter tapped as a
  copy of any land card in a graveyard") together with an Island. May Echoing
  Deeps copy the Island card?
- **Rules**: CR 608.2f, 614.12a, 614.13a; CR of 2026-11-06. Copy Enchantment's
  ruling (2023-09-01) that it can't copy a permanent entering beside it speaks
  of an original on the battlefield. No ruling speaks of one in a graveyard.
- **Decision**: Yes, whichever of the two the engine moves first. The choice is
  made before the permanent enters (CR 614.12a), and the Island is then still a
  card in a graveyard. CR 614.13a bars only choosing objects the effect will
  move, and copying a card doesn't move it. The card is copied as it was there,
  and is the object it was there: Ezri Dax reads how it came to the graveyard,
  and Superior Spider-Man's "exile that card" does not find the permanent it
  became (CR 400.7). It is no different for a card that goes elsewhere instead:
  a Dryad Arbor that Containment Priest exiles may be copied, and a Lotus Vale
  put into a graveyard from a library, unpaid for, may not.
- **Rejected**: No, since the card leaves in the event the copy enters in, the
  reading of
  [Animate Dead's host](whether-animate-dead-can-enchant-a-creature-card-returning-beside-it.md).
  An Aura needs its host once it has entered; a copy needs its original only as
  the choice is made.
- **Site**: `Parun.Engine.Replacement`'s `legalCopyTargets` and `copyBoard`,
  proved by the scenarios
  `copy/cr-614-12a-echoing-deeps-returned-after-an-island-may-copy-it`,
  `copy/cr-614-12a-echoing-deeps-returned-before-an-island-may-copy-it`,
  `copy/cr-614-12a-ezri-dax-returned-beside-a-creature-that-died-with-her-may-copy-it`,
  `copy/cr-614-12a-echoing-deeps-returned-after-a-dryad-arbor-containment-priest-exiles-may-copy-it`,
  `copy/cr-614-12a-echoing-deeps-put-in-beside-a-lotus-vale-nobody-pays-for-is-not-offered-it`
  and
  `copy/cr-400-7-superior-spider-man-copying-a-creature-returned-beside-him-exiles-nothing`.
- **Issue**: #15513, #15756.
