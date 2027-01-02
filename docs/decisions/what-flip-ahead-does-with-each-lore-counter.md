# What flip ahead does with each lore counter

- **Question**: Flip ahead (Saga of Krark Losing His Thumb, an Unknown Event
  playtest card): "If you would put a lore counter on this saga, instead flip
  a coin. If you lose the flip, don't put a counter on and repeat the current
  chapter." No rule names the keyword. Is the counter it enters with flipped
  for, what is the current chapter then, what does several counters at once
  flip, and how does a chapter repeat?
- **Rules**: CR 603.2, 614.1a, 614.5, 614.16, 705.2, 715.2b, 715.3a, 715.3c
  (CR of 2026-11-06). The card has no rulings.
- **Decision**: It is a replacement effect over every placement its controller
  makes, the entering counter's included, with a coin for each counter the
  event would put on. Each won flip's counter goes on, put there by the
  replacement effect (CR 614.16). For each lost one the ability of the last
  chapter reached triggers again, with no counter put on. That chapter is the
  one before any of the event's counters land, and there is none at no lore
  counters, so a flip lost as the Saga enters repeats nothing.
- **Rejected**: Leaving the entering counter out: CR 715.3a's is a counter its
  controller puts on. One coin for the whole placement: "a lore counter" is
  each one. Repeating the chapter's effect at once, off the stack: a chapter is
  a triggered ability, and chapter III needs its target chosen.
- **Site**: `Parun.Engine.Event.Core.flippedFor`, over the row
  `Parun.Engine.Keyword` mints, and `Parun.Engine.Saga.currentChapter`; proved
  by the `saga-of-krark-losing-his-thumb-*` scenarios and
  doubling-season-doubles-the-lore-counter-a-won-flip-puts-on.
- **Issue**: #16887.
