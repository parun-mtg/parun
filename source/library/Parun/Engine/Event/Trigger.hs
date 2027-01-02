{-# LANGUAGE Safe #-}

-- The trigger scan (CR 603.2, CR 603.10): which abilities trigger on a batch of
-- events, delayed triggers coming due, and the state triggers. Nothing here
-- raises an event.
module Parun.Engine.Event.Trigger where

import Control.Monad ((>=>))
import qualified Control.Monad as Monad
import qualified Data.Bifoldable as Bifoldable
import qualified Data.Containers.ListUtils as ListUtils
import qualified Data.Foldable as Foldable
import qualified Data.List as List
import Data.List.NonEmpty (NonEmpty ((:|)))
import qualified Data.List.NonEmpty as NonEmpty
import qualified Data.Map.Lazy as Map.Lazy
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Semigroup as Semigroup
import Data.Sequence ((|>))
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Data.Traversable as Traversable
import qualified Numeric.Natural as Natural.Type
import qualified Parun.Engine.Battle as Battle
import qualified Parun.Engine.Binding as Binding
import qualified Parun.Engine.Condition as Condition
import qualified Parun.Engine.Count as Count
import qualified Parun.Engine.Decide as Decide
import qualified Parun.Engine.EffectZone as EffectZone
import qualified Parun.Engine.Event.Binding as Event.Binding
import qualified Parun.Engine.Event.Match as Match
import qualified Parun.Engine.Expiry as Expiry
import qualified Parun.Engine.Filter as Filter
import qualified Parun.Engine.Game as Game
import qualified Parun.Engine.Keyword as Keyword
import qualified Parun.Engine.Modal as Modal
import qualified Parun.Engine.Plane as Plane
import qualified Parun.Engine.PlayerDesignation as PlayerDesignation
import qualified Parun.Engine.PlayerEffect as PlayerEffect
import qualified Parun.Engine.Projection as Projection
import qualified Parun.Engine.Projection.View as Projection
import qualified Parun.Engine.Quantity as Quantity
import qualified Parun.Engine.Referent as Referent
import qualified Parun.Engine.Replacement as Replacement
import qualified Parun.Engine.Resolve.Slots as Slots
import qualified Parun.Engine.Snapshot as Snapshot
import qualified Parun.Engine.Turn as Turn
import qualified Parun.Engine.Vanguard as Vanguard
import qualified Parun.Engine.Visibility as Visibility
import qualified Parun.Extra.Natural as Natural
import qualified Parun.Types.AbilityName as AbilityName
import qualified Parun.Types.AbilityPutOntoStack as AbilityPutOntoStack
import qualified Parun.Types.AbilityTriggered as AbilityTriggered
import qualified Parun.Types.AbilityWasActivated as AbilityWasActivated
import qualified Parun.Types.ActedCards as ActedCards
import qualified Parun.Types.ActingPermanent as ActingPermanent
import qualified Parun.Types.ActivatedAbilitySource as ActivatedAbilitySource
import qualified Parun.Types.Announced as Announced
import qualified Parun.Types.AttachDirection as AttachDirection
import qualified Parun.Types.AttachmentTrigger as AttachmentTrigger
import qualified Parun.Types.AttackTarget as AttackTarget
import qualified Parun.Types.AttackTrigger as AttackTrigger
import qualified Parun.Types.AttackedTrigger as AttackedTrigger
import qualified Parun.Types.AttackerBlocked as AttackerBlocked
import qualified Parun.Types.AttackerDeclared as AttackerDeclared
import qualified Parun.Types.AttackerUnblocked as AttackerUnblocked
import qualified Parun.Types.Ballot as Ballot
import qualified Parun.Types.BallotChoice as BallotChoice
import qualified Parun.Types.Batching as Batching
import qualified Parun.Types.BattlefieldCandidate as BattlefieldCandidate
import qualified Parun.Types.BecameAttached as BecameAttached
import qualified Parun.Types.BecameAttacked as BecameAttacked
import qualified Parun.Types.BecameBlocking as BecameBlocking
import qualified Parun.Types.BecameDesignated as BecameDesignated
import qualified Parun.Types.BecameTapped as BecameTapped
import qualified Parun.Types.BecameTarget as BecameTarget
import qualified Parun.Types.BecameUnattached as BecameUnattached
import qualified Parun.Types.BecameUntapped as BecameUntapped
import qualified Parun.Types.BecomesTapState as BecomesTapState
import qualified Parun.Types.BecomesTargetedTrigger as BecomesTargetedTrigger
import qualified Parun.Types.BindAmount as BindAmount
import qualified Parun.Types.Binding as Binding.Type
import qualified Parun.Types.BlockTrigger as BlockTrigger
import qualified Parun.Types.BlocksDeclared as BlocksDeclared
import qualified Parun.Types.Bookkeeping as Bookkeeping
import qualified Parun.Types.Card as Card
import qualified Parun.Types.CardAbilities as CardAbilities
import qualified Parun.Types.CausedBy as CausedBy
import qualified Parun.Types.ChaosCause as ChaosCause
import qualified Parun.Types.ChoseSecretly as ChoseSecretly
import qualified Parun.Types.ClassLevelChange as ClassLevelChange
import qualified Parun.Types.CoinFlipped as CoinFlipped
import qualified Parun.Types.CommittedCrime as CommittedCrime
import qualified Parun.Types.ContinuousEffect as ContinuousEffect
import qualified Parun.Types.ControlChanged as ControlChanged
import qualified Parun.Types.ControlDirection as ControlDirection
import qualified Parun.Types.ControlSubject as ControlSubject
import qualified Parun.Types.ControlTrigger as ControlTrigger
import qualified Parun.Types.Convoking as Convoking
import qualified Parun.Types.CostAnswered as CostAnswered
import qualified Parun.Types.CountedAct as CountedAct
import qualified Parun.Types.CounterChange as CounterChange
import qualified Parun.Types.CounterGrouping as CounterGrouping
import qualified Parun.Types.CounterTrigger as CounterTrigger
import qualified Parun.Types.Countering as Countering
import qualified Parun.Types.CountersPlaced as CountersPlaced
import qualified Parun.Types.Crewing as Crewing
import qualified Parun.Types.Crowned as Crowned
import qualified Parun.Types.DamageEvent as DamageEvent
import qualified Parun.Types.DamagePrevented as DamagePrevented
import qualified Parun.Types.DelayedKind as DelayedKind
import qualified Parun.Types.DelayedTrigger as DelayedTrigger
import qualified Parun.Types.DieResult as DieResult
import qualified Parun.Types.DiscardSubject as DiscardSubject
import qualified Parun.Types.DiscardTrigger as DiscardTrigger
import qualified Parun.Types.DiscardWay as DiscardWay
import qualified Parun.Types.Discarded as Discarded
import qualified Parun.Types.Drew as Drew
import qualified Parun.Types.Enlisted as Enlisted
import qualified Parun.Types.EntersTrigger as EntersTrigger
import qualified Parun.Types.EventGroup as EventGroup
import qualified Parun.Types.Expended as Expended
import qualified Parun.Types.Exploited as Exploited
import qualified Parun.Types.Face as Face
import qualified Parun.Types.Filter as Filter.Type
import qualified Parun.Types.Game as Game.Type
import qualified Parun.Types.GameEvent as GameEvent
import qualified Parun.Types.GameSettings as GameSettings
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.GrantedAbility as GrantedAbility
import qualified Parun.Types.HalfUnlocked as HalfUnlocked
import qualified Parun.Types.HeldBoard as HeldBoard
import qualified Parun.Types.Instructed as Instructed
import qualified Parun.Types.KeptDrawUnrevealed as KeptDrawUnrevealed
import qualified Parun.Types.Keyword as Keyword.Type
import qualified Parun.Types.KnownPrintings as KnownPrintings
import qualified Parun.Types.LandPlayed as LandPlayed
import qualified Parun.Types.LastKnown as LastKnown
import qualified Parun.Types.LeavesTrigger as LeavesTrigger
import qualified Parun.Types.LeavesZoneTrigger as LeavesZoneTrigger
import qualified Parun.Types.LeavingPermanent as LeavingPermanent
import qualified Parun.Types.LeftTheGame as LeftTheGame
import qualified Parun.Types.LifeChange as LifeChange
import qualified Parun.Types.LifeTrigger as LifeTrigger
import qualified Parun.Types.ListedSubtype as ListedSubtype
import qualified Parun.Types.LoggedEvent as LoggedEvent
import qualified Parun.Types.Looked as Looked
import qualified Parun.Types.ManaAbilityResolved as ManaAbilityResolved
import qualified Parun.Types.ManaAdded as ManaAdded
import qualified Parun.Types.ManifestedDread as ManifestedDread
import qualified Parun.Types.MatchScope as MatchScope
import qualified Parun.Types.Mentored as Mentored
import qualified Parun.Types.MillTrigger as MillTrigger
import qualified Parun.Types.Milled as Milled
import qualified Parun.Types.Modification as Modification
import qualified Parun.Types.Moved as Moved
import qualified Parun.Types.MulliganDeclared as MulliganDeclared
import qualified Parun.Types.Object as Object
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.ObjectSnapshot as ObjectSnapshot
import qualified Parun.Types.OwnedZone as OwnedZone
import qualified Parun.Types.PendingTrigger as PendingTrigger
import qualified Parun.Types.PermanentActed as PermanentActed
import qualified Parun.Types.PermanentAction as PermanentAction
import qualified Parun.Types.PermanentActsTrigger as PermanentActsTrigger
import qualified Parun.Types.PermanentIsDealtDamage as PermanentIsDealtDamage
import qualified Parun.Types.PermanentWasSacrificed as PermanentWasSacrificed
import qualified Parun.Types.PlanarDieRolled as PlanarDieRolled
import qualified Parun.Types.PlayerActed as PlayerActed
import qualified Parun.Types.PlayerActsTrigger as PlayerActsTrigger
import qualified Parun.Types.PlayerCountersPlaced as PlayerCountersPlaced
import qualified Parun.Types.PlayerCountersRemoved as PlayerCountersRemoved
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.ProjectedCharacteristics as PC
import qualified Parun.Types.Prompt as Prompt
import qualified Parun.Types.PutIntoZoneTrigger as PutIntoZoneTrigger
import qualified Parun.Types.RangeOfInfluence as RangeOfInfluence
import qualified Parun.Types.Recipient as Recipient
import qualified Parun.Types.Regenerated as Regenerated
import qualified Parun.Types.Resolving as Resolving
import qualified Parun.Types.RevealCause as RevealCause
import qualified Parun.Types.Revealed as Revealed
import qualified Parun.Types.SacrificeTrigger as SacrificeTrigger
import qualified Parun.Types.Scratch as Scratch
import qualified Parun.Types.SecretChoice as SecretChoice
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.Snapshots as Snapshots
import qualified Parun.Types.Source as Source
import qualified Parun.Types.SpellCast as SpellCast
import qualified Parun.Types.SpellWasCast as SpellWasCast
import qualified Parun.Types.SpellWasCopied as SpellWasCopied
import qualified Parun.Types.StateTrigger as StateTrigger
import qualified Parun.Types.StepBegan as StepBegan
import qualified Parun.Types.StepBegins as StepBegins
import qualified Parun.Types.StickerPut as StickerPut
import qualified Parun.Types.StoredEffects as StoredEffects
import qualified Parun.Types.Subtype as Subtype
import qualified Parun.Types.TappedForKeyword as TappedForKeyword
import qualified Parun.Types.TappedForMana as TappedForMana
import qualified Parun.Types.TappedToPay as TappedToPay
import qualified Parun.Types.TrackerChange as TrackerChange
import qualified Parun.Types.Transformed as Transformed
import qualified Parun.Types.TriggerCondition as TriggerCondition
import qualified Parun.Types.TriggerEntry as TriggerEntry
import qualified Parun.Types.TriggerSource as TriggerSource
import qualified Parun.Types.TriggeredAbility as TriggeredAbility
import qualified Parun.Types.TriggeredAbilitySource as TriggeredAbilitySource
import qualified Parun.Types.TurnRegisters as TurnRegisters
import qualified Parun.Types.TurnWindow as TurnWindow
import qualified Parun.Types.TurnedFaceUp as TurnedFaceUp
import qualified Parun.Types.TurnedUpOffDeck as TurnedUpOffDeck
import qualified Parun.Types.TypeLine as TypeLine
import qualified Parun.Types.UnblockedTrigger as UnblockedTrigger
import qualified Parun.Types.VentureMarkerEntered as VentureMarkerEntered
import qualified Parun.Types.VisitRoll as VisitRoll
import qualified Parun.Types.VoteFinished as VoteFinished
import qualified Parun.Types.Voted as Voted
import qualified Parun.Types.Zone as Zone
import qualified Parun.Types.ZoneChange as ZoneChange

-- CR 603.10's "objects that exist immediately after an event": the whole
-- battlefield rather than a diff, since only a full reading tells "unchanged"
-- from "not there". Projected once for the whole board, for cost, and again
-- where the event earned a player a designation (CR 702.131d, CR 702.195c).
--
-- CR 611.2b: swept first, since a duration the event itself ended is over by
-- then.
-- (data/scenarios/leaves-trigger/cr-603-10-a-sludge-strider-handed-back-sees-the-artifact-that-left-not-the-one-that-entered.json)
battlefieldCandidates :: GameState.GameState -> Map.Map ObjectId.ObjectId (BattlefieldCandidate.BattlefieldCandidate PC.ProjectedCharacteristics)
battlefieldCandidates unswept =
  let gs = Expiry.sweep (PlayerEffect.settling unswept) unswept
      pcs = Projection.projectAll gs
      sampled board = battlefieldCandidatesGiven board (Projection.controlGrants gs)
   in case PlayerDesignation.owing pcs gs of
        Nothing -> sampled pcs gs
        Just designated -> sampled (Projection.projectAll designated) designated

-- The same sample over a board and grant list the caller already took of that
-- same `gs`.
battlefieldCandidatesGiven :: Map.Map ObjectId.ObjectId PC.ProjectedCharacteristics -> [Projection.ControlGrant] -> GameState.GameState -> Map.Map ObjectId.ObjectId (BattlefieldCandidate.BattlefieldCandidate PC.ProjectedCharacteristics)
battlefieldCandidatesGiven pcs grants gs =
  Map.fromList
    ( Maybe.mapMaybe
        (\oid -> fmap (\ctrl -> (oid, BattlefieldCandidate.MkBattlefieldCandidate {BattlefieldCandidate.controller = ctrl, BattlefieldCandidate.characteristics = Projection.projectGiven pcs oid gs, BattlefieldCandidate.attached = Game.attachments oid gs, BattlefieldCandidate.counters = Projection.countersOf oid gs})) (Projection.controllerOfGiven grants oid gs))
        (Set.toAscList (GameState.battlefield gs))
    )

-- CR 702.70a: the printed and granted triggered abilities, those rule 702 mints
-- from keywords, and rule 310.12b's Siege ability, all off the finished
-- projection. The minted ones take no CR 612 text change (CR 702.1). An augment
-- card's half of an ability is none yet.
abilitiesOf :: PC.ProjectedCharacteristics -> [TriggeredAbility.TriggeredAbility Card.Card (GrantedAbility.GrantedAbility Card.Card)]
abilitiesOf pc = filter (not . Projection.isHalf . TriggeredAbility.modal) (PC.triggeredAbilities pc) <> Projection.mintedTriggeredAbilitiesOf pc <> Battle.triggeredAbilitiesOf pc

-- CR 113.6m's "functions ONLY in that zone", asked of a permanent read as being
-- on the battlefield, a look-back candidate included (CR 608.2h). A dies
-- trigger whose effect names the graveyard it just died into is exempted by
-- `zonesFunctionedIn`'s `conditionPutsSelfInto`
-- (`Parun.ZoneTriggerSpec.anyOfEffectZoneTriggerSpec`).
--
-- The delayed map is the projection's too (CR 707.2). It never has to hold a
-- grantor's text (Parun.AbilitySlotLintSpec's quoted-arm lint); a lending
-- card's is filed in it under that card's name (Binding.delayedAsRead).
battlefieldAbilitiesOf :: PC.ProjectedCharacteristics -> [(TriggerCondition.TriggerCondition, TriggeredAbility.TriggeredAbility Card.Card (GrantedAbility.GrantedAbility Card.Card))]
battlefieldAbilitiesOf pc = Maybe.mapMaybe (functionsIn (PC.subtypes pc) (PC.delayedAbilities pc) Zone.Battlefield) (abilitiesOf pc)

-- CR 603.10's first sentence, per EVENT GROUP: the permanents that existed
-- immediately after the event, with the abilities and the CR 603.3a controller
-- each had THEN. The live board is wrong for a permanent that entered later in
-- the batch, or whose abilities or controller changed after the event.
onBattlefieldOf :: Map.Map ObjectId.ObjectId (BattlefieldCandidate.BattlefieldCandidate PC.ProjectedCharacteristics) -> Map.Map ObjectId.ObjectId (PlayerId.PlayerId, [(TriggerCondition.TriggerCondition, TriggeredAbility.TriggeredAbility Card.Card (GrantedAbility.GrantedAbility Card.Card))])
onBattlefieldOf =
  Map.map
    (\candidate -> (BattlefieldCandidate.controller candidate, battlefieldAbilitiesOf (BattlefieldCandidate.characteristics candidate)))

-- The trigger sources read off the board as it stands rather than off an event:
-- the zones CR 113.6 lets a non-permanent's abilities function in. Many scans
-- of one board share one, and eventTriggersGiven's `commandAt` takes
-- `standingCommand` alone of each filed board: the fields stay lazy.
data Standing = MkStanding
  { standingGraveyards :: Map.Map ObjectId.ObjectId (PlayerId.PlayerId, [(TriggerCondition.TriggerCondition, TriggeredAbility.TriggeredAbility Card.Card (GrantedAbility.GrantedAbility Card.Card))]),
    standingExile :: Map.Map ObjectId.ObjectId (PlayerId.PlayerId, [(TriggerCondition.TriggerCondition, TriggeredAbility.TriggeredAbility Card.Card (GrantedAbility.GrantedAbility Card.Card))]),
    standingStated :: Map.Map ObjectId.ObjectId (PlayerId.PlayerId, [(TriggerCondition.TriggerCondition, TriggeredAbility.TriggeredAbility Card.Card (GrantedAbility.GrantedAbility Card.Card))]),
    standingCommand :: Map.Map ObjectId.ObjectId (PlayerId.PlayerId, [(TriggerCondition.TriggerCondition, TriggeredAbility.TriggeredAbility Card.Card (GrantedAbility.GrantedAbility Card.Card))])
  }

-- `gs`'s Standing.
standingOf :: GameState.GameState -> Standing
standingOf gs =
  let -- CR 113.6k and CR 113.6m: every card in every graveyard carrying at least
      -- one ability those rules put there. For cost, a card is projected only
      -- if its ability face passes `functionsIn` or a grant is in force
      -- (`graveyardGrantInForce`).
      --
      -- The abilities offered are the PROJECTION's, since CR 613.1 names no
      -- zone (data/scenarios/zone-trigger's "CR 613.1f Yixlid Jailer keeps a
      -- milled Narcomoeba from triggering"). The controller is the OWNER (CR
      -- 113.8, CR 108.4).
      --
      -- This is the whole graveyard as it stands: eventTriggersGiven's
      -- `arrivedLater` narrows it per event group (CR 603.10), and its
      -- `leftZone` and `ceased` add what has gone since. The `_ -> Nothing` arm
      -- keeps this disjoint from `ceased`.
      --
      -- The KEYWORD-MINTED abilities are NOT filtered by `functionsIn`: the
      -- rule minting each states the zone itself (CR 702.59a).
      graveyardCandidate oid = case Game.lookupObject oid gs of
        Just obj
          | Just face <- Projection.abilityFaceOf oid obj gs ->
              let inGraveyard subtypes cardTypes triggered keywords = Maybe.mapMaybe (functionsIn subtypes (Face.delayedAbilities face) Zone.Graveyard) triggered <> fmap whole (Keyword.graveyardTriggeredAbilitiesOf cardTypes keywords)
               in case inGraveyard (Set.fromList (TypeLine.subtypes (Face.typeLine face))) (TypeLine.types (Face.typeLine face)) (Face.triggeredAbilities face) (Face.keywordSet face) of
                    [] | not graveyardGrantInForce -> Nothing
                    _ ->
                      let pc = Projection.project oid gs
                       in case inGraveyard (PC.subtypes pc) (PC.cardTypes pc) (PC.triggeredAbilities pc) (Map.keysSet (PC.keywords pc)) of
                            [] -> Nothing
                            abilities -> Just (oid, (Object.owner obj, abilities))
        _ -> Nothing
      -- Does anything grant a keyword that mints a graveyard trigger, or a
      -- triggered ability outright (CR 613.1f)? A thunk. Asked with both spell
      -- types, since haunt mints only on an instant or sorcery: a superset.
      graveyardGrantInForce = Projection.mintingOrTriggeredGrantInForce (Keyword.graveyardTriggeredAbilitiesOf Projection.spellStaticTypes) gs
      inGraveyards =
        Map.fromList
          (Foldable.concatMap (Maybe.mapMaybe graveyardCandidate . Foldable.toList) (Map.elems (GameState.graveyard gs)))
      -- CR 113.6k in exile: every card there carrying an ability that functions
      -- from there, as haunt's does (CR 702.55c). Filtered by `functionsIn`,
      -- unlike the command zone's source, whose CR 113.6p is about the OBJECT.
      --
      -- The abilities are the PROJECTION's, since CR 613.1 names no zone
      -- (data/scenarios/special-action/cr-702-62a-the-countered-spell-*.json).
      -- For cost, a card is projected only when its ability face yields such an
      -- ability or a grant is in force (`exileGrantInForce`).
      --
      -- The controller is the OWNER (CR 108.4a). A card exiled FACE DOWN has no
      -- characteristics (CR 406.3a), so none of its own abilities stand here,
      -- only those an effect gave it
      -- (data/scenarios/conjure/darigaaz-shivan-champion-hatches-the-dragon-it-conjures-into-exile.json).
      --
      -- The KEYWORD-MINTED abilities are NOT filtered by `functionsIn`: CR
      -- 702.62a states their zone itself, and their condition (an upkeep) says
      -- nothing about exile. CR 702.35a's madness trigger is
      -- `exiledForMadness`'s.
      exileCandidate oid =
        let inExileZone delayed subtypes triggered keywords = Maybe.mapMaybe (functionsIn subtypes delayed Zone.Exile) triggered <> fmap whole (Keyword.exileTriggeredAbilitiesOf keywords)
            projected obj delayed =
              let pc = Projection.project oid gs
               in case inExileZone delayed (PC.subtypes pc) (PC.triggeredAbilities pc) (PC.keywords pc) of
                    [] -> Nothing
                    abilities -> Just (oid, (Object.owner obj, abilities))
         in case Game.lookupObject oid gs of
              Just obj
                | Object.exiledFaceDown obj -> Monad.guard exileGrantInForce *> projected obj Map.empty
                | Just face <- Projection.abilityFaceOf oid obj gs ->
                    let onFace = inExileZone (Face.delayedAbilities face) (Set.fromList (TypeLine.subtypes (Face.typeLine face))) (Face.triggeredAbilities face) (Face.keywords face)
                     in Monad.guard (not (Foldable.null onFace) || exileGrantInForce) *> projected obj (Face.delayedAbilities face)
              _ -> Nothing
      -- `graveyardGrantInForce`'s exile twin, a thunk too.
      exileGrantInForce = Projection.mintingOrTriggeredGrantInForce (Keyword.exileTriggeredAbilitiesOf . Map.fromSet (const 1)) gs
      inExile = Map.fromList (Maybe.mapMaybe exileCandidate (Set.toAscList (GameState.exile gs)))
      -- CR 113.6b's zones that no source above stands in: a card in a hand, a
      -- library, the ante zone or the command zone, or a spell on the stack,
      -- whose triggered ability STATES that it functions there.
      --
      -- For cost, a card is projected only when its ability face states the
      -- zone it is in, or some grantor hands out a triggered ability that
      -- states one (`statedGrantInForce`, a regression fence).
      --
      -- `inCommand`'s emblems, vanguards and planes are left out (CR 113.6p).
      -- `spellCast` and `revealedInHand` overlap this, so eventTriggersGiven's
      -- `candidates` must list both ahead of it: the left bias keeps their
      -- keyword-minted superset.
      --
      -- The controller is the OWNER off the stack (CR 113.8, CR 108.4) and the
      -- spell's controller on it.
      statesHere zone = Foldable.any (Set.member zone . TriggeredAbility.functionsFrom) . Face.triggeredAbilities
      statingIn = Projection.statingPrintings KnownPrintings.triggersStating gs
      statedCandidate zone stating oid = case Game.lookupObject oid gs of
        Just obj
          | statedGrantInForce || Projection.mayStateZone stating obj,
            Just face <- Projection.abilityFaceOf oid obj gs,
            statedGrantInForce || statesHere zone face,
            not (zone == Zone.Command && Vanguard.functionsFromCommandZone oid gs) ->
              let pc = Projection.project oid gs
                  controller = if zone == Zone.Stack then Maybe.fromMaybe (Object.owner obj) (Projection.controllerOf oid gs) else Object.owner obj
               in case Maybe.mapMaybe (functionsIn (PC.subtypes pc) (PC.delayedAbilities pc) zone) (PC.triggeredAbilities pc) of
                    [] -> Nothing
                    abilities -> Just (oid, (controller, abilities))
        _ -> Nothing
      statedGrantInForce =
        Projection.grantInForce
          ( \m -> case m of
              Modification.GainAbility (GrantedAbility.Triggered ability) -> not (Set.null (TriggeredAbility.functionsFrom ability))
              _ -> False
          )
          gs
      inStatedZones =
        Map.fromList
          ( Projection.foldZoneCards GameState.hand (Maybe.maybeToList . statedCandidate Zone.Hand (statingIn Zone.Hand)) gs
              <> Projection.foldZoneCards GameState.library (Maybe.maybeToList . statedCandidate Zone.Library (statingIn Zone.Library)) gs
              <> Maybe.mapMaybe (statedCandidate Zone.Stack (statingIn Zone.Stack)) (Game.allStacks gs)
              <> Maybe.mapMaybe (statedCandidate Zone.Command (statingIn Zone.Command)) (Set.toAscList (GameState.command gs))
              <> Maybe.mapMaybe (statedCandidate Zone.Ante (statingIn Zone.Ante)) (Set.toAscList (GameState.ante gs))
          )
      -- CR 114.4 / CR 113.6p: every ability of these objects functions in the
      -- command zone, so none is filtered through `functionsIn`: CR 113.6's
      -- default would send an emblem's upkeep trigger to the battlefield.
      --
      -- Not the whole zone, which also holds commanders and dungeon cards (CR
      -- 113.6, CR 309.4c): Vanguard.functionsFromCommandZone is the list (CR
      -- 113.6p, 313.4, 902.7).
      --
      -- The controller is the OWNER of an emblem (CR 114.2) or a vanguard (CR
      -- 902.6), and the planar controller of a face-up plane (CR 901.6):
      -- Plane.commandControllerOf.
      --
      -- An emblem's abilities are read unprojected (CR 114.3): no CR 613.1f
      -- remover in the pool reaches it.
      commandCandidate oid = case Game.lookupObject oid gs of
        Nothing -> Nothing
        Just obj ->
          if not (Vanguard.functionsFromCommandZone oid gs)
            then Nothing
            else case Projection.abilityFaceOf oid obj gs of
              Nothing -> Nothing
              Just face -> case if Plane.isPlanarCard oid gs && grantsTrigger then PC.triggeredAbilities (Projection.project oid gs) else Face.triggeredAbilities face of
                [] -> Nothing
                abilities -> Just (oid, (Plane.commandControllerOf oid obj gs, fmap whole abilities))
      -- CR 613.1f / 901.7: is an effect granting a triggered ability in force?
      -- Only then can a face-up plane card have one it does not print.
      grantsTrigger =
        Projection.grantInForce
          ( \m -> case m of
              Modification.GainAbility (GrantedAbility.Triggered _) -> True
              _ -> False
          )
          gs
      inCommand =
        Map.fromList
          (Maybe.mapMaybe commandCandidate (Set.toAscList (GameState.command gs)))
   in MkStanding
        { standingGraveyards = inGraveyards,
          standingExile = inExile,
          standingStated = inStatedZones,
          standingCommand = inCommand
        }

-- CR 603.10, FIRST sentence: the battlefield immediately after the event
-- `group` names, as `recordEvent` sampled it. The live board answers for a
-- group no sample names, as when a fixture appends to the log directly.
battlefieldAt :: EventGroup.EventGroup -> GameState.GameState -> Map.Map ObjectId.ObjectId (BattlefieldCandidate.BattlefieldCandidate PC.ProjectedCharacteristics)
battlefieldAt group gs = Map.findWithDefault (battlefieldCandidates gs) group (Snapshots.battlefieldWhenTriggered (GameState.snapshots gs))

-- CR 113.7a: the delayed abilities `oid`'s rules text declared as an ability of
-- it triggered, which the pending trigger freezes (PendingTrigger.delayed).
-- Read off `board`, the CR 603.10 sample, so the rest of the triggering
-- resolution cannot change them, and off Projection.delayedSnapshotOf for a
-- bearer the sample does not hold (data/scenarios/copy's Mirrorweaved Clone of
-- Harried Dronesmith, Protean Hydra and Synthetic Shifting Sting scenarios).
delayedAsTriggered :: Map.Map ObjectId.ObjectId (BattlefieldCandidate.BattlefieldCandidate PC.ProjectedCharacteristics) -> ObjectId.ObjectId -> GameState.GameState -> Map.Map AbilityName.AbilityName (TriggeredAbility.TriggeredAbility Card.Card (GrantedAbility.GrantedAbility Card.Card))
delayedAsTriggered board oid gs = maybe (Projection.delayedSnapshotOf oid gs) (PC.delayedAbilities . BattlefieldCandidate.characteristics) (Map.lookup oid board)

-- CR 603.10: the board "immediately after" a permanent entered includes what
-- its as-enters effects did (CR 614.1c), so the entry group's sample is
-- retaken.
-- (data/scenarios/face-down/cr-614-1c-603-10-a-watcher-ixidron-turns-face-down-does-not-see-it-enter.json).
-- Parun.Engine.Restamp.settle must resample too, after it reassigns CR 613.7m's
-- stamps. Only an existing sample is replaced; a group without one reads the
-- live board anyway (`battlefieldAt`).
resampleEntry :: ObjectId.ObjectId -> GameState.GameState -> GameState.GameState
resampleEntry oid gs = case Game.entryGroup oid gs of
  Nothing -> gs
  Just group -> gs {GameState.snapshots = (GameState.snapshots gs) {Snapshots.battlefieldWhenTriggered = Map.Lazy.adjust (const (battlefieldCandidates gs)) group (Snapshots.battlefieldWhenTriggered (GameState.snapshots gs))}}

-- CR 603.4: file `gs` as the board after every unscanned event that has none
-- yet (Snapshots.boardAfterEvent), and hold it for CR 603.8 (`holdBoard`). Call
-- it wherever an event is over with whatever else its instruction or action
-- does: between instructions (CR 608.2c), each part of a "repeat" (CR 121.2,
-- 701.40e), each part of a cost (CR 601.2h), and before each state-based action
-- check. The first filing stands. A group a `simultaneously` bracket still
-- holds open is left for the filing after it closes (CR 608.2f), a regression
-- fence.
fileBoards :: GameState.GameState -> GameState.GameState
fileBoards = fileBoardsAfter . holdBoard

-- `fileBoards`' CR 603.4 half.
fileBoardsAfter :: GameState.GameState -> GameState.GameState
fileBoardsAfter gs =
  let filed = Snapshots.boardAfterEvent (GameState.snapshots gs)
      open group = Bookkeeping.eventGroupDepth (GameState.bookkeeping gs) > 0 && group == Bookkeeping.nextEventGroup (GameState.bookkeeping gs)
      unfiled = Seq.takeWhileR (\logged -> Map.notMember (LoggedEvent.group logged) filed) (Seq.drop (Natural.toIntSaturating (TurnRegisters.scannedThrough (GameState.turn gs))) (TurnRegisters.events (GameState.turn gs)))
      groups = filter (not . open) (fmap LoggedEvent.group (Foldable.toList unfiled))
      board = withoutFiledBoards gs
   in if Foldable.null groups then gs else gs {GameState.snapshots = (GameState.snapshots gs) {Snapshots.boardAfterEvent = Foldable.foldl' (\m group -> Map.insert group board m) filed groups}}

-- CR 603.8: keep `gs` for the next scan (Snapshots.heldBoards) if a state
-- trigger is armed on it that no board held already accounts for, even for a
-- moment within a resolution (data/scenarios/between-instructions' cr-603-8-*
-- scenarios).
--
-- Not while an event is open (CR 608.2f), but for the check around a lost
-- game's replacement, nor while a permanent's as-enters effects run (CR
-- 614.12): neither board ever stands. Both are regression fences.
holdBoard :: GameState.GameState -> GameState.GameState
holdBoard gs =
  let held = Snapshots.heldBoards (GameState.snapshots gs)
      latest = heldBoard (withoutFiledBoards gs)
      accounted = Foldable.foldl' widenArmed [] (fmap HeldBoard.armed held)
      partway = Bookkeeping.eventGroupDepth (GameState.bookkeeping gs) > Scratch.bracketsAroundReplacement (GameState.scratch gs) || not (Map.null (Scratch.enteringSubjects (GameState.scratch gs)))
   in if partway || Foldable.null (newlyArmed accounted (HeldBoard.armed latest))
        then gs
        else gs {GameState.snapshots = (GameState.snapshots gs) {Snapshots.heldBoards = held <> [latest]}}

-- CR 603.8: `board`, which carries no filed boards of its own, beside what is
-- armed on it.
heldBoard :: GameState.GameState -> HeldBoard.HeldBoard GameState.GameState
heldBoard board = HeldBoard.MkHeldBoard {HeldBoard.board = board, HeldBoard.armed = stateTriggersArmedOn (Left board)}

-- Could this permanent bear a CR 603.8 state trigger? Read without projecting
-- it, so a superset: a grant, a lend, a full text or an exchanged text box in
-- force is taken to bring one to every permanent.
-- (data/scenarios/between-instructions/cr-603-8-cloudshift-on-the-only-other-creature-costs-a-*)
-- Bind the partial application outside a loop, which then asks about the grants
-- once.
mayBearStateTrigger :: GameState.GameState -> ObjectId.ObjectId -> Bool
mayBearStateTrigger gs =
  let states ability = case TriggeredAbility.condition ability of
        TriggerCondition.StateIs _ -> True
        _ -> False
      -- A merged permanent, or a copy of one, has its other components'
      -- abilities too (CR 702.140e), which its ability face can lack. A
      -- regression fence.
      merged oid = case Game.lookupLayerOne oid gs of
        Nothing -> False
        Just obj -> not (Seq.null (Game.componentsOf (Object.source obj))) || Foldable.any (not . Foldable.null . PC.mergedDonors) (Game.copyStampOf obj)
      brings m = case m of
        Modification.GainCardAbilities lend -> CardAbilities.triggered lend
        Modification.HasFullText _ -> True
        Modification.MoveTextBoxes _ -> True
        Modification.HasExiledTextBoxes -> True
        _ -> Projection.grantsAbilityWhere (\g -> case g of GrantedAbility.Triggered ability -> states ability; _ -> False) m
      granted = Projection.grantInForce brings gs
   in \oid -> granted || merged oid || Foldable.any (Foldable.any states . Face.triggeredAbilities) (Projection.abilityFaceOfId oid gs)

-- A board to file or hold, which carries none of its own.
withoutFiledBoards :: GameState.GameState -> GameState.GameState
withoutFiledBoards gs = gs {GameState.snapshots = (GameState.snapshots gs) {Snapshots.boardAfterEvent = Map.empty, Snapshots.boardBeforeEvent = Map.empty, Snapshots.boardAtControlSample = Nothing, Snapshots.heldBoards = []}}

-- The zone change an event describes, if it is one.
movedOf :: GameEvent.GameEvent -> Maybe ZoneChange.ZoneChange
movedOf event = case event of
  GameEvent.Moved (Moved.MkMoved zc _ _ _ _ _ _ _ _ _ _ _ _ _) -> Just zc
  -- CR 713.8 / CR 731.3: each component card after the leading one DID change
  -- zones. A regression fence.
  GameEvent.CardArrived zc -> Just zc
  GameEvent.DamageDealt _ -> Nothing
  GameEvent.DamagePrevented {} -> Nothing
  GameEvent.Regenerated {} -> Nothing
  GameEvent.StepBegan {} -> Nothing
  GameEvent.SpellCast {} -> Nothing
  GameEvent.SpellCopied _ -> Nothing
  GameEvent.AbilityPutOntoStack _ -> Nothing
  GameEvent.BecameMonarch _ -> Nothing
  GameEvent.TookInitiative _ -> Nothing
  GameEvent.MulliganDeclared _ -> Nothing
  GameEvent.PickedToChooseStarter _ -> Nothing
  GameEvent.StartingPlayerDetermined _ -> Nothing
  -- The zone change is the Moved event of the same discard (CR 701.9a).
  GameEvent.Discarded {} -> Nothing
  GameEvent.Drew {} -> Nothing
  -- CR 701.20b: never a zone change.
  GameEvent.Revealed {} -> Nothing
  GameEvent.KeptDrawUnrevealed {} -> Nothing
  GameEvent.Looked {} -> Nothing
  GameEvent.Voted {} -> Nothing
  GameEvent.VoteFinished {} -> Nothing
  GameEvent.ChoseSecretly {} -> Nothing
  GameEvent.Announced {} -> Nothing
  GameEvent.ChoiceRevealed {} -> Nothing
  GameEvent.AttackerDeclared {} -> Nothing
  GameEvent.BecameBlocking {} -> Nothing
  GameEvent.BlocksDeclared {} -> Nothing
  GameEvent.AttackerBlocked {} -> Nothing
  GameEvent.AttackerUnblocked _ -> Nothing
  -- The zone change is the Moved event `counter` records (CR 701.6a).
  GameEvent.SpellCountered _ -> Nothing
  -- CR 701.6a: a countered ability leaves no zone.
  GameEvent.AbilityCountered _ -> Nothing
  GameEvent.HalfUnlocked {} -> Nothing
  GameEvent.TurnedFaceUp _ -> Nothing
  GameEvent.PermanentActed _ -> Nothing
  GameEvent.Transformed {} -> Nothing
  GameEvent.BecameDesignated {} -> Nothing
  GameEvent.Mentored {} -> Nothing
  GameEvent.Exploited {} -> Nothing
  GameEvent.BecameCrewed _ -> Nothing
  GameEvent.Convoked _ -> Nothing
  GameEvent.TappedForKeyword _ -> Nothing
  GameEvent.Enlisted {} -> Nothing
  GameEvent.PermanentSacrificed {} -> Nothing
  GameEvent.AbilityTriggered {} -> Nothing
  GameEvent.AbilityActivated _ -> Nothing
  GameEvent.LifeLost {} -> Nothing
  GameEvent.LifeGained {} -> Nothing
  GameEvent.CountersPut {} -> Nothing
  GameEvent.PlayerCountersPut {} -> Nothing
  GameEvent.PlayerCountersRemoved {} -> Nothing
  GameEvent.CountersRemoved {} -> Nothing
  GameEvent.ControlChanged {} -> Nothing
  GameEvent.VentureMarkerEntered {} -> Nothing
  GameEvent.BecameTarget {} -> Nothing
  GameEvent.BecameAttached {} -> Nothing
  GameEvent.BecameUnattached {} -> Nothing
  GameEvent.LeftTheGame _ -> Nothing
  GameEvent.ArrivedUnseen _ -> Nothing
  GameEvent.Milled {} -> Nothing
  GameEvent.PlayerActed _ -> Nothing
  GameEvent.CountedAct _ -> Nothing
  GameEvent.LandPlayed {} -> Nothing
  GameEvent.LostTheGame _ -> Nothing
  GameEvent.ManifestedDread {} -> Nothing
  GameEvent.Instructed {} -> Nothing
  GameEvent.CommittedCrime {} -> Nothing
  GameEvent.Expended {} -> Nothing
  GameEvent.CostAnswered {} -> Nothing
  GameEvent.DieResultSettled _ -> Nothing
  GameEvent.RolledToVisit _ -> Nothing
  GameEvent.PlanarDieRolled _ -> Nothing
  GameEvent.TurnedUpOffDeck _ -> Nothing
  GameEvent.ChaosEnsued _ -> Nothing
  GameEvent.DaytimeChanged _ -> Nothing
  GameEvent.GameBegan -> Nothing
  GameEvent.ClassLevelSet _ -> Nothing
  GameEvent.TrackerChanged _ -> Nothing
  GameEvent.Plotted _ -> Nothing
  GameEvent.BecameAttacked _ -> Nothing
  GameEvent.AttackersDeclared _ -> Nothing
  GameEvent.BandDeclared _ -> Nothing
  GameEvent.BecameTapped _ -> Nothing
  GameEvent.TappedToPay _ -> Nothing
  GameEvent.BecameUntapped _ -> Nothing
  GameEvent.TappedForMana _ -> Nothing
  GameEvent.ManaAdded _ -> Nothing
  GameEvent.ManaAbilityResolved _ -> Nothing
  GameEvent.CoinFlipped {} -> Nothing
  GameEvent.StickerPut _ -> Nothing
  GameEvent.ActivatedAbilityResolved _ -> Nothing
  GameEvent.TriggeredAbilityResolved _ -> Nothing
  GameEvent.TriggeredAbilityFinished _ -> Nothing
  GameEvent.Resolving _ -> Nothing

-- CR 801.7: does this event happen entirely within @you@'s range of influence?
-- Always, under an unlimited range, and for no perspective at all: CR 801.18's
-- planar source (Plane.rangePerspective).
--
-- CR 801.7a: an object is read as it stood after the event where the board
-- sample holds it, and otherwise from last known information. A player who left
-- the game after the event is judged by the seat they held (Game.wasInRangeOf).
-- An object nobody controls cuts nothing.
--
-- CR 805.4: a step beginning is within range when any player whose turn it is
-- lies in range (data/scenarios/range-of-influence's "CR 805.4/801.7 a teammate
-- two seats from the active player still sees the team's own step begin").
eventWithinRange :: Map.Map ObjectId.ObjectId (BattlefieldCandidate.BattlefieldCandidate PC.ProjectedCharacteristics) -> GameState.GameState -> Maybe PlayerId.PlayerId -> GameEvent.GameEvent -> Bool
eventWithinRange board gs perspective event = case perspective of
  Nothing -> True
  Just you
    | Map.null (RangeOfInfluence.unwrap (GameSettings.rangeOfInfluence (MatchScope.settings (GameState.match gs)))) -> True
    | otherwise ->
        let (objects, players) = participants event
            reaches pid = Game.wasInRangeOf you pid gs
            controllerAt oid = case Map.lookup oid board of
              Just candidate -> Just (BattlefieldCandidate.controller candidate)
              Nothing -> Monad.join (Game.liveOrLastKnown (const (Projection.controllerOf oid gs)) (Just . LastKnown.controller) oid gs)
            protectorAt oid = Monad.join (Game.liveOrLastKnown Object.protector LastKnown.protector oid gs)
            objectWithin oid = case controllerAt oid of
              Nothing -> True
              Just pid -> reaches pid || maybe False reaches (protectorAt oid)
            -- Only a step beginning is shared by the turn's players.
            playerWithin pid =
              reaches pid || case event of
                GameEvent.StepBegan _ -> Foldable.any (\mate -> Turn.sharesTurn gs pid mate && reaches mate) (GameState.seating gs)
                _ -> False
         in Foldable.all playerWithin players && Foldable.all objectWithin objects

-- CR 801.7: the objects and players an event involves, as its trigger event
-- names it: the rule's example has "becomes blocked" leave out the blocker and
-- the defending player, so AttackerBlocked names the attacker alone. TOTAL, so
-- a new event is not silently counted in range.
participants :: GameEvent.GameEvent -> ([ObjectId.ObjectId], [PlayerId.PlayerId])
participants event =
  let recipient r = (Maybe.maybeToList (Recipient.objectOf r), Maybe.maybeToList (Recipient.playerOf r))
      attacked t = case t of
        AttackTarget.OfPlayer pid -> ([], [pid])
        AttackTarget.OfPlaneswalker oid -> ([oid], [])
        AttackTarget.OfBattle oid -> ([oid], [])
      -- CR 801.7a: a permanent leaving the battlefield is read before the
      -- event; anything else as it arrived.
      moved zc =
        if ZoneChange.from zc == Zone.Battlefield
          then ZoneChange.departed zc
          else ZoneChange.object zc
      one oid = ([oid], [])
      player pid = ([], [pid])
      abilityParticipants t =
        let source = case AbilityTriggered.source t of
              TriggerSource.OfObject oid -> [oid]
              TriggerSource.Sourceless -> []
         in (source, [AbilityTriggered.controller t])
      -- CR 701.38a: the voter and, for CR 701.38b's object or player choice,
      -- what they voted for.
      ballotParticipants ballot =
        player (Ballot.voter ballot) <> case Ballot.choice ballot of
          BallotChoice.ForObject snapshot -> one (ObjectSnapshot.object snapshot)
          BallotChoice.ForWord _ -> ([], [])
          BallotChoice.ForPlayer pid -> player pid
   in case event of
        GameEvent.Moved m -> one (moved (Moved.change m))
        GameEvent.CardArrived zc -> one (moved zc)
        GameEvent.DamageDealt d -> ([DamageEvent.source d], []) <> recipient (DamageEvent.target d)
        GameEvent.DamagePrevented p -> (Map.keys (DamagePrevented.amounts p), []) <> foldMap (foldMap recipient . Map.keys) (DamagePrevented.amounts p)
        GameEvent.Regenerated r -> one (Regenerated.permanent r)
        GameEvent.StepBegan b -> player (StepBegan.player b)
        GameEvent.SpellCast c -> ([SpellWasCast.spell c], [SpellWasCast.player c])
        GameEvent.SpellCopied c -> ([SpellWasCopied.copy c], [SpellWasCopied.player c])
        GameEvent.AbilityPutOntoStack c -> ([AbilityPutOntoStack.ability c], [AbilityPutOntoStack.controller c])
        GameEvent.BecameMonarch crowned -> player (Crowned.player crowned)
        GameEvent.TookInitiative pid -> player pid
        GameEvent.MulliganDeclared d -> player (MulliganDeclared.player d)
        GameEvent.PickedToChooseStarter pid -> player pid
        GameEvent.StartingPlayerDetermined pid -> player pid
        GameEvent.Discarded d -> ([Discarded.card d], [Discarded.player d])
        GameEvent.Milled m -> (Foldable.toList (Milled.cards m), [Milled.player m])
        GameEvent.Drew d -> player (Drew.player d)
        GameEvent.AttackerDeclared a -> one (AttackerDeclared.attacker a)
        GameEvent.BecameAttacked a -> ([], [BecameAttacked.attacker a]) <> attacked (BecameAttacked.target a)
        GameEvent.AttackersDeclared pid -> player pid
        GameEvent.BandDeclared members -> (Set.toList members, [])
        GameEvent.BecameBlocking b -> ([BecameBlocking.blocker b, BecameBlocking.attacker b], [])
        GameEvent.AttackerBlocked b -> one (AttackerBlocked.attacker b)
        GameEvent.AttackerUnblocked u -> one (AttackerUnblocked.attacker u)
        GameEvent.BlocksDeclared b -> one (BlocksDeclared.blocker b)
        GameEvent.Revealed r -> ([Revealed.card r], [Revealed.player r])
        GameEvent.KeptDrawUnrevealed k -> player (KeptDrawUnrevealed.player k)
        GameEvent.Looked l -> ([Looked.card l], Set.toList (Looked.audience l))
        GameEvent.Voted v -> ballotParticipants (Voted.ballot v)
        -- The trigger event names the voters, not what they voted for.
        GameEvent.VoteFinished v -> ([], Set.toList (VoteFinished.voters v))
        GameEvent.ChoseSecretly c -> ([SecretChoice.object (ChoseSecretly.choice c)], [SecretChoice.player (ChoseSecretly.choice c)])
        GameEvent.ChoiceRevealed c -> ([SecretChoice.object c], [SecretChoice.player c])
        GameEvent.Announced a -> ([Announced.object a], [Announced.player a])
        GameEvent.SpellCountered c -> ([Countering.countered c, Countering.source c], [])
        GameEvent.AbilityCountered c -> ([Countering.countered c, Countering.source c], [])
        GameEvent.LifeLost c -> player (LifeChange.player c)
        GameEvent.LifeGained c -> player (LifeChange.player c)
        GameEvent.AbilityActivated a -> (Maybe.maybeToList (AbilityWasActivated.ability a) <> [AbilityWasActivated.source a], [AbilityWasActivated.player a])
        GameEvent.CountersPut c -> one (CountersPlaced.object c)
        GameEvent.PlayerCountersPut c -> player (PlayerCountersPlaced.player c)
        GameEvent.PlayerCountersRemoved c -> player (PlayerCountersRemoved.player c)
        GameEvent.CountersRemoved c -> one (CounterChange.object c)
        GameEvent.HalfUnlocked h -> ([HalfUnlocked.object h], [HalfUnlocked.actor h])
        GameEvent.TurnedFaceUp t -> one (TurnedFaceUp.object t)
        GameEvent.PermanentActed acted -> one (PermanentActed.permanent acted)
        GameEvent.Transformed t -> one (Transformed.object t)
        GameEvent.BecameDesignated d -> one (BecameDesignated.object d)
        GameEvent.Mentored m -> ([Mentored.mentor m, Mentored.mentored m], [])
        GameEvent.Exploited e -> ([Exploited.exploiter e, Exploited.exploited e], [])
        -- "Becomes crewed" names the Vehicle alone; TappedForKeyword is the
        -- crewers' event.
        GameEvent.BecameCrewed c -> one (Crewing.vehicle c)
        GameEvent.Convoked c -> (Convoking.spell c : Set.toList (Convoking.convokedBy c), [])
        GameEvent.TappedForKeyword t -> ([TappedForKeyword.permanent t, TappedForKeyword.creature t], [])
        GameEvent.Enlisted e -> ([Enlisted.enlister e, Enlisted.enlisted e], [])
        GameEvent.PermanentSacrificed p -> ([PermanentWasSacrificed.permanent p], [PermanentWasSacrificed.player p])
        GameEvent.AbilityTriggered t -> abilityParticipants t
        GameEvent.TriggeredAbilityFinished t -> abilityParticipants t
        GameEvent.Resolving r -> (Resolving.object r : Maybe.maybeToList (Resolving.source r), [Resolving.controller r])
        -- CR 801.7a: the controller before the change, whom
        -- TriggerCondition.ControlChanges asks about: the loser, or under Gains
        -- the player it was gained from.
        GameEvent.ControlChanged c -> player (ControlChanged.before c)
        GameEvent.VentureMarkerEntered v -> ([VentureMarkerEntered.dungeon v], [VentureMarkerEntered.player v])
        GameEvent.BecameTarget t -> ([BecameTarget.source t], []) <> recipient (BecameTarget.targeted t)
        GameEvent.BecameAttached a -> ([BecameAttached.attachment a], []) <> recipient (BecameAttached.host a)
        GameEvent.BecameUnattached a -> ([BecameUnattached.attachment a], []) <> recipient (BecameUnattached.host a)
        GameEvent.LeftTheGame l -> one (LeftTheGame.object l)
        GameEvent.ArrivedUnseen oid -> one oid
        GameEvent.PlayerActed acted -> player (PlayerActed.player acted)
        GameEvent.CountedAct counted -> (Foldable.toList (CountedAct.cards counted), [CountedAct.player counted])
        GameEvent.LandPlayed l -> ([LandPlayed.land l], [LandPlayed.player l])
        GameEvent.LostTheGame pid -> player pid
        GameEvent.ManifestedDread d -> (Foldable.toList (ManifestedDread.cards d), [ManifestedDread.player d])
        GameEvent.Instructed d -> ([Instructed.object d], Maybe.maybeToList (Instructed.player d))
        GameEvent.CommittedCrime c -> ([CommittedCrime.object c], [CommittedCrime.player c])
        GameEvent.Expended e -> player (Expended.player e)
        GameEvent.CostAnswered a -> ([], [CostAnswered.payer a, CostAnswered.controller a])
        GameEvent.DieResultSettled r -> player (DieResult.roller r)
        GameEvent.RolledToVisit r -> (Foldable.toList (VisitRoll.visited r), [DieResult.roller (VisitRoll.rolled r)])
        GameEvent.PlanarDieRolled r -> player (PlanarDieRolled.roller r)
        GameEvent.TurnedUpOffDeck e -> ([TurnedUpOffDeck.card e], [TurnedUpOffDeck.player e])
        GameEvent.ChaosEnsued cause -> (case cause of ChaosCause.PlanarDie -> []; ChaosCause.Instruction on -> Maybe.maybeToList on, [])
        GameEvent.DaytimeChanged _ -> ([], [])
        GameEvent.GameBegan -> ([], [])
        GameEvent.ClassLevelSet c -> one (ClassLevelChange.object c)
        GameEvent.TrackerChanged c -> ([TrackerChange.object c], Bifoldable.bifoldMap pure (const []) (TrackerChange.place c))
        GameEvent.Plotted oid -> one oid
        GameEvent.BecameTapped t -> one (BecameTapped.permanent t)
        GameEvent.TappedToPay t -> one (TappedToPay.permanent t)
        GameEvent.BecameUntapped t -> one (BecameUntapped.permanent t)
        GameEvent.TappedForMana t -> one (TappedForMana.permanent t)
        GameEvent.ManaAdded m -> ([ManaAdded.source m], [ManaAdded.player m])
        GameEvent.ManaAbilityResolved m -> one (ManaAbilityResolved.permanent m)
        GameEvent.CoinFlipped c -> player (CoinFlipped.flipper c)
        GameEvent.StickerPut put -> (Maybe.maybeToList (StickerPut.object put), [StickerPut.placer put])
        GameEvent.ActivatedAbilityResolved a -> one (ActivatedAbilitySource.source a)
        GameEvent.TriggeredAbilityResolved t -> one (TriggeredAbilitySource.source t)

-- CR 603.10a-g: is this one of the conditions the game "looks back in time"
-- for? TOTAL, so a new condition is read against the rules' closed list; one
-- not on it takes CR 603.10's first sentence.
--
-- Decides whether a bearer that left the battlefield in the event's OWN group
-- is offered for this ability, and at which moment one still standing must have
-- it (`acrossEvent`). A bearer that left at a later group is offered either
-- way.
looksBack :: TriggerCondition.TriggerCondition -> Bool
looksBack condition = case condition of
  -- A dungeon card leaves the command zone only with the game (CR 309.2c).
  TriggerCondition.RoomEntered _ -> False
  -- The event is a player ACTING, whatever cards the act moved, but for a card
  -- watching for itself: its act is the event that takes it out of the graveyard
  -- (CR 603.10a).
  TriggerCondition.PlayerActs t -> PlayerActsTrigger.cards t == ActedCards.Itself
  TriggerCondition.PlayerPlaysLand _ -> False
  TriggerCondition.PlayerManifestsDread _ -> False
  TriggerCondition.PlayerFacesDilemma _ -> False
  TriggerCondition.PlayerCommitsCrime _ -> False
  TriggerCondition.PlayerExpends _ -> False
  TriggerCondition.CostAnswered _ -> False
  TriggerCondition.SelfBecomesPlotted -> False
  -- A permanent acts where it stands, whatever cards the act moved; only
  -- phasing out looks back (CR 603.10b).
  TriggerCondition.PermanentActs watched -> PermanentActed.action (PermanentActsTrigger.acted watched) == PermanentAction.PhaseOut
  TriggerCondition.PlacesSticker _ -> False
  TriggerCondition.PlayerRollsResult _ -> False
  TriggerCondition.Visit -> False
  TriggerCondition.ChaosEnsues -> False
  TriggerCondition.DaytimeChanges _ -> False
  TriggerCondition.PlayersFinishVoting -> False
  TriggerCondition.GameBegins -> False
  TriggerCondition.PlayerRollsPlanarDie _ -> False
  TriggerCondition.TurnedUpOffDeck _ -> False
  -- CR 603.10g; eventTriggersGiven's `walkedAwayFrom` is the source it decides
  -- for.
  TriggerCondition.SelfPlaneswalkedAwayFrom -> True
  TriggerCondition.FlipsCoin _ -> False
  -- CR 603.10c names the Unattaches direction alone; an attachment leaving the
  -- battlefield counts (CR 701.3d).
  TriggerCondition.AttachmentChanges t -> AttachmentTrigger.direction t == AttachDirection.Unattaches
  -- CR 603.10f: the loser's permanents leave the game in the departure's own
  -- event group (CR 800.4a) (data/scenarios's
  -- sengir-the-dark-baron-triggers-as-it-leaves-the-game-with-the-player-who-lost).
  TriggerCondition.PlayerLosesGame _ -> True
  -- CR 603.6c's family: CR 708.9's reveal happens only as the permanent leaves
  -- the battlefield (the Day of Judgment scenario in data/scenarios/face-down).
  TriggerCondition.FaceDownPermanentLeavesRevealed -> True
  -- CR 603.10a: Match.leavesZone asks each move whether all players could see
  -- it. By CR 113.6k a Self subject's bearer IS the departing card, so only the
  -- look-back finds it.
  TriggerCondition.LeavesZone t -> Match.leavesZoneLooksBack t
  -- CR 603.10a's "put into a hand or library", and a trigger naming the
  -- battlefield as an origin (CR 603.6c, whose last sentence leaves "from
  -- anywhere" out). Match.putIntoZone asks of each move whether all players
  -- could see the object (Parun.LeavesTriggerSpec's "CR 603.10a an exiled
  -- Seeker looks back at" cases).
  TriggerCondition.PutIntoZone t -> Match.putIntoZoneLooksBack t
  TriggerCondition.BecomesTapState _ -> False
  TriggerCondition.TappedForMana _ -> False
  TriggerCondition.AbilityAddsMana {} -> False
  TriggerCondition.SelfManaAbilityResolves -> False
  -- CR 603.10a's sacrifice family.
  TriggerCondition.PermanentSacrificed {} -> True
  -- CR 603.1b: looks back if ANY disjunct does. One that does not is
  -- unaffected, since its own matcher still has to admit the candidate.
  TriggerCondition.AnyOf conditions -> Foldable.any looksBack conditions
  TriggerCondition.CausedBy narrowed -> looksBack (CausedBy.condition narrowed)
  -- The permanent stays where it is (CR 708.8, CR 712.15, CR 702.112b).
  TriggerCondition.TurnedFaceUp _ -> False
  TriggerCondition.Transforms _ -> False
  TriggerCondition.PermanentBecomesDesignated {} -> False
  TriggerCondition.AttachedCreatureMentors -> False
  -- CR 603.10a's sacrifice family (CR 702.110b), the bearer sacrificed included
  -- (Colonel Autumn's ruling, 2024-03-08;
  -- data/scenarios/card-trigger's "CR 603.10a Skull Skaab exploiting itself
  -- still triggers").
  TriggerCondition.Exploits {} -> True
  TriggerCondition.Crews _ -> False
  -- CR 603.6a: checked AFTER the event.
  TriggerCondition.Enters _ -> False
  TriggerCondition.StepBegins {} -> False
  TriggerCondition.StateIs _ -> False
  TriggerCondition.DealsDamage _ -> False
  TriggerCondition.IsDealtDamage _ -> False
  TriggerCondition.PlayerIsDealtDamage _ -> False
  TriggerCondition.PermanentsDealDamageToPlayer _ -> False
  TriggerCondition.CreatureDealtCombatDamageToMonarch _ -> False
  TriggerCondition.CreaturesDealtCombatDamageToInitiative -> False
  TriggerCondition.PlayerTookInitiative -> False
  TriggerCondition.SelfRevealedForMiracle -> False
  TriggerCondition.RevealedThisWay _ -> False
  TriggerCondition.Discards _ -> False
  TriggerCondition.Mills _ -> False
  TriggerCondition.PlayerDrawsNthCard {} -> False
  TriggerCondition.Attacks _ -> False
  TriggerCondition.Blocks _ -> False
  -- CR 603.6c, which CR 603.10a names first. A Bound subject's bearer is a CR
  -- 603.7 delayed entry the store keeps, matched by the bound id.
  TriggerCondition.Leaves t -> case LeavesTrigger.permanent t of
    LeavingPermanent.Bound _ -> False
    _ -> True
  -- CR 603.10e names this one, and False is unobservable: CR 701.6a moves no
  -- permanent, so no bearer leaves in the counter's own group.
  TriggerCondition.Countered _ -> False
  TriggerCondition.DamageToPlayerPrevented _ -> False
  TriggerCondition.SelfPreventsDamage _ -> False
  TriggerCondition.SelfRegenerates -> False
  TriggerCondition.LifeChanges _ -> False
  TriggerCondition.CountersChange _ -> False
  TriggerCondition.SelfBecomesClassLevel _ -> False
  TriggerCondition.TrackerChanges _ -> False
  TriggerCondition.SpellCast {} -> False
  TriggerCondition.AbilityActivated _ -> False
  TriggerCondition.PutOntoStack _ -> False
  TriggerCondition.BecomesTargeted {} -> False
  TriggerCondition.SelfHalfUnlocked _ -> False
  TriggerCondition.RoomFullyUnlocked _ -> False
  TriggerCondition.AbilityWatch _ -> False
  TriggerCondition.PlayerBecomesMonarch _ -> False
  -- CR 603.10d: the bearer may be among the permanents taken, and answers to
  -- its controller before (Zidane, Tantalus Thief's ruling). A Bound subject's
  -- bearer is a CR 603.7 delayed entry the store keeps.
  TriggerCondition.ControlChanges (ControlTrigger.MkControlTrigger direction subject) -> case direction of
    ControlDirection.Gains -> False
    ControlDirection.Loses -> case subject of
      ControlSubject.Self -> True
      ControlSubject.Bound _ -> False
      ControlSubject.Matching _ -> True
  -- No event fires a reflexive, and its bearer is a CR 603.7 delayed entry.
  TriggerCondition.Reflexive -> False

-- The condition less its look-back ones (looksBack), an AnyOf keeping its other
-- disjuncts (CR 603.1b); Nothing where none is left.
withoutLookBack :: TriggerCondition.TriggerCondition -> Maybe TriggerCondition.TriggerCondition
withoutLookBack = disjunctsWhere (not . looksBack)

-- `withoutLookBack`'s converse: the look-back conditions alone.
onlyLookBack :: TriggerCondition.TriggerCondition -> Maybe TriggerCondition.TriggerCondition
onlyLookBack = disjunctsWhere looksBack

-- The condition if `keep` admits it, an AnyOf keeping the disjuncts it admits
-- (CR 603.1b); Nothing where none is left.
disjunctsWhere :: (TriggerCondition.TriggerCondition -> Bool) -> TriggerCondition.TriggerCondition -> Maybe TriggerCondition.TriggerCondition
disjunctsWhere keep condition = case condition of
  TriggerCondition.AnyOf conditions -> case Maybe.mapMaybe (disjunctsWhere keep) conditions of
    [] -> Nothing
    kept -> Just (TriggerCondition.AnyOf kept)
  _ -> if keep condition then Just condition else Nothing

-- Each ability with its condition cut down by `narrow`, less those with none left.
narrowedBy :: (TriggerCondition.TriggerCondition -> Maybe TriggerCondition.TriggerCondition) -> [(TriggerCondition.TriggerCondition, ability)] -> [(TriggerCondition.TriggerCondition, ability)]
narrowedBy narrow = Maybe.mapMaybe (\(condition, ability) -> fmap (flip (,) ability) (narrow condition))

-- CR 603.10: the abilities one object is offered for an event, given those it
-- had immediately before it and those it has immediately after: what looks back
-- (looksBack) from the first, everything else from the second. An AnyOf whose
-- disjuncts divide between the two stays whole where the object had it at both
-- moments, and otherwise keeps the disjuncts its one moment answers for
-- (data/scenarios/leaves-trigger's Daxos freed of Lignify scenario).
acrossEvent :: (Eq ability) => [(TriggerCondition.TriggerCondition, ability)] -> [(TriggerCondition.TriggerCondition, ability)] -> [(TriggerCondition.TriggerCondition, ability)]
acrossEvent before after =
  let step unmatched entry
        | not (looksBack (fst entry)) = (unmatched, [entry])
        | Foldable.elem entry unmatched = (List.delete entry unmatched, [entry])
        | otherwise = (unmatched, narrowedBy withoutLookBack [entry])
      -- Narrowing `gone` is a regression fence.
      (gone, kept) = Traversable.mapAccumL step (filter (looksBack . fst) before) after
   in Foldable.concat kept <> narrowedBy onlyLookBack gone

-- CR 603.2c: is the whole Parun.Types.EventGroup this condition's one trigger
-- event ("whenever one or more ... die"), or is each occurrence in it?
-- matchesTriggerGiven sees one event at a time and answers the same for both,
-- so every gatherer must ask this. TOTAL, so a new condition must be
-- classified.
--
-- CR 603.1b: of an AnyOf, only the branches `matches`, the matcher over the one
-- event asked about, admits have a say, and an event answering to a
-- per-occurrence branch is an occurrence of its own whatever batch branch it
-- also answers to (data/scenarios's "Lo and Li, Royal Advisors" scenarios).
batchScoped :: (TriggerCondition.TriggerCondition -> Bool) -> TriggerCondition.TriggerCondition -> Bool
batchScoped matches condition = case condition of
  TriggerCondition.RoomEntered _ -> False
  -- One Effect.RollDie's throw records one roll however many dice (CR 706.1),
  -- and a reroll (CR 706.2b) is a separate one. An instruction doing two of the
  -- named things is two occurrences
  -- (docs/decisions/how-often-chira-triggers-for-one-instruction-doing-two-of-the-things-it-names.md).
  TriggerCondition.PlayerActs _ -> False
  TriggerCondition.PlayerLosesGame _ -> False
  TriggerCondition.PlacesSticker _ -> False
  TriggerCondition.PlayerPlaysLand _ -> False
  TriggerCondition.PlayerManifestsDread _ -> False
  TriggerCondition.PlayerFacesDilemma _ -> False
  TriggerCondition.PlayerCommitsCrime _ -> False
  TriggerCondition.PlayerExpends _ -> False
  TriggerCondition.CostAnswered _ -> False
  TriggerCondition.SelfBecomesPlotted -> False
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
  -- CR 701.3d; no printing reads a batch of them.
  TriggerCondition.AttachmentChanges _ -> False
  -- CR 603.2c: "one or more cards leave your graveyard" names the whole CR
  -- 608.2f group Parun.Engine.Resolve brackets.
  -- (data/scenarios/leaves-trigger/cr-608-2f-rest-in-peace-exiling-three-cards-puts-one-counter-on-the-spirit-mascot.json)
  TriggerCondition.LeavesZone t -> LeavesZoneTrigger.batching t == Batching.OneOrMore
  TriggerCondition.PutIntoZone t -> PutIntoZoneTrigger.batching t == Batching.OneOrMore
  -- OneOrMore relies on each site that taps or untaps several bracketing its
  -- loop.
  TriggerCondition.BecomesTapState watched -> BecomesTapState.batching watched == Batching.OneOrMore
  -- OneOrMore is one occurrence for Parun.Engine.Phasing.phaseOutSet's whole
  -- group, indirect riders included (CR 702.26g).
  TriggerCondition.PermanentActs watched -> PermanentActsTrigger.batching watched == Batching.OneOrMore
  -- CR 106.12a: one resolution; no printing of it says "one or more".
  TriggerCondition.TappedForMana _ -> False
  -- Caged Sun's "one or more" counts MANA within one addition, not events:
  -- Parun.Types.ManaAdded is already one per player per activation.
  TriggerCondition.AbilityAddsMana {} -> False
  -- One resolution, one occurrence (CR 605.3b).
  TriggerCondition.SelfManaAbilityResolves -> False
  -- A whole Event.sacrificeIn bracket, unsplit by batchPartition: "one or more
  -- players sacrifice" (Evin, Waterdeep Opportunist) names every sacrificer
  -- together.
  TriggerCondition.PermanentSacrificed t -> SacrificeTrigger.batching t == Batching.OneOrMore
  TriggerCondition.AnyOf conditions -> Foldable.all (batchScoped matches) (filter matches conditions)
  TriggerCondition.CausedBy narrowed -> batchScoped matches (CausedBy.condition narrowed)
  TriggerCondition.TurnedFaceUp _ -> False
  TriggerCondition.FaceDownPermanentLeavesRevealed -> False
  TriggerCondition.Transforms _ -> False
  TriggerCondition.PermanentBecomesDesignated {} -> False
  TriggerCondition.AttachedCreatureMentors -> False
  TriggerCondition.Exploits {} -> False
  TriggerCondition.Crews _ -> False
  TriggerCondition.Enters t -> EntersTrigger.batching t == Batching.OneOrMore
  TriggerCondition.StepBegins {} -> False
  TriggerCondition.StateIs _ -> False
  -- CR 603.2c: naming no recipient, one occurrence per damage event and
  -- damager, its amount summed by batchBindings and split by batchPartition;
  -- naming one, one per recipient. "For the first time each turn" and OneOrMore
  -- are one per damager however many players it reached.
  TriggerCondition.DealsDamage watched -> Match.damageBatched watched
  -- One occurrence per damaged permanent however many sources dealt it at once
  -- (Ripjaw Raptor's ruling), split by batchPartition, or one for the whole
  -- batch where wholeBatch says so; "a source deals damage to" is one per
  -- damage event.
  TriggerCondition.IsDealtDamage watched -> PermanentIsDealtDamage.batching watched == Batching.OneOrMore
  -- CR 603.2c: simultaneous damage is one event of being dealt damage (Lich's
  -- ruling), split per damaged player and planeswalker by batchPartition.
  TriggerCondition.PlayerIsDealtDamage _ -> True
  -- CR 510.2: the whole group Parun.Engine.Damage.dealWave brackets, split by
  -- batchPartition per damaged player or battle and, where the filter names
  -- one, damagers' controller.
  TriggerCondition.PermanentsDealDamageToPlayer _ -> True
  -- CR 726.2's "a creature": one trigger per damaging creature.
  TriggerCondition.CreatureDealtCombatDamageToMonarch _ -> False
  -- CR 727.2's "one or more creatures", split per damagers' controller by
  -- batchPartition.
  TriggerCondition.CreaturesDealtCombatDamageToInitiative -> True
  TriggerCondition.PlayerTookInitiative -> False
  TriggerCondition.SelfRevealedForMiracle -> False
  TriggerCondition.RevealedThisWay _ -> False
  -- A whole CR 608.2f / 601.2h discard, split per discarder by batchPartition.
  -- Every caller discarding several cards at once must bracket them -- a cost,
  -- Effect.Discard, connive, the cleanup discard -- or each card gets a group
  -- of its own.
  TriggerCondition.Discards discardTrigger -> DiscardTrigger.batching discardTrigger == Batching.OneOrMore
  -- CR 603.2c: naming no miller, the batch spans the players milling at once
  -- (The Wise Mothman's ruling); otherwise batchPartition splits it per miller.
  -- EachOccurrence is one per card (`eventOccurrences`).
  TriggerCondition.Mills t -> MillTrigger.batching t == Batching.OneOrMore
  TriggerCondition.PlayerDrawsNthCard {} -> False
  -- CR 508.3b / 805.10b: Parun.Engine.Combat records one
  -- GameEvent.BecameAttacked per (attacking player, target) pair, bracketed as
  -- one group. "Is attacked" names no attacking player, so the group is the
  -- trigger event, split per attacked target by batchPartition
  -- (data/scenarios/team's "CR 508.3b a player two teammates attack is attacked
  -- once").
  TriggerCondition.Attacks (AttackTrigger.Attacked t) -> Maybe.isNothing (AttackedTrigger.attacker t)
  -- CR 603.2c: one occurrence per attacking player (Coveted Jewel's 2018-07-13
  -- ruling), split by batchPartition; Combat.declareBlockers brackets the
  -- declaration's records as one group.
  TriggerCondition.Attacks (AttackTrigger.Unblocked t) -> UnblockedTrigger.batching t == Batching.OneOrMore
  TriggerCondition.Attacks _ -> False
  -- CR 509.3e's "one or more" is minted once per declaration by
  -- Parun.Engine.Combat, so it is EachOccurrence here. OneOrMore is CR 603.2c's
  -- batch over CREATURES: the whole group Combat.declareBlockers brackets, or
  -- one effect's blocks (data/scenarios/card-trigger/'s
  -- neyith-of-the-dire-hunt-draws-once-for-two-blocked-attackers).
  TriggerCondition.Blocks t -> BlockTrigger.batching t == Batching.OneOrMore
  -- CR 603.2c: OneOrMore names a whole CR 608.2f / 704.3 batch, which
  -- Parun.Engine.Resolve brackets as one Parun.Types.EventGroup.
  TriggerCondition.Leaves t -> LeavesTrigger.batching t == Batching.OneOrMore
  TriggerCondition.Countered _ -> False
  TriggerCondition.DamageToPlayerPrevented _ -> False
  -- One record per applying instance already (groupPreventions), so CR 615.13's
  -- "one or more simultaneous damage events" is spent before this is asked.
  TriggerCondition.SelfPreventsDamage _ -> False
  -- One record per application, which is one regeneration.
  TriggerCondition.SelfRegenerates -> False
  -- "One or more players gain life" (and CR 702.179d's "one or more opponents
  -- lose life") names the whole CR 608.2f batch.
  TriggerCondition.LifeChanges lifeTrigger -> LifeTrigger.batching lifeTrigger == Batching.OneOrMore
  -- CR 603.2c: EachPermanent is batch-scoped too, split per permanent by
  -- batchPartition: GameEvent.CountersPut is one record per kind and putter, so
  -- two kinds put together would otherwise be two occurrences
  -- (cr-510-2-auntie-ool-triggers-once-for-two-teammates-infect-blockers).
  -- EachCounter's count is `eventOccurrences`'.
  TriggerCondition.CountersChange counterTrigger -> case CounterTrigger.grouping counterTrigger of
    CounterGrouping.EachBatch -> True
    CounterGrouping.EachPermanent -> True
    CounterGrouping.EachCounter -> False
  TriggerCondition.SelfBecomesClassLevel _ -> False
  TriggerCondition.TrackerChanges _ -> False
  TriggerCondition.SpellCast {} -> False
  TriggerCondition.AbilityActivated _ -> False
  TriggerCondition.PutOntoStack _ -> False
  -- CR 603.2c: OneOrMore names the whole CR 601.2c announcement. Relies on
  -- Event.becameTarget BRACKETING its per-recipient loop, since oncePerBatch
  -- collapses only within one Parun.Types.EventGroup
  -- (data/scenarios/leaves-trigger's "CR 603.2c one activation naming two of
  -- your creatures draws once").
  TriggerCondition.BecomesTargeted c -> BecomesTargetedTrigger.batching c == Batching.OneOrMore
  TriggerCondition.SelfHalfUnlocked _ -> False
  TriggerCondition.RoomFullyUnlocked _ -> False
  TriggerCondition.AbilityWatch _ -> False
  TriggerCondition.PlayerBecomesMonarch _ -> False
  TriggerCondition.ControlChanges _ -> False
  TriggerCondition.Reflexive -> False

-- The log cut into its CR 704.3 / CR 608.2f events: one block per
-- Parun.Types.EventGroup, in log order.
--
-- Groups are non-decreasing along the log, so adjacent grouping is exact, and
-- stays so for any order-preserving SUBLIST of it, as delayedPending passes.
eventGroups :: [LoggedEvent.LoggedEvent] -> [NonEmpty.NonEmpty LoggedEvent.LoggedEvent]
eventGroups = NonEmpty.groupBy (\a b -> LoggedEvent.group a == LoggedEvent.group b)

-- CR 400.7d / 702.82b: what the bearer recorded of the costs paid for the spell
-- it was and of what it devoured, carried onto an ability it triggers. Off its
-- last known information once it is gone (CR 608.2h).
-- (data/scenarios/voracious-dragon-deals-twice-the-goblins-it-devoured.json,
-- voracious-dragon-dead-before-its-trigger-still-counts-the-goblins-it-devoured)
bearerRecord :: GameState.GameState -> ObjectId.ObjectId -> TriggeredAbility.TriggeredAbility Card.Card (GrantedAbility.GrantedAbility Card.Card) -> Map.Map SlotName.SlotName Binding.Type.Binding
bearerRecord gs oid ability =
  Binding.triggeredRecord
    (Map.keysSet (Slots.triggeredAbilitySlots ability))
    (maybe (foldMap LastKnown.record (Game.lastKnownOf oid gs)) Object.bindings (Game.lookupObject oid gs))

-- CR 608.2k: what the bearer was attached to on `at`, the board its condition
-- was read against (Aggression's ruling, 2006-10-15), bound only for an ability
-- that refers to it: bound unnamed it would be an object the ability refers to
-- (arrivalsIfRead). `delayed` is the declarations its arms name.
-- (data/scenarios/aggression-moved-in-response-still-destroys-the-creature-it-was-on.json)
hostIfReferredTo :: Map.Map AbilityName.AbilityName (TriggeredAbility.TriggeredAbility Card.Card (GrantedAbility.GrantedAbility Card.Card)) -> GameState.GameState -> ObjectId.ObjectId -> TriggeredAbility.TriggeredAbility Card.Card (GrantedAbility.GrantedAbility Card.Card) -> Map.Map SlotName.SlotName Binding.Type.Binding
hostIfReferredTo delayed at bearer ability =
  if Referent.hostReferredTo delayed (Right ability)
    then maybe Map.empty (\host -> Binding.setAttachedHost host Map.empty) (Game.hostWithLastKnown bearer at)
    else Map.empty

-- The slots an ability reads, those of the delayed abilities it arms included
-- (CR 603.7c), or Nothing where the slot walk cannot tell the whole of the
-- reads (Slots.deferredSlots).
slotsRead :: Map.Map AbilityName.AbilityName (TriggeredAbility.TriggeredAbility Card.Card (GrantedAbility.GrantedAbility Card.Card)) -> TriggeredAbility.TriggeredAbility Card.Card (GrantedAbility.GrantedAbility Card.Card) -> Maybe (Set.Set SlotName.SlotName)
slotsRead delayed ability =
  let declared = Binding.delayedAsRead (TriggeredAbility.name ability) delayed
      deferred = fmap Set.unions (traverse (Slots.deferredSlots declared) (Modal.allEffects (TriggeredAbility.modal ability)))
   in fmap (Set.union (Map.keysSet (Slots.triggeredAbilitySlots ability))) deferred

-- CR 609.7a: the event's objects that a condition's own words never name, kept
-- only where the ability refers to them, since one bound unread would be a
-- source it refers to (Resolve.Common.referredToSources). `unnamed` says which
-- those are; any other slot is an object the condition watched. An AnyOf asks
-- only the branches that can bind the slot. Binding.castSpellTargets is also
-- narrowed, by `matching`, to the targets the ability describes where it refers
-- to those alone (Referent.spellTargetsReferredTo).
--
-- An ability this one arms reads a slot off the environment the arm captures
-- (CR 603.7c), so its reads count; `delayed` is the declarations its arms name.
-- Kept too wherever the slot walk cannot tell the whole of the reads
-- (Slots.deferredSlots). (The cr-609-7a-* scenarios.)
arrivalsIfRead :: ([Filter.Type.Filter Keyword.Type.Keyword] -> Set.Set Recipient.Recipient) -> Map.Map AbilityName.AbilityName (TriggeredAbility.TriggeredAbility Card.Card (GrantedAbility.GrantedAbility Card.Card)) -> TriggeredAbility.TriggeredAbility Card.Card (GrantedAbility.GrantedAbility Card.Card) -> Map.Map SlotName.SlotName Binding.Type.Binding -> Map.Map SlotName.SlotName Binding.Type.Binding
arrivalsIfRead matching delayed ability bindings =
  let unnamed slot condition = case condition of
        TriggerCondition.Leaves {} -> slot == Binding.became || slot == Binding.departedCard
        TriggerCondition.PermanentSacrificed {} -> slot == Binding.became
        TriggerCondition.AbilityActivated {} -> slot == Binding.became || slot == Binding.sacrificedPermanent
        TriggerCondition.Enters {} -> slot == Binding.attachedHost
        TriggerCondition.PlayerRollsResult {} -> slot == Binding.rolledFor
        TriggerCondition.SpellCast {} -> slot == Binding.castSpellTargets || slot == Binding.sacrificedPermanent
        TriggerCondition.AnyOf conditions -> Foldable.all (unnamed slot) (filter (binds slot) conditions)
        TriggerCondition.CausedBy narrowed -> unnamed slot (CausedBy.condition narrowed)
        _ -> False
      binds slot condition = Set.member slot (Set.union (Event.Binding.eventBindingSlots condition) (Event.Binding.eventBindingSlotsSometimes condition))
      named = slotsRead delayed ability
      ifNamed slot = Foldable.all (Set.member slot) named
      unread = do
        (slot, referredTo) <-
          [ (Binding.became, ifNamed Binding.became),
            (Binding.departedCard, ifNamed Binding.departedCard),
            (Binding.sacrificedPermanent, ifNamed Binding.sacrificedPermanent),
            (Binding.rolledFor, ifNamed Binding.rolledFor),
            (Binding.attachedHost, Referent.hostReferredTo delayed (Right ability)),
            (Binding.castSpellTargets, Foldable.all (not . Foldable.null) described)
          ]
        Monad.guard (droppable slot && not referredTo)
        pure slot
      droppable slot = Map.member slot bindings && unnamed slot (TriggeredAbility.condition ability)
      described = Referent.spellTargetsReferredTo delayed ability
      narrow = case described of
        Just filters@(_ : _) | droppable Binding.castSpellTargets -> Binding.setCastSpellTargets (matching filters)
        _ -> id
   in narrow (Map.withoutKeys bindings (Set.fromList unread))

-- CR 805.4d: the players a step beginning triggers this ability once each for,
-- or Nothing where it triggers once. An ability that reads CR 603.2b's "that
-- player" (Binding.triggerPlayer) triggers once per player whose step it is
-- (stepPlayers) and who is within @you@'s range (CR 801.7).
stepTriggerPlayers :: GameState.GameState -> ObjectId.ObjectId -> PlayerId.PlayerId -> TriggerCondition.TriggerCondition -> GameEvent.GameEvent -> TriggeredAbility.TriggeredAbility Card.Card (GrantedAbility.GrantedAbility Card.Card) -> Maybe [PlayerId.PlayerId]
stepTriggerPlayers gs bearer you cond event ability = case (cond, event) of
  (TriggerCondition.StepBegins (StepBegins.MkStepBegins wanted _ scope), GameEvent.StepBegan (StepBegan.MkStepBegan began _))
    | began == wanted && Map.member Binding.triggerPlayer (Slots.triggeredAbilitySlots ability) -> Just (filter (\player -> Game.wasInRangeOf you player gs) (Match.stepPlayers gs bearer scope you))
  (TriggerCondition.AnyOf conditions, _) -> Maybe.listToMaybe (Maybe.mapMaybe (\c -> stepTriggerPlayers gs bearer you c event ability) conditions)
  (TriggerCondition.CausedBy narrowed, _) -> stepTriggerPlayers gs bearer you (CausedBy.condition narrowed) event ability
  _ -> Nothing

-- CR 805.4d: the trigger once per player stepTriggerPlayers names, each naming
-- its own "that player" (Binding.triggerPlayer); the trigger alone otherwise.
stepCopies :: GameState.GameState -> ObjectId.ObjectId -> PlayerId.PlayerId -> TriggerCondition.TriggerCondition -> GameEvent.GameEvent -> TriggeredAbility.TriggeredAbility Card.Card (GrantedAbility.GrantedAbility Card.Card) -> PendingTrigger.PendingTrigger -> [PendingTrigger.PendingTrigger]
stepCopies gs bearer you cond event ability one =
  let for player = one {PendingTrigger.bindings = Binding.setTriggerPlayer player (PendingTrigger.bindings one)}
   in maybe [one] (fmap for) (stepTriggerPlayers gs bearer you cond event ability)

-- CR 603.2c's second sentence for an event recorded once for several
-- occurrences: an EachCounter CountersChange triggers once per counter moved
-- (Protean Hydra's ruling, 2009-10-01), and an EachOccurrence mill trigger once
-- per card it admits (Glowing One's ruling, 2024-03-08), which `admitted`
-- counts. `matches` is the matcher over this event, so an AnyOf counts only a
-- branch that matched. Nothing for every other condition, which keeps its
-- single trigger (data/scenarios/event's Protean Hydra cases and mill-trigger's
-- Glowing One).
eventOccurrences :: (TriggerCondition.TriggerCondition -> Bool) -> (MillTrigger.MillTrigger -> Milled.Milled -> Natural.Type.Natural) -> TriggerCondition.TriggerCondition -> GameEvent.GameEvent -> Maybe Natural.Type.Natural
eventOccurrences matches admitted cond event = case cond of
  TriggerCondition.CountersChange counterTrigger
    | CounterTrigger.grouping counterTrigger == CounterGrouping.EachCounter && matches cond -> fmap snd (Event.Binding.countersMovedOn event)
  TriggerCondition.Mills t
    | Batching.EachOccurrence <- MillTrigger.batching t,
      GameEvent.Milled milled <- event,
      matches cond ->
        Just (admitted t milled)
  TriggerCondition.AnyOf conditions -> Maybe.listToMaybe (Maybe.mapMaybe (\c -> eventOccurrences matches admitted c event) conditions)
  TriggerCondition.CausedBy narrowed -> eventOccurrences matches admitted (CausedBy.condition narrowed) event
  _ -> Nothing

-- CR 603.2 / 603.10: every event is checked against every permanent as it stood
-- immediately after the event, off the sample
-- Snapshots.battlefieldWhenTriggered took per group, never the board the scan
-- finds. The other zones are scanned for the abilities CR 113.6k puts there,
-- and the command zone under CR 114.4; a dungeon's room abilities are
-- inherentTriggers' (CR 309.4c).
--
-- A permanent missing from its group's sample is offered from last known
-- information (CR 608.2h) if it left at a LATER group (`laterGroups`), since
-- it existed immediately after the event, and for a look-back condition (CR
-- 603.10a) if it left at the event's OWN group (`sameGroup`). A permanent
-- still standing is offered its look-back abilities as it had them then
-- (`standingThrough`). No double fire: `lastKnown` is written as an id is
-- deleted, and CR 400.7 mints a fresh one per move.
--
-- Graveyard and exile are read the same way by `leftLater`, `leftSame` and
-- `ceasedAt`, except that their live read is of the boundary, so
-- `arrivedLater` withholds each later arrival from the earlier groups.
-- `arrivedOnBattlefieldLater` is its battlefield mirror.
--
-- Events outer, permanents inner (ascending by id): the canonical order the CR
-- 603.3b ordering prompt indexes into. CR 603.2c's batch conditions are a
-- DEDUP (`oncePerBatch`), so each surviving trigger keeps the position of its
-- earliest matching event.
eventTriggers :: [LoggedEvent.LoggedEvent] -> GameState.GameState -> [PendingTrigger.PendingTrigger]
eventTriggers events gs = eventTriggersGiven Nothing (standingOf gs) events gs

-- `eventTriggers` over a `standing` taken once for many scans of one board,
-- and offering only the trigger sources in `scope` (every one for Nothing):
-- its answer is the whole scan's, less the triggers of sources outside it.
-- `standing` MUST be `gs`'s own up to its log, Mana.triggeredYields' reason.
eventTriggersGiven :: Maybe (Set.Set ObjectId.ObjectId) -> Standing -> [LoggedEvent.LoggedEvent] -> GameState.GameState -> [PendingTrigger.PendingTrigger]
eventTriggersGiven scope standing events gs =
  let -- The scope, applied to every source alike, so the triggers it leaves
      -- are exactly the whole scan's triggers from objects in it.
      restrict m = maybe m (Map.restrictKeys m) scope
      inStatedZones = restrict (standingStated standing)
      -- CR 603.10 in the command zone: the objects there immediately after the
      -- group's events, offered every ability, and those there immediately
      -- before, offered what looks back (CR 603.10a), each read off the game
      -- filed at that moment. An object new to the zone in this very group
      -- loses its look-back abilities, a regression fence. A plane that left in
      -- the group is controlled by the planar controller after it, whom CR
      -- 901.6 names before the old one leaves (data/scenarios/planechase's
      -- cr-603-10-* and cr-603-10a-* scenarios).
      commandAt group =
        let snapshots = GameState.snapshots gs
            held = restrict . standingCommand . standingOf
            after = maybe (restrict (standingCommand standing)) held (Map.lookup group (Snapshots.boardAfterEvent snapshots))
            keeping p = Map.filter (not . Foldable.null . snd) . Map.map (fmap (filter (p . looksBack . fst)))
         in case Map.lookup group (Snapshots.boardBeforeEvent snapshots) of
              Nothing -> after
              Just board ->
                let before = held board
                    heir oid (controller, abilities) = (if Plane.isPlanarCard oid board then Maybe.fromMaybe controller (Game.lookupObject oid board >>= \obj -> Plane.planarControllerOf obj (Match.gameAfter group gs)) else controller, abilities)
                 in Map.unions [Map.intersection after before, keeping not (Map.difference after before), Map.mapWithKey heir (keeping id (Map.difference before after))]
      -- The command zone immediately after the event, whose objects `commandAt`
      -- offers.
      commandAfter = GameState.command . flip Match.gameAfter gs . LoggedEvent.group
      -- `leftBattlefield`, below: the permanent this event took OFF the
      -- battlefield, as `lastKnown` has it from the pre-move state (CR 603.10,
      -- 603.3a), keyed by the departing id, the placed trigger's SOURCE (CR
      -- 113.7a). Every destination contributes, since which count is the
      -- condition's business (CR 603.6c); the `to /= Battlefield` guard drops
      -- recordMintedArrival's pseudo-move.
      --
      -- CR 603.10d: the permanent this event took out of a player's control,
      -- offered for its look-back abilities under the player who lost it. Where
      -- a board before the change is filed and the permanent still stands,
      -- `standingThrough` offers it instead, so a Gains condition (CR 603.10)
      -- beside a look-back one is read under the player who gained it.
      -- (data/scenarios/risky-move-holding-a-granted-undying-triggers-when-you-gain-control-of-it.json)
      --
      -- CR 603.10b: likewise the permanent this event phased out, under its
      -- controller on the board before, the one
      -- Parun.Engine.Phasing.phaseOutSet always files. Offered for its OWN
      -- event alone, so a bearer phasing out beside others does not see theirs
      -- (The War Doctor's 2023-10-13 ruling).
      -- (data/scenarios/the-war-doctor-phasing-out-with-its-aura-gets-no-time-counter.json)
      lookedBackAt onBattlefield logged =
        let filed oid = case boardBefore (LoggedEvent.group logged) of
              Just board | Set.member oid (GameState.battlefield board) -> Just board
              _ -> Nothing
            lookingBack = filter (looksBack . fst)
         in case LoggedEvent.event logged of
              GameEvent.ControlChanged (ControlChanged.MkControlChanged oid before _)
                | Maybe.isJust (filed oid), Map.member oid onBattlefield -> Map.empty
                | otherwise -> case lookingBack (maybe (foldMap snd (Map.lookup oid onBattlefield)) (battlefieldAbilitiesOf . Projection.project oid) (filed oid)) of
                    [] -> Map.empty
                    kept -> Map.singleton oid (before, kept)
              GameEvent.PermanentActed (PermanentActed.MkPermanentActed PermanentAction.PhaseOut oid _ _ _ _) -> case filed oid of
                Just board | Just controller <- Projection.controllerOf oid board -> Map.singleton oid (controller, lookingBack (battlefieldAbilitiesOf (Projection.project oid board)))
                _ -> Map.empty
              _ -> Map.empty
      -- The board filed immediately before the events of a group
      -- (Snapshots.boardBeforeEvent), where one is.
      boardBefore group = Map.lookup group (Snapshots.boardBeforeEvent (GameState.snapshots gs))
      -- CR 603.10: the permanents standing after a group's events, each with
      -- the abilities it had before them where it looks back (`acrossEvent`),
      -- off the two samples. One the earlier sample lacks keeps what it has:
      -- `newlyThere` narrows an arrival (data/scenarios/leaves-trigger's Relic
      -- Vial, Vampiric Sliver, Humility and Decaying Soil scenarios).
      standingThrough prior board =
        let earlier = onBattlefieldOf prior
         in Map.mapWithKey (\oid (controller, abilities) -> (controller, maybe abilities (\(_, before) -> acrossEvent before abilities) (Map.lookup oid earlier))) (onBattlefieldOf board)
      leftBattlefield event = case event of
        GameEvent.Moved (Moved.MkMoved zc _ _ _ _ _ _ _ _ _ _ _ _ _)
          | ZoneChange.from zc == Zone.Battlefield && ZoneChange.to zc /= Zone.Battlefield ->
              case Map.lookup (ZoneChange.departed zc) (Snapshots.lastKnown (GameState.snapshots gs)) of
                Nothing -> Map.empty
                Just lk ->
                  Map.singleton
                    (ZoneChange.departed zc)
                    (LastKnown.controller lk, battlefieldAbilitiesOf (LastKnown.characteristics lk))
        -- CR 800.4a: the permanent is gone by the CR 117.5 boundary, so last
        -- known information is the only reading of it. Battlefield only: CR
        -- 730.4a's crossing records the event for a card leaving any main-game
        -- zone.
        GameEvent.LeftTheGame (LeftTheGame.MkLeftTheGame oid from _ _)
          | from == Zone.Battlefield -> case Map.lookup oid (Snapshots.lastKnown (GameState.snapshots gs)) of
              Nothing -> Map.empty
              Just lk -> Map.singleton oid (LastKnown.controller lk, battlefieldAbilitiesOf (LastKnown.characteristics lk))
          | otherwise -> Map.empty
        GameEvent.Milled {} -> Map.empty
        GameEvent.ArrivedUnseen _ -> Map.empty
        GameEvent.PlayerActed _ -> Map.empty
        GameEvent.CountedAct _ -> Map.empty
        GameEvent.LandPlayed {} -> Map.empty
        GameEvent.LostTheGame _ -> Map.empty
        GameEvent.ManifestedDread {} -> Map.empty
        GameEvent.Instructed {} -> Map.empty
        GameEvent.CommittedCrime {} -> Map.empty
        GameEvent.Expended {} -> Map.empty
        GameEvent.CostAnswered {} -> Map.empty
        GameEvent.DieResultSettled _ -> Map.empty
        GameEvent.RolledToVisit _ -> Map.empty
        GameEvent.PlanarDieRolled _ -> Map.empty
        GameEvent.TurnedUpOffDeck _ -> Map.empty
        GameEvent.ChaosEnsued _ -> Map.empty
        GameEvent.DaytimeChanged _ -> Map.empty
        GameEvent.GameBegan -> Map.empty
        GameEvent.ClassLevelSet _ -> Map.empty
        GameEvent.TrackerChanged _ -> Map.empty
        GameEvent.Plotted _ -> Map.empty
        GameEvent.PermanentActed _ -> Map.empty
        GameEvent.BecameAttacked _ -> Map.empty
        GameEvent.AttackersDeclared _ -> Map.empty
        GameEvent.BandDeclared _ -> Map.empty
        GameEvent.BecameTapped _ -> Map.empty
        GameEvent.TappedToPay _ -> Map.empty
        GameEvent.BecameUntapped _ -> Map.empty
        GameEvent.TappedForMana _ -> Map.empty
        GameEvent.ManaAdded _ -> Map.empty
        GameEvent.ManaAbilityResolved _ -> Map.empty
        GameEvent.CoinFlipped {} -> Map.empty
        GameEvent.StickerPut _ -> Map.empty
        GameEvent.ActivatedAbilityResolved _ -> Map.empty
        GameEvent.TriggeredAbilityResolved _ -> Map.empty
        GameEvent.TriggeredAbilityFinished _ -> Map.empty
        GameEvent.Resolving _ -> Map.empty
        GameEvent.CardArrived _ -> Map.empty
        GameEvent.Moved {} -> Map.empty
        GameEvent.DamageDealt _ -> Map.empty
        GameEvent.DamagePrevented {} -> Map.empty
        GameEvent.Regenerated {} -> Map.empty
        GameEvent.StepBegan {} -> Map.empty
        GameEvent.SpellCast {} -> Map.empty
        GameEvent.SpellCopied _ -> Map.empty
        GameEvent.AbilityPutOntoStack _ -> Map.empty
        GameEvent.BecameMonarch _ -> Map.empty
        GameEvent.TookInitiative _ -> Map.empty
        GameEvent.MulliganDeclared _ -> Map.empty
        GameEvent.PickedToChooseStarter _ -> Map.empty
        GameEvent.StartingPlayerDetermined _ -> Map.empty
        GameEvent.Discarded {} -> Map.empty
        GameEvent.Drew {} -> Map.empty
        GameEvent.Revealed {} -> Map.empty
        GameEvent.KeptDrawUnrevealed {} -> Map.empty
        GameEvent.Looked {} -> Map.empty
        GameEvent.Voted {} -> Map.empty
        GameEvent.VoteFinished {} -> Map.empty
        GameEvent.ChoseSecretly {} -> Map.empty
        GameEvent.Announced {} -> Map.empty
        GameEvent.ChoiceRevealed {} -> Map.empty
        GameEvent.AttackerDeclared {} -> Map.empty
        GameEvent.BecameBlocking {} -> Map.empty
        GameEvent.BlocksDeclared {} -> Map.empty
        GameEvent.AttackerBlocked {} -> Map.empty
        GameEvent.AttackerUnblocked _ -> Map.empty
        GameEvent.SpellCountered _ -> Map.empty
        GameEvent.AbilityCountered _ -> Map.empty
        GameEvent.HalfUnlocked {} -> Map.empty
        GameEvent.TurnedFaceUp _ -> Map.empty
        GameEvent.Transformed {} -> Map.empty
        GameEvent.BecameDesignated {} -> Map.empty
        GameEvent.Mentored {} -> Map.empty
        GameEvent.Exploited {} -> Map.empty
        GameEvent.BecameCrewed _ -> Map.empty
        GameEvent.Convoked _ -> Map.empty
        GameEvent.TappedForKeyword _ -> Map.empty
        GameEvent.Enlisted {} -> Map.empty
        GameEvent.PermanentSacrificed {} -> Map.empty
        GameEvent.AbilityTriggered {} -> Map.empty
        GameEvent.AbilityActivated _ -> Map.empty
        GameEvent.LifeLost {} -> Map.empty
        GameEvent.LifeGained {} -> Map.empty
        GameEvent.CountersPut {} -> Map.empty
        GameEvent.PlayerCountersPut {} -> Map.empty
        GameEvent.PlayerCountersRemoved {} -> Map.empty
        GameEvent.CountersRemoved {} -> Map.empty
        GameEvent.ControlChanged {} -> Map.empty
        GameEvent.VentureMarkerEntered {} -> Map.empty
        GameEvent.BecameTarget {} -> Map.empty
        GameEvent.BecameAttached {} -> Map.empty
        GameEvent.BecameUnattached {} -> Map.empty
      -- CR 400.7f: for each permanent this batch put from the battlefield into
      -- a graveyard, the id it BECAME there, keyed by the id a borne trigger
      -- carries as its source (CR 113.7a). The whole scanned batch rather than
      -- one group, because the CR 704.5m burial happens at a strictly later SBA
      -- pass than the host's death. No wider than the rule: a permanent that
      -- reached a graveyard EARLIER than the event is offered by no candidate
      -- source below.
      becameInGraveyard =
        Map.fromList
          ( Maybe.mapMaybe
              (fmap (\zc -> (ZoneChange.departed zc, ZoneChange.object zc)) . Game.diedChange . LoggedEvent.event)
              events
          )
      -- CR 400.7e's new object for a sacrifice, which
      -- GameEvent.PermanentSacrificed names only by its pre-move id. Every
      -- PUBLIC destination, and every card a melded or merged permanent became
      -- (CR 713.8c, 731.3c).
      becameInPublicZone =
        Map.fromList
          ( Maybe.mapMaybe
              (publicDeparture . LoggedEvent.event)
              events
          )
      publicDeparture event = case event of
        GameEvent.Moved m
          | let change = Moved.change m,
            ZoneChange.from change == Zone.Battlefield,
            not (Game.isHiddenZone (ZoneChange.to change)) ->
              Just (ZoneChange.departed change, Moved.arrivals m)
        _ -> Nothing
      groups = eventGroups events
      -- Computed ONCE per group and shared by `laterGroups` and `sameGroup`
      -- below.
      perGroup = fmap (Map.unions . fmap (leftBattlefield . LoggedEvent.event)) groups
      -- CR 603.10's first sentence, per EVENT GROUP: the permanents still on
      -- the battlefield when each event happened that have left since. Entry i
      -- is the union of `leftBattlefield` over the strictly LATER groups (`drop
      -- 1`), never strictly later indices: a permanent this same group removed
      -- does not exist immediately after it, and reaches it only through
      -- `sameGroup`.
      --
      -- The controller and abilities are those the permanent had as it LEFT,
      -- one moment too late, so the sample at the event itself must win
      -- (`candidates`' left bias). This decides only for a group the sample
      -- does not name.
      --
      -- NARROWED by `arrivedOnBattlefieldLater`: a permanent the batch put onto
      -- the battlefield AFTER this event did not exist immediately after it.
      laterGroups = List.zipWith Map.withoutKeys (drop 1 (List.scanr Map.union Map.empty perGroup)) arrivedOnBattlefieldLater
      -- The ids a BATTLEFIELD arrival in this block minted: ZoneChange.object
      -- here and `leftBattlefield`'s ZoneChange.departed name the same
      -- incarnation. A token's or conjured card's arrival counts too
      -- (recordMintedArrival).
      arrivalsOnBattlefieldIn block = Set.fromList (Maybe.mapMaybe (arrivedOnBattlefieldAt . LoggedEvent.event) (Foldable.toList block))
      arrivedOnBattlefieldAt event = fmap ZoneChange.object (Game.enteredBattlefieldChange event)
      -- CR 603.10's first sentence on the battlefield's ARRIVAL side: the ids
      -- that reached it at a STRICTLY LATER group. One that entered alongside
      -- the event did exist immediately after it (CR 603.6a), a boundary
      -- unobservable on any recorded board, whose sample already holds such an
      -- id. Not applied to `sameGroup`: CR 603.10a asks about the board before
      -- the event.
      arrivedOnBattlefieldLater = drop 1 (List.scanr (Set.union . arrivalsOnBattlefieldIn) Set.empty groups)
      -- The ids an arrival in `zone` in this block minted, the key the live
      -- read and `leftZone` file the same card under.
      arrivalsIn zone block = Set.fromList (Maybe.mapMaybe (arrivedAt zone . LoggedEvent.event) (Foldable.toList block))
      arrivedAt zone event = case movedOf event of
        Just zc | ZoneChange.to zc == zone -> Just (ZoneChange.object zc)
        _ -> Nothing
      -- CR 603.10's first sentence on the ARRIVAL side: a card that reached
      -- `zone` at a STRICTLY LATER group did not exist immediately after this
      -- group's events; one buried by the SAME group did. One there BEFORE the
      -- batch has no arrival event in the log this scan reads, so it survives.
      arrivedLater zone = drop 1 (List.scanr (Set.union . arrivalsIn zone) Set.empty groups)
      -- `laterGroups`' graveyard and exile twin: entry i holds every card that
      -- left `zone` at a STRICTLY LATER group, from CR 608.2h last known
      -- information (data/scenarios/zone-trigger's "CR 603.10 Bloodghast sees a
      -- land enter before the same resolution returns it to hand" and
      -- data/scenarios/leaves-trigger's cr-702-55c-blind-hunter-spent-*).
      -- `zoneAt` narrows it by `arrivedLater`, so a card the batch put there
      -- reaches no event before its own arrival. Both boundaries are regression
      -- fences.
      leftLater zone = drop 1 (List.scanr (Map.union . Map.unions . fmap (leftZone zone . LoggedEvent.event)) Map.empty groups)
      -- CR 603.10a, `sameGroup`'s twin: a card that left `zone` at the event's
      -- OWN group, offered for its look-back abilities only. Disjoint from
      -- `leftLater`'s entry, an id departing at exactly one group
      -- (data/scenarios/zone-trigger's "CR 603.10a a card's own
      -- leaves-your-graveyard trigger sees its own departure"). In exile a
      -- regression fence.
      leftSame zone = fmap (Map.filter (not . Foldable.null . snd) . Map.map (fmap (filter (looksBack . fst))) . Map.unions . fmap (leftZone zone . LoggedEvent.event) . NonEmpty.toList) groups
      -- CR 111.7 / 704.5e: the tokens and copies the batch put into `zone` that
      -- have ceased to exist there. No event says so, so the filed boards say
      -- how long each stood: an ability is checked against the board after the
      -- group, or, looking back (CR 603.10a), the board before it. It was there
      -- immediately after the group that put it there even when no filed board
      -- holds it, since one state-based action check both buries a token and
      -- ends it; `notYetThere` drops its look-back conditions for that group
      -- (data/scenarios/leaves-trigger's cr-111-7-*, cr-704-5e-*,
      -- cr-702-55a-a-* and cr-603-10a-a-token-*). In exile a regression fence.
      ceased zone = Map.unions (fmap (recordedIn zone) (filter (\oid -> Maybe.isNothing (Game.lookupObject oid gs)) (Set.toAscList (foldMap (arrivalsIn zone) groups))))
      ceasedAt zone =
        let gone = ceased zone
            standsIn board oid = maybe False ((== zone) . Object.zone) (Game.lookupObject oid board)
            at block arrived =
              let group = LoggedEvent.group (NonEmpty.head block)
                  after = Match.gameAfter group gs
                  before = Map.findWithDefault after group (Snapshots.boardBeforeEvent (GameState.snapshots gs))
               in Map.filter (not . Foldable.null . snd) (Map.mapWithKey (\oid -> fmap (filter (\(condition, _) -> Set.member oid arrived || standsIn (if looksBack condition then before else after) oid))) gone)
         in zipWith at groups (arrivedSame zone)
      -- CR 603.10a on the ARRIVAL side: a card the event's OWN group put into a
      -- zone was not there immediately before it, so it keeps only its
      -- first-sentence conditions for that group (Nether Traitor's ruling,
      -- 2021-03-19; data/scenarios/zone-trigger's "CR 603.10a a Kami of
      -- Mourning grant does not see the death that buried its own card").
      arrivedSame zone = fmap (arrivalsIn zone) groups
      notYetThere arrived =
        Map.filter (not . Foldable.null . snd) . Map.mapWithKey (\oid entry -> if Set.member oid arrived then fmap (filter (not . looksBack . fst)) entry else entry)
      -- The graveyards, or exile, each group's events are checked against: the
      -- live read, plus what departed later, looks back at its own departure or
      -- ceased to exist, less what arrived later, and less the look-back
      -- conditions of what arrived in this very group. What looks back is read
      -- off the board before the group where one is filed (`acrossEvent`).
      zoneAt zone standingIn =
        let throughGroup block current = case boardBefore (LoggedEvent.group (NonEmpty.head block)) of
              Nothing -> current
              Just board ->
                Map.filter (not . Foldable.null . snd) $
                  Map.mergeWithKey
                    (\_ (_, before) (controller, after) -> Just (controller, acrossEvent before after))
                    (fmap (fmap (\before -> acrossEvent before [])))
                    (fmap (fmap (acrossEvent [])))
                    (restrict (standingIn (standingOf board)))
                    current
         in List.zipWith6
              (\block same later gone arrived here -> notYetThere here (Map.withoutKeys (throughGroup block (Map.unions [restrict (standingIn standing), later, same, gone])) arrived))
              groups
              (leftSame zone)
              (leftLater zone)
              (ceasedAt zone)
              (arrivedLater zone)
              (arrivedSame zone)
      graveyardAt = zoneAt Zone.Graveyard standingGraveyards
      exileAt = zoneAt Zone.Exile standingExile
      -- CR 603.10a: a bearer that departed in the event's OWN group, offered
      -- for its look-back conditions alone, an AnyOf's disjuncts included (CR
      -- 603.1b): it did not exist immediately after the event that removed it.
      -- Disjoint from the later groups' entry, since an id departs at exactly
      -- one group (data/scenarios/zone-trigger's
      -- cr-603-10a-meren-sees-the-piker-* pair, for BOTH object-id orders).
      sameGroup = fmap (Map.map (fmap (narrowedBy onlyLookBack))) perGroup
      -- CR 113.6k / 702.29c: the discarded card, cycled or not, where no
      -- standing scan finds it: in a library a redirect revealed it into, in
      -- the command zone (CR 903.9b), or gone since from the zone it landed in
      -- (CR 903.9a). A card nobody saw triggers nothing (CR 603.2f, CR 701.9c).
      -- (The quagnoth-*, titanbones-* and into-the-command-zone discard
      -- scenarios.)
      --
      -- Abilities come from the PROJECTION or its last known record (CR 613.1,
      -- CR 608.2h). The controller is the OWNER (CR 113.8, CR 108.4).
      discardedCard event = case event of
        GameEvent.Discarded discarded
          | Count.findableAfterMove gs (Discarded.card discarded) ->
              let oid = Discarded.card discarded
                  offered owner zone pc = case Maybe.mapMaybe (functionsIn (PC.subtypes pc) (PC.delayedAbilities pc) zone) (PC.triggeredAbilities pc) of
                    [] -> Map.empty
                    abilities -> Map.singleton oid (owner, abilities)
               in case Game.lookupObject oid gs of
                    Just obj
                      | Game.isHiddenZone (Object.zone obj) || Object.zone obj == Zone.Command -> offered (Object.owner obj) (Object.zone obj) (Projection.project oid gs)
                      | otherwise -> Map.empty
                    Nothing -> case Game.lastKnownOf oid gs of
                      Nothing -> Map.empty
                      Just lk -> offered (LastKnown.owner lk) (LastKnown.zone lk) (LastKnown.characteristics lk)
        _ -> Map.empty
      -- A card this event took OUT of a graveyard, or of exile, from CR 608.2h
      -- last known information: the twin of `leftBattlefield`
      -- (data/scenarios/zone-trigger's "CR 603.10 Corpse Churn mills Narcomoeba
      -- and returns it in one resolution; the trigger still fires").
      --
      -- Keyed by `ZoneChange.departed`, the id `ZoneChange.object` named when
      -- it ARRIVED in that zone: the one `arrivedLater` subtracts, the live
      -- read would have offered, and `matchesTriggerGiven` compares against for
      -- a Self PutIntoZone.
      --
      -- Abilities come from the last known projection, so a granted one is seen
      -- (data/scenarios/zone-trigger's "CR 603.10a Oglor's perpetual grant
      -- fires as the milled card leaves the graveyard"). The KEYWORD-MINTED
      -- abilities join them unfiltered, as in `standingOf`
      -- (data/scenarios/leaves-trigger's cr-702-59a-grim-harvest-delved-*). The
      -- controller is the OWNER (CR 113.8, 108.4).
      --
      -- `functionsIn` is CR 113.6k's own gate: without it a battlefield-only
      -- watcher would be offered its trigger for the move that buried it
      -- (data/scenarios/zone-trigger's "CR 113.6k a battlefield-only trigger on
      -- a card that arrived in a graveyard and left it is not offered").
      --
      -- Disjoint from the live read by construction, not by Map.union's bias:
      -- an id in `lastKnown` is one the same write deleted from
      -- GameState.objects, and CR 400.7 mints a fresh id per move, so
      -- `standingOf` drops it.
      --
      -- Unprinted: a card exiled face down (CR 406.3a) whose own ability would
      -- trigger there; its record is filed face up and would be offered.
      leftZone zone event = case movedOf event of
        Just zc | ZoneChange.from zc == zone && Game.leftOrigin zc -> recordedIn zone (ZoneChange.departed zc)
        _ -> Map.empty
      -- The abilities functioning in `zone` of an object that ceased there.
      recordedIn zone oid = case Map.lookup oid (Snapshots.lastKnown (GameState.snapshots gs)) of
        Just lk
          | LastKnown.zone lk == zone ->
              let pc = LastKnown.characteristics lk
                  minted = case zone of
                    Zone.Graveyard -> Keyword.graveyardTriggeredAbilitiesOf (PC.cardTypes pc) (Map.keysSet (PC.keywords pc))
                    Zone.Exile -> Keyword.exileTriggeredAbilitiesOf (PC.keywords pc)
                    _ -> []
               in case Maybe.mapMaybe (functionsIn (PC.subtypes pc) (PC.delayedAbilities pc) zone) (PC.triggeredAbilities pc) <> fmap whole minted of
                    [] -> Map.empty
                    abilities -> Map.singleton oid (LastKnown.controller lk, abilities)
        _ -> Map.empty
      -- CR 702.35a's SECOND ability, minted off the madness ability the discard
      -- RECORDED as applied (Discarded.madness), not off the exiled card's
      -- keywords now: a granted one still triggers after its grantor has left,
      -- since state-based actions run before triggers are gathered (CR 117.5)
      -- (data/scenarios/cast's "CR 702.35a the Gorger dying before the trigger
      -- is gathered still casts the Vampire"). The controller is the OWNER.
      exiledForMadness event = case event of
        GameEvent.Discarded (Discarded.MkDiscarded _ oid _ (Just payload) _ _)
          | Just obj <- Game.lookupObject oid gs ->
              Map.singleton oid (Object.owner obj, [whole (Keyword.madnessCast payload)])
        _ -> Map.empty
      -- CR 603.10g: the planes and phenomena a planeswalk walked away from,
      -- offered for their look-back abilities only. Each that is gone by the
      -- scan -- turned face down into a new object (CR 901.7a) or out of the
      -- game with its owner (CR 901.10, CR 701.31d) -- has its printed face
      -- read from CR 608.2h last known information. One still face up is
      -- `commandAt`'s; that gate is unobserved. CR 901.6's controller is the
      -- player who planeswalked (CR 701.31a): the record would name the
      -- departing owner for a plane that left with them (CR 800.4p).
      walkedAwayFrom logged = case LoggedEvent.event logged of
        GameEvent.TurnedUpOffDeck e ->
          Map.fromList
            ( do
                oid <- Set.toAscList (TurnedUpOffDeck.awayFrom e)
                Monad.guard (Set.notMember oid (commandAfter logged))
                Just face <- [Game.faceOfWithLastKnown oid gs]
                let abilities = filter (looksBack . fst) (fmap whole (Face.triggeredAbilities face))
                Monad.guard (not (Foldable.null abilities))
                pure (oid, (TurnedUpOffDeck.player e, abilities))
            )
        _ -> Map.empty
      -- CR 311.7's last case: chaos ensuing for a plane card still in its
      -- planar deck. Last known information (CR 608.2h), so a card the
      -- effect has moved on since still triggers. One face up is
      -- `commandAt`'s. (Parun.PlanechaseSpec's "CR 311.7 Pools of Becoming
      -- triggers each revealed plane's chaos ability")
      --
      -- Implementation-defined: in Grand Melee, the worked turn's planar
      -- controller, CR 311.7 naming one "current planar controller" of
      -- several.
      chaosEnsuedOn logged = case LoggedEvent.event logged of
        GameEvent.ChaosEnsued (ChaosCause.Instruction (Just oid))
          | Set.notMember oid (commandAfter logged),
            Just face <- Game.faceOfWithLastKnown oid gs,
            Plane.isPlanarFace face,
            abilities@(_ : _) <- filter (Set.member Zone.Command . zonesTriggeredFrom . fst) (fmap whole (Face.triggeredAbilities face)) ->
              Map.singleton oid (Plane.planarController gs, abilities)
        _ -> Map.empty
      -- CR 113.6k: the spell that just became cast, offered from the stack
      -- (CR 601.2a). Only the cast event: no other condition
      -- `zonesTriggeredFrom` puts there matches another, and an ability
      -- stating the stack (CR 113.6b) is `inStatedZones`'.
      --
      -- Keyword-minted abilities skip `functionsIn`: their rule states the
      -- zone (CR 702.85a). All are the PROJECTION's (CR 613.1, CR 707.2):
      -- (data/scenarios/keyword-trigger/cr-613-1f-imoti-grants-a-six-drop-spell-cascade.json).
      -- The face only gates a spell with a card behind it.
      spellCast event = case event of
        GameEvent.SpellCast (SpellWasCast.MkSpellWasCast caster spell _ _ _ _ _ _ _ _ _ _ _ _ _ _) -> case Game.faceOf spell gs of
          Nothing -> Map.empty
          Just _ ->
            let pc = Projection.project spell gs
             in case Maybe.mapMaybe (functionsIn (PC.subtypes pc) (PC.delayedAbilities pc) Zone.Stack) (PC.triggeredAbilities pc) <> fmap whole (Keyword.stackTriggeredAbilitiesOf (PC.keywords pc)) of
                  [] -> Map.empty
                  abilities -> Map.singleton spell (caster, abilities)
        -- CR 707.10: a copy is not cast, so no "when you cast this spell" fires.
        GameEvent.SpellCopied _ -> Map.empty
        GameEvent.AbilityPutOntoStack _ -> Map.empty
        GameEvent.Discarded {} -> Map.empty
        GameEvent.Drew {} -> Map.empty
        GameEvent.Moved {} -> Map.empty
        GameEvent.DamageDealt _ -> Map.empty
        GameEvent.DamagePrevented {} -> Map.empty
        GameEvent.Regenerated {} -> Map.empty
        GameEvent.StepBegan {} -> Map.empty
        GameEvent.BecameMonarch _ -> Map.empty
        GameEvent.TookInitiative _ -> Map.empty
        GameEvent.MulliganDeclared _ -> Map.empty
        GameEvent.PickedToChooseStarter _ -> Map.empty
        GameEvent.StartingPlayerDetermined _ -> Map.empty
        GameEvent.Revealed {} -> Map.empty
        GameEvent.KeptDrawUnrevealed {} -> Map.empty
        GameEvent.Looked {} -> Map.empty
        GameEvent.Voted {} -> Map.empty
        GameEvent.VoteFinished {} -> Map.empty
        GameEvent.ChoseSecretly {} -> Map.empty
        GameEvent.Announced {} -> Map.empty
        GameEvent.ChoiceRevealed {} -> Map.empty
        GameEvent.AttackerDeclared {} -> Map.empty
        GameEvent.BecameBlocking {} -> Map.empty
        GameEvent.BlocksDeclared {} -> Map.empty
        GameEvent.AttackerBlocked {} -> Map.empty
        GameEvent.AttackerUnblocked _ -> Map.empty
        GameEvent.SpellCountered _ -> Map.empty
        GameEvent.AbilityCountered _ -> Map.empty
        GameEvent.HalfUnlocked {} -> Map.empty
        GameEvent.TurnedFaceUp _ -> Map.empty
        GameEvent.PermanentActed _ -> Map.empty
        GameEvent.Transformed {} -> Map.empty
        GameEvent.BecameDesignated {} -> Map.empty
        GameEvent.Mentored {} -> Map.empty
        GameEvent.Exploited {} -> Map.empty
        GameEvent.BecameCrewed _ -> Map.empty
        GameEvent.Convoked _ -> Map.empty
        GameEvent.TappedForKeyword _ -> Map.empty
        GameEvent.Enlisted {} -> Map.empty
        GameEvent.PermanentSacrificed {} -> Map.empty
        GameEvent.AbilityTriggered {} -> Map.empty
        GameEvent.AbilityActivated _ -> Map.empty
        GameEvent.LifeLost {} -> Map.empty
        GameEvent.LifeGained {} -> Map.empty
        GameEvent.CountersPut {} -> Map.empty
        GameEvent.PlayerCountersPut {} -> Map.empty
        GameEvent.PlayerCountersRemoved {} -> Map.empty
        GameEvent.CountersRemoved {} -> Map.empty
        GameEvent.ControlChanged {} -> Map.empty
        GameEvent.VentureMarkerEntered {} -> Map.empty
        GameEvent.BecameTarget {} -> Map.empty
        GameEvent.BecameAttached {} -> Map.empty
        GameEvent.BecameUnattached {} -> Map.empty
        GameEvent.LeftTheGame _ -> Map.empty
        GameEvent.ArrivedUnseen _ -> Map.empty
        GameEvent.Milled {} -> Map.empty
        GameEvent.PlayerActed _ -> Map.empty
        GameEvent.CountedAct _ -> Map.empty
        GameEvent.LandPlayed {} -> Map.empty
        GameEvent.LostTheGame _ -> Map.empty
        GameEvent.ManifestedDread {} -> Map.empty
        GameEvent.Instructed {} -> Map.empty
        GameEvent.CommittedCrime {} -> Map.empty
        GameEvent.Expended {} -> Map.empty
        GameEvent.CostAnswered {} -> Map.empty
        GameEvent.DieResultSettled _ -> Map.empty
        GameEvent.RolledToVisit _ -> Map.empty
        GameEvent.PlanarDieRolled _ -> Map.empty
        GameEvent.TurnedUpOffDeck _ -> Map.empty
        GameEvent.ChaosEnsued _ -> Map.empty
        GameEvent.DaytimeChanged _ -> Map.empty
        GameEvent.GameBegan -> Map.empty
        GameEvent.ClassLevelSet _ -> Map.empty
        GameEvent.TrackerChanged _ -> Map.empty
        GameEvent.Plotted _ -> Map.empty
        GameEvent.BecameAttacked _ -> Map.empty
        GameEvent.AttackersDeclared _ -> Map.empty
        GameEvent.BandDeclared _ -> Map.empty
        GameEvent.BecameTapped _ -> Map.empty
        GameEvent.TappedToPay _ -> Map.empty
        GameEvent.BecameUntapped _ -> Map.empty
        GameEvent.TappedForMana _ -> Map.empty
        GameEvent.ManaAdded _ -> Map.empty
        GameEvent.ManaAbilityResolved _ -> Map.empty
        GameEvent.CoinFlipped {} -> Map.empty
        GameEvent.StickerPut _ -> Map.empty
        GameEvent.ActivatedAbilityResolved _ -> Map.empty
        GameEvent.TriggeredAbilityResolved _ -> Map.empty
        GameEvent.TriggeredAbilityFinished _ -> Map.empty
        GameEvent.Resolving _ -> Map.empty
        GameEvent.CardArrived _ -> Map.empty
      -- CR 113.6k: the card just revealed from a HAND as it was drawn (CR
      -- 702.94a, CR 121.9). An ability stating the hand (CR 113.6b) is
      -- `inStatedZones`'.
      --
      -- Filtered by `functionsIn`, or a drawn creature would be offered its
      -- dies trigger from a hand. The keywords are the PROJECTION's (CR
      -- 613.1), as Event.offerMiracleReveal's are, so a granted miracle mints
      -- its trigger -- only the revealed one (Keyword.revealedForMiracle).
      --
      -- The controller is the OWNER (CR 113.8, CR 108.4).
      revealedInHand event = case event of
        GameEvent.Revealed (Revealed.MkRevealed _ oid (RevealCause.ForMiracle cost) _) -> case Game.lookupObject oid gs of
          Just obj | Just face <- Projection.abilityFaceOf oid obj gs ->
            case Maybe.mapMaybe (functionsIn (Set.fromList (TypeLine.subtypes (Face.typeLine face))) (Face.delayedAbilities face) Zone.Hand) (Face.triggeredAbilities face <> Keyword.handTriggeredAbilitiesOf (Keyword.revealedForMiracle cost (Map.keysSet (Projection.keywordsOf oid gs)))) of
              [] -> Map.empty
              abilities -> Map.singleton oid (Object.owner obj, abilities)
          _ -> Map.empty
        GameEvent.Revealed (Revealed.MkRevealed _ _ RevealCause.Ordinary _) -> Map.empty
        -- CR 607.2h: the linked trigger is the revealing permanent's.
        GameEvent.Revealed (Revealed.MkRevealed _ _ (RevealCause.AsDrawnUnder _) _) -> Map.empty
        GameEvent.Revealed (Revealed.MkRevealed _ _ RevealCause.LeavingFaceDown _) -> Map.empty
        GameEvent.Revealed (Revealed.MkRevealed _ _ RevealCause.LeavingFaceDownComponent _) -> Map.empty
        GameEvent.Revealed (Revealed.MkRevealed _ _ RevealCause.FaceDownSpell _) -> Map.empty
        GameEvent.KeptDrawUnrevealed {} -> Map.empty
        GameEvent.Looked {} -> Map.empty
        GameEvent.Voted {} -> Map.empty
        GameEvent.VoteFinished {} -> Map.empty
        GameEvent.ChoseSecretly {} -> Map.empty
        GameEvent.Announced {} -> Map.empty
        GameEvent.ChoiceRevealed {} -> Map.empty
        GameEvent.Discarded {} -> Map.empty
        GameEvent.Drew {} -> Map.empty
        GameEvent.Moved {} -> Map.empty
        GameEvent.DamageDealt _ -> Map.empty
        GameEvent.DamagePrevented {} -> Map.empty
        GameEvent.Regenerated {} -> Map.empty
        GameEvent.StepBegan {} -> Map.empty
        GameEvent.SpellCast {} -> Map.empty
        GameEvent.SpellCopied _ -> Map.empty
        GameEvent.AbilityPutOntoStack _ -> Map.empty
        GameEvent.BecameMonarch _ -> Map.empty
        GameEvent.TookInitiative _ -> Map.empty
        GameEvent.MulliganDeclared _ -> Map.empty
        GameEvent.PickedToChooseStarter _ -> Map.empty
        GameEvent.StartingPlayerDetermined _ -> Map.empty
        GameEvent.AttackerDeclared {} -> Map.empty
        GameEvent.BecameBlocking {} -> Map.empty
        GameEvent.BlocksDeclared {} -> Map.empty
        GameEvent.AttackerBlocked {} -> Map.empty
        GameEvent.AttackerUnblocked _ -> Map.empty
        GameEvent.SpellCountered _ -> Map.empty
        GameEvent.AbilityCountered _ -> Map.empty
        GameEvent.HalfUnlocked {} -> Map.empty
        GameEvent.TurnedFaceUp _ -> Map.empty
        GameEvent.PermanentActed _ -> Map.empty
        GameEvent.Transformed {} -> Map.empty
        GameEvent.BecameDesignated {} -> Map.empty
        GameEvent.Mentored {} -> Map.empty
        GameEvent.Exploited {} -> Map.empty
        GameEvent.BecameCrewed _ -> Map.empty
        GameEvent.Convoked _ -> Map.empty
        GameEvent.TappedForKeyword _ -> Map.empty
        GameEvent.Enlisted {} -> Map.empty
        GameEvent.PermanentSacrificed {} -> Map.empty
        GameEvent.AbilityTriggered {} -> Map.empty
        GameEvent.AbilityActivated _ -> Map.empty
        GameEvent.LifeLost {} -> Map.empty
        GameEvent.LifeGained {} -> Map.empty
        GameEvent.CountersPut {} -> Map.empty
        GameEvent.PlayerCountersPut {} -> Map.empty
        GameEvent.PlayerCountersRemoved {} -> Map.empty
        GameEvent.CountersRemoved {} -> Map.empty
        GameEvent.ControlChanged {} -> Map.empty
        GameEvent.VentureMarkerEntered {} -> Map.empty
        GameEvent.BecameTarget {} -> Map.empty
        GameEvent.BecameAttached {} -> Map.empty
        GameEvent.BecameUnattached {} -> Map.empty
        GameEvent.LeftTheGame _ -> Map.empty
        GameEvent.ArrivedUnseen _ -> Map.empty
        GameEvent.Milled {} -> Map.empty
        GameEvent.PlayerActed _ -> Map.empty
        GameEvent.CountedAct _ -> Map.empty
        GameEvent.LandPlayed {} -> Map.empty
        GameEvent.LostTheGame _ -> Map.empty
        GameEvent.ManifestedDread {} -> Map.empty
        GameEvent.Instructed {} -> Map.empty
        GameEvent.CommittedCrime {} -> Map.empty
        GameEvent.Expended {} -> Map.empty
        GameEvent.CostAnswered {} -> Map.empty
        GameEvent.DieResultSettled _ -> Map.empty
        GameEvent.RolledToVisit _ -> Map.empty
        GameEvent.PlanarDieRolled _ -> Map.empty
        GameEvent.TurnedUpOffDeck _ -> Map.empty
        GameEvent.ChaosEnsued _ -> Map.empty
        GameEvent.DaytimeChanged _ -> Map.empty
        GameEvent.GameBegan -> Map.empty
        GameEvent.ClassLevelSet _ -> Map.empty
        GameEvent.TrackerChanged _ -> Map.empty
        GameEvent.Plotted _ -> Map.empty
        GameEvent.BecameAttacked _ -> Map.empty
        GameEvent.AttackersDeclared _ -> Map.empty
        GameEvent.BandDeclared _ -> Map.empty
        GameEvent.BecameTapped _ -> Map.empty
        GameEvent.TappedToPay _ -> Map.empty
        GameEvent.BecameUntapped _ -> Map.empty
        GameEvent.TappedForMana _ -> Map.empty
        GameEvent.ManaAdded _ -> Map.empty
        GameEvent.ManaAbilityResolved _ -> Map.empty
        GameEvent.CoinFlipped {} -> Map.empty
        GameEvent.StickerPut _ -> Map.empty
        GameEvent.ActivatedAbilityResolved _ -> Map.empty
        GameEvent.TriggeredAbilityResolved _ -> Map.empty
        GameEvent.TriggeredAbilityFinished _ -> Map.empty
        GameEvent.Resolving _ -> Map.empty
        GameEvent.CardArrived _ -> Map.empty
      forOne prior board arrived logged (oid, (sampled, abilities)) =
        let event = LoggedEvent.event logged
            -- CR 603.3a, CR 603.10: a look-back ability's bearer answers to its
            -- controller on the board BEFORE the event (Zidane, Tantalus Thief's
            -- ruling). `back` is `answering`'s. (data/scenarios's "Funeral March
            -- stays while its stealer leaves" and "Angelic Sleuth stolen by a
            -- conceding player" scenarios)
            controllerFor back = case boardBefore (LoggedEvent.group logged) of
              Just before
                | back,
                  Map.member oid board,
                  Set.member oid (GameState.battlefield before) ->
                    Maybe.fromMaybe sampled (Projection.controllerOf oid before)
              _ -> sampled
            -- CR 603.10: the board before the event when looking back, else
            -- the one after.
            readAgainst back =
              Maybe.fromMaybe
                (Match.gameAfter (LoggedEvent.group logged) gs)
                (Monad.guard back *> boardBefore (LoggedEvent.group logged))
            -- CR 113.7a: frozen off the sample the ability came from
            -- (`standingThrough`). A regression fence: no card reaches `prior`.
            declared back = delayedAsTriggered (if back && Map.member oid board && Map.member oid prior then prior else board) oid gs
            -- For a condition naming a slot (a Bound ControlChanges). Empty for a
            -- bearer that has since left.
            bindings = maybe Map.empty Object.bindings (Game.lookupObject oid gs)
            -- The event must be within the controller's range (CR 801.7), and no
            -- effect silence the ability (CR 613.11, Match.bearerTriggers). A
            -- planar bearer's "you" is each member of the planar team, triggering
            -- once (CR 901.12c, Plane.planarYous).
            --
            -- `matched` asks one half of a condition (`halves`) or one branch,
            -- for the controller that half answers to.
            matched branch = Foldable.any (\you -> Match.matchesTriggerGiven bindings Nothing board (LoggedEvent.group logged) gs oid you branch event) (Plane.planarYous oid (controllerFor (looksBack branch)) gs)
            -- CR 603.10a, 603.10b: a permanent the event's own group put onto the
            -- battlefield or phased in (CR 702.26b) sees nothing of that group with
            -- its look-back conditions. Asked of the match alone: the pending
            -- trigger keeps the printed condition its bindings are read by. (The
            -- Goblin Welder scenarios with Magnetic Mine and Ichor Wellspring, and
            -- data/scenarios/phasing/cr-603-10b-the-war-doctor-phasing-in-does-not-see-breezekeeper-phase-out.json)
            newlyThere = Map.member oid board && (Set.member oid arrived || maybe False (Set.notMember oid . GameState.battlefield) (boardBefore (LoggedEvent.group logged)))
            -- CR 603.10: the two halves are judged at different moments. Each is
            -- paired with whether it looks back.
            halves cond =
              fmap ((,) True) (Maybe.maybeToList (Monad.guard (not newlyThere) *> onlyLookBack cond))
                <> fmap ((,) False) (Maybe.maybeToList (withoutLookBack cond))
            -- Whether the half the event answers looks back; Nothing where the
            -- ability does not trigger. The halves have controllers of their own:
            -- (data/scenarios/leaves-trigger/cr-603-10-a-sludge-strider-handed-back-sees-the-artifact-that-left-not-the-one-that-entered.json)
            answering (cond, ab) =
              let fires (back, half) =
                    matched half
                      && eventWithinRange board gs (Plane.rangePerspective oid (controllerFor back) gs) event
                      && Match.bearerTriggers gs (controllerFor back) oid ab (LoggedEvent.group logged) back
               in fmap fst (Foldable.find fires (halves cond))
            -- CR 400.7d: the costs paid for the spell the bearer was ride on
            -- every ability it triggers (bearerRecord).
            pend back (cond, ab) = PendingTrigger.MkPendingTrigger (TriggerSource.OfObject oid) (controllerFor back) ab (Map.unions [bearerRecord gs oid ab, arrivalsIfRead (Match.spellTargetsMatching bindings Nothing (LoggedEvent.group logged) gs oid (controllerFor back) event) (declared back) ab (Event.Binding.eventBindingsOver board (Match.gameAfter (LoggedEvent.group logged) gs) gs (Map.lookup oid becameInGraveyard) becameInPublicZone oid (controllerFor back) cond event), hostIfReferredTo (declared back) (readAgainst back) oid ab]) Nothing (Just (logged :| [])) (EventGroup.next (LoggedEvent.group logged)) (copiesIn (fmap snd abilities) ab) (declared back) Nothing (Visibility.triggerAudience (controllerFor back) oid (Match.gameAfter (LoggedEvent.group logged) gs)) []
            -- CR 603.2d. A permanent entering doubles whichever side of the move
            -- the condition names
            -- (docs/decisions/a-silenced-entry-silences-its-departure.md), but
            -- not an event riding the entry
            -- (docs/decisions/an-entrys-own-triggers-are-the-zone-changes.md) nor
            -- a token's creation
            -- (docs/decisions/creating-a-token-is-not-its-entering.md). A
            -- death doubles for every card it puts into a graveyard (CR 713.8,
            -- 731.3), but not an event causing it (Teysa Karlov's ruling).
            -- Attacks count over Binding.attackCausers, and a crime or an expend
            -- a cast makes is that cast.
            --
            -- A "triggers only once" limit still caps the instances (CR 101.2;
            -- Yarok's ruling of 2019-07-12). Delayed and reflexive triggers are
            -- never multiplied.
            additional back (cond, ab) =
              Match.additionalTriggers gs (controllerFor back) oid ab (LoggedEvent.group logged) back
                + Match.additionalAttackTriggers gs (controllerFor back) oid (LoggedEvent.group logged) back (Event.Binding.attackCausers board (Match.gameAfter (LoggedEvent.group logged) gs) gs oid (controllerFor back) cond event)
                + Match.additionalPlayerTriggers gs (controllerFor back) oid (LoggedEvent.group logged) back event
                + case Game.enteredBattlefieldChange event of
                  Just zc
                    | Match.watchesCreation cond -> 0
                    | otherwise -> Match.additionalMoveTriggers gs (controllerFor back) oid (LoggedEvent.group logged) back zc
                  _ -> case event of
                    GameEvent.LeftTheGame left
                      | LeftTheGame.from left == Zone.Battlefield ->
                          Match.additionalLeavingTriggers gs (controllerFor back) oid (LoggedEvent.group logged) back (LeftTheGame.object left) False
                    _ -> maybe 0 (Match.additionalMoveTriggers gs (controllerFor back) oid (LoggedEvent.group logged) back) (Monad.mfilter ((== Zone.Battlefield) . ZoneChange.from) (movedOf event))
            -- CR 603.2d: what its controller may tap for more, where `additional`
            -- reads the entry.
            tappable back cond = case Game.enteredBattlefieldChange event of
              Just zc | not (Match.watchesCreation cond) -> Match.entryTappings gs (controllerFor back) oid zc
              _ -> []
            -- CR 805.4d: one trigger per player whose step this is (stepCopies),
            -- each paired with which of CR 603.2d's instances it is.
            pends back (cond, ab) =
              let perPlayer = stepCopies gs oid (controllerFor back) cond event ab (pend back (cond, ab))
                  occurrences = maybe perPlayer (\n -> Foldable.concat (List.genericReplicate n perPlayer)) (eventOccurrences (\c -> Match.matchesTriggerGiven bindings Nothing board (LoggedEvent.group logged) gs oid (controllerFor (looksBack c)) c event) (\t -> Natural.length . Event.Binding.admittedMilled gs oid (controllerFor back) t) cond event)
               in do
                    extra <- [0 .. additional back (cond, ab)]
                    trigger <- occurrences
                    -- One offer for the ability, whatever else adds to it.
                    pure (extra, if extra == 0 then trigger {PendingTrigger.tapping = tappable back cond} else trigger)
            -- CR 603.2c's key for `oncePerBatch`, Nothing when the condition is
            -- per-occurrence. By the ability's POSITION in the bearer's list
            -- (`positioned`), so two printings of one batch condition both
            -- trigger; by the seats `batchPartition` names, each an occurrence of
            -- its own; and by CR 603.2d's instance, so the additional ones
            -- survive.
            key (index, (cond, _)) (extra, trigger) =
              if batchScoped matched cond
                then Just ((oid, index :: (Bool, Natural.Type.Natural), Event.Binding.batchPartition cond (PendingTrigger.bindings trigger)), extra :: Natural.Type.Natural)
                else Nothing
            -- Look-back abilities are counted apart: one group's events do not all
            -- offer one list, `sameGroup` and `lookedBackAt` keeping those alone or
            -- first, each in order.
            -- (data/scenarios/rinoa-angel-wing-dying-with-another-attacker-returns-the-other.json)
            positioned listed =
              let number seen ability =
                    let back = looksBack (fst ability)
                     in (Map.insertWith (+) back 1 seen, ((back, Map.findWithDefault 0 back seen), ability))
               in snd (Traversable.mapAccumL number Map.empty listed)
            keyed indexed = foldMap (\back -> fmap (\pair -> (key indexed pair, snd pair)) (pends back (snd indexed))) (answering (snd indexed))
         in Foldable.concatMap keyed (positioned abilities)
      -- Map.unions is left-biased: one entry per id, so no double fire. The
      -- order matters where sources overlap:
      --
      -- - `lookedBackAt` before `onBattlefield`, for a control change no board
      --   before is filed for.
      -- - `onBattlefield` before `later`: a permanent departing at a LATER
      --   group is in both, and CR 603.10 asks for the at-the-event sample.
      -- - `revealedInHand` and `spellCast` before `inStatedZones`: each offers
      --   the stated abilities the scan would, plus its keyword-minted ones.
      --
      -- Other overlaps offer equivalent abilities.
      candidates onBattlefield inCommand logged later same graveyard inExile = let event = LoggedEvent.event logged in Map.toAscList (restrict (Map.unions [lookedBackAt onBattlefield logged, onBattlefield, later, same, walkedAwayFrom logged, chaosEnsuedOn logged, spellCast event, revealedInHand event, graveyard, inCommand, Map.unionWith (\(c, a) (_, b) -> (c, a <> b)) inExile (exiledForMadness event), discardedCard event, inStatedZones]))
      scanOne prior board onBattlefield arrived inCommand later same graveyard inExile logged = Foldable.concatMap (forOne prior board arrived logged) (candidates onBattlefield inCommand logged later same graveyard inExile)
      -- The battlefield reading is per group, so shared by the block. A group
      -- no condition can read (Match.anyTriggerReads, which every `fires`
      -- passes through) is skipped before its whole-board sample is forced.
      scanBlock block later same graveyard inExile =
        if Foldable.any (Match.anyTriggerReads . LoggedEvent.event) block
          then
            let group = LoggedEvent.group (NonEmpty.head block)
                board = battlefieldAt group gs
                prior = foldMap battlefieldCandidates (boardBefore group)
             in oncePerBatch fst (Foldable.concatMap (scanOne prior board (standingThrough (restrict prior) (restrict board)) (arrivalsOnBattlefieldIn block) (commandAt group) later same graveyard inExile) block)
          else []
   in Foldable.concat (List.zipWith5 scanBlock groups laterGroups sameGroup graveyardAt exileAt)

-- CR 603.2c, applied to ONE event group's matches: a batch-scoped condition
-- triggers once for the whole group, a per-occurrence one (key Nothing) once
-- per matching member. The FIRST match keeps its place, with every duplicate's
-- bindings (batchBindings) and events.
--
-- `joinOn` names which keys share those: every CR 603.2d instance of one batch
-- trigger is a trigger of the whole batch. The join reads the least key's
-- members alone, since each further instance repeats the same events and would
-- count them again.
-- (data/scenarios/harmonic-prodigy-killed-by-the-damage-still-doubled-what-it-triggered.json)
--
-- Per GROUP, never per scan: several groups can share one CR 117.5 scan, and
-- each state-based-action pass is its own event (CR 704.3).
-- (data/scenarios/zone-trigger/cr-704-3-two-death-groups-in-one-trigger-scan-are-two-trigger-events.json)
oncePerBatch :: (Ord j, Ord k) => (k -> j) -> [(Maybe k, PendingTrigger.PendingTrigger)] -> [PendingTrigger.PendingTrigger]
oncePerBatch joinOn entries =
  let canonical =
        Map.fromListWith
          min
          ( do
              (Just batch, _) <- entries
              pure (joinOn batch, batch)
          )
      joined =
        Map.fromListWith
          (flip (<>))
          ( do
              (Just batch, trigger) <- entries
              Monad.guard (Map.lookup (joinOn batch) canonical == Just batch)
              pure (joinOn batch, [trigger])
          )
      joinedFor batch trigger = case Map.lookup (joinOn batch) joined of
        Just (first : rest) ->
          trigger
            { PendingTrigger.bindings = Event.Binding.batchBindings (fmap PendingTrigger.bindings (first :| rest)),
              PendingTrigger.firedBy = Semigroup.sconcat (fmap PendingTrigger.firedBy (first :| rest)),
              -- One offer per effect, whichever of the batch it admits.
              PendingTrigger.tapping = if Map.lookup (joinOn batch) canonical == Just batch then ListUtils.nubOrd (Foldable.concatMap PendingTrigger.tapping (first : rest)) else []
            }
        _ -> trigger
      go seen remaining = case remaining of
        [] -> []
        (k, trigger) : rest -> case k of
          Nothing -> trigger : go seen rest
          Just batch
            | Set.member batch seen -> go seen rest
            | otherwise -> joinedFor batch trigger : go (Set.insert batch seen) rest
   in go Set.empty entries

-- CR 726.2, 727.2, 702.179d, 729.1, 901.8 and 309.4c: the triggered abilities
-- the rulebook rather than a card writes out. No such ability reads "that
-- player" yet, so stepCopies is a regression fence here.
--
-- A Sourceless one is matched with an id naming no object, so a self-scoped
-- condition could never match. A room ability's bearer is the dungeon card,
-- CR 309.4c's "this room".
--
-- `held` answers who holds which, asked of the game filed after each group's
-- events (CR 603.10):
-- (data/scenarios/speed/cr-702-179d-life-lost-before-you-had-speed-raises-nothing.json)
--
-- Groups outer, then abilities, then events: the CR 603.3b ordering prompt
-- indexes into that order.
inherentTriggers :: (GameState.GameState -> [(TriggerSource.TriggerSource, PlayerId.PlayerId, TriggeredAbility.TriggeredAbility Card.Card (GrantedAbility.GrantedAbility Card.Card))]) -> [LoggedEvent.LoggedEvent] -> GameState.GameState -> [PendingTrigger.PendingTrigger]
inherentTriggers held events gs =
  let forBlock block =
        if Foldable.any (Match.anyTriggerReads . LoggedEvent.event) block
          then Foldable.concatMap (scanBlock block) (held (Match.gameAfter (LoggedEvent.group (NonEmpty.head block)) gs))
          else []
      scanBlock block (source, you, ability) =
        let board = battlefieldAt (LoggedEvent.group (NonEmpty.head block)) gs
            bearer = case source of
              TriggerSource.OfObject oid -> oid
              TriggerSource.Sourceless -> Bookkeeping.nextObjectId (GameState.bookkeeping gs)
            cond = TriggeredAbility.condition ability
            -- CR 801.11: a sourceless ability sees through its holder's range.
            -- The planar arm is a regression fence.
            perspective = case source of
              TriggerSource.OfObject oid -> Plane.rangePerspective oid you gs
              TriggerSource.Sourceless -> Just you
            matched event branch = Match.matchesTriggerGiven Map.empty Nothing board (LoggedEvent.group (NonEmpty.head block)) gs bearer you branch event
            fires event = matched event cond && eventWithinRange board gs perspective event
            frozen = case source of
              TriggerSource.OfObject oid -> delayedAsTriggered board oid gs
              TriggerSource.Sourceless -> Map.empty
            pend logged = PendingTrigger.MkPendingTrigger source you ability (Event.Binding.eventBindingsOver board (Match.gameAfter (LoggedEvent.group logged) gs) gs Nothing Map.empty bearer you cond (LoggedEvent.event logged)) Nothing (Just (logged :| [])) (EventGroup.next (LoggedEvent.group logged)) 1 frozen Nothing Nothing []
            -- CR 603.2d: a sourceless ability has no object to name.
            additional = case source of
              TriggerSource.OfObject oid -> PlayerEffect.additionalTriggers you oid ability (Match.gameAfter (LoggedEvent.group (NonEmpty.head block)) gs)
              TriggerSource.Sourceless -> 0
            -- Keyed by the instance too, so a batch trigger's additional
            -- instances survive the join.
            key event extra trigger = if batchScoped (matched event) cond then Just (Event.Binding.batchPartition cond (PendingTrigger.bindings trigger), extra :: Natural.Type.Natural) else Nothing
         in oncePerBatch
              fst
              ( do
                  logged <- NonEmpty.toList block
                  let event = LoggedEvent.event logged
                  Monad.guard (fires event)
                  extra <- [0 .. additional]
                  trigger <- stepCopies gs bearer you cond event ability (pend logged)
                  pure (key event extra trigger, trigger)
              )
   in Maybe.mapMaybe (asTriggered gs) (Foldable.concatMap forBlock (eventGroups events))

-- CR 113.6m read off a TRIGGERED ability, AbilityZone.zonesFunctionedIn being
-- the activated half: the zones its effect moves its own object out of, over
-- ALL MODES (CR 700.2) and conjoined (EffectZone.conjoin), so two such zones
-- leave it functioning nowhere: a regression fence.
--
-- A trigger condition satisfies CR 113.6m's "unless" clause two ways:
-- `enchantedObjectLeaves`, only for an Aura bearer (Parun.LeavesTriggerSpec's
-- `widowedBladeSpec`), and `conditionPutsSelfInto`. The clause's "previous part
-- of its cost or effect" half is the fold's, as is the look into the `delayed`
-- map for an arm an Effect.ArmDelayedTrigger names.
--
-- The SUBTYPES are projected wherever the caller has a projection: an object
-- that becomes an Aura in layer 4 is one here too.
--
-- PER CONDITION (CR 113.6k's second sentence): each disjunct of an AnyOf is
-- exempted or pinned on its own, and the ability functions in the union.
-- (Parun.ZoneTriggerSpec's `anyOfEffectZoneTriggerSpec`)
zonesFunctionedIn :: Set.Set Subtype.Subtype -> Map.Map AbilityName.AbilityName (TriggeredAbility.TriggeredAbility Card.Card (GrantedAbility.GrantedAbility Card.Card)) -> TriggeredAbility.TriggeredAbility Card.Card (GrantedAbility.GrantedAbility Card.Card) -> Set.Set Zone.Zone
zonesFunctionedIn subtypes delayed ability = conditionZones subtypes delayed ability (TriggeredAbility.condition ability)

-- `zonesFunctionedIn`'s answer for one condition of the ability, perhaps a
-- disjunct: the effect's pin is the ability's, the exemption the condition's
-- own. An ability stating its zones (CR 113.6b) comes ahead of all of it.
--
-- CR 613.1f: an ability acquired from a lending card arms that card's delayed
-- ability of a name (Binding.delayedAsRead).
-- (koh-the-face-stealer-s-borrowed-graveyard-trigger-does-not-function-on-the-battlefield)
conditionZones :: Set.Set Subtype.Subtype -> Map.Map AbilityName.AbilityName (TriggeredAbility.TriggeredAbility Card.Card (GrantedAbility.GrantedAbility Card.Card)) -> TriggeredAbility.TriggeredAbility Card.Card (GrantedAbility.GrantedAbility Card.Card) -> TriggerCondition.TriggerCondition -> Set.Set Zone.Zone
conditionZones subtypes delayed ability
  | not (Set.null (TriggeredAbility.functionsFrom ability)) = const (TriggeredAbility.functionsFrom ability)
  | otherwise =
      let pinned = foldMap (EffectZone.zonesFunctionedFrom (selfNamingSlots (TriggeredAbility.condition ability)) (Binding.delayedAsRead (TriggeredAbility.name ability) delayed)) (Modal.allEffects (TriggeredAbility.modal ability))
          exempted c zone = (Set.member (Subtype.Listed ListedSubtype.Aura) subtypes && enchantedObjectLeaves c) || conditionPutsSelfInto c zone
          zonesOf c = case c of
            -- The empty list keeps zonesTriggeredFrom's own reading.
            TriggerCondition.AnyOf cs@(_ : _) -> Set.unions (fmap zonesOf cs)
            _ -> Maybe.fromMaybe (zonesTriggeredFrom c) (EffectZone.conjoin (EffectZone.onlyIn (Set.filter (not . exempted c) pinned)))
       in zonesOf

-- Which slots name "the object it's on" for CR 113.6m. CR 113.7a's source slot
-- always; CR 400.7e's `became` only when the condition is the bearer's OWN
-- arrival somewhere (`conditionPutsSelfInto`), whose effect must name the new
-- incarnation. A bystander's death binds `became` to somebody else's card, which
-- must not pin the ability to a graveyard.
selfNamingSlots :: TriggerCondition.TriggerCondition -> Set.Set SlotName.SlotName
selfNamingSlots condition =
  Set.insert
    Binding.triggerSource
    (if Foldable.any (conditionPutsSelfInto condition) [minBound ..] then Set.singleton Binding.became else Set.empty)

-- CR 113.6m's Aura clause: does the condition specify "that the object it
-- enchants leaves the battlefield"? Any one condition of an AnyOf is enough.
--
-- The caller must ask separately whether the bearer is an Aura: an Equipment's
-- "equipped creature" (CR 301.5f) is the same TriggerCondition.
-- (Parun.LeavesTriggerSpec's `widowedBladeSpec`)
enchantedObjectLeaves :: TriggerCondition.TriggerCondition -> Bool
enchantedObjectLeaves condition = case condition of
  TriggerCondition.Leaves t -> LeavesTrigger.permanent t == LeavingPermanent.Attached
  -- The attachment link again, but the enchanted permanent does not leave.
  TriggerCondition.BecomesTapState _ -> False
  TriggerCondition.TappedForMana _ -> False
  TriggerCondition.AnyOf conditions -> Foldable.any enchantedObjectLeaves conditions
  TriggerCondition.CausedBy narrowed -> enchantedObjectLeaves (CausedBy.condition narrowed)
  _ -> False

-- CR 113.6m's general clause: does the condition specify that the OBJECT THE
-- ABILITY IS ON is put into this zone? Self-scoped conditions only: the
-- enchanted creature dying does not put the Aura itself anywhere.
--
-- The discard arm lets an ability returning the card "from your graveyard"
-- trigger where a replacement exiled the card instead (the
-- mangaras-blessing-exiled-* scenario). The put-into-a-zone arm is unobservable
-- today: `zonesTriggeredFrom` already answers that zone.
--
-- A self condition spelled as a bystander constructor narrowed by
-- Filter.IsSource answers False through the `_`, so `selfNamingSlots` leaves
-- `became` out and the battlefield default stands. (Parun.LeavesTriggerSpec's
-- `biolumeEggSpec`)
conditionPutsSelfInto :: TriggerCondition.TriggerCondition -> Zone.Zone -> Bool
conditionPutsSelfInto condition zone = case condition of
  -- CR 603.6c's unnarrowed departure names no destination, so CR 113.6m's
  -- exemption does not reach it. The printed shape is "dies" (CR 700.4).
  TriggerCondition.Leaves (LeavesTrigger.MkLeavesTrigger LeavingPermanent.Self destinations _ _ _ _) -> Foldable.any ((== zone) . OwnedZone.zone) destinations
  -- CR 701.9a, cycling's included (CR 702.29c). ExiledForMadness falls to the
  -- `_`: `exileCandidate` scans its keyword-minted ability unasked.
  TriggerCondition.Discards (DiscardTrigger.MkDiscardTrigger DiscardSubject.Self way _ _)
    | way /= DiscardWay.ExiledForMadness -> zone == Zone.Graveyard
  -- CR 603.6, whatever the origin or CR 608.2n's cause.
  TriggerCondition.PutIntoZone (PutIntoZoneTrigger.MkPutIntoZoneTrigger ActingPermanent.Self _ _ to _ _ _ _) -> zone == to
  TriggerCondition.AnyOf conditions -> Foldable.any (\x -> conditionPutsSelfInto x zone) conditions
  TriggerCondition.CausedBy narrowed -> conditionPutsSelfInto (CausedBy.condition narrowed) zone
  _ -> False

-- CR 113.6: does this triggered ability function from this zone? In precedence
-- order (`conditionZones`): the zones it states (CR 113.6b); the ONLY zone its
-- effect names (CR 113.6m); the zones its condition can trigger from (CR
-- 113.6k); the battlefield. No printing sets CR 113.6m against 113.6k.
--
-- The answer pairs the CONDITION AS IT FUNCTIONS THERE with the ability as
-- printed: CR 113.6k's second sentence cuts an AnyOf down to the disjuncts that
-- function in the zone. A nested AnyOf is kept or dropped whole. The ability
-- stays whole because it goes on the stack, where CR 707.9a copies it from.
functionsIn :: Set.Set Subtype.Subtype -> Map.Map AbilityName.AbilityName (TriggeredAbility.TriggeredAbility Card.Card (GrantedAbility.GrantedAbility Card.Card)) -> Zone.Zone -> TriggeredAbility.TriggeredAbility Card.Card (GrantedAbility.GrantedAbility Card.Card) -> Maybe (TriggerCondition.TriggerCondition, TriggeredAbility.TriggeredAbility Card.Card (GrantedAbility.GrantedAbility Card.Card))
functionsIn subtypes delayed zone ability =
  let here = Set.member zone . conditionZones subtypes delayed ability
      condition = TriggeredAbility.condition ability
   in case condition of
        TriggerCondition.AnyOf cs@(_ : _) -> case filter here cs of
          [] -> Nothing
          kept
            | Foldable.length kept == Foldable.length cs -> Just (condition, ability)
            | otherwise -> Just (TriggerCondition.AnyOf kept, ability)
        _ -> if here condition then Just (condition, ability) else Nothing

-- A candidate from a source `functionsIn` does not filter, paired as
-- `functionsIn` pairs.
whole :: TriggeredAbility.TriggeredAbility Card.Card (GrantedAbility.GrantedAbility Card.Card) -> (TriggerCondition.TriggerCondition, TriggeredAbility.TriggeredAbility Card.Card (GrantedAbility.GrantedAbility Card.Card))
whole ability = (TriggeredAbility.condition ability, ability)

-- CR 113.6k: the zones a trigger condition can trigger from, or the battlefield
-- (CR 113.6) where it can trigger from there. A SET: conditions of one ability
-- may function in different zones.
--
-- Looks at the CONDITION only: CR 113.6m is `functionsIn`'s to apply first. The
-- command zone's scan is CR 114.4's, but for a discarded card's, which is
-- `discardedCard`'s (CR 903.9b).
zonesTriggeredFrom :: TriggerCondition.TriggerCondition -> Set.Set Zone.Zone
zonesTriggeredFrom cond =
  let battlefield = Set.singleton Zone.Battlefield
   in case cond of
        -- CR 309.4c. Inert: inherentTriggers gathers a room ability off
        -- Dungeon.abilities.
        TriggerCondition.RoomEntered _ -> Set.singleton Zone.Command
        -- NOT the graveyard, though Dungeon Crawler watches from there: CR
        -- 113.6m puts it there, read off its effect by `zonesFunctionedIn`.
        -- (data/scenarios/dungeon's "completing a dungeon triggers Dungeon
        -- Crawler out of the graveyard")
        --
        -- CR 113.6k: a card collected as evidence is in the graveyard (CR 701.59a);
        -- eventTriggersGiven's `leftSame` serves it.
        TriggerCondition.PlayerActs t -> if PlayerActsTrigger.cards t == ActedCards.Itself then Set.singleton Zone.Graveyard else battlefield
        TriggerCondition.PlayerPlaysLand _ -> battlefield
        TriggerCondition.PlayerManifestsDread _ -> battlefield
        TriggerCondition.PlayerFacesDilemma _ -> battlefield
        TriggerCondition.PlayerCommitsCrime _ -> battlefield
        TriggerCondition.PlayerExpends _ -> battlefield
        TriggerCondition.CostAnswered _ -> battlefield
        TriggerCondition.PlayerLosesGame _ -> battlefield
        -- An exerted Self bearer is on the battlefield (CR 701.43c).
        TriggerCondition.PermanentActs _ -> battlefield
        -- A Good Day to Pie's graveyard is CR 113.6m's.
        -- (data/scenarios/sticker's cr-113-6m-a-good-day-to-pie-* pair)
        TriggerCondition.PlacesSticker _ -> battlefield
        TriggerCondition.PlayerRollsPlanarDie _ -> battlefield
        TriggerCondition.PlayerRollsResult _ -> battlefield
        -- CR 311.7 / 901.7: a chaos ability triggers from the face-up plane, or
        -- from a permanent that has the plane's abilities.
        TriggerCondition.ChaosEnsues -> Set.fromList [Zone.Battlefield, Zone.Command]
        TriggerCondition.DaytimeChanges _ -> battlefield
        TriggerCondition.PlayersFinishVoting -> battlefield
        -- A vanguard's reaches the command zone by CR 902.7
        -- (Vanguard.functionsFromCommandZone).
        TriggerCondition.GameBegins -> battlefield
        -- CR 904.9 / 312.5: the card is face up in the command zone.
        TriggerCondition.TurnedUpOffDeck _ -> Set.singleton Zone.Command
        -- CR 901.7: from the card as it stood face up (CR 603.10g).
        TriggerCondition.SelfPlaneswalkedAwayFrom -> Set.singleton Zone.Command
        TriggerCondition.Visit -> battlefield
        TriggerCondition.FlipsCoin _ -> battlefield
        -- The battlefield for Unattaches too, though the bearer may have left it
        -- (CR 701.3d): CR 603.10c is what still offers that one.
        TriggerCondition.AttachmentChanges _ -> battlefield
        -- CR 702.170b exiles the card as it becomes plotted. eventTriggers' exile
        -- scan is gated on this answer.
        TriggerCondition.SelfBecomesPlotted -> Set.singleton Zone.Exile
        TriggerCondition.Enters _ -> battlefield
        TriggerCondition.StepBegins {} -> battlefield
        TriggerCondition.SelfHalfUnlocked _ -> battlefield
        TriggerCondition.RoomFullyUnlocked _ -> battlefield
        -- CR 113.6k's second sentence. No double fire: `functionsIn` hands each
        -- zone's scan only the conditions that function there.
        --
        -- The empty list, which no card writes, takes CR 113.6's default rather
        -- than functioning nowhere.
        TriggerCondition.AnyOf conditions -> case conditions of
          [] -> battlefield
          _ -> Set.unions (fmap zonesTriggeredFrom conditions)
        TriggerCondition.CausedBy narrowed -> zonesTriggeredFrom (CausedBy.condition narrowed)
        TriggerCondition.TurnedFaceUp _ -> battlefield
        TriggerCondition.Transforms _ -> battlefield
        TriggerCondition.FaceDownPermanentLeavesRevealed -> battlefield
        TriggerCondition.PermanentBecomesDesignated {} -> battlefield
        TriggerCondition.AttachedCreatureMentors -> battlefield
        TriggerCondition.BecomesTapState _ -> battlefield
        TriggerCondition.TappedForMana _ -> battlefield
        TriggerCondition.AbilityAddsMana {} -> battlefield
        TriggerCondition.SelfManaAbilityResolves -> battlefield
        TriggerCondition.Exploits {} -> battlefield
        TriggerCondition.Crews _ -> battlefield
        TriggerCondition.PermanentSacrificed {} -> battlefield
        -- CR 603.8: not an event trigger; stateTriggersOn gathers it, from the
        -- battlefield and, for CR 113.6p's objects, the command zone.
        TriggerCondition.StateIs _ -> battlefield
        TriggerCondition.DealsDamage _ -> battlefield
        TriggerCondition.IsDealtDamage _ -> battlefield
        TriggerCondition.PlayerIsDealtDamage _ -> battlefield
        TriggerCondition.PermanentsDealDamageToPlayer _ -> battlefield
        TriggerCondition.CreatureDealtCombatDamageToMonarch _ -> battlefield
        TriggerCondition.CreaturesDealtCombatDamageToInitiative -> battlefield
        TriggerCondition.PlayerTookInitiative -> battlefield
        TriggerCondition.Attacks _ -> battlefield
        TriggerCondition.Blocks _ -> battlefield
        -- CR 603.10a's look-back lets a self subject trigger from the
        -- battlefield: `leftBattlefield` serves it, and neither graveyard source
        -- may, or the graveyard card's owner would be credited. Haunted is CR
        -- 702.55c's exile. A Bound subject's answer is never consulted: its
        -- bearer is a StoredEffects.delayedTriggers entry.
        TriggerCondition.Leaves t -> case LeavesTrigger.permanent t of
          LeavingPermanent.Haunted -> Set.singleton Zone.Exile
          _ -> battlefield
        -- CR 702.94a's reveal leaves the card in the hand (CR 701.20b).
        -- eventTriggers' `revealedInHand` serves it.
        TriggerCondition.SelfRevealedForMiracle -> Set.singleton Zone.Hand
        TriggerCondition.RevealedThisWay _ -> battlefield
        -- CR 701.9a discards from a HAND, so a Self discard triggers from the
        -- zone the card winds up in: the graveyard, or the exile, library or
        -- command zone (CR 903.9b) a replacement sent it to (Quagnoth's
        -- 2007-05-01 ruling), cycling's included (CR 702.29c). standingOf's
        -- `inGraveyards` and `inExile` and eventTriggersGiven's `discardedCard`
        -- serve them. (data/scenarios/event-trigger's "CR 701.9a whole card:
        -- discarding Bartered Cow creates a Food token") ExiledForMadness's
        -- exile (CR 702.35a) is unread in practice (`exileCandidate`).
        TriggerCondition.Discards discardTrigger -> case DiscardTrigger.subject discardTrigger of
          DiscardSubject.Self
            | DiscardTrigger.way discardTrigger == DiscardWay.ExiledForMadness -> Set.singleton Zone.Exile
            | otherwise -> Set.fromList [Zone.Graveyard, Zone.Exile, Zone.Library, Zone.Command]
          DiscardSubject.Discarder _ -> battlefield
        -- Infesting Radroach's graveyard is TriggeredAbility.functionsFrom's.
        TriggerCondition.Mills _ -> battlefield
        TriggerCondition.PlayerDrawsNthCard {} -> battlefield
        -- A Self arrival has no look-back (CR 603.6c's last sentence), so the
        -- bearer is the card that arrived. CR 608.2n's cause has put it there by
        -- the time the ability is gathered.
        TriggerCondition.PutIntoZone t -> case PutIntoZoneTrigger.card t of
          ActingPermanent.Self -> Set.singleton (PutIntoZoneTrigger.to t)
          ActingPermanent.Matching _ -> battlefield
        -- A Self subject triggers from the zone it leaves; eventTriggersGiven's
        -- `leftSame` serves it.
        TriggerCondition.LeavesZone t -> case LeavesZoneTrigger.card t of
          ActingPermanent.Self -> Set.singleton (LeavesZoneTrigger.from t)
          ActingPermanent.Matching _ -> battlefield
        TriggerCondition.Countered _ -> battlefield
        TriggerCondition.DamageToPlayerPrevented _ -> battlefield
        TriggerCondition.SelfPreventsDamage _ -> battlefield
        TriggerCondition.SelfRegenerates -> battlefield
        TriggerCondition.LifeChanges _ -> battlefield
        -- "While it's exiled" is the ability stating its zone
        -- (TriggeredAbility.functionsFrom, CR 113.6b), read ahead of this.
        -- (data/scenarios/special-action/cr-113-6b-a-suspended-benalish-*.json)
        TriggerCondition.CountersChange _ -> battlefield
        TriggerCondition.SelfBecomesClassLevel _ -> battlefield
        TriggerCondition.TrackerChanges _ -> battlefield
        -- A Self subject is on the stack (CR 601.2a); eventTriggers' `spellCast`
        -- serves it.
        TriggerCondition.SpellCast c -> case SpellCast.spell c of
          ActingPermanent.Self -> Set.singleton Zone.Stack
          ActingPermanent.Matching _ -> battlefield
        TriggerCondition.AbilityActivated _ -> battlefield
        TriggerCondition.PutOntoStack _ -> battlefield
        -- A bearer on the stack could watch too, and no card in the pool does.
        TriggerCondition.BecomesTargeted {} -> battlefield
        TriggerCondition.AbilityWatch _ -> battlefield
        TriggerCondition.PlayerBecomesMonarch _ -> battlefield
        -- A Self bearer losing control by leaving is offered from last known
        -- information (Event.Match's leftUnder). A Bound subject never consults
        -- this: its only carrier is a CR 603.7 delayed entry.
        TriggerCondition.ControlChanges _ -> battlefield
        -- Never consulted: a reflexive's only carrier is a delayed entry (CR
        -- 603.12), and it watches no zone.
        TriggerCondition.Reflexive -> Set.empty

-- CR 603.8: state triggers. Each StateIs ability whose condition is currently
-- TRUE -- once for the bearer, or once per watched permanent meeting it -- and
-- which has no instance of ITSELF for that object already on the stack.
--
-- Armedness is DERIVED, never stored: an instance on the stack is the whole
-- suppression rule. The triggered-but-not-yet-placed window (CR 704.3) is
-- `stateTriggers`' to span.
--
-- A trigger whose modes are all unfillable would be removed (CR 603.3c) and
-- re-trigger on every settle pass, never terminating. No card in the pool can
-- do that; the first that could must revisit this.
--
-- The command zone too (CR 114.4). (Parun.ZoneTriggerSpec's
-- "CommandZoneStateTrigger")
--
-- Off a bare state, only the permanents `mayBearStateTrigger` admits and those
-- their conditions read are projected, each once: this runs after every
-- instruction and every draw (`fileBoards`).
stateTriggersOn :: Either GameState.GameState Snapshot.Snapshot -> [PendingTrigger.PendingTrigger]
stateTriggersOn board =
  let snapshot@(Snapshot.MkSnapshot {Snapshot.state = gs}) = either Snapshot.each id board
      bearers = either (const (filter (mayBearStateTrigger gs))) (const id) board (Set.toAscList (GameState.battlefield gs))
      viewOf = Just . Snapshot.views snapshot
      onBattlefield oid = case Projection.controllerOfGiven (Snapshot.grants snapshot) oid gs of
        Nothing -> []
        -- CR 603.3a / 109.5. Outside the layer fold, so the ViewOf is the FULL
        -- projection rather than the layer-bounded one.
        Just ctrl -> forOne oid ctrl (PC.triggeredAbilities (Projection.projectGiven (Snapshot.projected snapshot) oid gs))
      -- As standingOf's `commandCandidate`: CR 113.6p's objects only,
      -- unfiltered by `functionsIn` (CR 114.4), the owner as controller (CR
      -- 114.2, CR 902.6).
      inCommand oid = case Game.lookupObject oid gs of
        Just obj
          | Vanguard.functionsFromCommandZone oid gs,
            Just face <- Projection.abilityFaceOf oid obj gs ->
              forOne oid (Plane.commandControllerOf oid obj gs) (Face.triggeredAbilities face)
        _ -> []
      -- CR 603.8's suppression, scoped to (source, ability) and COUNTED,
      -- because each of two identical abilities on one object functions
      -- independently (CR 113.2c). Which one an instance came from is
      -- unobservable, so N live copies minus K instances on the stack is exact
      -- (TriggerSpec, "one instance leaving re-arms ITS ability").
      --
      -- And per watched object:
      -- (docs/decisions/a-state-trigger-watching-several-objects-triggers-per-object.md).
      instancesOnStack srcId ab watched =
        let isInstance sid = case Game.lookupObject sid gs of
              -- Not the whole record: CR 603.7a's creation moment also rides on
              -- that arm. As printed, a text change leaving it the same ability
              -- (CR 612.1). (data/scenarios'
              -- dandan-s-ability-on-the-stack-is-not-doubled-by-a-text-change)
              Just obj
                | Source.OfTrigger triggered <- Object.source obj ->
                    TriggeredAbilitySource.source triggered == srcId
                      && Maybe.fromMaybe (TriggeredAbilitySource.ability triggered) (TriggeredAbilitySource.printed triggered) == Projection.printedTriggeredAbility srcId gs ab
                      && Foldable.all (\x -> Map.lookup Binding.became (Object.bindings obj) == Just (Binding.toObject x)) watched
              _ -> False
         in Foldable.length (filter isInstance (Game.allStacks gs))
      forOne oid ctrl abilities =
        let context = Projection.sourceContext gs (Just ctrl) oid
            -- Which objects meet the state: Nothing for the bearer, Just each
            -- watched permanent. None does where the condition reads a choice
            -- never made for the source (CR 607.5a; Lurebound Scarecrow's
            -- ruling, 2008-05-01).
            meeting (StateTrigger.MkStateTrigger subject cond) = case subject of
              _ | Condition.readsUndefinedChoice context cond -> []
              ActingPermanent.Self -> Nothing <$ Monad.guard (Condition.holds viewOf context gs oid cond)
              ActingPermanent.Matching f ->
                fmap Just (filter (\x -> maybe False (\view -> Filter.matches context view f) (viewOf x) && Condition.holds viewOf context gs x cond) (Set.toList (GameState.battlefield gs)))
            liveCondition condition = case condition of
              TriggerCondition.StateIs state -> meeting state
              TriggerCondition.Enters _ -> []
              -- Each [] arm is no CR 603.8 state. A state read of what an event
              -- leaves behind (a designation, a face, a tapped permanent) would
              -- fire again on every settle (CR 603.2e).
              TriggerCondition.RoomEntered _ -> []
              TriggerCondition.PlayerActs _ -> []
              TriggerCondition.PlayerLosesGame _ -> []
              TriggerCondition.PlayerPlaysLand _ -> []
              TriggerCondition.PlayerManifestsDread _ -> []
              TriggerCondition.PlayerFacesDilemma _ -> []
              TriggerCondition.PlayerCommitsCrime _ -> []
              TriggerCondition.PlayerExpends _ -> []
              TriggerCondition.CostAnswered _ -> []
              TriggerCondition.SelfBecomesPlotted -> []
              TriggerCondition.PermanentActs _ -> []
              TriggerCondition.PlacesSticker _ -> []
              TriggerCondition.PlayerRollsResult _ -> []
              TriggerCondition.Visit -> []
              TriggerCondition.ChaosEnsues -> []
              TriggerCondition.DaytimeChanges _ -> []
              TriggerCondition.PlayersFinishVoting -> []
              TriggerCondition.GameBegins -> []
              TriggerCondition.PlayerRollsPlanarDie _ -> []
              TriggerCondition.TurnedUpOffDeck _ -> []
              TriggerCondition.SelfPlaneswalkedAwayFrom -> []
              TriggerCondition.FlipsCoin _ -> []
              TriggerCondition.AttachmentChanges _ -> []
              TriggerCondition.StepBegins {} -> []
              TriggerCondition.DealsDamage _ -> []
              TriggerCondition.IsDealtDamage _ -> []
              TriggerCondition.PlayerIsDealtDamage _ -> []
              TriggerCondition.PermanentsDealDamageToPlayer _ -> []
              TriggerCondition.CreatureDealtCombatDamageToMonarch _ -> []
              TriggerCondition.CreaturesDealtCombatDamageToInitiative -> []
              TriggerCondition.PlayerTookInitiative -> []
              TriggerCondition.Attacks _ -> []
              TriggerCondition.Blocks _ -> []
              TriggerCondition.Leaves _ -> []
              TriggerCondition.SelfRevealedForMiracle -> []
              TriggerCondition.RevealedThisWay _ -> []
              TriggerCondition.Discards _ -> []
              TriggerCondition.Mills _ -> []
              TriggerCondition.PlayerDrawsNthCard {} -> []
              TriggerCondition.LeavesZone _ -> []
              TriggerCondition.PutIntoZone _ -> []
              TriggerCondition.Countered _ -> []
              TriggerCondition.DamageToPlayerPrevented _ -> []
              TriggerCondition.SelfPreventsDamage _ -> []
              TriggerCondition.SelfRegenerates -> []
              TriggerCondition.LifeChanges _ -> []
              TriggerCondition.AbilityWatch _ -> []
              TriggerCondition.PlayerBecomesMonarch _ -> []
              TriggerCondition.ControlChanges _ -> []
              TriggerCondition.Reflexive -> []
              TriggerCondition.SelfHalfUnlocked _ -> []
              TriggerCondition.TurnedFaceUp _ -> []
              TriggerCondition.Transforms _ -> []
              TriggerCondition.FaceDownPermanentLeavesRevealed -> []
              TriggerCondition.PermanentBecomesDesignated {} -> []
              TriggerCondition.AttachedCreatureMentors -> []
              TriggerCondition.BecomesTapState _ -> []
              TriggerCondition.TappedForMana _ -> []
              TriggerCondition.AbilityAddsMana {} -> []
              TriggerCondition.SelfManaAbilityResolves -> []
              TriggerCondition.Exploits {} -> []
              TriggerCondition.Crews _ -> []
              TriggerCondition.PermanentSacrificed {} -> []
              TriggerCondition.CountersChange _ -> []
              TriggerCondition.SelfBecomesClassLevel _ -> []
              TriggerCondition.TrackerChanges _ -> []
              TriggerCondition.SpellCast {} -> []
              TriggerCondition.AbilityActivated _ -> []
              TriggerCondition.PutOntoStack _ -> []
              TriggerCondition.BecomesTargeted {} -> []
              TriggerCondition.RoomFullyUnlocked _ -> []
              -- Never non-empty today: Parun.CardSpec's lint forbids a StateIs
              -- inside an AnyOf, so that an ability cannot be gathered by this
              -- scan and by the event scan at once.
              TriggerCondition.AnyOf conditions -> Set.toList (Set.fromList (Foldable.concatMap liveCondition conditions))
              TriggerCondition.CausedBy narrowed -> liveCondition (CausedBy.condition narrowed)
            lives = Foldable.concatMap (\ab -> fmap ((,) ab) (liveCondition (TriggeredAbility.condition ab))) abilities
            -- The j-th equal copy is armed exactly when fewer than j instances of
            -- it are on the stack: instancesOnStack's N-minus-K subtraction.
            armed (before, live) = 1 + Foldable.length (filter (live ==) before) > uncurry (instancesOnStack oid) live
            -- CR 400.7d and 608.2k, the event scan's stamps. A fence: no state
            -- trigger in data/cards/ reads either.
            pend (ab, watched) = PendingTrigger.MkPendingTrigger (TriggerSource.OfObject oid) ctrl ab (maybe id Binding.setBecame watched (Map.union (bearerRecord gs oid ab) (hostIfReferredTo (Projection.delayedSnapshotOf oid gs) gs oid ab))) Nothing Nothing (Bookkeeping.nextEventGroup (GameState.bookkeeping gs)) (copiesIn abilities ab) (Projection.delayedSnapshotOf oid gs) Nothing Nothing []
            -- CR 603.2d, on a permanent; CR 603.8 holds each back while any is on
            -- the stack.
            instances ab = if Set.member oid (GameState.battlefield gs) then 1 + PlayerEffect.additionalTriggers ctrl oid ab gs else 1
         in Foldable.concatMap ((\live -> List.genericReplicate (instances (fst live)) (pend live)) . snd) (filter armed (zip (List.inits lives) lives))
   in -- A stack id whose object can't be found: fail CLOSED, not open. This runs
      -- inside the settleForPriority fixpoint, so a lost suppression loops forever
      -- while failing closed costs at most one settle pass. Unreachable: Game.cease
      -- removes the stack entry and its object together.
      if Foldable.any (\sid -> Maybe.isNothing (Game.lookupObject sid gs)) (Game.allStacks gs)
        then []
        else Foldable.concatMap onBattlefield bearers <> Foldable.concatMap inCommand (Set.toAscList (GameState.command gs))

-- CR 603.8: a state trigger triggers "as soon as the game state matches", so
-- one armed on any board held since triggers were last placed (`holdBoard`)
-- has triggered although something later made its condition false, and is
-- gathered off the board it was armed on, CR 603.4's check with it. Each later
-- board adds only the instances beyond what the earlier readings already hold:
-- an instance armed on two boards is one waiting ability, and it triggered on
-- the first, whose controller has it (CR 603.3a):
-- (data/scenarios/between-instructions/cr-603-3a-covetous-dragon-s-ability-is-its-controller-s-as-the-last-artifact-went.json)
-- (data/scenarios/trigger's City in a Bottle scenario, and
-- data/scenarios/between-instructions' cr-603-8-* ones within a resolution)
stateTriggers :: Either GameState.GameState Snapshot.Snapshot -> [PendingTrigger.PendingTrigger]
stateTriggers board = Foldable.foldl' widenArmed [] (fmap HeldBoard.armed (Snapshots.heldBoards (GameState.snapshots (either id Snapshot.state board))) <> [stateTriggersArmedOn board])

-- stateTriggersOn, each as it triggers there (`asTriggered`).
stateTriggersArmedOn :: Either GameState.GameState Snapshot.Snapshot -> [PendingTrigger.PendingTrigger]
stateTriggersArmedOn board = Maybe.mapMaybe (asTriggered (either id Snapshot.state board)) (stateTriggersOn board)

-- `earlier` and what `newlyArmed` finds beyond it.
widenArmed :: [PendingTrigger.PendingTrigger] -> [PendingTrigger.PendingTrigger] -> [PendingTrigger.PendingTrigger]
widenArmed earlier armed = earlier <> newlyArmed earlier armed

-- CR 603.8: the instances among `armed`, one board's, that `earlier` does not
-- hold already (`stateTriggers`).
newlyArmed :: [PendingTrigger.PendingTrigger] -> [PendingTrigger.PendingTrigger] -> [PendingTrigger.PendingTrigger]
newlyArmed earlier armed =
  let key pending = (PendingTrigger.source pending, PendingTrigger.ability pending, Map.lookup Binding.became (PendingTrigger.bindings pending))
      held k = Foldable.length . filter ((== k) . key)
   in fmap snd (filter (\(before, pending) -> held (key pending) before >= held (key pending) earlier) (zip (List.inits armed) armed))

-- The card's OWN onset ("on your next turn"), read against the LIVE turn
-- number. CR 603.7a's floor is the watermark's job.
delayedArmed :: GameState.GameState -> DelayedTrigger.DelayedTrigger -> Bool
delayedArmed gs entry = case DelayedTrigger.window entry of
  TurnWindow.AnyTurn -> True
  -- The named turn has not begun, so no occurrence counts.
  TurnWindow.NextTurnOf _ -> False
  TurnWindow.OnExtraTurn _ -> False
  -- EQUALITY, not a floor: the printed onset names ONE turn.
  TurnWindow.OnTurn n -> n == TurnRegisters.turnNumber (GameState.turn gs)
  -- CR 500.8: the named combat phase is under way exactly when the schedule
  -- holds that many combat phases behind it.
  TurnWindow.InCombatPhase behind -> Turn.combatPhasesIn (TurnRegisters.remaining (GameState.turn gs)) == behind
  -- Armed, `delayedSees` bounding which events it still sees.
  TurnWindow.Lapsed _ -> True

-- CR 514.2: a lapsed entry sees the events of the action that ended its
-- duration and earlier, never a later one (CR 514.3a's included).
delayedSees :: DelayedTrigger.DelayedTrigger -> LoggedEvent.LoggedEvent -> Bool
delayedSees entry logged = case DelayedTrigger.window entry of
  TurnWindow.Lapsed ended -> LoggedEvent.group logged <= ended
  _ -> True

-- Is this entry's duration already over (TurnWindow.Lapsed)? It is retired by
-- the gather that gives it its last look, whether or not it fired.
hasLapsed :: DelayedTrigger.DelayedTrigger -> Bool
hasLapsed entry = case DelayedTrigger.window entry of
  TurnWindow.Lapsed _ -> True
  _ -> False

-- CR 603.12: is this delayed entry REFLEXIVE? Such an entry is appended only
-- where its trigger event has already occurred -- by the CR 118.12 pay-gate
-- branch that ran, and by Resolve.applyClauseEffects, which skips the arm when
-- the preceding instruction did nothing (CR 701.28f) -- so its EXISTENCE is
-- the affirmative answer, and it fires at the first gather after.
--
-- `delayedArmed` still gates it, a regression fence: CardSpec's onset lint
-- keeps an onset off this condition.
isReflexive :: DelayedTrigger.DelayedTrigger -> Bool
isReflexive entry = TriggeredAbility.condition (DelayedTrigger.ability entry) == TriggerCondition.Reflexive

-- CR 603.2: is this an object's own ability an effect said triggers
-- (Parun.Engine.Event.Delayed.force)? It fires once, at the first gather
-- after, whatever its condition.
isForced :: DelayedTrigger.DelayedTrigger -> Bool
isForced entry = DelayedTrigger.kind entry == DelayedKind.Forced

-- Does this entry fire at the next gather, waiting for no event?
firesAtOnce :: DelayedTrigger.DelayedTrigger -> Bool
firesAtOnce entry = isReflexive entry || isForced entry

-- What such an entry fires: a reflexive one under CR 603.4's check, a forced
-- one without it.
firingAtOnce :: GameState.GameState -> DelayedTrigger.DelayedTrigger -> [PendingTrigger.PendingTrigger]
firingAtOnce gs entry
  | not (delayedArmed gs entry) = []
  | isForced entry = [forcedFiring gs entry]
  | otherwise = Maybe.maybeToList (asTriggered gs (reflexiveFiring entry))

-- The pending trigger of a forced entry: its bearer's own ability and no
-- delayed one (CR 603.7a), so it names no creation moment.
forcedFiring :: GameState.GameState -> DelayedTrigger.DelayedTrigger -> PendingTrigger.PendingTrigger
forcedFiring gs entry =
  let bearer = DelayedTrigger.source entry
      ability = DelayedTrigger.ability entry
      borne = if Set.member bearer (GameState.battlefield gs) then copiesIn (abilitiesOf (Projection.project bearer gs)) ability else 1
   in (reflexiveFiring entry) {PendingTrigger.createdAt = Nothing, PendingTrigger.copies = max 1 borne}

-- One firing, whatever the batch holds (CR 603.12a's second sentence). Its
-- FIRST sentence, once per occurrence, is one entry armed per occurrence.
reflexiveFiring :: DelayedTrigger.DelayedTrigger -> PendingTrigger.PendingTrigger
reflexiveFiring entry =
  PendingTrigger.MkPendingTrigger
    (TriggerSource.OfObject (DelayedTrigger.source entry))
    (DelayedTrigger.controller entry)
    (DelayedTrigger.ability entry)
    (DelayedTrigger.bindings entry)
    -- CR 603.12: it follows CR 603.7, so it carries the creation moment. No
    -- card exercises the pairing (CR 701.27g).
    (Just (DelayedTrigger.createdAt entry))
    -- CR 603.12: no one event fired this.
    Nothing
    -- CR 603.12: it triggered as it was created, so a crowning between then
    -- and CR 603.3's placement counts (CR 610.3b).
    -- (data/scenarios/trigger/cr-610-3b-a-crowning-before-a-reflexive-exile-reaches-the-stack-keeps-the-creature.json)
    (DelayedTrigger.armedIn entry)
    1
    -- CR 113.7a: its own text, frozen as it was created. A regression fence:
    -- no reflexive ability in data/cards/ arms another by name (2026-11-13).
    (DelayedTrigger.delayed entry)
    Nothing
    Nothing
    []

-- CR 113.2c: how many instances of `ability` a bearer's list holds
-- (PendingTrigger.copies).
copiesIn :: [TriggeredAbility.TriggeredAbility Card.Card (GrantedAbility.GrantedAbility Card.Card)] -> TriggeredAbility.TriggeredAbility Card.Card (GrantedAbility.GrantedAbility Card.Card) -> Natural.Type.Natural
copiesIn abilities ability = List.genericLength (filter (== ability) abilities)

-- CR 603.7, CR 603.2c: the occurrences among `grouped` that fire one delayed
-- entry, and the pending trigger each becomes -- before CR 603.7b's one-shot
-- choice and CR 603.4's check, which delayedPending applies. Pure, so
-- Parun.Engine.Mana's offer reads the same match the payment fires.
delayedMatches :: [LoggedEvent.LoggedEvent] -> GameState.GameState -> (DelayedTrigger.DelayedTrigger -> [LoggedEvent.LoggedEvent], DelayedTrigger.DelayedTrigger -> LoggedEvent.LoggedEvent -> PendingTrigger.PendingTrigger)
delayedMatches grouped gs =
  let -- WHICH events fired the entry, rather than merely whether one did: the
      -- payload reads each (`eventSlots`).
      matching entry =
        let cond = TriggeredAbility.condition (DelayedTrigger.ability entry)
         in -- The entry's own bindings, which is CR 603.7c's captured environment:
            -- a Bound ControlChanges asks about an object only the store
            -- still remembers.
            if delayedArmed gs entry && not (isForced entry)
              then
                filter
                  ( \logged ->
                      delayedSees entry logged
                        && matched entry logged cond
                        -- CR 801.7, as eventTriggers asks it.
                        && eventWithinRange (battlefieldAt (LoggedEvent.group logged) gs) gs (Plane.rangePerspective (DelayedTrigger.source entry) (DelayedTrigger.controller entry) gs) (LoggedEvent.event logged)
                  )
                  grouped
              else []
      -- CR 901.12c: a planar source's "you" is any member of the planar team.
      matched entry logged branch = Foldable.any (\you -> Match.matchesTriggerGiven (DelayedTrigger.bindings entry) (Just (DelayedTrigger.choices entry)) (battlefieldAt (LoggedEvent.group logged) gs) (LoggedEvent.group logged) gs (DelayedTrigger.source entry) you branch (LoggedEvent.event logged)) (Plane.planarYous (DelayedTrigger.source entry) (DelayedTrigger.controller entry) gs)
      -- `batchScoped` of one event the entry matched.
      batched entry logged = batchScoped (matched entry logged) (TriggeredAbility.condition (DelayedTrigger.ability entry))
      -- CR 603.2c, `oncePerBatch` asked of a delayed entry: a batch-scoped
      -- condition is ONE occurrence per `batchPartition` key per event GROUP,
      -- never per scan (CR 704.3); a per-occurrence one keeps its whole match
      -- list, each member keyed by its position.
      -- (data/scenarios/event-trigger/cr-603-2c-the-ravens-warning-draws-once-per-player-its-flyers-hit.json)
      -- (Parun.LifeTriggerSpec's three-seat Forth Eorlingas! case)
      occurrences entry =
        let key (index, logged)
              | batched entry logged = Right (partitionOf entry logged)
              | otherwise = Left (index :: Natural.Type.Natural)
         in Foldable.concatMap (fmap snd . ListUtils.nubOrdOn key . zip [0 ..] . NonEmpty.toList) (eventGroups (matching entry))
      memberSlots entry logged = Event.Binding.eventBindingsOver (battlefieldAt (LoggedEvent.group logged) gs) (Match.gameAfter (LoggedEvent.group logged) gs) gs Nothing Map.empty (DelayedTrigger.source entry) (DelayedTrigger.controller entry) (TriggeredAbility.condition (DelayedTrigger.ability entry)) (LoggedEvent.event logged)
      partitionOf entry = Event.Binding.batchPartition (TriggeredAbility.condition (DelayedTrigger.ability entry)) . memberSlots entry
      -- CR 603.2c, `oncePerBatch`'s join: a batch-scoped condition's trigger
      -- event is every matching member of the occurrence, a per-occurrence
      -- one's its own event.
      members entry logged =
        let sameOccurrence other = LoggedEvent.group other == LoggedEvent.group logged && batched entry other && partitionOf entry other == partitionOf entry logged
         in case filter sameOccurrence (matching entry) of
              first : rest | batched entry logged -> first :| rest
              _ -> logged :| []
      eventSlots entry = Event.Binding.batchBindings . fmap (memberSlots entry) . members entry
      pend entry logged =
        PendingTrigger.MkPendingTrigger
          (TriggerSource.OfObject (DelayedTrigger.source entry))
          (DelayedTrigger.controller entry)
          (DelayedTrigger.ability entry)
          -- CR 603.2's event slots over CR 603.7c's captured environment.
          -- Map.union is left-biased, so a shared name is THIS firing's.
          --
          -- Except a step's beginning, which names only the seat the turn began
          -- with: under CR 805.4 that may be a teammate of the one the ability
          -- means, so the arming environment stands.
          -- (data/scenarios/nafs-asp-under-shared-turns-costs-the-teammate-it-hit.json)
          --
          -- No bearer arrival (CR 400.7f) and an empty arrival table: this scan
          -- gathers no batch, so CR 400.7e's new object is claimed by
          -- eventBindingSlotsSometimes.
          ( case LoggedEvent.event logged of
              GameEvent.StepBegan _ -> Map.union (DelayedTrigger.bindings entry) (eventSlots entry logged)
              _ -> Map.union (arrivalsIfRead (Match.spellTargetsMatching (DelayedTrigger.bindings entry) (Just (DelayedTrigger.choices entry)) (LoggedEvent.group logged) gs (DelayedTrigger.source entry) (DelayedTrigger.controller entry) (LoggedEvent.event logged)) (DelayedTrigger.delayed entry) (DelayedTrigger.ability entry) (eventSlots entry logged)) (DelayedTrigger.bindings entry)
          )
          -- CR 603.7a: tells this ability apart from one its source simply has.
          (Just (DelayedTrigger.createdAt entry))
          -- The same members the slots above were read off.
          (Just (members entry logged))
          (EventGroup.next (LoggedEvent.group logged))
          1
          -- CR 113.7a: frozen as it was created (Projection.delayedReadBy).
          (DelayedTrigger.delayed entry)
          Nothing
          -- It triggers from no zone, its source aside.
          Nothing
          -- CR 603.2d: an object's ability alone, never a delayed one.
          []
   in (occurrences, pend)

-- CR 603.7: delayed abilities whose trigger event is among these events, and
-- the surviving store. An entry that TRIGGERS its last time is removed (CR
-- 603.7b), which its first is unless it carries a stated duration or is a boon
-- of more uses (Expiry.usesLeft). The controller travels with the entry (CR
-- 603.7d-f).
--
-- A stored entry whose condition is StateIs would never fire. No card in this
-- pool arms one.
--
-- CR 603.4 is applied HERE rather than in gatherTriggers, because the store
-- depends on it: an entry whose "if" is false has not triggered, so it spends
-- nothing against CR 603.7b's one shot -- but for a reflexive one (`spent`).
delayedPending :: [LoggedEvent.LoggedEvent] -> GameState.GameState -> Game.Type.Game ([PendingTrigger.PendingTrigger], Seq.Seq DelayedTrigger.DelayedTrigger)
delayedPending grouped gs =
  let (occurrences, pend) = delayedMatches grouped gs
      -- Which entries `firedBy` will prompt for, known ahead for the CR 101.4c
      -- ordering below. A controller who has left is not asked (CR 800.4d).
      asks entry =
        not (firesAtOnce entry)
          && Foldable.elem (DelayedTrigger.controller entry) (Game.stillPlaying gs)
          && Foldable.any (\uses -> Foldable.any (\(quota, block) -> quota < Natural.length block) (allotted uses entry)) (Expiry.usesLeft gs entry)
      -- The groups `uses` triggers reach, each beside how many are left for it.
      allotted uses entry =
        let spend left blocks = case blocks of
              block : later | left > 0 -> (left, block) : spend (Natural.minusSaturating left (Natural.length block)) later
              _ -> []
         in spend uses (eventGroups (occurrences entry))
      -- CR 603.7b: a stated duration lifts the one shot, and every occurrence in
      -- the batch fires the entry once (CR 603.2c). (data/scenarios/life-trigger's
      -- "CR 603.2c three seats gain in one batch, so the entry fires three
      -- times")
      --
      -- A limited entry commits to the EARLIEST groups holding an occurrence, CR
      -- 603.7b's "next time", as many as its uses reach: one, but for a boon of
      -- more. Occurrences sharing a group are simultaneous (CR 608.2f), and the
      -- controller chooses among them where they outnumber the uses left
      -- (data/scenarios/life-trigger's cr-603-7b-* cases, and
      -- mangled-soulrager-s-boon-with-two-uses-left-*). A batch-scoped
      -- condition gets there only when one group holds two `batchPartition` keys.
      firedBy entry = case Expiry.usesLeft gs entry of
        Nothing -> pure (occurrences entry)
        Just uses -> fmap Foldable.concat (traverse (\(quota, block) -> pick entry quota (NonEmpty.toList block)) (allotted uses entry))
      -- `quota` of a group's occurrences, chosen one at a time where they are
      -- too many.
      pick entry quota block = case block of
        first : rest
          | quota == 0 -> pure []
          | quota >= Natural.length block -> pure block
          | not (asks entry) -> pure (List.genericTake quota block)
          | otherwise -> do
              let controller = DelayedTrigger.controller entry
              answer <- Game.choose (Prompt.ChooseDelayedTriggerEvent (Decide.deciderFor controller gs) controller (DelayedTrigger.source entry) (fmap LoggedEvent.event (first :| rest)))
              -- An answer off the end falls back to the earliest.
              let (before, after) = List.genericSplitAt (if answer < Natural.length block then answer else 0) block
              fmap (take 1 after <>) (pick entry (Natural.minusSaturating quota 1) (before <> drop 1 after))
        [] -> pure []
      store = StoredEffects.delayedTriggers (GameState.stored gs)
      -- CR 603.4 AFTER firedBy: a limited entry commits to the occurrences CR
      -- 603.7b's chooser named, then triggers or does not, never skipping to a
      -- later one. The choice is not narrowed to those whose "if" holds.
      triggered entry
        | firesAtOnce entry = pure (firingAtOnce gs entry)
        | otherwise = fmap (Maybe.mapMaybe (asTriggered gs . pend entry)) (firedBy entry)
      -- A reflexive entry's one shot is spent by the check itself, its "if" false
      -- or not (CR 603.12).
      -- (earthbender-ascension-triggers-nothing-at-its-third-quest-counter-and-once-at-its-fourth)
      --
      -- Every other entry is left with the uses it did not spend.
      remaining (entry, fired) = case Expiry.usesLeft gs entry of
        Nothing -> Just entry
        Just uses
          | checked entry || Natural.length fired >= uses -> Nothing
          | otherwise ->
              Just
                ( case DelayedTrigger.kind entry of
                    DelayedKind.Ordinary -> entry
                    DelayedKind.Forced -> entry
                    DelayedKind.Boon _ -> entry {DelayedTrigger.kind = DelayedKind.Boon (Natural.minusSaturating uses (Natural.length fired))}
                )
      checked entry = firesAtOnce entry && delayedArmed gs entry
   in do
        -- One pass, because `triggered` can ASK: once per entry, `remaining` reading
        -- the answer.
        --
        -- CR 101.4: entries with different controllers are asked in APNAP order,
        -- by the ENTRY's controller (CR 603.7d-f), not Decide.deciderFor's
        -- decider. A STABLE sort, so one controller's entries stay in arming
        -- order. CR 101.4c: within one controller's share the order of asking is
        -- that player's choice, prompted only where TWO or more will ask.
        --
        -- Only the ASKING is reordered. `outcomes` is reassembled in store order,
        -- the arming order every later pass reads.
        let seated = List.sortOn (Replacement.seatOf (Game.apnapOrder gs) . DelayedTrigger.controller . snd) (zip [0 :: Int ..] (Foldable.toList store))
            controllers = ListUtils.nubOrd (fmap (DelayedTrigger.controller . snd) seated)
            -- Built from a STORE entry: no PendingTrigger exists yet.
            entryOf entry = TriggerEntry.MkTriggerEntry (TriggerSource.OfObject (DelayedTrigger.source entry)) (DelayedTrigger.ability entry)
            ordering pid =
              let mine = filter ((pid ==) . DelayedTrigger.controller . snd) seated
                  asking = filter (asks . snd) mine
               in if Foldable.length asking < 2
                    then pure mine
                    else do
                      -- Game.permute keeps the offered order for an answer that
                      -- is not a permutation.
                      answer <- Game.choose (Prompt.OrderTriggers (Decide.deciderFor pid gs) pid (fmap (entryOf . snd) asking))
                      pure (Game.permute asking answer <> filter (not . asks . snd) mine)
            asked (index, entry) = fmap (\fired -> (index, (entry, fired))) (triggered entry)
        answered <- fmap Foldable.concat (traverse (ordering >=> traverse asked) controllers)
        let outcomes = Seq.fromList (fmap snd (List.sortOn fst answered))
        pure (Foldable.concatMap snd outcomes, Seq.filter (not . hasLapsed) (foldMap (foldMap Seq.singleton . remaining) outcomes))

-- CR 603.4: the ability doesn't trigger at all when its intervening "if" is
-- false as the trigger event occurs. Decided at the gather, because "doesn't
-- trigger" must be indistinguishable from "no ability existed" to the CR 117.5
-- settle loop's re-run flag, but READ off the board the event left
-- (`boardWhenTriggered`): a later instruction (CR 608.2c) or state-based action
-- (CR 704.3) can change the answer. (data/scenarios/trigger's Moonlit
-- Scavengers and Slaughterhouse Bouncer scenarios)
--
-- Stack's CR 608.2a re-check must read the same view and the same slots, or a
-- trigger would be placed and then removed for disagreeing with itself.
--
-- The UNSCOPED viewWithLastKnownAnywhere, since a look-back trigger's source or
-- a slot may name an object that has since left (CR 608.2h). For a slot, a
-- fence keeping the two checks alike: nothing observes it at this end.
interveningHolds :: GameState.GameState -> PendingTrigger.PendingTrigger -> Bool
interveningHolds live pending =
  let (gs, oid, context) = triggerFrame live pending
   in case TriggeredAbility.intervening (PendingTrigger.ability pending) of
        Nothing -> True
        Just cond -> Condition.holds (Projection.viewWithLastKnownAnywhere gs) context gs oid cond

-- CR 603.2: the pending trigger as it triggered -- Nothing where CR 603.4's
-- check refuses it, otherwise with each TriggeredAbility.fixed amount read now
-- rather than as it resolves (Imminent Doom's ruling). An amount that cannot be
-- evaluated binds nothing, a negative one (CR 107.1b) among them.
-- (data/scenarios/imminent-doom-deals-the-doom-counters-it-had-as-it-triggered.json)
--
-- A look-back ability (CR 603.10a) reads them off the board before its event
-- where its bearer is on that board (Match.bearerBoard).
-- (data/scenarios/kodama-of-the-center-tree-soulshifts-counting-itself.json)
asTriggered :: GameState.GameState -> PendingTrigger.PendingTrigger -> Maybe PendingTrigger.PendingTrigger
asTriggered live pending
  | interveningHolds live pending = Just (amountsFixed live pending)
  | otherwise = Nothing

-- `asTriggered`'s second half, for a trigger no CR 603.4 check refused.
amountsFixed :: GameState.GameState -> PendingTrigger.PendingTrigger -> PendingTrigger.PendingTrigger
amountsFixed live pending =
  let (after, oid, context) = triggerFrame live pending
      condition = TriggeredAbility.condition (PendingTrigger.ability pending)
      gs = Maybe.fromMaybe after $ do
        fired <- PendingTrigger.firedBy pending
        Monad.guard (looksBack condition)
        Match.bearerBoard live oid (LoggedEvent.group (NonEmpty.head fired)) True
      fix bindings (BindAmount.MkBindAmount quantity slot) =
        maybe bindings (\n -> Map.insert slot (Binding.toSignedAmount n) bindings) (Quantity.evaluate (Projection.viewWithLastKnownAnywhere gs) context gs oid quantity)
   in pending {PendingTrigger.bindings = Foldable.foldl' fix (PendingTrigger.bindings pending) (TriggeredAbility.fixed (PendingTrigger.ability pending))}

-- The board, subject and frame both CR 603.4's check and `asTriggered` read a
-- pending trigger against.
triggerFrame :: GameState.GameState -> PendingTrigger.PendingTrigger -> (GameState.GameState, ObjectId.ObjectId, Filter.Context)
triggerFrame live pending =
  let gs = boardWhenTriggered live pending
      -- An inherent ability has no source; an id naming no object stands in.
      oid = case PendingTrigger.source pending of
        TriggerSource.OfObject bearer -> bearer
        TriggerSource.Sourceless -> Bookkeeping.nextObjectId (GameState.bookkeeping gs)
      -- CR 113.7a: the source slot TriggerPlacement.placeBorne stamps, so a source that
      -- died is read off its last known information at both checks.
      bindings = case PendingTrigger.source pending of
        TriggerSource.OfObject bearer -> Binding.setTriggerSource bearer (PendingTrigger.bindings pending)
        TriggerSource.Sourceless -> PendingTrigger.bindings pending
   in ( gs,
        oid,
        -- The SOURCE's frame, for its CR 303.4b host and CR 607.2d choices.
        -- Stack's CR 608.2a re-check must build the same record.
        -- recallsDeparted is a regression fence here: no card's clause asks what
        -- a departed player controls or holds.
        (Slots.framedByRetargets gs bindings (Projection.framedByBindings gs bindings (Projection.sourceContextFor (TriggeredAbility.name (PendingTrigger.ability pending)) gs (Just (PendingTrigger.controller pending)) oid))) {Filter.boundAmounts = Condition.interveningAmounts bindings (TriggeredAbility.condition (PendingTrigger.ability pending)) oid gs, Filter.recallsDeparted = True}
      )

-- CR 603.4's "when the trigger event occurs": the board filed under the
-- event's group, or `live` where no event fired it.
boardWhenTriggered :: GameState.GameState -> PendingTrigger.PendingTrigger -> GameState.GameState
boardWhenTriggered live pending = case PendingTrigger.firedBy pending of
  Just fired -> Match.gameAfter (LoggedEvent.group (NonEmpty.head fired)) live
  Nothing -> live

-- CR 801.16: the players a triggered ability's placement names as in a loop
-- beside its controller -- the controllers of the continuous effects it needed
-- to trigger, among those applying to its source or to an object its event
-- bound (Projection.effectSourcesOn).
--
-- A source is needed when it belongs to some MINIMAL set of candidates that is
-- enough for the trigger to fire on its own (`firesWithout` the rest). Each of
-- two Life and Limbs is such a set, so both are needed although removing
-- either alone changes nothing. (Parun.RangeOfInfluenceSpec's six-seat CR
-- 801.16 loop)
--
-- An effect sourced by the trigger's source or by a bound object is named
-- without the question: removing it would remove an object of the event itself.
loopShapers :: PendingTrigger.PendingTrigger -> GameState.GameState -> [PlayerId.PlayerId]
loopShapers pending gs =
  let bearer = case PendingTrigger.source pending of
        TriggerSource.OfObject oid -> [oid]
        TriggerSource.Sourceless -> []
      subjects = bearer <> Foldable.concatMap Set.toList (Map.elems (Binding.slotObjects (PendingTrigger.bindings pending)))
      (direct, open) = List.partition (\x -> Foldable.elem x subjects) (Projection.effectSourcesOn subjects gs)
      named src = case Projection.controllerWithLastKnown src gs of
        Just pid | pid /= PendingTrigger.controller pending -> Just pid
        _ -> Nothing
   in ListUtils.nubOrd (Maybe.mapMaybe named (direct <> Set.toList (neededAmong (Set.fromList open) pending gs)))

-- The union of the minimal subsets of `open` enough for the trigger to fire
-- with the rest of `open` gone, walked smallest first so that a superset of one
-- already found is skipped. Past `neededLimit` candidates it names them all --
-- never short of the rule, at worst over it. That bound is a regression fence.
neededAmong :: Set.Set ObjectId.ObjectId -> PendingTrigger.PendingTrigger -> GameState.GameState -> Set.Set ObjectId.ObjectId
neededAmong open pending gs
  | firesWithout open pending gs = Set.empty
  | Set.size open > neededLimit = open
  | otherwise =
      let members = Set.toList open
          subsetsOf k xs = case (k :: Int, xs) of
            (0, _) -> [Set.empty]
            (_, []) -> []
            (_, x : rest) -> fmap (Set.insert x) (subsetsOf (k - 1) rest) <> subsetsOf k rest
          step found k =
            found
              <> filter
                (\set -> not (Foldable.any (\y -> Set.isSubsetOf y set) found) && firesWithout (Set.difference open set) pending gs)
                (subsetsOf k members)
       in Set.unions (Foldable.foldl' step [] [1 .. Foldable.length members])

-- `neededAmong`'s bound on the candidates it walks every subset of.
neededLimit :: Int
neededLimit = 8

-- Would this pending trigger still have fired with the continuous effects of
-- every source in `gone` removed? Its event is scanned again against that board,
-- snapshot re-read there (`resnapshot`), and must yield the same ability,
-- source and controller, its CR 603.4 "if" still holding (a regression fence).
-- Scanned under its own group, since a match on an amount of damage sums the
-- group's logged events (CR 603.2c). (Parun.RangeOfInfluenceSpec's lent Matoc,
-- Lavamancer)
--
-- Answers False -- the effects count -- wherever the question cannot be put: a
-- delayed, reflexive or state trigger, or a snapshot `resnapshot` cannot
-- re-read.
--
-- The re-scan reads the live board, not the event's CR 603.10 sample, which
-- cannot be re-projected without `gone`. The two differ only where a CR 704
-- action since the event changed a subject the match reads off the sample
-- (Event.Binding.postEventView): an enters trigger inside a CR 801.16 loop
-- whose entrant a state-based action re-shapes.
firesWithout :: Set.Set ObjectId.ObjectId -> PendingTrigger.PendingTrigger -> GameState.GameState -> Bool
firesWithout gone pending gs =
  case (PendingTrigger.firedBy pending, PendingTrigger.createdAt pending, PendingTrigger.source pending) of
    (Just (logged :| _), Nothing, TriggerSource.OfObject _) ->
      let without =
            gs
              { GameState.battlefield = Set.difference (GameState.battlefield gs) gone,
                GameState.command = Set.difference (GameState.command gs) gone,
                GameState.stored = (GameState.stored gs) {StoredEffects.continuousEffects = filter (\e -> Set.notMember (ContinuousEffect.source e) gone) (StoredEffects.continuousEffects (GameState.stored gs))},
                GameState.snapshots =
                  (GameState.snapshots gs)
                    { Snapshots.boardAfterEvent = Map.empty,
                      Snapshots.boardBeforeEvent = Map.empty,
                      Snapshots.battlefieldWhenTriggered = Map.empty
                    }
              }
          same p =
            PendingTrigger.source p == PendingTrigger.source pending
              && PendingTrigger.controller p == PendingTrigger.controller pending
              && PendingTrigger.ability p == PendingTrigger.ability pending
              && interveningHolds without p
       in case resnapshot gs without (LoggedEvent.event logged) of
            Nothing -> False
            Just event' -> Foldable.any same (eventTriggers [logged {LoggedEvent.event = event'}] without)
    _ -> False

-- CR 603.2: the abilities `event` would trigger were it to leave the game as
-- `gs`, each by its source, controller and text, CR 603.4's "if" holding. A
-- question: nothing is recorded.
triggersOn :: GameEvent.GameEvent -> GameState.GameState -> [(TriggerSource.TriggerSource, PlayerId.PlayerId, TriggeredAbility.TriggeredAbility Card.Card (GrantedAbility.GrantedAbility Card.Card))]
triggersOn event gs =
  let logged = LoggedEvent.MkLoggedEvent {LoggedEvent.group = Bookkeeping.nextEventGroup (GameState.bookkeeping gs), LoggedEvent.event = event, LoggedEvent.audience = Nothing}
      after = Game.overTurn (\registers -> registers {TurnRegisters.events = TurnRegisters.events registers |> logged}) gs
   in fmap (\pending -> (PendingTrigger.source pending, PendingTrigger.controller pending, PendingTrigger.ability pending)) (filter (interveningHolds after) (eventTriggers [logged] after))

-- An event as it would have been recorded on the board `without`: each
-- characteristics snapshot is re-read there, off the object it describes --
-- for a move, the incarnation that LEFT and, for its `arrived`, the one that
-- arrived. Kept where that object is gone or reads the same on both boards,
-- replaced where it still reads as the snapshot on `gs`. One changed since the
-- event that `without` reads differently cannot be re-read: Nothing.
-- (Parun.RangeOfInfluenceSpec's Thelonite Hermit board) WHICH snapshot the
-- re-read hands on is unobserved.
--
-- A TOTAL case: a new event carrying a snapshot must be read here, not kept.
resnapshot :: GameState.GameState -> GameState.GameState -> GameEvent.GameEvent -> Maybe GameEvent.GameEvent
resnapshot gs without event =
  let reread = rereadBy Projection.project
      -- By the view that took it: a reveal's or a look's snapshot is what it
      -- showed. A fence: Projection.project instead reddens nothing.
      rereadBy :: (Eq a) => (ObjectId.ObjectId -> GameState.GameState -> a) -> ObjectId.ObjectId -> a -> Maybe a
      rereadBy view oid pc =
        let before = view oid gs
            after = view oid without
         in if not (Map.member oid (GameState.objects gs)) || before == after
              then Just pc
              else if before == pc then Just after else Nothing
      -- CR 611.3a: re-read with its "as long as" clauses' answers, since
      -- `without` can flip a clause and leave the characteristics the same.
      sampled oid g =
        let pc = Projection.project oid g
         in (pc, Projection.lapsedGrantsOf (Projection.fullView g) pc oid g)
      resample oid pc lapsed = rereadBy sampled oid (pc, lapsed)
      resampleObject snapshot =
        fmap
          (\(pc, lapsed) -> snapshot {ObjectSnapshot.characteristics = pc, ObjectSnapshot.lapsedGrants = lapsed})
          (resample (ObjectSnapshot.object snapshot) (ObjectSnapshot.characteristics snapshot) (ObjectSnapshot.lapsedGrants snapshot))
      rereadBallot ballot = case Ballot.choice ballot of
        BallotChoice.ForObject snapshot -> fmap (\resampled -> ballot {Ballot.choice = BallotChoice.ForObject resampled}) (resampleObject snapshot)
        BallotChoice.ForWord _ -> Just ballot
        BallotChoice.ForPlayer _ -> Just ballot
   in case event of
        GameEvent.Moved m -> do
          pc <- reread (ZoneChange.departed (Moved.change m)) (Moved.characteristics m)
          arrived <- traverse resampleObject (Moved.arrived m)
          Just (GameEvent.Moved m {Moved.characteristics = pc, Moved.arrived = arrived})
        GameEvent.SpellCast c -> do
          (pc, lapsed) <- resample (SpellWasCast.spell c) (SpellWasCast.characteristics c) (SpellWasCast.lapsedGrants c)
          targets <- traverse resampleObject (SpellWasCast.targets c)
          Just (GameEvent.SpellCast c {SpellWasCast.characteristics = pc, SpellWasCast.lapsedGrants = lapsed, SpellWasCast.targets = targets})
        GameEvent.Revealed r -> fmap (\pc -> GameEvent.Revealed r {Revealed.characteristics = pc}) (rereadBy Projection.projectShown (Revealed.card r) (Revealed.characteristics r))
        GameEvent.Looked l -> fmap (\pc -> GameEvent.Looked l {Looked.characteristics = pc}) (rereadBy Projection.projectShown (Looked.card l) (Looked.characteristics l))
        GameEvent.Voted v -> fmap (\b -> GameEvent.Voted v {Voted.ballot = b}) (rereadBallot (Voted.ballot v))
        GameEvent.VoteFinished v -> fmap (\bs -> GameEvent.VoteFinished v {VoteFinished.ballots = bs}) (traverse rereadBallot (VoteFinished.ballots v))
        GameEvent.KeptDrawUnrevealed {} -> Just event
        GameEvent.ChoseSecretly {} -> Just event
        GameEvent.Announced {} -> Just event
        GameEvent.ChoiceRevealed {} -> Just event
        GameEvent.Transformed t -> fmap (\(pc, lapsed) -> GameEvent.Transformed t {Transformed.characteristics = pc, Transformed.lapsedGrants = lapsed}) (resample (Transformed.object t) (Transformed.characteristics t) (Transformed.lapsedGrants t))
        GameEvent.CardArrived {} -> Just event
        GameEvent.SpellCopied {} -> Just event
        GameEvent.AbilityPutOntoStack {} -> Just event
        GameEvent.DamageDealt {} -> Just event
        GameEvent.DamagePrevented {} -> Just event
        GameEvent.Regenerated {} -> Just event
        GameEvent.StepBegan {} -> Just event
        GameEvent.BecameMonarch {} -> Just event
        GameEvent.TookInitiative {} -> Just event
        GameEvent.MulliganDeclared {} -> Just event
        GameEvent.PickedToChooseStarter {} -> Just event
        GameEvent.StartingPlayerDetermined {} -> Just event
        GameEvent.Discarded {} -> Just event
        GameEvent.Milled {} -> Just event
        GameEvent.Drew {} -> Just event
        GameEvent.AttackerDeclared d -> fmap (\resampled -> GameEvent.AttackerDeclared d {AttackerDeclared.snapshot = resampled}) (resampleObject (AttackerDeclared.snapshot d))
        GameEvent.BecameAttacked {} -> Just event
        GameEvent.AttackersDeclared {} -> Just event
        GameEvent.BandDeclared {} -> Just event
        -- Kept, snapshots and all: no trigger's match reads them, only
        -- Count.blockPartnersThisTurn's look-back.
        GameEvent.BecameBlocking {} -> Just event
        GameEvent.AttackerBlocked {} -> Just event
        GameEvent.AttackerUnblocked {} -> Just event
        GameEvent.BlocksDeclared {} -> Just event
        GameEvent.SpellCountered {} -> Just event
        GameEvent.AbilityCountered {} -> Just event
        GameEvent.LifeLost {} -> Just event
        GameEvent.LifeGained {} -> Just event
        GameEvent.AbilityActivated {} -> Just event
        -- Kept, snapshot and all: no trigger's match reads it, only
        -- Count.snapshotView's look-back, and a later placement in the batch
        -- changes the object, so a re-read would answer Nothing.
        GameEvent.CountersPut {} -> Just event
        GameEvent.CountersRemoved {} -> Just event
        GameEvent.PlayerCountersPut {} -> Just event
        GameEvent.PlayerCountersRemoved {} -> Just event
        GameEvent.HalfUnlocked {} -> Just event
        GameEvent.TurnedFaceUp {} -> Just event
        GameEvent.PermanentActed a -> case PermanentActed.revealed a of
          Nothing -> Just event
          Just r -> fmap (\pc -> GameEvent.PermanentActed a {PermanentActed.revealed = Just r {Revealed.characteristics = pc}}) (rereadBy Projection.projectShown (Revealed.card r) (Revealed.characteristics r))
        GameEvent.BecameDesignated {} -> Just event
        GameEvent.Mentored {} -> Just event
        GameEvent.Exploited {} -> Just event
        GameEvent.BecameCrewed {} -> Just event
        GameEvent.Convoked {} -> Just event
        GameEvent.TappedForKeyword {} -> Just event
        GameEvent.Enlisted {} -> Just event
        GameEvent.PermanentSacrificed {} -> Just event
        GameEvent.AbilityTriggered {} -> Just event
        GameEvent.ControlChanged {} -> Just event
        GameEvent.VentureMarkerEntered {} -> Just event
        GameEvent.BecameTarget {} -> Just event
        GameEvent.BecameAttached {} -> Just event
        GameEvent.BecameUnattached {} -> Just event
        GameEvent.LeftTheGame {} -> Just event
        GameEvent.ArrivedUnseen {} -> Just event
        GameEvent.PlayerActed {} -> Just event
        GameEvent.CountedAct {} -> Just event
        GameEvent.LandPlayed {} -> Just event
        GameEvent.LostTheGame {} -> Just event
        GameEvent.ManifestedDread {} -> Just event
        GameEvent.Instructed {} -> Just event
        GameEvent.CommittedCrime {} -> Just event
        GameEvent.Expended {} -> Just event
        GameEvent.CostAnswered {} -> Just event
        GameEvent.DieResultSettled {} -> Just event
        GameEvent.RolledToVisit {} -> Just event
        GameEvent.PlanarDieRolled {} -> Just event
        GameEvent.TurnedUpOffDeck {} -> Just event
        GameEvent.ChaosEnsued {} -> Just event
        GameEvent.DaytimeChanged {} -> Just event
        GameEvent.GameBegan -> Just event
        GameEvent.ClassLevelSet {} -> Just event
        GameEvent.TrackerChanged {} -> Just event
        GameEvent.Plotted {} -> Just event
        GameEvent.BecameTapped {} -> Just event
        GameEvent.BecameUntapped {} -> Just event
        -- Kept, snapshot and all: no trigger's match reads it, only
        -- Count.tappedForManaThisTurn's look-back and EventShape.TappedToPay's.
        GameEvent.TappedForMana {} -> Just event
        GameEvent.TappedToPay {} -> Just event
        GameEvent.ManaAdded {} -> Just event
        GameEvent.ManaAbilityResolved {} -> Just event
        GameEvent.CoinFlipped {} -> Just event
        GameEvent.StickerPut {} -> Just event
        GameEvent.ActivatedAbilityResolved {} -> Just event
        GameEvent.TriggeredAbilityResolved {} -> Just event
        GameEvent.TriggeredAbilityFinished _ -> Just event
        GameEvent.Resolving _ -> Just event
