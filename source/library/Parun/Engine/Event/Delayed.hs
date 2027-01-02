{-# LANGUAGE Safe #-}

-- Arming and spending delayed triggers (CR 603.7), and the CR 603.2 match a
-- permanent's condition makes against one event.
module Parun.Engine.Event.Delayed where

import qualified Data.Foldable as Foldable
import qualified Data.List as List
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import Data.Sequence ((|>))
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Numeric.Natural as Natural
import qualified Parun.Engine.Binding as Binding
import qualified Parun.Engine.Defender as Defender
import qualified Parun.Engine.Event.Binding as Event.Binding
import qualified Parun.Engine.Event.Match as Match
import qualified Parun.Engine.Event.Trigger as Trigger
import qualified Parun.Engine.Filter as Filter
import qualified Parun.Engine.Game as Game
import qualified Parun.Engine.PlayerEffect as PlayerEffect
import qualified Parun.Engine.Projection as Projection
import qualified Parun.Engine.SourceContext as SourceContext
import qualified Parun.Engine.Turn as Turn
import qualified Parun.Types.AbilityName as AbilityName
import qualified Parun.Types.Acquisition as Acquisition
import qualified Parun.Types.AttackCompany as AttackCompany
import qualified Parun.Types.AttackTrigger as AttackTrigger
import qualified Parun.Types.AttackedTrigger as AttackedTrigger
import qualified Parun.Types.AttackerDeclared as AttackerDeclared
import qualified Parun.Types.AttackerTrigger as AttackerTrigger
import qualified Parun.Types.Binding as Binding.Type
import qualified Parun.Types.Bookkeeping as Bookkeeping
import qualified Parun.Types.Card as Card.Type
import qualified Parun.Types.CausedBy as CausedBy
import qualified Parun.Types.Combat as Combat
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
import qualified Parun.Types.PendingTrigger as PendingTrigger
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
import qualified Parun.Types.TriggerSource as TriggerSource
import qualified Parun.Types.TriggeredAbility as TriggeredAbility
import qualified Parun.Types.TurnRegisters as TurnRegisters
import qualified Parun.Types.TurnWindow as TurnWindow

-- CR 603.2: does this condition fire on this event, for the bearer of the
-- ability and its controller (CR 603.3a, 109.5)?
--
-- No board from before the event, so a look-back pool (CR 603.10a) is empty,
-- and no group, so the event is its own batch. Event.Match.matchesTriggerGiven
-- takes both, and CR 603.7c's captured environment.
matchesTrigger :: GameState.GameState -> ObjectId.ObjectId -> PlayerId.PlayerId -> TriggerCondition.TriggerCondition -> GameEvent.GameEvent -> Bool
matchesTrigger gs = Match.matchesAt Map.empty Nothing (Trigger.battlefieldCandidates gs) gs Nothing [] gs

-- CR 603.2b / 109.5: does this condition restrict its event to the ability's
-- controller's turn?
--
-- For the card lint: Onset.FromNextTurnOf over @Relative You@ already delivers
-- both halves of "your next turn", so arming it over an each-turn condition
-- would silently narrow the printed "each".
--
-- No wildcard: a new condition must force a decision. A False arm with no comment
-- names no turn.
controllerTurnScoped :: TriggerCondition.TriggerCondition -> Bool
controllerTurnScoped cond = case cond of
  -- CR 309.4c.
  TriggerCondition.RoomEntered _ -> False
  TriggerCondition.PlayerActs _ -> False
  -- CR 104.3.
  TriggerCondition.PlayerLosesGame _ -> False
  TriggerCondition.PlayerPlaysLand _ -> False
  -- CR 701.62, CR 702.170.
  TriggerCondition.PlayerManifestsDread _ -> False
  TriggerCondition.PlayerFacesDilemma _ -> False
  TriggerCondition.PlayerCommitsCrime _ -> False
  TriggerCondition.PlayerExpends _ -> False
  TriggerCondition.CostAnswered _ -> False
  TriggerCondition.SelfBecomesPlotted -> False
  -- Not even where the act needs the ACTIVE player's turn (CR 508.1g's exert,
  -- CR 508.1a's training): a stolen creature is exerted, or trains, on its
  -- thief's turn, which is not CR 109.5's "you".
  TriggerCondition.PermanentActs _ -> False
  TriggerCondition.PlacesSticker _ -> False
  -- CR 706.2.
  TriggerCondition.PlayerRollsResult _ -> False
  TriggerCondition.Visit -> False
  TriggerCondition.ChaosEnsues -> False
  TriggerCondition.DaytimeChanges _ -> False
  TriggerCondition.PlayersFinishVoting -> False
  TriggerCondition.GameBegins -> False
  TriggerCondition.PlayerRollsPlanarDie _ -> False
  TriggerCondition.TurnedUpOffDeck _ -> False
  TriggerCondition.SelfPlaneswalkedAwayFrom -> False
  TriggerCondition.FlipsCoin _ -> False
  -- CR 701.3a, CR 701.3d.
  TriggerCondition.AttachmentChanges _ -> False
  -- CR 603.3a, CR 109.5: "your <step>" only. A named player's step is not the
  -- controller's as such.
  TriggerCondition.StepBegins (StepBegins.MkStepBegins _ _ scope) -> Turn.isControllersTurn scope
  TriggerCondition.Enters _ -> False
  -- CR 709.5e restricts only the special action to the taker's turn, not CR
  -- 709.5f's keyword action or CR 709.5d's entry.
  TriggerCondition.SelfHalfUnlocked _ -> False
  -- CR 709.5i.
  TriggerCondition.RoomFullyUnlocked _ -> False
  -- `all`, since one clause that admits every turn means the WHOLE ability is not
  -- narrowed. Vacuously True for the empty list, which no card writes.
  TriggerCondition.AnyOf conditions -> Foldable.all controllerTurnScoped conditions
  TriggerCondition.CausedBy narrowed -> controllerTurnScoped (CausedBy.condition narrowed)
  -- CR 702.37e.
  TriggerCondition.TurnedFaceUp _ -> False
  -- CR 701.27a, CR 702.145c.
  TriggerCondition.Transforms _ -> False
  TriggerCondition.FaceDownPermanentLeavesRevealed -> False
  -- CR 702.112a: any player's turn can carry the combat damage.
  TriggerCondition.PermanentBecomesDesignated {} -> False
  -- CR 702.134c. CR 508.1 puts every mentoring on the mentor's controller's turn,
  -- but the Equipment's controller need not be that player.
  TriggerCondition.AttachedCreatureMentors -> False
  -- CR 701.26a, CR 701.26b: beyond CR 502.3's untap step, an effect or CR 107.6's
  -- untap symbol reaches any turn.
  TriggerCondition.BecomesTapState _ -> False
  -- CR 106.12a. The relation names a seat, not a turn.
  TriggerCondition.TappedForMana _ -> False
  -- CR 605.1b.
  TriggerCondition.AbilityAddsMana {} -> False
  -- CR 605.3b.
  TriggerCondition.SelfManaAbilityResolves -> False
  TriggerCondition.Exploits {} -> False
  -- CR 702.122e, 702.122b: CR 702.122a's cost carries no timing clause.
  TriggerCondition.Crews _ -> False
  -- CR 701.21a. The relation names a seat, not a turn.
  TriggerCondition.PermanentSacrificed {} -> False
  TriggerCondition.StateIs _ -> False
  TriggerCondition.DealsDamage _ -> False
  TriggerCondition.IsDealtDamage _ -> False
  TriggerCondition.PlayerIsDealtDamage watched -> Turn.isControllersTurn (PlayerIsDealtDamage.scope watched)
  TriggerCondition.PermanentsDealDamageToPlayer _ -> False
  TriggerCondition.CreatureDealtCombatDamageToMonarch _ -> False
  TriggerCondition.CreaturesDealtCombatDamageToInitiative -> False
  TriggerCondition.PlayerTookInitiative -> False
  TriggerCondition.SelfRevealedForMiracle -> False
  TriggerCondition.RevealedThisWay _ -> False
  TriggerCondition.Discards _ -> False
  TriggerCondition.Mills _ -> False
  TriggerCondition.PlayerDrawsNthCard p -> Foldable.any (Turn.isControllersTurn . StepBegins.scope) (PlayerDrawsNthCard.within p)
  -- CR 508.1 lets only an active player declare attackers (CR 805.10a), so a
  -- declaring player pinned to You is on CR 109.5's "you"'s own turn. An attacker
  -- pinned to You is the CREATURE instead, which attacks on its thief's turn when
  -- stolen, and "attacks you" (CR 506.2) is an opponent's turn.
  TriggerCondition.Attacks (AttackTrigger.Declaration t) -> DeclarationTrigger.player t == PlayerRelation.You
  TriggerCondition.Attacks (AttackTrigger.Attacked t) -> AttackedTrigger.attacker t == Just PlayerRelation.You
  TriggerCondition.Attacks _ -> False
  TriggerCondition.Blocks _ -> False
  -- CR 603.6c. A delayed entry's "this turn" is its CR 603.7b duration, not the
  -- condition's.
  TriggerCondition.Leaves _ -> False
  TriggerCondition.LeavesZone t -> Turn.isControllersTurn (LeavesZoneTrigger.scope t)
  TriggerCondition.PutIntoZone t -> Turn.isControllersTurn (PutIntoZoneTrigger.scope t)
  TriggerCondition.Countered _ -> False
  TriggerCondition.DamageToPlayerPrevented _ -> False
  TriggerCondition.SelfPreventsDamage _ -> False
  TriggerCondition.SelfRegenerates -> False
  -- CR 702.179d.
  TriggerCondition.LifeChanges lifeTrigger -> Turn.isControllersTurn (LifeTrigger.scope lifeTrigger)
  -- CR 122.6: only CR 715.3c's turn-based action is on the controller's own turn;
  -- CR 715.3a's entry replacement fires whenever the Saga enters.
  TriggerCondition.CountersChange _ -> False
  TriggerCondition.SelfBecomesClassLevel _ -> False
  TriggerCondition.TrackerChanges _ -> False
  -- CR 601.2i, CR 117.1a: the condition's own TurnScope (CR 603.3a, CR 109.5).
  TriggerCondition.SpellCast (SpellCast.MkSpellCast _ scope _ _ _ _ _ _ _ _) -> Turn.isControllersTurn scope
  -- CR 117.1b.
  TriggerCondition.AbilityActivated _ -> False
  TriggerCondition.PutOntoStack _ -> False
  TriggerCondition.BecomesTargeted {} -> False
  -- CR 715.3c is on the Saga controller's own turn, but CR 715.3a can put the last
  -- lore counter on during anybody's.
  TriggerCondition.AbilityWatch _ -> False
  -- CR 726.1, CR 726.2: a crowning happens on anybody's turn.
  TriggerCondition.PlayerBecomesMonarch _ -> False
  -- CR 514.2 ending a control effect on a given turn is the DURATION's doing, not
  -- this condition's.
  TriggerCondition.ControlChanges _ -> False
  -- CR 603.12: on whatever turn the creating ability resolved.
  TriggerCondition.Reflexive -> False

-- CR 603.7a: create a delayed triggered ability, appended so it never fires on
-- an event that already happened. Every entry is built here.
--
-- `armed` is armOnset's answer.
--
-- CR 113.7a: `declared` is what the entry can arm by name, the declarations its
-- creator read: Projection.delayedReadBy for a resolving object, and
-- Projection.delayedSnapshotOf its source for every other creator.
--
-- CR 607.5: `acquisition` is the one whose choices and entrants the entry reads
-- off its source: Game.readingAcquisition for a resolving ability, so it
-- matches the until-return link the same resolution recorded, and
-- Game.acquisitionOf for every other creator. CR 603.7 / 608.2c: `resolution`
-- is the resolving object creating it, whose entry links alone the entry reads
-- ("this way"), and Nothing for every other creator.
armDelayed :: DelayedKind.DelayedKind -> TriggeredAbility.TriggeredAbility Card.Type.Card (GrantedAbility.Type.GrantedAbility Card.Type.Card) -> Map.Map AbilityName.AbilityName (TriggeredAbility.TriggeredAbility Card.Type.Card (GrantedAbility.Type.GrantedAbility Card.Type.Card)) -> ObjectId.ObjectId -> Acquisition.Acquisition -> Maybe ObjectId.ObjectId -> PlayerId.PlayerId -> Map.Map SlotName.SlotName Binding.Type.Binding -> Maybe TurnWindow.TurnWindow -> Maybe Expiry.Type.Expiry -> GameState.GameState -> GameState.GameState
armDelayed kind ability declared source acquisition resolution controller captured armed expiry gs = case armed of
  -- The onset names no turn or no player, so the ability could never fire (CR
  -- 603.7a).
  Nothing -> gs
  Just window ->
    let -- CR 603.7a's creation moment, from the same counter every other moment
        -- comes from, so CR 701.27g can compare it against Object.turnedOverAt.
        -- Not the resolving object's stamp: one resolution can arm several.
        (createdAt, gs1) = Game.freshTimestamp gs
        entry =
          DelayedTrigger.MkDelayedTrigger
            { DelayedTrigger.ability = ability,
              DelayedTrigger.source = source,
              DelayedTrigger.controller = controller,
              DelayedTrigger.bindings = captured,
              -- CR 608.2h: read once, as the entry is created.
              DelayedTrigger.choices = (SourceContext.choicesOf acquisition source gs) {SourceChoices.resolution = resolution},
              DelayedTrigger.delayed = declared,
              DelayedTrigger.window = window,
              DelayedTrigger.expiry = expiry,
              DelayedTrigger.createdAt = createdAt,
              -- CR 603.12: every event already recorded is behind it.
              DelayedTrigger.armedIn = Bookkeeping.nextEventGroup (GameState.bookkeeping gs),
              DelayedTrigger.kind = kind
            }
     in gs1 {GameState.stored = (GameState.stored gs1) {StoredEffects.delayedTriggers = StoredEffects.delayedTriggers (GameState.stored gs1) |> entry}}

-- An effect says `ability`, `bearer`'s, triggers, under `you`r control (Trigger
-- Happy): an entry for each time it does (CR 603.2d), none where an effect
-- keeps it from triggering. Its intervening "if" is ignored now and checked as
-- it resolves (Trigger Happy's ruling of 2022-10-07; CR 603.4). With no event
-- it binds only what its bearer and the board say, and what refers to the event
-- finds nothing (its ruling).
-- (data/scenarios/trigger-happy-*)
--
-- `given` is what an event it is treated as triggering on binds
-- (`forceSelfAttacks`), and empty for none.
force :: PlayerId.PlayerId -> ObjectId.ObjectId -> Map.Map SlotName.SlotName Binding.Type.Binding -> TriggeredAbility.TriggeredAbility Card.Type.Card (GrantedAbility.Type.GrantedAbility Card.Type.Card) -> GameState.GameState -> GameState.GameState
force you bearer given ability gs =
  let captured = PendingTrigger.bindings (eventless you bearer given ability gs)
      arm = armDelayed DelayedKind.Forced ability (Projection.delayedSnapshotOf bearer gs) bearer (Game.acquisitionFor (TriggeredAbility.name ability) bearer gs) Nothing you captured (Just TurnWindow.AnyTurn) Nothing
      times = if PlayerEffect.silencesTriggers you bearer ability gs then 0 else 1 + PlayerEffect.additionalTriggers you bearer ability gs
   in Foldable.foldl' (\g _ -> arm g) gs (List.genericReplicate times ())

-- `bearer`'s ability as `you` would put it on the stack with no event behind it:
-- one an effect says triggers (`force`), or a copy of one that never triggered
-- (Resolve.Arms.Objects.copyChapter). `given` is `force`'s.
eventless :: PlayerId.PlayerId -> ObjectId.ObjectId -> Map.Map SlotName.SlotName Binding.Type.Binding -> TriggeredAbility.TriggeredAbility Card.Type.Card (GrantedAbility.Type.GrantedAbility Card.Type.Card) -> GameState.GameState -> PendingTrigger.PendingTrigger
eventless you bearer given ability gs =
  let declared = Projection.delayedSnapshotOf bearer gs
      -- What the event would have bound names nothing, answered so rather than
      -- left unbound, which a CR 601.2c offer would take for a slot not chosen
      -- yet; a number it would have given is 0 (CR 107.2).
      condition = TriggeredAbility.condition ability
      unfilled = Map.fromSet (const Binding.unfilled) (Set.union (Event.Binding.eventBindingSlots condition) (Event.Binding.eventBindingSlotsSometimes condition))
      bare = PendingTrigger.MkPendingTrigger (TriggerSource.OfObject bearer) you ability (Map.unions [given, Trigger.bearerRecord gs bearer ability, Trigger.hostIfReferredTo declared gs bearer ability, unfilled]) Nothing Nothing (Bookkeeping.nextEventGroup (GameState.bookkeeping gs)) 1 declared Nothing Nothing []
   in Trigger.amountsFixed gs bare

-- CR 508.3a: an effect says `bearer`'s "whenever this creature attacks"
-- triggers trigger (The Vast Scrier): each of its own attack abilities that
-- would have on its being declared attacking what it is attacking, and none
-- where it is attacking nothing. No declaration is recorded (CR 508.4), so
-- nothing else sees one
-- (docs/decisions/which-attack-triggers-the-vast-scrier-triggers.md).
-- (data/scenarios/the-vast-scrier-*)
forceSelfAttacks :: PlayerId.PlayerId -> ObjectId.ObjectId -> GameState.GameState -> GameState.GameState
forceSelfAttacks you bearer gs = Maybe.fromMaybe gs $ do
  target <- Map.lookup bearer (Combat.attackers (TurnRegisters.combat (GameState.turn gs)))
  defender <- Defender.playerOf Projection.viewWithLastKnownAnywhere target gs
  snapshot <- Projection.objectSnapshot bearer gs
  let declared = GameEvent.AttackerDeclared (AttackerDeclared.MkAttackerDeclared bearer defender target 1 you snapshot)
      board = Trigger.battlefieldCandidates gs
      triggersOn ability = do
        half <- Foldable.find (\half -> Match.matchesAt Map.empty Nothing board gs Nothing [] gs bearer you half declared) (selfAttacks (TriggeredAbility.condition ability))
        Just (Event.Binding.eventBindingsOver board gs gs Nothing Map.empty bearer you half declared, ability)
  Just (Foldable.foldl' (\g (given, ability) -> force you bearer given ability g) gs (Maybe.mapMaybe triggersOn (Trigger.abilitiesOf (Projection.project bearer gs))))

-- CR 508.3a: the halves of a condition (CR 603.1b) that say "whenever this
-- creature attacks", whatever it attacks. One also naming the creature's
-- company ("attacks alone", CR 702.149a's training) says something else.
selfAttacks :: TriggerCondition.TriggerCondition -> [TriggerCondition.TriggerCondition]
selfAttacks condition = case condition of
  TriggerCondition.AnyOf conditions -> Foldable.concatMap selfAttacks conditions
  TriggerCondition.Attacks (AttackTrigger.Attacker t) | Filter.namesSource (AttackerTrigger.creature t) && AttackerTrigger.company t == AttackCompany.AnyCompany -> [condition]
  _ -> []

-- CR 603.7a: the printed Onset as the game first stores it. "Your next turn"
-- has not begun yet, so settleOnsets supplies its number later.
--
-- CR 500.7: "that turn" is the extra turn this resolution just created for the
-- controller. CR 500.8: "that combat" is the combat phase it just added. Where
-- there is none, or `seat` reads the ref as nobody, nothing is armed.
armOnset :: (PlayerRef.PlayerRef -> Maybe PlayerId.PlayerId) -> ObjectId.ObjectId -> PlayerId.PlayerId -> GameState.GameState -> Onset.Onset -> Maybe TurnWindow.TurnWindow
armOnset seat source controller gs onset = case onset of
  Onset.Immediately -> Just TurnWindow.AnyTurn
  Onset.FromNextTurnOf Nothing -> Just (TurnWindow.NextTurnOf Nothing)
  Onset.FromNextTurnOf (Just ref) -> fmap (TurnWindow.NextTurnOf . Just) (seat ref)
  Onset.FromThatExtraTurn -> fmap TurnWindow.OnExtraTurn (Turn.thatExtraTurn source controller gs)
  Onset.FromThatCombatPhase anchor -> fmap TurnWindow.InCombatPhase (Turn.addedCombatPhase anchor gs)

-- CR 603.7a: a turn has begun, so settle every delayed entry waiting for it and
-- drop every entry whose turn is over. Called once the new turn's number and
-- active player are in place, and only for a turn that actually begins (CR
-- 614.10a, 800.4k).
--
-- The number is sampled here because nothing in GameState remembers which
-- player each earlier turn belonged to. Settling comes before dropping, and
-- only numbers strictly behind go, so an entry settled onto this turn stays. A
-- dropped entry's event cannot occur again.
--
-- An entry with a stated duration is dropped here too: a duration keeps an
-- ability armed for its event's next occurrence, not for a turn its printed
-- text never named. Triggering ends entries in delayedPending (CR 603.7b).
--
-- `begun` is the ExtraTurn.createdAt of the extra turn beginning, if this is
-- one. An entry waiting for an extra turn no longer pending is dropped, CR
-- 800.4k having spent it unbegun.
settleOnsets :: Maybe Timestamp.Timestamp -> GameState.GameState -> GameState.GameState
settleOnsets begun gs =
  let settled entry = case DelayedTrigger.window entry of
        -- Settled even if the step it waits for is then skipped: that is
        -- lost, not deferred (CR 614.10a).
        TurnWindow.NextTurnOf named
          | maybe True (Turn.isActive gs) named ->
              entry {DelayedTrigger.window = TurnWindow.OnTurn (TurnRegisters.turnNumber (GameState.turn gs))}
        TurnWindow.NextTurnOf _ -> entry
        -- CR 500.7: this extra turn and no other, one created later and so
        -- taken first included.
        TurnWindow.OnExtraTurn stamp
          | Just stamp == begun ->
              entry {DelayedTrigger.window = TurnWindow.OnTurn (TurnRegisters.turnNumber (GameState.turn gs))}
        TurnWindow.OnExtraTurn _ -> entry
        TurnWindow.InCombatPhase _ -> entry
        TurnWindow.AnyTurn -> entry
        -- `live` is what ends it.
        TurnWindow.OnTurn _ -> entry
        TurnWindow.Lapsed _ -> entry
      live entry = case DelayedTrigger.window entry of
        TurnWindow.AnyTurn -> True
        TurnWindow.NextTurnOf _ -> True
        TurnWindow.OnExtraTurn stamp -> Foldable.any ((== stamp) . ExtraTurn.createdAt) (GameState.extraTurns gs)
        TurnWindow.OnTurn n -> n >= TurnRegisters.turnNumber (GameState.turn gs)
        -- Its turn is now over.
        TurnWindow.InCombatPhase _ -> False
        -- CR 514.2 ended it last turn; a turn whose cleanup no gather followed
        -- (CR 500.11's skipped ending phase) retires it here.
        TurnWindow.Lapsed _ -> False
   in gs {GameState.stored = (GameState.stored gs) {StoredEffects.delayedTriggers = Seq.filter live (fmap settled (StoredEffects.delayedTriggers (GameState.stored gs)))}}

-- CR 500.8: phases have been added, so every "at the beginning of that combat"
-- entry's count is renumbered to go on naming the phase it named. Twin of
-- Expiry.recountCombatPhases.
-- (cr-500-8-world-at-war-after-moraug-s-landfall-leaves-its-untap-at-its-own-combat,
-- cr-500-11-moraug-s-untap-is-lost-with-its-skipped-combat-with-world-at-war-s-behind-it)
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

-- CR 500.8 / 614.10a: a combat phase has been reached (it begins, or CR 500.11
-- skips it), so retire every "at the beginning of that combat" entry whose phase
-- it can no longer be: one naming this phase when it is skipped, and one naming
-- more phases than are left behind this one. Not left to the next turn: a combat
-- phase added later in the turn brings delayedArmed's count back round to the
-- gone phase's. Twin of Expiry.reachCombatPhase.
--
-- Unprinted: no card skips a beginning of combat step alone, so an entry whose
-- phase begins fires there and needs no pin.
--
-- (cr-614-10a-world-at-war-s-trigger-is-spent-with-its-skipped-combat-phase)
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
