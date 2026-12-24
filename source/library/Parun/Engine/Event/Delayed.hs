{-# LANGUAGE Safe #-}

-- Arming and spending delayed triggers (CR 603.7), and the CR 603.2 match a
-- permanent's condition makes against one event.
module Parun.Engine.Event.Delayed where

import qualified Data.Foldable as Foldable
import qualified Data.Map.Strict as Map
import Data.Sequence ((|>))
import qualified Data.Sequence as Seq
import qualified Numeric.Natural as Natural
import qualified Parun.Engine.Event.Match as Match
import qualified Parun.Engine.Event.Trigger as Trigger
import qualified Parun.Engine.Game as Game
import qualified Parun.Engine.SourceContext as SourceContext
import qualified Parun.Engine.Turn as Turn
import qualified Parun.Types.AbilityName as AbilityName
import qualified Parun.Types.Acquisition as Acquisition
import qualified Parun.Types.AttackTrigger as AttackTrigger
import qualified Parun.Types.AttackedTrigger as AttackedTrigger
import qualified Parun.Types.Binding as Binding.Type
import qualified Parun.Types.Bookkeeping as Bookkeeping
import qualified Parun.Types.Card as Card.Type
import qualified Parun.Types.CausedBy as CausedBy
import qualified Parun.Types.DeclarationTrigger as DeclarationTrigger
import qualified Parun.Types.DelayedKind as DelayedKind
import qualified Parun.Types.DelayedTrigger as DelayedTrigger
import qualified Parun.Types.Expiry as Expiry.Type
import qualified Parun.Types.ExtraTurn as ExtraTurn
import qualified Parun.Types.GameEvent as GameEvent
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.GrantedAbility as GrantedAbility.Type
import qualified Parun.Types.LeavesZoneTrigger as LeavesZoneTrigger
import qualified Parun.Types.LifeTrigger as LifeTrigger
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.Onset as Onset
import qualified Parun.Types.PlayerDrawsNthCard as PlayerDrawsNthCard
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.PlayerIsDealtDamage as PlayerIsDealtDamage
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.PutIntoZoneTrigger as PutIntoZoneTrigger
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.SourceChoices as SourceChoices
import qualified Parun.Types.SpellCast as SpellCast
import qualified Parun.Types.StepBegins as StepBegins
import qualified Parun.Types.StoredEffects as StoredEffects
import qualified Parun.Types.Timestamp as Timestamp
import qualified Parun.Types.TriggerCondition as TriggerCondition
import qualified Parun.Types.TriggeredAbility as TriggeredAbility
import qualified Parun.Types.TurnRegisters as TurnRegisters
import qualified Parun.Types.TurnWindow as TurnWindow

-- CR 603.2: does this condition fire on this event, for the permanent that bears
-- it? `bearer` is the object whose ability this is and `you` its controller (CR
-- 603.3a, CR 109.5); both are part of the match because the scan visits EVERY
-- permanent, not only the one an event names. The sole home of casing on
-- TriggerCondition for rules purposes -- Parun.Codec also cases on every
-- constructor, but only at the JSON boundary.
--
-- The BINDINGLESS reading, which is every caller that has no environment to offer
-- and every condition but one, with no board filed before the event, so a
-- look-back pool (CR 603.10a, Event.Match.leaves) is empty, and no group, so
-- the event is its own batch.
-- Event.Match.matchesTriggerGiven is the same act with CR 603.7c's captured
-- environment and the event's group in hand.
matchesTrigger :: GameState.GameState -> ObjectId.ObjectId -> PlayerId.PlayerId -> TriggerCondition.TriggerCondition -> GameEvent.GameEvent -> Bool
matchesTrigger gs = Match.matchesAt Map.empty Nothing (Trigger.battlefieldCandidates gs) gs Nothing [] gs

-- CR 603.2b / 109.5: does this condition restrict the turn its event may occur
-- on to the ABILITY'S CONTROLLER's turn? True for "at the beginning of YOUR
-- <step>", "whenever you attack", and a scope naming your turn ("during your
-- turn").
--
-- A CLASSIFICATION of a trigger condition, the third of the same kind as
-- eventBindingSlots and zonesTriggeredFrom above.
--
-- Its customer is the card lint. Onset.FromNextTurnOf over @Relative You@
-- delivers both halves of "your next turn" on its own, so this no longer guards
-- the firing -- it guards the DATA: a card arming that onset over an each-turn
-- condition would have its printed "each" silently narrowed by the window.
--
-- Exhaustive with no wildcard, for eventBindingSlots' reason: a new condition must
-- force a decision rather than defaulting to False.
controllerTurnScoped :: TriggerCondition.TriggerCondition -> Bool
controllerTurnScoped cond = case cond of
  -- CR 309.4c names no turn at all.
  TriggerCondition.RoomEntered _ -> False
  -- No PlayerAction's rule names a turn: each states when the act happens and
  -- says nothing about whose turn it is.
  TriggerCondition.PlayerActs _ -> False
  -- CR 104.3 names no turn either.
  TriggerCondition.PlayerLosesGame _ -> False
  TriggerCondition.PlayerPlaysLand _ -> False
  -- None of these keyword-action conditions names a turn either: CR 701.62
  -- and CR 702.170 each state when their event happens.
  TriggerCondition.PlayerManifestsDread _ -> False
  TriggerCondition.PlayerFacesDilemma _ -> False
  TriggerCondition.PlayerCommitsCrime _ -> False
  TriggerCondition.PlayerExpends _ -> False
  TriggerCondition.SelfBecomesPlotted -> False
  -- No PermanentAction's rule names a turn. Where the act can only happen on the
  -- ACTIVE player's turn -- CR 508.1g's exert, the attack CR 508.1a makes
  -- training fire on -- that is still not CR 109.5's "you": a stolen creature is
  -- exerted, or trains, on its thief's turn. The Attacks arm below settles it.
  TriggerCondition.PermanentActs _ -> False
  TriggerCondition.PlacesSticker _ -> False
  -- CR 706.2 names no turn either.
  TriggerCondition.PlayerRollsResult _ -> False
  TriggerCondition.Visit -> False
  TriggerCondition.ChaosEnsues -> False
  TriggerCondition.DaytimeChanges -> False
  TriggerCondition.PlayersFinishVoting -> False
  TriggerCondition.GameBegins -> False
  TriggerCondition.PlayerRollsPlanarDie _ -> False
  TriggerCondition.TurnedUpOffDeck _ -> False
  TriggerCondition.SelfPlaneswalkedAwayFrom -> False
  TriggerCondition.FlipsCoin _ -> False
  -- CR 701.3a names no turn: an Aura can be cast, and an Equipment equipped, on
  -- any turn its controller has priority for. CR 701.3d names no turn either: an
  -- Equipment comes off on whatever turn the move, the zone change or the
  -- state-based action happens.
  TriggerCondition.AttachmentChanges _ -> False
  -- One of the two arms carrying a TurnScope, and the one the lint below this
  -- was written for (CR 603.3a, CR 109.5): "your <step>" only. "Each <step>"
  -- admits every player's turn, the pairing the lint rejects; "each opponent's"
  -- every turn but the controller's; and a named player's step is not the
  -- controller's as such -- Soul Bleed on an opponent's creature fires on that
  -- opponent's upkeep.
  TriggerCondition.StepBegins (StepBegins.MkStepBegins _ _ scope) -> Turn.isControllersTurn scope
  -- None of the rest is turn-scoped: each names an event that can happen on
  -- anybody's turn.
  TriggerCondition.Enters _ -> False
  -- CR 709.5e restricts the special action to the taker's own turn, but CR
  -- 709.5f's keyword action and CR 709.5d's entry have no such restriction, and
  -- this classification is about the CONDITION rather than about how the
  -- designation came to be given.
  TriggerCondition.SelfHalfUnlocked _ -> False
  -- CR 709.5i says nothing about whose turn it is, for SelfHalfUnlocked's reason.
  TriggerCondition.RoomFullyUnlocked _ -> False
  -- `all`, because the lint this feeds asks whether the WHOLE ability is already
  -- narrowed to its controller's turn, and one clause that admits every turn is
  -- enough to make the answer no. Vacuously True for the empty list, which no card
  -- writes.
  TriggerCondition.AnyOf conditions -> Foldable.all controllerTurnScoped conditions
  TriggerCondition.CausedBy narrowed -> controllerTurnScoped (CausedBy.condition narrowed)
  -- CR 702.37e offers the special action "any time you have priority", which is
  -- every turn and not only the controller's own; and a Matching subject's
  -- watcher is not even the player taking it.
  TriggerCondition.TurnedFaceUp _ -> False
  -- CR 701.27a names no turn at all: an activated ability can transform a
  -- permanent whenever it can be activated, and CR 702.145c's sweep fires on
  -- whosever turn it becomes night; and a watcher is not even the permanent
  -- that turned over.
  TriggerCondition.Transforms _ -> False
  TriggerCondition.FaceDownPermanentLeavesRevealed -> False
  -- CR 702.112a's ability fires on combat damage to a player, which any player's
  -- turn can carry, and the watcher's turn is not asked about at all.
  TriggerCondition.PermanentBecomesDesignated {} -> False
  -- Rule 702.134c names no turn either. CR 508.1 does make every mentoring happen on
  -- the mentor's controller's turn, but that is a consequence of what mentor
  -- watches rather than a narrowing this condition states, and the Equipment's
  -- controller need not be that player.
  TriggerCondition.AttachedCreatureMentors -> False
  -- Nor does CR 701.26a: an enchanted creature can be tapped on anyone's turn,
  -- and Betrayal's whole point is that the Aura's controller is not the tapping
  -- creature's. Nor CR 701.26b: CR 502.3's untap step is the active player's,
  -- but an Effect.Untap and CR 107.6's untap symbol reach any turn.
  TriggerCondition.BecomesTapState _ -> False
  -- Nor does CR 106.12a: an enchanted land can be tapped for mana on anyone's
  -- turn, and Wild Growth's whole point is that the mana is its controller's.
  -- Nor read by a bystander: the RELATION names a seat and not a turn, the
  -- PermanentSacrificed arm's reason -- Autumn Willow, Harmony's controller taps
  -- a land creature for mana on an opponent's turn too.
  TriggerCondition.TappedForMana _ -> False
  -- CR 605.1b's mana-added event: the same answer, for the same reason.
  TriggerCondition.AbilityAddsMana {} -> False
  -- Nor does CR 605.3b: a creature's mana ability resolves on anyone's turn.
  TriggerCondition.SelfManaAbilityResolves -> False
  TriggerCondition.Exploits {} -> False
  -- Rule 702.122e names no turn either: a Vehicle may be crewed at instant speed
  -- on any player's turn, CR 702.122a's cost carrying no timing clause.
  -- Rule 702.122b names no turn for the crewer's side either, and for that
  -- arm's reason: the cost it watches is the same one.
  TriggerCondition.Crews _ -> False
  -- CR 701.21a says nothing about whose turn it is, and neither does the printed
  -- "whenever an opponent sacrifices an artifact" -- the relation names a seat,
  -- not a turn.
  TriggerCondition.PermanentSacrificed {} -> False
  TriggerCondition.StateIs _ -> False
  TriggerCondition.DealsDamage _ -> False
  TriggerCondition.IsDealtDamage _ -> False
  -- The field again, LeavesZone's reading below: Fblthp, Impossibly Lost's
  -- "during your turn".
  TriggerCondition.PlayerIsDealtDamage watched -> Turn.isControllersTurn (PlayerIsDealtDamage.scope watched)
  TriggerCondition.PermanentsDealDamageToPlayer _ -> False
  TriggerCondition.CreatureDealtCombatDamageToMonarch _ -> False
  TriggerCondition.CreaturesDealtCombatDamageToInitiative -> False
  TriggerCondition.PlayerTookInitiative -> False
  TriggerCondition.SelfRevealedForMiracle -> False
  TriggerCondition.RevealedThisWay _ -> False
  TriggerCondition.Discards _ -> False
  TriggerCondition.Mills _ -> False
  -- A draw counted within "your <step>" is scoped as StepBegins is.
  TriggerCondition.PlayerDrawsNthCard p -> Foldable.any (Turn.isControllersTurn . StepBegins.scope) (PlayerDrawsNthCard.within p)
  -- CR 508.1 lets only an active player declare attackers (CR 805.10a), so a
  -- declaring player the trigger pins to You pins the event to CR 109.5's
  -- "you"'s own turn. An attacker trigger pins the CREATURE instead, which
  -- attacks on its thief's turn when stolen, and "attacks you" (CR 506.2) is an
  -- opponent's turn; neither is the controller's. The attacked side says
  -- nothing about whose turn it is.
  TriggerCondition.Attacks (AttackTrigger.Declaration t) -> DeclarationTrigger.player t == PlayerRelation.You
  TriggerCondition.Attacks (AttackTrigger.Attacked t) -> AttackedTrigger.attacker t == Just PlayerRelation.You
  TriggerCondition.Attacks _ -> False
  TriggerCondition.Blocks _ -> False
  -- CR 603.6c names no turn: a permanent can leave the battlefield on anyone's.
  -- Whippoorwill's "this turn" is its delayed entry's CR 603.7b duration, not
  -- anything the condition states.
  TriggerCondition.Leaves _ -> False
  -- The classification follows the FIELD rather than the constructor, LifeChanges'
  -- reading: Kishla Skimmer and Stonebinder's Familiar print "during your turn",
  -- and Spirit Mascot and Dutiful Knowledge Seeker print no turn.
  TriggerCondition.LeavesZone t -> Turn.isControllersTurn (LeavesZoneTrigger.scope t)
  TriggerCondition.PutIntoZone t -> Turn.isControllersTurn (PutIntoZoneTrigger.scope t)
  TriggerCondition.Countered _ -> False
  -- Damage can be prevented on anybody's turn.
  TriggerCondition.DamageToPlayerPrevented _ -> False
  -- Damage can be prevented on anybody's turn, the arm above's reason.
  TriggerCondition.SelfPreventsDamage _ -> False
  -- A permanent can be destroyed on anybody's turn.
  TriggerCondition.SelfRegenerates -> False
  -- StepBegins' TurnScope reading: CR 702.179d's "during YOUR turn" is
  -- @Relative You@, and no other scope is the controller's turn as such.
  TriggerCondition.LifeChanges lifeTrigger -> Turn.isControllersTurn (LifeTrigger.scope lifeTrigger)
  -- CR 122.6 puts counters on at any time, and a Saga can receive one on an
  -- opponent's turn: CR 715.3a's entry replacement fires whenever the Saga enters,
  -- which a flash effect or an opponent's Sneak Attack could make happen. Only CR
  -- 715.3c's turn-based action is the controller's own turn, and that is the
  -- action's restriction rather than this condition's.
  TriggerCondition.CountersChange _ -> False
  TriggerCondition.SelfBecomesClassLevel _ -> False
  -- CR 601.2i says nothing about whose turn it is and CR 117.1a lets an instant
  -- be cast on anybody's, so the answer is the condition's own TurnScope --
  -- StepBegins' arms one more time, and for its reason (CR 603.3a, CR 109.5).
  -- Brineborn Cutthroat's "an opponent's turn" is turn-scoped and is not the
  -- CONTROLLER's turn, which is the only thing this classification asks. A
  -- Self subject's is each turn: a spell can be cast on anybody's turn.
  TriggerCondition.SpellCast (SpellCast.MkSpellCast _ scope _ _ _ _ _ _ _) -> Turn.isControllersTurn scope
  -- Nor an activation, which CR 117.1b allows on anybody's turn.
  TriggerCondition.AbilityActivated _ -> False
  -- Nor anything put onto the stack, which a triggered ability can be on
  -- anybody's turn.
  TriggerCondition.PutOntoStack _ -> False
  -- The condition carries no TurnScope, and an opponent can target the bearer,
  -- an activated ability name a creature, or a spell name its controller, on
  -- anybody's turn.
  TriggerCondition.BecomesTargeted {} -> False
  -- CR 715.3c's turn-based action falls on the Saga controller's own turn, but
  -- nothing restricts this CONDITION to it: CR 715.3a's entry replacement can put
  -- a Saga's last lore counter on during anybody's turn, and the watcher is not
  -- even the Saga's controller under the Opponent relation.
  TriggerCondition.AbilityWatch _ -> False
  -- The condition carries no TurnScope, and CR 726 restricts a crowning to no
  -- turn at all: CR 726.1's "an effect instructs a player to become the monarch"
  -- can resolve on anybody's turn, and CR 726.2's crown steal happens in the
  -- combat damage step of whoever is attacking. The watcher may or may not be
  -- that player, which is exactly what makes this not controller-scoped.
  TriggerCondition.PlayerBecomesMonarch _ -> False
  -- Carries no TurnScope at all: control may change on anyone's turn. CR 514.2
  -- ends the control effect Ray of Command's delayed ability watches on the turn
  -- the spell resolved, but that is the DURATION's doing rather than a
  -- restriction the condition states.
  TriggerCondition.ControlChanges _ -> False
  -- Carries no TurnScope either, and CR 603.12 restricts a reflexive to no turn:
  -- it fires on whatever turn the ability that created it resolved on, which for
  -- an instant-speed creator is an opponent's as readily as its controller's.
  TriggerCondition.Reflexive -> False

-- CR 603.7a: create a delayed triggered ability, appended so it never fires on
-- an event that already happened. Every entry is built here: by
-- Parun.Engine.Resolve.Effect for Effect.ArmDelayedTrigger, by Parun.Engine.Stack
-- for CR 702.109a's, CR 702.152a's and CR 702.185a's spell, and by
-- Parun.Engine.Combat for CR 702.154a's reflexive ability at rule 508.1g, and by
-- Copy.becomeCopyAs for CR 707.9g's linked one.
--
-- The window is armOnset's answer, taken already armed so the caller reads any
-- player the onset names against its own slots.
--
-- CR 113.7a: `declared` is what the entry can arm by name, the declarations
-- its creator read: Projection.delayedReadBy for a resolving object, and for
-- every other creator its source's as they stand
-- (Projection.delayedSnapshotOf).
--
-- CR 607.5: `acquisition` is the one whose choices and entrants the entry
-- reads off its source: Game.readingAcquisition for a resolving ability, so
-- it matches the until-return link the same resolution recorded, and for
-- every other creator Game.acquisitionOf. CR 603.7 / 608.2c: `resolution` is
-- the resolving object creating it, whose entry links alone the entry reads
-- ("this way"), and Nothing for every other creator.
armDelayed :: DelayedKind.DelayedKind -> TriggeredAbility.TriggeredAbility Card.Type.Card (GrantedAbility.Type.GrantedAbility Card.Type.Card) -> Map.Map AbilityName.AbilityName (TriggeredAbility.TriggeredAbility Card.Type.Card (GrantedAbility.Type.GrantedAbility Card.Type.Card)) -> ObjectId.ObjectId -> Acquisition.Acquisition -> Maybe ObjectId.ObjectId -> PlayerId.PlayerId -> Map.Map SlotName.SlotName Binding.Type.Binding -> Maybe TurnWindow.TurnWindow -> Maybe Expiry.Type.Expiry -> GameState.GameState -> GameState.GameState
armDelayed kind ability declared source acquisition resolution controller captured armed expiry gs = case armed of
  -- "That turn" names no turn this resolution created, or "that player's next
  -- turn" no player, so the ability could never fire (CR 603.7a).
  Nothing -> gs
  Just window ->
    let -- CR 603.7a's creation moment, from the same counter every other moment
        -- comes from, so CR 701.27g can compare it against Object.turnedOverAt.
        -- Minted here rather than reusing the resolving object's stamp: one
        -- resolution can arm several entries, and each is created as its own
        -- opcode runs.
        (createdAt, gs1) = Game.freshTimestamp gs
        entry =
          DelayedTrigger.MkDelayedTrigger
            { DelayedTrigger.ability = ability,
              DelayedTrigger.source = source,
              DelayedTrigger.controller = controller,
              DelayedTrigger.bindings = captured,
              -- CR 608.2h: read once, as the entry is created, so a later choice
              -- the source makes reaches no entry already armed.
              DelayedTrigger.choices = (SourceContext.choicesOf acquisition source gs) {SourceChoices.resolution = resolution},
              DelayedTrigger.delayed = declared,
              DelayedTrigger.window = window,
              DelayedTrigger.expiry = expiry,
              DelayedTrigger.createdAt = createdAt,
              -- CR 603.12: a reflexive entry triggers as it is created, so
              -- every event already recorded is behind it.
              DelayedTrigger.armedIn = Bookkeeping.nextEventGroup (GameState.bookkeeping gs),
              DelayedTrigger.kind = kind
            }
     in gs1 {GameState.stored = (GameState.stored gs1) {StoredEffects.delayedTriggers = StoredEffects.delayedTriggers (GameState.stored gs1) |> entry}}

-- CR 603.7a: the printed Onset as the game first stores it. The delayed-trigger
-- twin of Expiry.arm. "Your next turn" is a boundary that has not happened yet,
-- so settleOnsets supplies its number later.
--
-- CR 500.7: "that turn" is the extra turn this resolution just created for the
-- controller (Turn.thatExtraTurn). "That player's next turn" is the one seat
-- `seat` reads the ref as, and none -- an unfilled or illegal slot -- arms
-- nothing. CR 500.8: "that combat" is the combat phase this resolution just
-- added (Turn.addedCombatPhase), and none arms nothing.
armOnset :: (PlayerRef.PlayerRef -> Maybe PlayerId.PlayerId) -> ObjectId.ObjectId -> PlayerId.PlayerId -> GameState.GameState -> Onset.Onset -> Maybe TurnWindow.TurnWindow
armOnset seat source controller gs onset = case onset of
  Onset.Immediately -> Just TurnWindow.AnyTurn
  Onset.FromNextTurnOf Nothing -> Just (TurnWindow.NextTurnOf Nothing)
  Onset.FromNextTurnOf (Just ref) -> fmap (TurnWindow.NextTurnOf . Just) (seat ref)
  Onset.FromThatExtraTurn -> fmap TurnWindow.OnExtraTurn (Turn.thatExtraTurn source controller gs)
  Onset.FromThatCombatPhase anchor -> fmap TurnWindow.InCombatPhase (Turn.addedCombatPhase anchor gs)

-- CR 603.7a: a turn has BEGUN, so settle every delayed entry waiting for one and
-- drop every entry whose turn is now over. Engine.beginTurn calls this once the
-- new turn's number and active player are in place, and only for a turn that
-- actually begins -- CR 614.10a read on the turn axis, so CR 800.4k's turn a
-- departed seat never begins is walked past without settling anything.
--
-- The turn handoff is the ONLY moment either transition can be made, which is what
-- makes this a boundary sweep rather than something derived on demand. Two of
-- them, in this order:
--
-- 1. WAITING -> THIS TURN, for an entry waiting for the player whose turn this
--    is. The number is sampled here because nothing in GameState remembers
--    which player each earlier turn belonged to, so the question cannot be
--    answered later. Sampled once and thereafter only ever cleared.
--
-- 2. THIS TURN -> GONE, for an entry whose settled turn is behind us. Its trigger
--    event cannot occur again, so CR 603.7a has already decided the matter.
--    Dropping it is hygiene: an entry that can never fire and states no duration
--    would otherwise outlive the game.
--
-- Ordered settle-then-drop within one pass: an entry settled onto THIS turn
-- carries this turn's number, and the drop removes only numbers strictly behind.
--
-- CR 603.7b's one shot is untouched -- this ends entries by the CALENDAR, and
-- triggering still ends them in delayedPending. An entry with a stated duration is
-- dropped here too, and rightly: a duration keeps an ability armed for its event's
-- next occurrence, not for a turn its printed text never named.
--
-- `begun` is the ExtraTurn.createdAt of the extra turn beginning, if this is
-- one: an entry waiting for THAT turn settles here, and one waiting for an extra
-- turn no longer pending is dropped, CR 800.4k having spent it unbegun.
settleOnsets :: Maybe Timestamp.Timestamp -> GameState.GameState -> GameState.GameState
settleOnsets begun gs =
  let settled entry = case DelayedTrigger.window entry of
        -- The turn that is beginning IS the one the printed phrase named exactly
        -- when it belongs to the player the onset named, or the onset named none
        -- ("the next turn's upkeep"). Settled even if that upkeep is then
        -- skipped: the step is lost, not deferred (CR 614.10a's first sentence).
        TurnWindow.NextTurnOf named
          | maybe True (Turn.isActive gs) named ->
              entry {DelayedTrigger.window = TurnWindow.OnTurn (TurnRegisters.turnNumber (GameState.turn gs))}
        -- Anyone else's turn, including an intervening one: still waiting.
        TurnWindow.NextTurnOf _ -> entry
        -- CR 500.7: the extra turn the entry names, and no other, including
        -- another extra turn created after it and so taken first.
        TurnWindow.OnExtraTurn stamp
          | Just stamp == begun ->
              entry {DelayedTrigger.window = TurnWindow.OnTurn (TurnRegisters.turnNumber (GameState.turn gs))}
        TurnWindow.OnExtraTurn _ -> entry
        TurnWindow.InCombatPhase _ -> entry
        TurnWindow.AnyTurn -> entry
        -- Already settled, and this is a later turn -- `live` is what ends it.
        TurnWindow.OnTurn _ -> entry
        TurnWindow.Lapsed _ -> entry
      live entry = case DelayedTrigger.window entry of
        TurnWindow.AnyTurn -> True
        TurnWindow.NextTurnOf _ -> True
        TurnWindow.OnExtraTurn stamp -> Foldable.any ((== stamp) . ExtraTurn.createdAt) (GameState.extraTurns gs)
        TurnWindow.OnTurn n -> n >= TurnRegisters.turnNumber (GameState.turn gs)
        -- Armed this turn, which is now over.
        TurnWindow.InCombatPhase _ -> False
        -- CR 514.2 ended it last turn; a turn whose cleanup no gather followed
        -- (CR 500.11's skipped ending phase) retires it here.
        TurnWindow.Lapsed _ -> False
   in gs {GameState.stored = (GameState.stored gs) {StoredEffects.delayedTriggers = Seq.filter live (fmap settled (StoredEffects.delayedTriggers (GameState.stored gs)))}}

-- CR 500.8: phases have been added, so every "at the beginning of that combat"
-- entry's count is renumbered (Turn.recountCombatPhase) to go on naming the phase
-- it named. The delayed twin of Expiry.recountCombatPhases.
--
-- Scenarios
-- cr-500-8-world-at-war-after-moraug-s-landfall-leaves-its-untap-at-its-own-combat
-- and
-- cr-500-11-moraug-s-untap-is-lost-with-its-skipped-combat-with-world-at-war-s-behind-it
-- prove it.
recountCombatPhases :: (Natural.Natural -> Natural.Natural) -> GameState.GameState -> GameState.GameState
recountCombatPhases recount gs =
  let recounted entry = case DelayedTrigger.window entry of
        TurnWindow.InCombatPhase named -> entry {DelayedTrigger.window = TurnWindow.InCombatPhase (recount named)}
        TurnWindow.AnyTurn -> entry
        TurnWindow.NextTurnOf _ -> entry
        TurnWindow.OnTurn _ -> entry
        TurnWindow.OnExtraTurn _ -> entry
        TurnWindow.Lapsed _ -> entry
   in gs {GameState.stored = (GameState.stored gs) {StoredEffects.delayedTriggers = fmap recounted (StoredEffects.delayedTriggers (GameState.stored gs))}}

-- CR 500.8 / 614.10a: a combat phase has been reached -- it begins, or CR
-- 500.11 skips it -- so retire every "at the beginning of that combat" entry
-- whose phase it can no longer be: one naming this phase when it is skipped,
-- since a skipped phase's trigger event never happens, and one naming more
-- phases than are left behind this one. Retired here rather than at the next
-- turn because a combat phase added behind this one later in the turn brings
-- delayedArmed's count back round to the gone phase's. The delayed twin of
-- Expiry.reachCombatPhase.
--
-- Unprinted: no card skips a beginning of combat step alone, so an entry whose
-- phase begins fires there and needs no pin.
--
-- Scenario
-- cr-614-10a-world-at-war-s-trigger-is-spent-with-its-skipped-combat-phase
-- proves it.
reachCombatPhase :: Bool -> GameState.GameState -> GameState.GameState
reachCombatPhase begins gs =
  let behind = Turn.combatPhasesIn (TurnRegisters.remaining (GameState.turn gs))
      live entry = case DelayedTrigger.window entry of
        TurnWindow.InCombatPhase named -> named < behind || (named == behind && begins)
        TurnWindow.AnyTurn -> True
        TurnWindow.NextTurnOf _ -> True
        TurnWindow.OnTurn _ -> True
        TurnWindow.OnExtraTurn _ -> True
        TurnWindow.Lapsed _ -> True
   in gs {GameState.stored = (GameState.stored gs) {StoredEffects.delayedTriggers = Seq.filter live (StoredEffects.delayedTriggers (GameState.stored gs))}}
