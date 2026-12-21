# A crime or an expend is the cast making it

- **Question**: Veyran, Voice of Duality doubles a triggered ability that "you
  casting or copying an instant or sorcery spell causes" to trigger. Casting
  such a spell can commit a crime, expend N, face a dilemma, or make something
  a target. Does it cause "whenever you commit a crime" (At Knifepoint),
  "whenever you expend 4" (Teapot Slinger), "whenever you face a dilemma"
  (Melkotian Adjudicator) or "becomes the target of a spell" (Illuminator
  Virtuoso) abilities to trigger?
- **Rules**: CR 603.2d, 601.2b, 601.2c, 601.2h, 601.2i, 115.7, 700.2a, 700.2e,
  700.2g, 700.13, 700.14, 700.17; CR of 2026-11-06. No ruling: Veyran's
  rulings (2021-04-16) name only magecraft.
- **Decision**: A crime, an expend and a dilemma, yes; becoming a target, no.
  CR 700.13 defines a crime only as a player casting a spell (or activating or
  putting on the stack an ability) that targets an opponent or what they
  control, CR 700.14 an expend only as paying a cost to cast a spell, and CR
  700.17 a dilemma as choosing modes, which for a spell happens only as it is
  cast (CR 700.2a, 601.2b; a copy chooses none, CR 700.2g): none exists apart
  from the cast, so the cast is what makes it. A crime or a dilemma an ability
  makes is no cast, and Veyran's instant-or-sorcery filter refuses it. A
  dilemma counts when you cast the spell, whoever chose its modes (CR 700.2e).
- **Rejected**: Doubling becoming a target too. It happens as the spell is
  cast (CR 601.2c) but is an event of its own, also made by a copy and by a
  change of targets (CR 115.7), so the cast is at most its occasion, as an
  entry is of the counters a permanent enters with
  (an-entrys-own-triggers-are-the-zone-changes.md); a dilemma is unlike it,
  since no copy or later change makes one. Doubling no crime, expend or
  dilemma either, reading "casting" as CR 601.2i's event alone: that makes
  Veyran's "causes" no wider than "whenever you cast", which magecraft's own
  "cast or copy" condition already names.
- **Site**: `Parun.Engine.Event.Match.additionalPlayerTriggers`. Proved by the
  scenarios veyran-voice-of-duality-doubles-a-crime-your-instant-commits,
  veyran-voice-of-duality-doubles-an-expend-your-sorcery-makes and
  veyran-voice-of-duality-doubles-a-dilemma-your-instant-makes.
- **Issue**: #13938, #13950.
