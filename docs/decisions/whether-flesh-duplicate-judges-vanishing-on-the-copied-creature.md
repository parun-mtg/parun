# Whether Flesh Duplicate judges vanishing on the copied creature

**Question**: "except it has vanishing 3 if that creature doesn't have
vanishing": is "that creature" the one copied, or the resulting copy? They
differ where a creature has vanishing that is not copiable, as a Maelstrom
Djinn turned face up does.

**Rules**: CR 101.1, 707.2, 707.9f (CR of 2026-11-06). No Scryfall ruling.

**Decision**: the creature copied, as the card names it. A Duplicate of such a
Djinn has no vanishing.

**Rejected**: CR 707.9f's test of the resulting permanent, which would give that
Duplicate vanishing 3. The rule covers exceptions conditioned on what the copy
is or has; this one is conditioned on the object copied.
- **Site**: the `CopyClause` condition in `data/cards/flesh-duplicate.json`;
  the scenario `flesh-duplicate-judges-vanishing-on-the-copied-creature`.
- **Issue**: #14109.
