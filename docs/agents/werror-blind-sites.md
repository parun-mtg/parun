# Sites -Werror won't find

Step 4 of `CLAUDE.md`'s "Before you consider a change done": grep the sibling
constructor, read every hit, and record in the PR which you read and why each
is right as it stands. Then check each case below that the change reaches.
Rules only: the incidents behind them are in git history.

A `{}` or `_` pattern absorbs a new constructor or field silently:
`Parun.Engine.Event.Binding`'s `eventBindings` fallthrough, the arms of
`Parun.Engine.Event.Match`'s `matchesTriggerGiven` and their gate
`anyTriggerReads` (grep the arms a sibling event reaches),
`Parun.ZoneTriggerSpec`'s hand-kept `everyTriggerCondition` and
`representativeEvents`, the position-tagging collectors
(`Parun.CardSpec`'s `cardFilters` family, `Parun.EffectLintSpec`'s
`effectObjectRefs`).
A `case` ends in a wildcard by design (`docs/style-guide.md`, "Expressions"):
every selector and classification over a sum, and the leaves of the
traversals in `Parun.Engine.Children`, `Parun.Engine.Interchangeable.Mentions`
and `Parun.Engine.ObjectIds`. For a new constructor the build names only the
interpreters, where each has an arm of its own (`applyOneEffect`, the codecs,
`Parun.Engine.Filter.matches`, the `Prompt` answers); everywhere else the
sibling grep does, since a reader that answers for the sibling names it. A
comment saying a new constructor "owes an arm here" or "must answer here"
marks a site where the wildcard's answer would be wrong for one: grep both.

An `Arm.tagged` codec forces only the new constructor's tag; a tag with no
arm encodes as `{}`, so it still owes a round-trip case. An `Arm.enum`
codec needs neither.

A TYPE THAT GAINS an ObjectId, a slot name or a Filter where it held none:
`Parun.Engine.Children` passes it whole (`pure x`), and
`Parun.Engine.Interchangeable.Mentions` discards the fields of a type
Children has no traversal for by name; both compile on. Give the type a
traversal there and turn each discard into a visit.

AN EFFECT ARM THAT READS THE HISTORY ITSELF (`Filter.castViews`, the turn
log) rather than through a child: its `Parun.Engine.Children` arm compiles
without naming it, and `Parun.Engine.Fragmented.readers` misses the read.
The arm owes `onLooksBack` (`Effect.ChooseCastSpell`).

A CONSTRUCTOR GREP allows for the module ALIAS: `Keyword.Flying` is
`Keyword.Type.Flying` in some modules (`Parun.Engine.Filter`'s
`rewriteKeyword`).

A NEW FIELD: grep every construction site by hand; positional
construction in the test suite absorbs it in argument order. `Object` is
the exception: its neutral value goes in `Object.new` once, and
`Object.newIncarnation` resets it on every zone change unless carried
across there.

A NEW `GameState` FIELD's group decides whether it survives a restart
and a subgame (`Parun.Engine.Setup`): `match` crosses whole,
`bookkeeping` through `inheritedBookkeeping`, `links` by
the maps `inheritedLinks` and `restartGame` name, and `scratch`, `history`
and every other group reset in `blankGame`. A top-level field resets
too unless `restartGame` or `subgameStateFrom` names it; only a board
field the rebuild carries belongs there.

A NEW RELATION outside `GameState.links` (an `Object` field naming another
object, say) gets a `Parun.Types.ObjectLink`
constructor, built in `Parun.Engine.PlayerView.objectLinks`, or a line
in `docs/agents/unshown-relations.md` saying why no seat sees it.

A RECORD UPDATE keeps the old value of a field you added, so a descent
that rebuilds a record drops it: grep `{ SomeRecord.field = ` and say in
the PR which you checked. A walk built on a `Parun.Engine.Children`
traversal is forced by its positional match instead. A write an
instruction makes whether or not it happened --- a
prune, a cache, a stamp, a zero tally --- goes in `GameState.bookkeeping`
or `GameState.snapshots`, which
`Parun.Engine.Resolve.Common.happenedBetween` (CR 603.12) skips whole;
anywhere else it arms an ignored instruction's "when you do".

A NEW READ OF A PERMANENT'S CARD goes through the projection
(`Parun.Engine.Projection.View`) or the copiable record it stamps
(`Game.copyStampOf`), never `Game.cardOf` or `Game.faceOf`, which answer
the PRINTED card and misread a copy or a merged permanent
(`Source.OfMerge`). Put a Clone of the producer in the test. A bare
`Binding.copyOf` misses a conjured duplicate's values (`Object.duplicate`).

A new field or disjunct on `Parun.Types.ProjectedCharacteristics` or
`Parun.Engine.Filter`'s `View` is filled in EVERY builder:
`Parun.Engine.Projection.View`'s `viewOfCard`, `viewOfCharacteristics`
and `copiableCharacteristics`, and `Parun.Engine.Count`'s
`viewOfSnapshot`. A `View` field read by id off the turn's log or a
LastKnown field is `Count.lastKnownView`'s too.

A DELETED TEST's orphaned helpers compile clean (spec modules have no
export list): grep every top-level helper the deleted block called.

WIDENING AN EXISTING FUNCTION'S RESULT has no tripwire, and a mutation
proves only that your test sees your line: grep the callers, and say in
the PR which paths you drove and which you did not.
