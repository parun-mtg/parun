{-# LANGUAGE Safe #-}

-- What a trigger condition binds off the event it matched (CR 603.2,
-- CR 603.10): the slot map a matched trigger carries onto the stack. Sits below
-- Parun.Engine.Event.Match and Parun.Engine.Event.Trigger.
module Parun.Engine.Event.Binding where

import qualified Control.Monad as Monad
import qualified Data.Either as Either
import qualified Data.Foldable as Foldable
import Data.List.NonEmpty (NonEmpty ((:|)))
import qualified Data.List.NonEmpty as NonEmpty
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import Data.Sequence (Seq ((:<|)))
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Numeric.Natural
import qualified Parun.Engine.Binding as Binding
import qualified Parun.Engine.Count as Count
import qualified Parun.Engine.Filter as Filter
import qualified Parun.Engine.Game as Game
import qualified Parun.Engine.Plane as Plane
import qualified Parun.Engine.Projection as Projection
import qualified Parun.Engine.Projection.View as ProjectionView
import qualified Parun.Extra.Natural as Natural
import qualified Parun.Types.AbilityPutOntoStack as AbilityPutOntoStack
import qualified Parun.Types.AbilityTriggered as AbilityTriggered
import qualified Parun.Types.AbilityWasActivated as AbilityWasActivated
import qualified Parun.Types.AbilityWatch as AbilityWatch
import qualified Parun.Types.ActingPermanent as ActingPermanent
import qualified Parun.Types.AttachDirection as AttachDirection
import qualified Parun.Types.AttachmentEnd as AttachmentEnd
import qualified Parun.Types.AttachmentTrigger as AttachmentTrigger
import qualified Parun.Types.AttackCount as AttackCount
import qualified Parun.Types.AttackTarget as AttackTarget
import qualified Parun.Types.AttackTargetKind as AttackTargetKind
import qualified Parun.Types.AttackTrigger as AttackTrigger
import qualified Parun.Types.AttackedSubject as AttackedSubject
import qualified Parun.Types.AttackedTrigger as AttackedTrigger
import qualified Parun.Types.AttackerBlocked as AttackerBlocked
import qualified Parun.Types.AttackerDeclared as AttackerDeclared
import qualified Parun.Types.AttackerTarget as AttackerTarget
import qualified Parun.Types.AttackerTrigger as AttackerTrigger
import qualified Parun.Types.AttackerUnblocked as AttackerUnblocked
import qualified Parun.Types.Ballot as Ballot
import qualified Parun.Types.Batching as Batching
import qualified Parun.Types.BattlefieldCandidate as BattlefieldCandidate
import qualified Parun.Types.BecameAttached as BecameAttached
import qualified Parun.Types.BecameAttacked as BecameAttacked
import qualified Parun.Types.BecameBlocking as BecameBlocking
import qualified Parun.Types.BecameTapped as BecameTapped
import qualified Parun.Types.BecameTarget as BecameTarget
import qualified Parun.Types.BecameUnattached as BecameUnattached
import qualified Parun.Types.BecameUntapped as BecameUntapped
import qualified Parun.Types.BecomesTapState as BecomesTapState
import qualified Parun.Types.BecomesTargetedTrigger as BecomesTargetedTrigger
import qualified Parun.Types.Binding as Binding.Type
import qualified Parun.Types.BlockCount as BlockCount
import qualified Parun.Types.BlockProducer as BlockProducer
import qualified Parun.Types.BlockRole as BlockRole
import qualified Parun.Types.BlockTrigger as BlockTrigger
import qualified Parun.Types.BlocksDeclared as BlocksDeclared
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.Cause as Cause
import qualified Parun.Types.CausedBy as CausedBy
import qualified Parun.Types.ChapterMoment as ChapterMoment
import qualified Parun.Types.CommittedCrime as CommittedCrime
import qualified Parun.Types.Copies as Copies
import qualified Parun.Types.CostAnswer as CostAnswer
import qualified Parun.Types.CostAnswered as CostAnswered
import qualified Parun.Types.CostAnsweredTrigger as CostAnsweredTrigger
import qualified Parun.Types.CountedAct as CountedAct
import qualified Parun.Types.CounterChange as CounterChange
import qualified Parun.Types.CounterGrouping as CounterGrouping
import qualified Parun.Types.CounterHolder as CounterHolder
import qualified Parun.Types.CounterKind as CounterKind
import qualified Parun.Types.CounterMotion as CounterMotion
import qualified Parun.Types.CounterTrigger as CounterTrigger
import qualified Parun.Types.Countering as Countering
import qualified Parun.Types.CountersPlaced as CountersPlaced
import qualified Parun.Types.CrewRole as CrewRole
import qualified Parun.Types.CrewerTrigger as CrewerTrigger
import qualified Parun.Types.Crewing as Crewing
import qualified Parun.Types.Crowned as Crowned
import qualified Parun.Types.DamageEvent as DamageEvent
import qualified Parun.Types.DamageKind as DamageKind
import qualified Parun.Types.DamagePrevented as DamagePrevented
import qualified Parun.Types.DamageRecipient as DamageRecipient
import qualified Parun.Types.DamageTrigger as DamageTrigger
import qualified Parun.Types.DeclarationTrigger as DeclarationTrigger
import qualified Parun.Types.DiscardSubject as DiscardSubject
import qualified Parun.Types.DiscardTrigger as DiscardTrigger
import qualified Parun.Types.Discarded as Discarded
import qualified Parun.Types.Drew as Drew
import qualified Parun.Types.Enlisted as Enlisted
import qualified Parun.Types.EntersTrigger as EntersTrigger
import qualified Parun.Types.Exploited as Exploited
import qualified Parun.Types.Filter as Filter.Type
import qualified Parun.Types.GameEvent as GameEvent
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.Holder as Holder
import qualified Parun.Types.KeptDrawUnrevealed as KeptDrawUnrevealed
import qualified Parun.Types.Keyword as Keyword.Type
import qualified Parun.Types.LandPlayed as LandPlayed
import qualified Parun.Types.LastKnown as LastKnown
import qualified Parun.Types.LeavesTrigger as LeavesTrigger
import qualified Parun.Types.LeavesZoneTrigger as LeavesZoneTrigger
import qualified Parun.Types.LeavingPermanent as LeavingPermanent
import qualified Parun.Types.LeftTheGame as LeftTheGame
import qualified Parun.Types.LifeChange as LifeChange
import qualified Parun.Types.LifeTrigger as LifeTrigger
import qualified Parun.Types.ManaAbilityResolved as ManaAbilityResolved
import qualified Parun.Types.ManifestedDread as ManifestedDread
import qualified Parun.Types.Mentored as Mentored
import qualified Parun.Types.MillTrigger as MillTrigger
import qualified Parun.Types.Milled as Milled
import qualified Parun.Types.Moved as Moved
import qualified Parun.Types.Object as Object
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.ObjectSnapshot as ObjectSnapshot
import qualified Parun.Types.OwnedZone as OwnedZone
import qualified Parun.Types.PairwiseFrame as PairwiseFrame
import qualified Parun.Types.PermanentActed as PermanentActed
import qualified Parun.Types.PermanentActsTrigger as PermanentActsTrigger
import qualified Parun.Types.PermanentIsDealtDamage as PermanentIsDealtDamage
import qualified Parun.Types.PermanentWasSacrificed as PermanentWasSacrificed
import qualified Parun.Types.PermanentsDealDamageToPlayer as PermanentsDealDamageToPlayer
import qualified Parun.Types.PlayerActed as PlayerActed
import qualified Parun.Types.PlayerAction as PlayerAction
import qualified Parun.Types.PlayerActsTrigger as PlayerActsTrigger
import qualified Parun.Types.PlayerCountersPlaced as PlayerCountersPlaced
import qualified Parun.Types.PlayerCountersRemoved as PlayerCountersRemoved
import qualified Parun.Types.PlayerDrawsNthCard as PlayerDrawsNthCard
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.PlayerIsDealtDamage as PlayerIsDealtDamage
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.ProjectedCharacteristics as PC
import qualified Parun.Types.PutIntoZoneTrigger as PutIntoZoneTrigger
import qualified Parun.Types.Recipient as Recipient
import qualified Parun.Types.Revealed as Revealed
import qualified Parun.Types.RollKind as RollKind
import qualified Parun.Types.RollReading as RollReading
import qualified Parun.Types.RollTrigger as RollTrigger
import qualified Parun.Types.SacrificeTrigger as SacrificeTrigger
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.Source as Source
import qualified Parun.Types.SpellCast as SpellCast
import qualified Parun.Types.SpellWasCast as SpellWasCast
import qualified Parun.Types.SpellWasCopied as SpellWasCopied
import qualified Parun.Types.StateTrigger as StateTrigger
import qualified Parun.Types.StepBegan as StepBegan
import qualified Parun.Types.StickerPut as StickerPut
import qualified Parun.Types.TapState as TapState
import qualified Parun.Types.TappedForKeyword as TappedForKeyword
import qualified Parun.Types.TappedForMana as TappedForMana
import qualified Parun.Types.TappedForManaTrigger as TappedForManaTrigger
import qualified Parun.Types.TappedPermanent as TappedPermanent
import qualified Parun.Types.TappedToPay as TappedToPay
import qualified Parun.Types.TargetedSubject as TargetedSubject
import qualified Parun.Types.TrackerChange as TrackerChange
import qualified Parun.Types.TrackerPlace as TrackerPlace
import qualified Parun.Types.TrackerTrigger as TrackerTrigger
import qualified Parun.Types.TransformTrigger as TransformTrigger
import qualified Parun.Types.Transformed as Transformed
import qualified Parun.Types.TriggerCondition as TriggerCondition
import qualified Parun.Types.TriggerSource as TriggerSource
import qualified Parun.Types.TriggeredAbility as TriggeredAbility
import qualified Parun.Types.TriggeredAbilitySource as TriggeredAbilitySource
import qualified Parun.Types.TurnRegisters as TurnRegisters
import qualified Parun.Types.TurnedFaceUp as TurnedFaceUp
import qualified Parun.Types.TurnedFaceUpTrigger as TurnedFaceUpTrigger
import qualified Parun.Types.TurnedUpOffDeck as TurnedUpOffDeck
import qualified Parun.Types.UnblockedTrigger as UnblockedTrigger
import qualified Parun.Types.VisitRoll as VisitRoll
import qualified Parun.Types.VoteFinished as VoteFinished
import qualified Parun.Types.WatchedAbility as WatchedAbility
import qualified Parun.Types.WhichCounters as WhichCounters
import qualified Parun.Types.Zone as Zone
import qualified Parun.Types.ZoneChange as ZoneChange

-- CR 603.2: the bindings the EVENT contributes to a trigger it fired. Called
-- only for a pair `matchesTrigger` accepted, so an arm may assume its
-- condition's shape matched. eventBindingSlots promises a slot per CONDITION,
-- so an arm binding one unconditionally may not depend on which event or
-- relation matched.
--
-- Separate from `matchesTrigger` because a DELAYED ability matches several
-- events at once and carries the environment captured when it was armed
-- (CR 603.7c). A sourceless inherent ability passes an id naming no object as
-- its bearer.
--
-- After the game: the Aura's new graveyard object (CR 400.7f); the CR 117.5
-- batch's battlefield-to-public-zone arrivals, keyed by the departed id, since
-- a sacrifice is recorded BEFORE the move (CR 400.7e); the bearer; and CR 109.5
-- / 603.3a's "you". `delayedPending` scans no batch, so it passes Nothing and
-- the empty map.
eventBindings :: GameState.GameState -> Maybe ObjectId.ObjectId -> Map.Map ObjectId.ObjectId (Seq.Seq ObjectId.ObjectId) -> ObjectId.ObjectId -> PlayerId.PlayerId -> TriggerCondition.TriggerCondition -> GameEvent.GameEvent -> Map.Map SlotName.SlotName Binding.Type.Binding
eventBindings gs = eventBindingsOver Map.empty gs gs

-- CR 107.3e / 601.2b: the X a spell on the stack was cast with, off its own
-- bindings while it is still there; 0 where it announced none.
castX :: GameState.GameState -> ObjectId.ObjectId -> Numeric.Natural.Natural
castX gs spell = Maybe.fromMaybe 0 (Game.lookupObject spell gs >>= Binding.amountOf Binding.variableX . Object.bindings)

-- CR 122: the object or player a counter event names and how many counters
-- moved. Each record exists only where its count changed, so the saturating
-- difference is never 0.
countersMovedOn :: GameEvent.GameEvent -> Maybe (Either PlayerId.PlayerId ObjectId.ObjectId, Numeric.Natural.Natural)
countersMovedOn event = case event of
  GameEvent.CountersPut placed -> Just (Right (CountersPlaced.object placed), Natural.minusSaturating (CountersPlaced.after placed) (CountersPlaced.before placed))
  GameEvent.PlayerCountersPut placed -> Just (Left (PlayerCountersPlaced.player placed), Natural.minusSaturating (PlayerCountersPlaced.after placed) (PlayerCountersPlaced.before placed))
  GameEvent.PlayerCountersRemoved removed -> Just (Left (PlayerCountersRemoved.player removed), PlayerCountersRemoved.amount removed)
  GameEvent.CountersRemoved change -> Just (Right (CounterChange.object change), Natural.minusSaturating (CounterChange.before change) (CounterChange.after change))
  _ -> Nothing

-- CR 122.1: the kind of counter an event moved on or off an OBJECT. A player's
-- counters are another type and bind none.
objectCounterKind :: GameEvent.GameEvent -> Maybe (CounterKind.CounterKind Keyword.Type.Keyword)
objectCounterKind event = case event of
  GameEvent.CountersPut placed -> Just (CountersPlaced.kind placed)
  GameEvent.CountersRemoved change -> Just (CounterChange.kind change)
  _ -> Nothing

-- CR 122.1: whether a counter trigger can match counters put on a player: its
-- holder admits players, and it watches placements of any kind or of a
-- player's kind (no WhichCounters.OfKind names a player's kind).
watchesPlayers :: CounterTrigger.CounterTrigger -> Bool
watchesPlayers counterTrigger = case (CounterTrigger.holder counterTrigger, CounterTrigger.motion counterTrigger, CounterTrigger.kind counterTrigger) of
  (CounterHolder.Permanent _ (Just _), CounterMotion.Put _, Right WhichCounters.OfAnyKind) -> True
  (CounterHolder.Permanent _ (Just _), CounterMotion.Put _, Left _) -> True
  _ -> False

-- CR 122.1: whether a counter trigger matches counters put on players alone,
-- naming a player's kind (CR 107.14's energy).
watchesOnlyPlayers :: CounterTrigger.CounterTrigger -> Bool
watchesOnlyPlayers counterTrigger = watchesPlayers counterTrigger && Either.isLeft (CounterTrigger.kind counterTrigger)

-- CR 122.6a: the player who put an event's counters on an object.
counterPutter :: GameEvent.GameEvent -> Maybe PlayerId.PlayerId
counterPutter event = case event of
  GameEvent.CountersPut placed -> Just (CountersPlaced.putter placed)
  _ -> Nothing

-- CR 120.3h: which players this relation admits took an event's counters off an
-- object, themselves or by damage from a source each controlled.
counterTakers :: GameState.GameState -> PlayerId.PlayerId -> PlayerRelation.PlayerRelation -> GameEvent.GameEvent -> Set.Set PlayerId.PlayerId
counterTakers gs you relation event = case event of
  GameEvent.CountersRemoved change -> Set.filter (PlayerRelation.holds (Game.teams gs) relation you) (maybe id Set.insert (CounterChange.remover change) (CounterChange.damagers change))
  _ -> Set.empty

-- CR 122.6a / 603.2c: whether a counter trigger names one permanent that its
-- Filter requires the putter to control. Several players may put one
-- permanent's counters at once, but it has one controller, so only then is the
-- putter one player. Only a conjunct proves it.
heldByPutter :: CounterTrigger.CounterTrigger -> Bool
heldByPutter counterTrigger =
  let requiresPutter f = case f of
        Filter.Type.HeldByBound Holder.Controller slot -> slot == Binding.putter
        Filter.Type.And fs -> Foldable.any requiresPutter fs
        _ -> False
   in case (CounterTrigger.motion counterTrigger, CounterTrigger.holder counterTrigger) of
        (CounterMotion.Put _, CounterHolder.Permanent f Nothing) -> CounterTrigger.grouping counterTrigger /= CounterGrouping.EachBatch && requiresPutter f
        _ -> False

-- `eventBindings` given the event's CR 603.10 sample (Event.Trigger.battlefieldAt),
-- the board matchesTriggerGiven read the same event against, and the game it
-- left (Event.Match.gameAfter); an empty sample answers every id off the live
-- board (`postEventView`).
eventBindingsOver :: Map.Map ObjectId.ObjectId (BattlefieldCandidate.BattlefieldCandidate PC.ProjectedCharacteristics) -> GameState.GameState -> GameState.GameState -> Maybe ObjectId.ObjectId -> Map.Map ObjectId.ObjectId (Seq.Seq ObjectId.ObjectId) -> ObjectId.ObjectId -> PlayerId.PlayerId -> TriggerCondition.TriggerCondition -> GameEvent.GameEvent -> Map.Map SlotName.SlotName Binding.Type.Binding
eventBindingsOver board atEvent gs bearerBecame becameInPublicZone bearer you cond event = case (cond, event) of
  -- CR 603.2b's "that player": the active player as the step began, for EVERY
  -- TurnScope. Under shared team turns an ability reading the slot is re-bound
  -- once per player whose step it is (CR 805.4d,
  -- Parun.Engine.Event.Trigger.stepTriggerPlayers).
  (TriggerCondition.StepBegins {}, GameEvent.StepBegan ev) ->
    Binding.setTriggerPlayer (StepBegan.player ev) Map.empty
  -- CR 603.2 / 120.1. The amount is the event's, never the damager's power,
  -- which a trampler splits (CR 702.19b)
  -- (data/scenarios/counter-keyword-trigger's "that many is the damage dealt").
  -- batchBindings sums it, and `batchPartition` splits by the damager.
  --
  -- A recipient's slot only where the trigger admits that kind, so a batch
  -- naming no recipient binds neither. A bystander also binds the damager's
  -- CONTROLLER as it dealt the damage.
  (TriggerCondition.DealsDamage watched, GameEvent.DamageDealt ev) ->
    let target = DamageEvent.target ev
        (players, permanents) = namesRecipients watched
        player = if players then Recipient.playerOf target else Nothing
        permanent = if permanents then Recipient.objectOf target else Nothing
        controller = case DamageTrigger.actor watched of
          ActingPermanent.Self -> Nothing
          ActingPermanent.Matching _ -> Filter.controller =<< postEventView board atEvent gs (DamageEvent.source ev)
     in maybe id Binding.setTriggerPlayer player
          . maybe id Binding.setBecame permanent
          . maybe id Binding.setDamagersController controller
          . Binding.setCombatDamager (DamageEvent.source ev)
          $ Binding.setEventAmount (DamageEvent.amount ev) Map.empty
  -- CR 603.2's "that many": the event's own before/after change, so the loyalty
  -- that came off and not the damage that caused it (CR 306.8), and after any
  -- replacement (CR 614.6). batchBindings sums the amount and the number per
  -- kind.
  --
  -- The object only where it is one permanent the bearer does not name already:
  -- none for a batch (CR 603.2c) or a Self holder. A player holder goes under
  -- `triggerPlayer` instead, the key batchPartition splits players by. The
  -- putter (CR 122.6a) only where heldByPutter makes it one player.
  --
  -- A DEAD ID IS POSSIBLE and is the payload's problem: matchesTrigger admits
  -- the CR 704.5f victim a -1/-1 counter made through postEventView.
  (TriggerCondition.CountersChange counterTrigger, _)
    | Just (holder, amount) <- countersMovedOn event ->
        let withObject = case (CounterTrigger.holder counterTrigger, CounterTrigger.grouping counterTrigger, holder) of
              (CounterHolder.Permanent {}, CounterGrouping.EachCounter, Right oid) -> Binding.setBecame oid
              (CounterHolder.Permanent {}, CounterGrouping.EachPermanent, Right oid) -> Binding.setBecame oid
              (CounterHolder.Permanent {}, CounterGrouping.EachCounter, Left pid) -> Binding.setTriggerPlayer pid
              (CounterHolder.Permanent {}, CounterGrouping.EachPermanent, Left pid) -> Binding.setTriggerPlayer pid
              _ -> id
            withAmount = case CounterTrigger.grouping counterTrigger of
              CounterGrouping.EachCounter -> id
              _ -> Binding.setEventAmount amount
            -- EachCounter's occurrence is one counter (eventOccurrences).
            number = case CounterTrigger.grouping counterTrigger of
              CounterGrouping.EachCounter -> 1
              _ -> amount
            withKinds = maybe id (\kind -> Binding.setThoseKinds (Map.singleton kind number)) (objectCounterKind event)
            withPutter = if heldByPutter counterTrigger then maybe id Binding.setPutter (counterPutter event) else id
            withTakers = case CounterTrigger.motion counterTrigger of
              CounterMotion.TakenOff relation -> Binding.setCounterTakers (counterTakers gs you relation event)
              _ -> id
         in withTakers (withPutter (withKinds (withObject (withAmount Map.empty))))
  -- CR 603.2c's batch reading: the damagers' CONTROLLER, off the same
  -- `postEventView` the matcher read the Filter through, and the DAMAGED PLAYER
  -- under `triggerPlayer`; `batchPartition` splits by both. No controller where
  -- the filter names none. For "to one or more players" the player joins
  -- Binding.damagedPlayers instead, which batchBindings unites and
  -- `batchPartition` never splits by.
  --
  -- A damaged battle goes under `became`, which `batchPartition` splits by
  -- (Zurgo and Ojutai's ruling, 2023-04-14). batchBindings appends the damagers
  -- into one group and sums the amount (CR 120.1).
  --
  -- Regression fence: no scenario changes a damager's controller between the
  -- damage and the scan.
  (TriggerCondition.PermanentsDealDamageToPlayer p, GameEvent.DamageDealt ev) ->
    let damager = DamageEvent.source ev
        whole = PermanentsDealDamageToPlayer.oneOrMorePlayers p
        hit = Recipient.playerOf (DamageEvent.target ev)
        seat = if whole then Binding.setDamagedPlayers . Set.singleton else Binding.setTriggerPlayer
        battle = if whole then Nothing else Recipient.objectOf (DamageEvent.target ev)
        controller = if PermanentsDealDamageToPlayer.anyController p then Nothing else Filter.controller =<< postEventView board atEvent gs damager
     in maybe id seat hit
          . maybe id Binding.setBecame battle
          . maybe id Binding.setDamagersController controller
          . Binding.setEventAmount (DamageEvent.amount ev)
          $ Binding.setCombatDamagers (Seq.singleton damager) Map.empty
  -- CR 726.2: the damaging creature, under the trigger-source slot
  -- Effect.BecomeMonarch's ControllerOfSource reads. The ability has no source
  -- and no card bears this condition, so TriggerPlacement.placeBorne's restamp of that
  -- slot never meets it.
  (TriggerCondition.CreatureDealtCombatDamageToMonarch _, GameEvent.DamageDealt ev) -> Binding.setTriggerSource (DamageEvent.source ev) Map.empty
  -- CR 727.2: the damager under the slot Effect.TakeTheInitiative's
  -- ControllerOfSource reads, and its controller, which `batchPartition` splits
  -- by. batchBindings keeps the FIRST member's trigger source, so the first
  -- damaging creature stands for the occurrence.
  (TriggerCondition.CreaturesDealtCombatDamageToInitiative, GameEvent.DamageDealt ev) ->
    let damager = DamageEvent.source ev
     in maybe id Binding.setDamagersController (Filter.controller =<< postEventView board atEvent gs damager) (Binding.setTriggerSource damager Map.empty)
  -- CR 400.7e off the CARD, not the move: ZoneChange.object alone, so a melded
  -- permanent's two triggers exile a card each instead of both exiling both.
  (TriggerCondition.PutIntoZone t, GameEvent.Moved m)
    | bindsArrival t -> arrivalBindings t (ZoneChange.object (Moved.change m))
  (TriggerCondition.PutIntoZone t, GameEvent.CardArrived zc)
    | bindsArrival t -> arrivalBindings t (ZoneChange.object zc)
  -- CR 603.6a: entersSlots' slots, off the entry matched.
  (TriggerCondition.Enters t, GameEvent.Moved moved) -> entersBindings board atEvent gs t moved
  -- CR 708.7 / 603.2. A Matching subject binds the permanent turned up, under
  -- the zone-change arms' slot though this is no zone change (CR 708.8): a
  -- fresh name would empty CR 603.1b's AnyOf intersection with Matching Enters.
  -- "That player" is who turned it.
  --
  -- A Self subject is the bearer. It binds the chosen X (CR 702.37f / 702.168e)
  -- where a spell's announced X is bound, so TriggerPlacement.placeBorne's
  -- target count and the effects read it alike; off the event, since
  -- state-based actions may already have taken the permanent. A watcher gets no
  -- X: those rules give it to the permanent's own abilities.
  (TriggerCondition.TurnedFaceUp trigger, GameEvent.TurnedFaceUp t) -> case TurnedFaceUpTrigger.permanent trigger of
    ActingPermanent.Self -> maybe Map.empty (\x -> Binding.fromChoices Map.empty (Just x) Seq.empty) (TurnedFaceUp.announcedX t)
    ActingPermanent.Matching _ -> Binding.setTriggerPlayer (TurnedFaceUp.player t) (Binding.setBecame (TurnedFaceUp.object t) Map.empty)
  -- CR 701.27f: the permanent that transformed. A Self subject IS the bearer.
  (TriggerCondition.Transforms (TransformTrigger.MkTransformTrigger (ActingPermanent.Matching _) _), GameEvent.Transformed t) ->
    Binding.setBecame (Transformed.object t) Map.empty
  -- The actor, for a Matching subject and per occurrence only: a OneOrMore
  -- batch's one slot would name one of several. A Self actor is the bearer.
  -- Under either, the mana the act spent.
  (TriggerCondition.PermanentActs (PermanentActsTrigger.MkPermanentActsTrigger watched Batching.EachOccurrence), GameEvent.PermanentActed acted) ->
    let actor = case PermanentActed.permanent watched of
          ActingPermanent.Matching _ -> Binding.setBecame (PermanentActed.permanent acted)
          ActingPermanent.Self -> id
     in actor (maybe Map.empty (\spent -> Binding.setPaidMana spent Map.empty) (PermanentActed.spent acted))
  -- CR 701.32b: the scheme set in motion.
  (TriggerCondition.TurnedUpOffDeck (ActingPermanent.Matching _), GameEvent.TurnedUpOffDeck e) ->
    Binding.setBecame (TurnedUpOffDeck.card e) Map.empty
  -- CR 123.3: the object the sticker went on, if it is in the game.
  (TriggerCondition.PlacesSticker _, GameEvent.StickerPut put) ->
    maybe id Binding.setBecame (StickerPut.object put) Map.empty
  -- CR 701.9a's discarder, and CR 400.7e's new incarnation of the card. A batch
  -- (CR 603.2c) stamps 1 per event, which batchBindings sums, and its card as a
  -- one-member `became` GROUP, which batchBindings joins.
  --
  -- A Self discard stamps neither: its card is the bearer, and its discarder
  -- the controller (CR 113.8, CR 108.4a). It stamps CR 107.3e's X where the
  -- discard paid an X ability's cost (data/scenarios/webstrike-elite-*).
  (TriggerCondition.Discards trigger, GameEvent.Discarded (Discarded.MkDiscarded discarder card _ _ _ announcedX)) -> case (DiscardTrigger.subject trigger, DiscardTrigger.batching trigger) of
    (DiscardSubject.Discarder _, Batching.OneOrMore) -> Binding.setBecameGroup (Seq.singleton card) (Binding.setEventAmount 1 (Binding.setTriggerPlayer discarder Map.empty))
    (DiscardSubject.Self, Batching.OneOrMore) -> Binding.setEventAmount 1 Map.empty
    (DiscardSubject.Discarder _, Batching.EachOccurrence) -> Binding.setBecame card (Binding.setTriggerPlayer discarder Map.empty)
    (DiscardSubject.Self, Batching.EachOccurrence) -> maybe Map.empty (\x -> Binding.fromChoices Map.empty (Just x) Seq.empty) announcedX
  -- millSlots' slots: the miller where the trigger names one, and for a batch
  -- how many milled cards it admits, summed across millers by batchBindings.
  (TriggerCondition.Mills t, GameEvent.Milled milled) ->
    let miller = if Maybe.isJust (MillTrigger.player t) then Binding.setTriggerPlayer (Milled.player milled) else id
     in miller $ case MillTrigger.batching t of
          Batching.EachOccurrence -> Map.empty
          Batching.OneOrMore -> Binding.setEventAmount (Natural.length (admittedMilled gs bearer you t milled)) Map.empty
  -- CR 121.1's drawing player, and the card where the condition describes it,
  -- under Binding.handArrival because a hand is hidden (CR 400.2).
  (TriggerCondition.PlayerDrawsNthCard t, GameEvent.Drew (Drew.MkDrew drawer _ _ card)) ->
    Binding.setTriggerPlayer drawer (if Maybe.isJust (PlayerDrawsNthCard.card t) then Binding.setHandArrival card Map.empty else Map.empty)
  -- CR 607.2h: the card the linked static revealed, and the drawing player.
  (TriggerCondition.RevealedThisWay _, GameEvent.Revealed revealed) ->
    Binding.setTriggerPlayer (Revealed.player revealed) (Map.singleton Binding.revealedThisWay (Binding.toObject (Revealed.card revealed)))
  -- The drawer alone when no reveal showed the card (CR 121.8).
  (TriggerCondition.RevealedThisWay _, GameEvent.KeptDrawUnrevealed unrevealed) ->
    Binding.setTriggerPlayer (KeptDrawUnrevealed.player unrevealed) Map.empty
  -- CR 701.62a: the graveyard incarnations the event carries. A CR 701.40f
  -- refusal sends both looked-at cards, bound as a group.
  (TriggerCondition.PlayerManifestsDread _, GameEvent.ManifestedDread ev) -> case ManifestedDread.cards ev of
    Seq.Empty -> Map.empty
    only :<| Seq.Empty -> Binding.setBecame only Map.empty
    every -> Binding.setBecameGroup every Map.empty
  -- CR 508.3: attackSlots' slots, off the event each arity matches.
  (TriggerCondition.Attacks t, _) -> attackBindings board atEvent gs bearer you t event
  -- CR 603.6c: leavesSlots' slots, off the departure matched.
  (TriggerCondition.Leaves t, _) -> leavesBindings gs bearerBecame t event
  -- CR 615.13's "that many": the PLAYER share of the record, since one
  -- application can cover a player and their permanents at once. Re-asked
  -- against the relation as matchesTrigger asks it (CR 109.5), since one record
  -- may hold entries for players this relation does not admit.
  (TriggerCondition.DamageToPlayerPrevented relation, GameEvent.DamagePrevented prevented) ->
    Binding.setEventAmount
      ( Foldable.sum
          ( Map.filterWithKey
              (\recipient _ -> maybe False (PlayerRelation.holds (Game.teams gs) relation you) (Recipient.playerOf recipient))
              (Map.unionsWith (+) (DamagePrevented.amounts prevented))
          )
      )
      Map.empty
  -- CR 615.13's "that much": every recipient's share, this condition being
  -- scoped to the applying instance. Only from the SOURCES its Filter admits
  -- (CR 120.1), which are bound too; re-asked exactly as the match arm asks it.
  (TriggerCondition.SelfPreventsDamage f, GameEvent.DamagePrevented prevented) ->
    let admitted = admittedPreventedSources (Projection.sourceContext gs (Just you) bearer) gs f prevented
     in Binding.setPreventedDamageSources (Map.keysSet admitted) (Binding.setEventAmount (Foldable.sum (fmap Foldable.sum admitted)) Map.empty)
  -- CR 603.2: the amount the change recorded, never a life total, and the
  -- player whose life changed. Bound whichever relation matched, since
  -- eventBindingSlots promises per condition. A batch binds neither.
  (TriggerCondition.LifeChanges lifeTrigger, _)
    | LifeTrigger.batching lifeTrigger == Batching.EachOccurrence,
      Just (pid, amount) <- Game.lifeChangeOf (LifeTrigger.direction lifeTrigger) event ->
        Binding.setTriggerPlayer pid (Binding.setEventAmount amount Map.empty)
  (TriggerCondition.CostAnswered _, GameEvent.CostAnswered answered)
    | CostAnswer.Paid amount <- CostAnswered.answer answered -> Binding.setEventAmount amount Map.empty
  -- CR 601.2i's spell, as the STACK object, and its caster (CR 112.2). The
  -- caster, targets and X are stamped now because the spell can be gone by
  -- resolution (CR 608.2h). Also the other player who helped pay and the
  -- permanents sacrificed to, where any.
  --
  -- A Self subject binds nothing: it takes the fallthrough.
  (TriggerCondition.SpellCast (SpellCast.MkSpellCast (ActingPermanent.Matching _) _ _ _ _ _ _ _ _ _), GameEvent.SpellCast (SpellWasCast.MkSpellWasCast caster spell _ _ _ _ _ _ _ _ _ _ _ _ sacrificed _)) ->
    Binding.setSacrificed sacrificed (Binding.setAssistingPlayer (Game.assistantOf spell caster gs) (Binding.setTriggerPlayer caster (Binding.setCastSpellTargets (ProjectionView.targetsOfStackObject gs spell) (Binding.setCastSpellX (castX gs spell) (Binding.setCastSpell spell Map.empty)))))
  -- CR 707.10: magecraft's "or copy" binds the copy, who copied it, and the
  -- copy's X and targets.
  (TriggerCondition.SpellCast (SpellCast.MkSpellCast (ActingPermanent.Matching _) _ _ _ _ _ _ _ _ _), GameEvent.SpellCopied (SpellWasCopied.MkSpellWasCopied copier copy)) ->
    Binding.setTriggerPlayer copier (Binding.setCastSpellTargets (ProjectionView.targetsOfStackObject gs copy) (Binding.setCastSpellX (castX gs copy) (Binding.setCastSpell copy Map.empty)))
  -- CR 305.1's player and the land as it arrived (CR 400.7), under the cast
  -- spell's slot: CR 603.1b's AnyOf "play a land or cast a spell" needs one
  -- slot for both branches, since eventBindingSlots intersects.
  (TriggerCondition.PlayerPlaysLand _, GameEvent.LandPlayed (LandPlayed.MkLandPlayed player land _ _ _)) ->
    Binding.setTriggerPlayer player (Binding.setCastSpell land Map.empty)
  -- CR 602.2a / 602.2b: the ability on the stack and its activator. An
  -- activation that put nothing on the stack leaves "that ability" unbound, so
  -- a copy of it copies nothing
  -- (docs/decisions/whether-copying-an-activation-that-never-reached-the-stack-copies-anything.md).
  -- CR 113.7's source too, and the life and sacrifices paid, where any.
  (TriggerCondition.AbilityActivated _, GameEvent.AbilityActivated activated) -> eventBindingsOfActivation activated
  -- CR 601.2i / 602.2b / 603.3 / 707.10: the arrival, under the cast spell's
  -- slot whichever kind it is, and its controller. A match leaves the arrival
  -- on the stack, so each road binds both.
  (TriggerCondition.PutOntoStack _, GameEvent.SpellCast cast) ->
    Binding.setTriggerPlayer (SpellWasCast.player cast) (Binding.setCastSpell (SpellWasCast.spell cast) Map.empty)
  (TriggerCondition.PutOntoStack _, GameEvent.SpellCopied copied) ->
    Binding.setTriggerPlayer (SpellWasCopied.player copied) (Binding.setCastSpell (SpellWasCopied.copy copied) Map.empty)
  (TriggerCondition.PutOntoStack _, GameEvent.AbilityActivated activated) ->
    Binding.setTriggerPlayer (AbilityWasActivated.player activated) (maybe id Binding.setCastSpell (AbilityWasActivated.ability activated) Map.empty)
  (TriggerCondition.PutOntoStack _, GameEvent.AbilityPutOntoStack put) ->
    Binding.setTriggerPlayer (AbilityPutOntoStack.controller put) (Binding.setCastSpell (AbilityPutOntoStack.ability put) Map.empty)
  -- CR 603.2: the player who acted.
  (TriggerCondition.PlayerActs _, GameEvent.PlayerActed acted) ->
    Binding.setTriggerPlayer (PlayerActed.player acted) Map.empty
  -- CR 603.2 / 700.13: the player who committed the crime.
  (TriggerCondition.PlayerCommitsCrime _, GameEvent.CommittedCrime crime) ->
    Binding.setTriggerPlayer (CommittedCrime.player crime) Map.empty
  -- CR 603.2: the player whose place it is.
  (TriggerCondition.TrackerChanges _, GameEvent.TrackerChanged change) -> case TrackerChange.place change of
    TrackerPlace.OfPlayer pid -> Binding.setTriggerPlayer pid Map.empty
    TrackerPlace.Numbered _ -> Map.empty
    TrackerPlace.Worded _ -> Map.empty
  -- CR 603.9: the player who lost. Unconditional given a match.
  (TriggerCondition.PlayerLosesGame _, GameEvent.LostTheGame loser) ->
    Binding.setTriggerPlayer loser Map.empty
  -- CR 603.2 / 701.38a: the opponents who voted as you did, and those who did
  -- not, off this vote's ballots alone (Grudge Keeper's ruling, 2014-05-29). An
  -- opponent with several votes can be in both (Erestor of the Council's,
  -- 2023-06-16). A departed voter stays in: CR 800.4i has a count find what
  -- they did, and an instruction skips them.
  (TriggerCondition.PlayersFinishVoting, GameEvent.VoteFinished vote) ->
    let -- An object by its id, since each ballot snapshots it anew.
        choiceOf ballot = fmap ObjectSnapshot.object (Ballot.choice ballot)
        (yours, others) = Seq.partition ((== you) . Ballot.voter) (VoteFinished.ballots vote)
        mine = Set.fromList (Foldable.toList (fmap choiceOf yours))
        theirs = Seq.filter (PlayerRelation.holds (Game.teams gs) PlayerRelation.Opponent you . Ballot.voter) others
        (alike, apart) = Seq.partition (\ballot -> Set.member (choiceOf ballot) mine) theirs
        votersOf ballots = Set.fromList (Foldable.toList (fmap Ballot.voter ballots))
     in Binding.setVotedWithYou (votersOf alike) (Binding.setVotedOtherwise (votersOf apart) Map.empty)
  -- A counted act, its count under the event amount. A numbered roll's is its
  -- highest result, and its total goes under Binding.rollTotal. The cards
  -- conjured or sought are "those cards".
  (TriggerCondition.PlayerActs _, GameEvent.CountedAct counted) ->
    let cards = if Set.member (CountedAct.action counted) Game.cardedActions then Binding.setBecameGroup (CountedAct.cards counted) else id
     in cards (Binding.setTriggerPlayer (CountedAct.player counted) (Binding.setRollTotal (CountedAct.total counted) (Binding.setEventAmount (CountedAct.value counted) Map.empty)))
  -- CR 601.2c / 603.2c: becomesTargetedSlots' slots, off the announcement
  -- matched.
  (TriggerCondition.BecomesTargeted c, GameEvent.BecameTarget t) -> becomesTargetedBindings c t
  -- CR 509.3a / 509.3e on the blocking side: the blocker. Under CR 509.3a the
  -- attackers go unbound. EachCreature reads the other event, so it stamps
  -- nothing here, which keeps a pairwise branch of CR 603.1b's AnyOf from
  -- naming its own blocker. A OneOrMore batch binds nothing (CR 603.2c).
  (TriggerCondition.Blocks (BlockTrigger.MkBlockTrigger _ _ _ _ Batching.OneOrMore _), _) -> Map.empty
  -- CR 509.3e's count names the creatures it counted too: those on the other
  -- side that its Filter admits.
  (TriggerCondition.Blocks (BlockTrigger.MkBlockTrigger BlockRole.Blocker _ count _ _ _), GameEvent.BlocksDeclared (BlocksDeclared.MkBlocksDeclared blocker blocked)) -> case count of
    BlockCount.Once -> Binding.setBlockingCreature blocker Map.empty
    BlockCount.AtLeast _ others -> Binding.setBlockingCreature blocker (blockCounted (Projection.sourceContext gs (Just you) bearer) board atEvent gs others blocked)
    BlockCount.EachCreature _ -> Map.empty
  -- CR 509.3b's "that creature" is the ATTACKER, CR 509.3d's the blocker. The
  -- named creature is bound too, as the trigger saw it
  -- (data/scenarios/infinite-authority-counters-the-first-creature-after-the-aura-moves.json)
  --
  -- Guarded on the named end, so where the Filter admits the OTHER end this
  -- stamps nothing: under CR 603.1b's AnyOf both roles read one event, and
  -- "that creature" could otherwise name the bearer itself
  -- (data/scenarios/thicket-basilisk-destroys-a-non-wall-at-end-of-combat.json).
  -- Read outside CR 603.7c's frame, so a delayed trigger's slot atom in the
  -- Filter would stamp nothing; none in data/cards, 2026-11-03.
  (TriggerCondition.Blocks (BlockTrigger.MkBlockTrigger role creature (BlockCount.EachCreature _) _ _ _), GameEvent.BecameBlocking (BecameBlocking.MkBecameBlocking {BecameBlocking.attacker = attacker, BecameBlocking.blocker = blocker})) -> case role of
    BlockRole.Blocker
      | admittedAt (Projection.sourceContext gs (Just you) bearer) board atEvent gs blocker creature -> Binding.setBlockedCreature attacker (Binding.setBlockingOrBlocked blocker Map.empty)
    BlockRole.Attacker
      | admittedAt (Projection.sourceContext gs (Just you) bearer) board atEvent gs attacker creature -> Binding.setBlockingCreature blocker (Binding.setBlockingOrBlocked attacker Map.empty)
    _ -> Map.empty
  -- CR 509.3c: the blocked attacker and CR 508.5's defending player, which
  -- every writer of the event stamps: Combat.declareBlockers,
  -- Combat.becomeBlocked and Combat.putOntoBattlefieldBlocking.
  (TriggerCondition.Blocks (BlockTrigger.MkBlockTrigger BlockRole.Attacker _ BlockCount.Once _ _ _), GameEvent.AttackerBlocked (AttackerBlocked.MkAttackerBlocked attacker defending _)) ->
    Binding.setTriggerPlayer defending (Binding.setAttackingCreature attacker Map.empty)
  -- CR 509.3e's attacking side, off both of its events: the becoming, and an
  -- arrival at an attacker already blocked. Without the second arm the trigger
  -- fires with nothing bound (Parun.ZoneTriggerSpec's representativeEvents).
  -- The defending player goes unbound, since the arrival does not carry one.
  -- The arrival's blockers are those before it and itself, or on the effect
  -- road the producer's whole set.
  (TriggerCondition.Blocks (BlockTrigger.MkBlockTrigger BlockRole.Attacker _ (BlockCount.AtLeast _ others) _ _ _), GameEvent.AttackerBlocked (AttackerBlocked.MkAttackerBlocked attacker _ blockers)) ->
    Binding.setAttackingCreature attacker (blockCounted (Projection.sourceContext gs (Just you) bearer) board atEvent gs others blockers)
  (TriggerCondition.Blocks (BlockTrigger.MkBlockTrigger BlockRole.Attacker _ (BlockCount.AtLeast _ others) _ _ _), GameEvent.BecameBlocking (BecameBlocking.MkBecameBlocking {BecameBlocking.attacker = attacker, BecameBlocking.blocker = blocker, BecameBlocking.producer = producer, BecameBlocking.blockersBefore = before})) ->
    let after = case producer of
          BlockProducer.ByEffect whole -> whole
          _ -> Set.insert blocker before
     in Binding.setAttackingCreature attacker (blockCounted (Projection.sourceContext gs (Just you) bearer) board atEvent gs others after)
  -- CR 701.3a: the host the bearer went onto. A Host end has no arm. The
  -- Map.empty branch is dead: matchesTrigger declined every event whose host is
  -- a player.
  (TriggerCondition.AttachmentChanges (AttachmentTrigger.MkAttachmentTrigger AttachmentEnd.Attachment AttachDirection.Attaches _), GameEvent.BecameAttached (BecameAttached.MkBecameAttached {BecameAttached.host = host})) ->
    maybe Map.empty (\y -> Binding.setAttachedHost y Map.empty) (Recipient.objectOf host)
  -- CR 701.3d: the host the bearer came OFF, guaranteed likewise.
  (TriggerCondition.AttachmentChanges (AttachmentTrigger.MkAttachmentTrigger AttachmentEnd.Attachment AttachDirection.Unattaches _), GameEvent.BecameUnattached (BecameUnattached.MkBecameUnattached {BecameUnattached.host = host})) ->
    maybe Map.empty (\y -> Binding.setUnattachedHost y Map.empty) (Recipient.objectOf host)
  -- CR 603.2 read by a bystander: both ends earn a name.
  (TriggerCondition.AttachmentChanges (AttachmentTrigger.MkAttachmentTrigger (AttachmentEnd.Neither _) AttachDirection.Attaches _), GameEvent.BecameAttached (BecameAttached.MkBecameAttached {BecameAttached.attachment = attachment, BecameAttached.host = host})) ->
    Binding.setAttachingObject attachment (maybe Map.empty (\y -> Binding.setAttachedHost y Map.empty) (Recipient.objectOf host))
  (TriggerCondition.AttachmentChanges (AttachmentTrigger.MkAttachmentTrigger (AttachmentEnd.Neither _) AttachDirection.Unattaches _), GameEvent.BecameUnattached (BecameUnattached.MkBecameUnattached {BecameUnattached.attachment = attachment, BecameUnattached.host = host})) ->
    Binding.setAttachingObject attachment (maybe Map.empty (\y -> Binding.setUnattachedHost y Map.empty) (Recipient.objectOf host))
  -- CR 702.134c: the creature that was mentored. The MENTOR gets no slot, being
  -- the bearer's host.
  (TriggerCondition.AttachedCreatureMentors, GameEvent.Mentored (Mentored.MkMentored _ mentored)) ->
    Binding.setMentoredCreature mentored Map.empty
  -- CR 702.110b's "a creature": the creature that was exploited, the event's
  -- second id (Henry Wu, InGen Geneticist). The EXPLOITER gets no slot: under
  -- Self it is the bearer, and under Matching no printed payload names it.
  (TriggerCondition.Exploits {}, GameEvent.Exploited (Exploited.MkExploited _ exploited)) ->
    Binding.setExploitedCreature exploited Map.empty
  -- CR 702.122b's Vehicle, CR 702.171c's Mount or CR 702.184a's permanent, and
  -- the creature tapped for it. Gated on the watched keyword, so under CR
  -- 603.1b's AnyOf the other keyword's event stamps nothing.
  (TriggerCondition.Crews (CrewRole.Crewer watched), GameEvent.TappedForKeyword ev)
    | CrewerTrigger.keyword watched == TappedForKeyword.keyword ev ->
        Binding.setCrewedOrSaddled (TappedForKeyword.permanent ev) (Map.singleton Binding.tappedPermanent (Binding.toObject (TappedForKeyword.creature ev)))
  -- CR 702.154c's enlisted creature, under enlist's own slot.
  (TriggerCondition.Crews (CrewRole.Enlister _), GameEvent.Enlisted ev) ->
    Map.singleton Binding.tappedPermanent (Binding.toObject (Enlisted.enlisted ev))
  -- CR 702.122e: the creatures that paid THAT activation's crew cost, off the
  -- event, which keeps two activations in one turn apart. An empty set still
  -- binds, and the count reads 0.
  (TriggerCondition.Crews (CrewRole.Vehicle _), GameEvent.BecameCrewed ev) ->
    Binding.setCrewers (Crewing.crewedBy ev) Map.empty
  -- CR 701.26a's permanent, bound because the Aura may leave the battlefield
  -- before its trigger resolves, and the player who tapped it, whom TappedToPay
  -- doesn't name. Gated on the watched direction, so under
  -- CR 603.1b's AnyOf the other direction's event stamps nothing. A OneOrMore
  -- batch stamps 1 per permanent instead, summed by batchBindings (CR 603.2c).
  (TriggerCondition.BecomesTapState watched, GameEvent.BecameTapped tapped)
    | BecomesTapState.batching watched == Batching.EachOccurrence && BecomesTapState.status watched == TapState.Tapped ->
        Binding.setTriggerPlayer (BecameTapped.tapper tapped) (Binding.setTapStatePermanent TapState.Tapped (BecameTapped.permanent tapped) Map.empty)
  (TriggerCondition.BecomesTapState watched, GameEvent.TappedToPay paid)
    | BecomesTapState.batching watched == Batching.EachOccurrence && BecomesTapState.status watched == TapState.Tapped ->
        Binding.setTapStatePermanent TapState.Tapped (TappedToPay.permanent paid) Map.empty
  (TriggerCondition.BecomesTapState watched, GameEvent.BecameUntapped untapped)
    | BecomesTapState.batching watched == Batching.EachOccurrence && BecomesTapState.status watched == TapState.Untapped ->
        Binding.setTapStatePermanent TapState.Untapped (BecameUntapped.permanent untapped) Map.empty
  (TriggerCondition.BecomesTapState watched, GameEvent.BecameTapped _)
    | BecomesTapState.status watched == TapState.Tapped -> Binding.setEventAmount 1 Map.empty
  (TriggerCondition.BecomesTapState watched, GameEvent.TappedToPay _)
    | BecomesTapState.status watched == TapState.Tapped -> Binding.setEventAmount 1 Map.empty
  (TriggerCondition.BecomesTapState watched, GameEvent.BecameUntapped _)
    | BecomesTapState.status watched == TapState.Untapped -> Binding.setEventAmount 1 Map.empty
  -- CR 106.12a's permanent, bound so a payload can read its controller, where
  -- CR 109.5's "you" would answer the Aura's.
  (TriggerCondition.TappedForMana (TappedForManaTrigger.MkTappedForManaTrigger TappedPermanent.Attached _ _), GameEvent.TappedForMana tapped) ->
    Binding.setProducedMana (TappedForMana.mana tapped) (Binding.setManaSource (TappedForMana.permanent tapped) Map.empty)
  -- The bystander reading. "That player" is the tapping player, who can differ
  -- from the permanent's controller (Piracy).
  (TriggerCondition.TappedForMana (TappedForManaTrigger.MkTappedForManaTrigger (TappedPermanent.Matching _) _ _), GameEvent.TappedForMana tapped) ->
    Binding.setTriggerPlayer (TappedForMana.player tapped) (Binding.setProducedMana (TappedForMana.mana tapped) (Binding.setManaSource (TappedForMana.permanent tapped) Map.empty))
  -- CR 605.1b: how much mana the activation of the bearer's own ability made.
  (TriggerCondition.SelfManaAbilityResolves, GameEvent.ManaAbilityResolved resolved) ->
    Binding.setEventAmount (ManaAbilityResolved.amount resolved) Map.empty
  -- CR 701.6a / 109.4: "that player" controlled what was countered.
  (TriggerCondition.Countered _, GameEvent.SpellCountered c) ->
    Binding.setTriggerPlayer (Countering.holder c) Map.empty
  (TriggerCondition.Countered _, GameEvent.AbilityCountered c) ->
    Binding.setTriggerPlayer (Countering.holder c) Map.empty
  -- CR 726.1's newly crowned player, bound whichever relation matched, since
  -- eventBindingSlots answers per CONDITION.
  (TriggerCondition.PlayerBecomesMonarch _, GameEvent.BecameMonarch crowned) ->
    Binding.setTriggerPlayer (Crowned.player crowned) Map.empty
  -- CR 701.21a's sacrificing player, bound whichever relation matched.
  --
  -- CR 400.7e's new object is looked up by the departed id, since the event is
  -- recorded BEFORE the move, in whichever public zone it reached
  -- (data/scenarios/trigger's "a sacrifice redirected to exile"). CONDITIONAL,
  -- so only eventBindingSlotsSometimes claims it: a replacement can send the
  -- permanent to a HIDDEN zone, and delayedPending scans no batch. CR 603.10a's
  -- departed permanent beside it, as it last existed on the battlefield.
  --
  -- A OneOrMore batch counts its sacrifices instead: no one permanent is "it".
  (TriggerCondition.PermanentSacrificed (SacrificeTrigger.MkSacrificeTrigger _ Batching.OneOrMore _ _), GameEvent.PermanentSacrificed ev) ->
    Binding.setEventAmount 1 (Binding.setTriggerPlayer (PermanentWasSacrificed.player ev) Map.empty)
  (TriggerCondition.PermanentSacrificed (SacrificeTrigger.MkSacrificeTrigger _ Batching.EachOccurrence _ _), GameEvent.PermanentSacrificed ev) ->
    let arrival = maybe Map.empty (\arrived -> setArrivals Binding.became arrived Map.empty) (Map.lookup (PermanentWasSacrificed.permanent ev) becameInPublicZone)
     in Binding.setDepartedPermanent (PermanentWasSacrificed.permanent ev) $
          Binding.setTriggerPlayer (PermanentWasSacrificed.player ev) arrival
  -- CR 603.3b's second class: the watched ability's source (CR 113.7) and its
  -- controller (CR 603.3a), neither of them the watcher
  -- (data/cards/synthetic-chronicle-warden.json). Both unconditional given a
  -- match: matchesTrigger rejects TriggerSource.Sourceless for a Saga's chapter
  -- and an attack, and no sourceless ability the rules state triggers on an
  -- entry.
  --
  -- CR 707.10's "that ability" is the id Engine.reactions reserved for it,
  -- which every record that function mints carries.
  (TriggerCondition.AbilityWatch _, GameEvent.AbilityActivated activated) -> eventBindingsOfActivation activated
  (TriggerCondition.AbilityWatch _, GameEvent.AbilityTriggered record) -> watchedAbilityBindings record
  (TriggerCondition.AbilityWatch _, GameEvent.TriggeredAbilityFinished record) -> watchedAbilityBindings record
  -- CR 120.3's "that much", read by the damage's RECIPIENT: the event's amount,
  -- never the damager's power (CR 702.19b, CR 120.2b). batchBindings sums it
  -- under Batching.OneOrMore
  -- (data/scenarios/life-trigger/cr-603-2c-coalhauler-swine-reads-a-double-blocks-total-once.json)
  --
  -- Only EachOccurrence binds the damager, since a batch may name several, and
  -- under Binding.combatDamager even for noncombat damage
  -- (data/scenarios/life-trigger's Belltower Sphinx cases). The RECIPIENT goes
  -- under `became`, except for a whole batch, which names no one recipient and
  -- which batchPartition therefore leaves whole.
  (TriggerCondition.IsDealtDamage watched, GameEvent.DamageDealt ev) ->
    let damager = case PermanentIsDealtDamage.batching watched of
          Batching.EachOccurrence -> Binding.setCombatDamager (DamageEvent.source ev)
          Batching.OneOrMore -> id
        recipient = if PermanentIsDealtDamage.wholeBatch watched then Nothing else Recipient.objectOf (DamageEvent.target ev)
        -- CR 120.10: batchBindings sums these to the permanent's excess.
        dealtAmount = if PermanentIsDealtDamage.excess watched then DamageEvent.excess ev else DamageEvent.amount ev
     in maybe id Binding.setBecame recipient (damager (Binding.setEventAmount dealtAmount Map.empty))
  -- CR 120.3: the amount, which batchBindings sums, and the damaged player
  -- under `triggerPlayer` or planeswalker under `became`, the keys
  -- batchPartition splits by. A OneOrMore batch stamps the amount alone.
  (TriggerCondition.PlayerIsDealtDamage watched, GameEvent.DamageDealt ev)
    | PlayerIsDealtDamage.batching watched == Batching.OneOrMore -> Binding.setEventAmount (DamageEvent.amount ev) Map.empty
  (TriggerCondition.PlayerIsDealtDamage _, GameEvent.DamageDealt ev) ->
    maybe id Binding.setTriggerPlayer (Recipient.playerOf (DamageEvent.target ev)) (maybe id Binding.setBecame (Recipient.objectOf (DamageEvent.target ev)) (Binding.setEventAmount (DamageEvent.amount ev) Map.empty))
  -- CR 603.2c: how many cards THIS event moved that the condition admits, which
  -- batchBindings sums; a meld's entry moves two (CR 701.42a). The cards
  -- themselves are a group batchBindings joins.
  (TriggerCondition.LeavesZone t, GameEvent.Moved m)
    | LeavesZoneTrigger.batching t == Batching.OneOrMore ->
        let admitted = admittedDepartures gs bearer you t m
         in departedGroup t admitted (Binding.setEventAmount (Natural.length admitted) Map.empty)
  -- CR 730.4a's crossing moves one card, which the match arm has admitted.
  (TriggerCondition.LeavesZone t, GameEvent.LeftTheGame l)
    | LeavesZoneTrigger.batching t == Batching.OneOrMore ->
        departedGroup t (Seq.singleton (LeftTheGame.object l)) (Binding.setEventAmount 1 Map.empty)
  -- The card a hand received, under Binding.handArrival because CR 400.7e
  -- withholds `became` from a hidden destination (CR 400.2).
  (TriggerCondition.LeavesZone _, GameEvent.Moved m)
    | ZoneChange.to (Moved.change m) == Zone.Hand ->
        Binding.setHandArrival (ZoneChange.object (Moved.change m)) Map.empty
  -- CR 603.1b's multi-condition ability: the UNION of what its branches stamp
  -- off this one event. A branch watching another event class contributes
  -- nothing. Two branches of one class stamp off the SAME event, so they agree
  -- and Map.unions' left bias settles nothing.
  (TriggerCondition.AnyOf conditions, _) ->
    Map.unions (fmap (\c -> eventBindingsOver board atEvent gs bearerBecame becameInPublicZone bearer you c event) conditions)
  -- CR 609.1's causer's controller, beside what the narrowed condition binds. A
  -- matched event always records a cause, so eventBindingSlots claims the slot.
  (TriggerCondition.CausedBy narrowed, _) ->
    maybe id (Binding.setCausingController . Cause.controller) (causeOf event) $
      eventBindingsOver board atEvent gs bearerBecame becameInPublicZone bearer you (CausedBy.condition narrowed) event
  -- CR 706.2: the number the condition compared, and what the die was rolled
  -- for.
  (TriggerCondition.PlayerRollsResult _, GameEvent.DieResultSettled settled) -> Binding.setDieResult settled Map.empty
  (TriggerCondition.PlayerRollsResult _, GameEvent.RolledToVisit rolled) -> Binding.setDieResult (VisitRoll.rolled rolled) Map.empty
  -- The CR 701/702 keyword-action conditions and CR 705.2's FlipsCoin reach
  -- this fallthrough deliberately: no card reads what their events name beyond
  -- the bearer or CR 109.5's "you". CR 603.12's Reflexive admits no event at
  -- all.
  _ -> Map.empty

-- CR 603.2c inside one batch: the seats and objects that split a batch-scoped
-- condition's group into several occurrences, read off the bindings
-- eventBindings stamped for one member. Empty where the group is one occurrence
-- whole.
--
-- PermanentsDealDamageToPlayer splits by the damagers' controller where the
-- printing names it, and by the damaged player (CR 506.2a, 508.1b) or battle; a
-- key its arm does not stamp splits nothing
-- (data/scenarios/card-trigger/cr-603-2c-feline-sovereign-triggers-once-per-player-its-cats-hit.json)
-- (data/scenarios/card-trigger/cr-603-2c-witch-king-triggers-once-whoever-controls-the-damagers.json)
batchPartition :: TriggerCondition.TriggerCondition -> Map.Map SlotName.SlotName Binding.Type.Binding -> Seq.Seq (Either PlayerId.PlayerId ObjectId.ObjectId)
batchPartition cond bindings =
  let seat slot = maybe Seq.empty (Seq.singleton . Left) (Map.lookup slot (Binding.playerSlots bindings))
      object slot = maybe Seq.empty (Seq.singleton . Right) (Map.lookup slot (Binding.objectSlots bindings))
   in case cond of
        -- One occurrence per damager. A Self reading has one damager, the
        -- bearer, so the split leaves it whole.
        TriggerCondition.DealsDamage _ -> object Binding.combatDamager
        TriggerCondition.PermanentsDealDamageToPlayer _ -> seat Binding.damagersController <> seat Binding.triggerPlayer <> object Binding.became
        -- CR 727.2: one occurrence per damagers' controller.
        TriggerCondition.CreaturesDealtCombatDamageToInitiative -> seat Binding.damagersController
        -- CR 603.2c: one occurrence per damaged player, and per damaged
        -- planeswalker (Vengeful Pharaoh's ruling, 2011-09-22). OneOrMore
        -- stamps neither key, so it stays whole
        -- (data/scenarios/card-trigger/cr-603-2c-vengeful-pharaoh-triggers-once-for-you-and-once-per-planeswalker.json)
        TriggerCondition.PlayerIsDealtDamage _ -> seat Binding.triggerPlayer <> object Binding.became
        -- One occurrence per damaged permanent. A whole batch stamps no
        -- `became`, so the split leaves it whole.
        TriggerCondition.IsDealtDamage _ -> object Binding.became
        -- CR 601.2c: one occurrence per targeting object, even where several
        -- land in one group
        -- (data/scenarios/leyline-of-combustion-burns-once-per-hive-mind-copy.json)
        TriggerCondition.BecomesTargeted c | BecomesTargetedTrigger.batching c == Batching.OneOrMore -> object Binding.targetingObject
        -- The branch that matched is the one that stamped.
        TriggerCondition.AnyOf conditions -> Maybe.fromMaybe Seq.empty (Foldable.find (not . Seq.null) (fmap (\x -> batchPartition x bindings) conditions))
        TriggerCondition.CausedBy narrowed -> batchPartition (CausedBy.condition narrowed) bindings
        -- CR 508.3b / 603.2c: one occurrence per attacked player, however many
        -- attacking players name them. A Source subject stamps no player: its
        -- one target is the bearer
        -- (data/scenarios/garruk-curse-breaker-triggers-once-per-opponent-attacked.json)
        TriggerCondition.Attacks (AttackTrigger.Attacked _) -> seat Binding.triggerPlayer
        -- CR 603.2c: one occurrence per attacking player, of whom CR 805.10a
        -- allows several
        -- (data/scenarios/coveted-jewel-triggers-once-for-each-attacking-opponent.json)
        TriggerCondition.Attacks (AttackTrigger.Unblocked _) -> seat Binding.attackingPlayer
        -- CR 603.2c: one occurrence per discarder
        -- (data/scenarios/tinybones-pocket-nuisance-makes-each-opponent-discard-and-pings-them-once-per-discarding-player.json)
        TriggerCondition.Discards _ -> seat Binding.triggerPlayer
        -- CR 603.2c: one occurrence per miller. A trigger naming no player
        -- stamps none, so its batch stays whole (The Wise Mothman's ruling).
        TriggerCondition.Mills _ -> seat Binding.triggerPlayer
        -- CR 603.2c: an EachPermanent is one occurrence per permanent, and per
        -- player (All Will Be One's ruling), its kinds' and putters' records joined
        -- (batchBindings sums "that many"). A Self holder and an EachBatch stamp
        -- neither key, so the split leaves them whole.
        TriggerCondition.CountersChange _ -> object Binding.became <> seat Binding.triggerPlayer
        -- A wildcard where batchScoped is exhaustive: a batch condition splits only
        -- where an arm above says by what.
        _ -> Seq.empty

-- CR 603.2c: a batch-scoped trigger's event is one `batchPartition` key's share
-- of the whole Parun.Types.EventGroup, so its bindings are the JOIN of its
-- members', in log order. Amounts add, objects append, and kinds add per kind.
-- Targets unite under Binding.damagedPlayers alone, the one slot whose members
-- name different players of one occurrence; everything else keeps
-- Binding.mergeBinding's left bias
-- (data/scenarios/cost/cr-601-2h-delving-three-cards-fires-rakshasa-vizier-once-for-three-counters.json)
batchBindings :: NonEmpty.NonEmpty (Map.Map SlotName.SlotName Binding.Type.Binding) -> Map.Map SlotName.SlotName Binding.Type.Binding
batchBindings (first :| rest) =
  let join slot a b =
        let merged = Binding.mergeBinding a b
         in merged
              { Binding.Type.targets = if slot == Binding.damagedPlayers then Binding.Type.targets a <> Binding.Type.targets b else Binding.Type.targets merged,
                Binding.Type.amount = Foldable.asum [(+) <$> Binding.Type.amount a <*> Binding.Type.amount b, Binding.Type.amount a, Binding.Type.amount b],
                Binding.Type.objects = Binding.Type.objects a <> Binding.Type.objects b,
                Binding.Type.kinds = Foldable.asum [Map.unionWith (+) <$> Binding.Type.kinds a <*> Binding.Type.kinds b, Binding.Type.kinds a, Binding.Type.kinds b]
              }
   in Foldable.foldl' (Map.unionWithKey join) first rest

-- CR 509.3b / 509.3d: whether one end of a block is what the pair's Filter
-- watches, as the event's own board sample shows it (`postEventView`, CR
-- 603.10), so Venom's host is still enchanted after CR 704.5m buried Venom.
admittedAt :: Filter.Context -> Map.Map ObjectId.ObjectId (BattlefieldCandidate.BattlefieldCandidate PC.ProjectedCharacteristics) -> GameState.GameState -> GameState.GameState -> ObjectId.ObjectId -> Filter.Type.Filter Keyword.Type.Keyword -> Bool
admittedAt context board atEvent gs oid f = maybe False (\view -> Filter.matches context view f) (postEventView board atEvent gs oid)

-- CR 509.3e: the other side's creatures a count trigger's Filter admits,
-- read as admittedAt reads them, under Binding.blockCreatures.
blockCounted :: Filter.Context -> Map.Map ObjectId.ObjectId (BattlefieldCandidate.BattlefieldCandidate PC.ProjectedCharacteristics) -> GameState.GameState -> GameState.GameState -> Filter.Type.Filter Keyword.Type.Keyword -> Set.Set ObjectId.ObjectId -> Map.Map SlotName.SlotName Binding.Type.Binding
blockCounted context board atEvent gs others oids = Binding.setBlockCreatures (Seq.fromList (filter (\oid -> admittedAt context board atEvent gs oid others) (Set.toAscList oids))) Map.empty

-- CR 509.3b / 509.3d / 109.5: the context a pairwise block trigger's count
-- Filter is read in. Counterpart frames it by `named`, the creature the
-- trigger's own Filter admitted, off the event's sample (CR 603.10, CR 509.3f):
-- its controller is "you" (No Quarter's scenarios in data/scenarios).
counterpartContext :: Filter.Context -> Map.Map ObjectId.ObjectId (BattlefieldCandidate.BattlefieldCandidate PC.ProjectedCharacteristics) -> GameState.GameState -> GameState.GameState -> PairwiseFrame.PairwiseFrame -> ObjectId.ObjectId -> Filter.Context
counterpartContext context board atEvent gs frame named = case frame of
  PairwiseFrame.Source -> context
  PairwiseFrame.Counterpart ->
    let view = postEventView board atEvent gs named
     in Projection.withCharacteristicsFrom view named gs (Filter.contextIn gs (view >>= Filter.controller) (Just named))

-- CR 509.3: the slots eventBindings stamps for a block trigger. CR 509.3e's
-- attacking side omits the defending player, whom its arrivals do not carry.
blockSlots :: BlockRole.BlockRole -> BlockCount.BlockCount -> Set.Set SlotName.SlotName
blockSlots role count = case (role, count) of
  (BlockRole.Blocker, BlockCount.Once) -> Set.singleton Binding.blockingCreature
  (BlockRole.Blocker, BlockCount.AtLeast {}) -> Set.fromList [Binding.blockingCreature, Binding.blockCreatures]
  (BlockRole.Blocker, BlockCount.EachCreature _) -> Set.fromList [Binding.blockedCreature, Binding.blockingOrBlocked]
  (BlockRole.Attacker, BlockCount.Once) -> Set.fromList [Binding.attackingCreature, Binding.triggerPlayer]
  (BlockRole.Attacker, BlockCount.AtLeast {}) -> Set.fromList [Binding.attackingCreature, Binding.blockCreatures]
  (BlockRole.Attacker, BlockCount.EachCreature _) -> Set.fromList [Binding.blockingCreature, Binding.blockingOrBlocked]

-- CR 603.10: `oid` as the event's own board sample shows it, and by CR 608.2h's
-- last known information for an id the sample does not hold: one gone before it
-- was taken, or any id when the board is empty.
postEventView :: Map.Map ObjectId.ObjectId (BattlefieldCandidate.BattlefieldCandidate PC.ProjectedCharacteristics) -> GameState.GameState -> GameState.GameState -> ObjectId.ObjectId -> Maybe Filter.View
postEventView board atEvent gs oid = case Map.lookup oid board of
  Just candidate -> Just (Projection.sampledView board atEvent oid candidate gs)
  Nothing -> Projection.viewWithLastKnown oid gs oid

-- CR 726.2 / CR 727.2: the creature that dealt this event's COMBAT damage to
-- `victim`, paired with who controlled it. Read off `board`, the event's
-- CR 603.10 sample, never last known information: the CR 704.5g destruction of
-- a trampler that traded with its blocker is a LATER event
-- (data/scenarios/initiative's "a trampler that trades with its blocker").
combatDamagerOn :: Map.Map ObjectId.ObjectId (BattlefieldCandidate.BattlefieldCandidate PC.ProjectedCharacteristics) -> PlayerId.PlayerId -> GameEvent.GameEvent -> Maybe (ObjectId.ObjectId, PlayerId.PlayerId)
combatDamagerOn board victim event = case event of
  GameEvent.DamageDealt ev
    | DamageEvent.kind ev == DamageKind.Combat && DamageEvent.target ev == Recipient.ToPlayer victim ->
        case Map.lookup (DamageEvent.source ev) board of
          Just candidate
            | Set.member CardType.Creature (PC.cardTypes (BattlefieldCandidate.characteristics candidate)) ->
                Just (DamageEvent.source ev, BattlefieldCandidate.controller candidate)
          _ -> Nothing
  _ -> Nothing

-- CR 701.17a: the milled cards the trigger admits, none when it names another
-- miller. Each is read where it landed, a library included (the scenario
-- glowing-one-gains-life-for-a-milled-card-yawgmoths-testament-hid), or through
-- CR 608.2h's last known information once it has moved on.
admittedMilled :: GameState.GameState -> ObjectId.ObjectId -> PlayerId.PlayerId -> MillTrigger.MillTrigger -> Milled.Milled -> Seq.Seq ObjectId.ObjectId
admittedMilled gs bearer you t milled =
  let named = Foldable.all (\relation -> PlayerRelation.holds (Game.teams gs) relation you (Milled.player milled)) (MillTrigger.player t)
      admits card = maybe False (\view -> Filter.matches (Projection.sourceContext gs (Just you) bearer) view (MillTrigger.filter t)) (Projection.viewWithLastKnown card gs card)
   in if named then Seq.filter admits (Milled.cards milled) else Seq.empty

-- What eventBindings stamps for a Mills, each guaranteed given a match.
millSlots :: MillTrigger.MillTrigger -> Set.Set SlotName.SlotName
millSlots t =
  Set.fromList
    ( (Monad.guard (Maybe.isJust (MillTrigger.player t)) *> [Binding.triggerPlayer])
        <> (Monad.guard (MillTrigger.batching t == Batching.OneOrMore) *> [Binding.eventAmount])
    )

-- The cards a Moved event took out of the condition's zone that its filter
-- admits, off CR 608.2h's last known information. Every departure is asked, not
-- only ZoneChange.departed: a meld's entry is one event for several cards
-- (CR 701.42a). Match.leavesZone asks about the zones and the turn.
admittedDepartures :: GameState.GameState -> ObjectId.ObjectId -> PlayerId.PlayerId -> LeavesZoneTrigger.LeavesZoneTrigger -> Moved.Moved -> Seq.Seq ObjectId.ObjectId
admittedDepartures gs bearer you t = Seq.filter (admitsDeparture gs bearer you t) . Moved.departures

-- leavesZoneSlots' batch group: the admitted departures for a Matching subject,
-- nothing for a Self one, whose card the source slot names.
departedGroup :: LeavesZoneTrigger.LeavesZoneTrigger -> Seq.Seq ObjectId.ObjectId -> Map.Map SlotName.SlotName Binding.Type.Binding -> Map.Map SlotName.SlotName Binding.Type.Binding
departedGroup t departed = case LeavesZoneTrigger.card t of
  ActingPermanent.Matching _ -> Map.insert Binding.departedPermanent (Binding.toObjects departed)
  ActingPermanent.Self -> id

-- Whether the trigger's subject is one departed card, from the pile it names:
-- the bearer by id, or a card its Filter admits off CR 608.2h's last known
-- information.
admitsDeparture :: GameState.GameState -> ObjectId.ObjectId -> PlayerId.PlayerId -> LeavesZoneTrigger.LeavesZoneTrigger -> ObjectId.ObjectId -> Bool
admitsDeparture gs bearer you t departed =
  -- CR 400.1: the pile the card LEFT (CR 608.2h), not its owner's: an ownership
  -- change can precede the move (Tempest Efreet).
  let fromWhose = case LeavesZoneTrigger.whose t of
        Nothing -> True
        Just relation -> case Game.lastKnownOf departed gs >>= LastKnown.pile of
          Just holder -> PlayerRelation.holds (Game.teams gs) relation you holder
          Nothing -> False
      watched = case LeavesZoneTrigger.card t of
        ActingPermanent.Self -> departed == bearer
        ActingPermanent.Matching f -> case Projection.viewWithLastKnown departed gs departed of
          Nothing -> False
          Just view -> Filter.matches (Projection.sourceContext gs (Just you) bearer) view f
   in fromWhose && watched

-- CR 615.13 / 120.1: the sources of one prevention that a SelfPreventsDamage
-- Filter admits, each with its per-recipient share, read by CR 608.2h since a
-- source may have left. A source whose share is 0 is not admitted: CR 615.12's
-- inert application prevented none of its damage. `context` is the caller's, so
-- the match arm can pass the delayed ability's slot objects (CR 603.7c).
admittedPreventedSources :: Filter.Context -> GameState.GameState -> Filter.Type.Filter Keyword.Type.Keyword -> DamagePrevented.DamagePrevented -> Map.Map ObjectId.ObjectId (Map.Map Recipient.Recipient Numeric.Natural.Natural)
admittedPreventedSources context gs f =
  let admits damager share =
        Foldable.sum share > 0 && maybe False (\view -> Filter.matches context (Count.lastZoned gs damager view) f) (Projection.viewWithLastKnown damager gs damager)
   in Map.filterWithKey admits . DamagePrevented.amounts

-- The attackers the admitted `declaring` players declared (CR 508.3c) that the
-- Filter admits. Off Count.declaredThisCombat, so one that left after the
-- attack is counted.
admittedAttackers :: Map.Map ObjectId.ObjectId (BattlefieldCandidate.BattlefieldCandidate PC.ProjectedCharacteristics) -> GameState.GameState -> GameState.GameState -> ObjectId.ObjectId -> PlayerId.PlayerId -> Filter.Type.Filter Keyword.Type.Keyword -> (PlayerId.PlayerId -> Bool) -> Seq.Seq ObjectId.ObjectId
admittedAttackers board atEvent gs bearer you f declaring =
  let admits oid d = declaring (AttackerDeclared.attackingPlayer d) && admitsAttacker board atEvent gs bearer you f oid
   in Seq.fromList (Map.keys (Map.filterWithKey admits (declarations gs)))

-- CR 508.3d / 805.10b: whose declared attackers a Declaration trigger reads off
-- `attacker`'s GameEvent.AttackersDeclared: that player's, or, where the
-- trigger is on the one combined attack ('combinedDeclaration'), every player's
-- its relation admits who is within its range (CR 801.7,
-- docs/decisions/how-much-of-a-teams-attack-a-limited-range-sees.md).
declaringPlayers :: GameState.GameState -> ObjectId.ObjectId -> Filter.Context -> DeclarationTrigger.DeclarationTrigger -> PlayerId.PlayerId -> PlayerId.PlayerId -> PlayerId.PlayerId -> Bool
declaringPlayers gs bearer context t you attacker declarer
  | combinedDeclaration context t =
      Filter.relationHolds context (DeclarationTrigger.player t) you declarer
        && maybe True (\seat -> Game.wasInRangeOf seat declarer gs) (Plane.rangePerspective bearer you gs)
  | otherwise = declarer == attacker

-- CR 102.4 / 805.10b: is a Declaration trigger on a team's combined attack, one
-- occurrence however many of its members declared? Where its batching says so,
-- or its player reads as the team: "your team attacks", or a planar "you" under
-- CR 901.12c.
combinedDeclaration :: Filter.Context -> DeclarationTrigger.DeclarationTrigger -> Bool
combinedDeclaration context t =
  DeclarationTrigger.batching t == Batching.OneOrMore
    || Filter.readRelation context (DeclarationTrigger.player t) == PlayerRelation.YourTeam

-- declaringPlayers framed by the bearer, admitsAttacker's context.
declaringFor :: GameState.GameState -> ObjectId.ObjectId -> PlayerId.PlayerId -> DeclarationTrigger.DeclarationTrigger -> PlayerId.PlayerId -> PlayerId.PlayerId -> Bool
declaringFor gs bearer you t = declaringPlayers gs bearer (Projection.sourceContext gs (Just you) bearer) t you

-- Whether the Filter admits this declared attacker, viewed off `board`, the
-- event's CR 603.10 sample, so a state-based action after the attack changes
-- nothing
-- (rigo-streetwise-mentor-draws-nothing-when-the-small-attacker-shrinks-only-after-the-attack)
admitsAttacker :: Map.Map ObjectId.ObjectId (BattlefieldCandidate.BattlefieldCandidate PC.ProjectedCharacteristics) -> GameState.GameState -> GameState.GameState -> ObjectId.ObjectId -> PlayerId.PlayerId -> Filter.Type.Filter Keyword.Type.Keyword -> ObjectId.ObjectId -> Bool
admitsAttacker board atEvent gs bearer you f oid = maybe False (\view -> Filter.matches (Projection.sourceContext gs (Just you) bearer) view f) (postEventView board atEvent gs oid)

-- CR 508.3: the slots eventBindings stamps for an attack trigger. A batch of
-- unblocked attackers names their controller alone.
attackSlots :: AttackTrigger.AttackTrigger -> Set.Set SlotName.SlotName
attackSlots trigger = case trigger of
  AttackTrigger.Attacker _ -> Set.fromList [Binding.attackingCreature, Binding.triggerPlayer]
  AttackTrigger.Attacked t ->
    Set.fromList
      ( ( do
            Monad.guard (attacksPlayersAlone (AttackedTrigger.attacked t))
            [Binding.triggerPlayer]
        )
          <> ( do
                 Monad.guard (Maybe.isJust (AttackedTrigger.attacker t))
                 [Binding.attackingPlayer]
             )
          <> [Binding.attackingCreatures]
      )
  AttackTrigger.Declaration t -> case DeclarationTrigger.attackers t of
    Nothing -> Set.singleton Binding.attackingPlayer
    Just _ -> Set.fromList [Binding.attackingPlayer, Binding.attackingCreatures, Binding.attackedPlayers]
  AttackTrigger.Banded _ -> Set.singleton Binding.attackingCreatures
  AttackTrigger.Unblocked t -> case UnblockedTrigger.batching t of
    Batching.EachOccurrence -> Set.fromList [Binding.attackingCreature, Binding.triggerPlayer]
    Batching.OneOrMore -> Set.singleton Binding.attackingPlayer

-- Whether every target the subject admits is a player, so that "that player" is
-- bound for each match. A subject a planeswalker answers too binds it only when
-- a player was attacked, which eventBindingSlotsSometimes claims.
attacksPlayersAlone :: AttackedSubject.AttackedSubject -> Bool
attacksPlayersAlone subject = case subject of
  AttackedSubject.Related _ kinds -> kinds == Set.singleton AttackTargetKind.OfPlayer
  AttackedSubject.NamedBySource _ kinds -> kinds == Set.singleton AttackTargetKind.OfPlayer
  AttackedSubject.Source -> False
  AttackedSubject.PlayerWho _ -> True

-- CR 400.7: what eventBindings stamps for a LeavesZone, as (guaranteed given a
-- match, bound for some matches only). CR 400.7e's `became` is never bound: the
-- trigger admits hidden destinations (CR 400.2). Binding.handArrival is
-- guaranteed only when the trigger pins the destination to a hand. A Self
-- subject binds no group, being itself the card that left.
leavesZoneSlots :: LeavesZoneTrigger.LeavesZoneTrigger -> (Set.Set SlotName.SlotName, Set.Set SlotName.SlotName)
leavesZoneSlots t = case LeavesZoneTrigger.batching t of
  Batching.OneOrMore -> case LeavesZoneTrigger.card t of
    ActingPermanent.Matching _ -> (Set.fromList [Binding.eventAmount, Binding.departedPermanent], Set.empty)
    ActingPermanent.Self -> (Set.singleton Binding.eventAmount, Set.empty)
  Batching.EachOccurrence -> case LeavesZoneTrigger.to t of
    Just Zone.Hand -> (Set.singleton Binding.handArrival, Set.empty)
    Just _ -> (Set.empty, Set.empty)
    Nothing -> (Set.empty, Set.singleton Binding.handArrival)

-- CR 603.6: what eventBindings stamps for a PutIntoZone, each guaranteed given
-- a match.
putIntoZoneSlots :: PutIntoZoneTrigger.PutIntoZoneTrigger -> Set.Set SlotName.SlotName
putIntoZoneSlots t
  | bindsArrival t = Set.singleton Binding.became
  | otherwise = Set.empty

-- Does a PutIntoZone bind CR 400.7e's arrival? Only a Matching card's, and only
-- into a public zone (CR 400.2). A Self subject's bearer already IS the
-- arriving incarnation.
bindsArrival :: PutIntoZoneTrigger.PutIntoZoneTrigger -> Bool
bindsArrival t = case PutIntoZoneTrigger.card t of
  ActingPermanent.Self -> False
  ActingPermanent.Matching _ -> not (Game.isHiddenZone (PutIntoZoneTrigger.to t))

-- CR 400.7e's arrival, as bindsArrival admits it. A OneOrMore batch stamps it
-- as a one-member GROUP, which batchBindings joins (CR 603.2c).
arrivalBindings :: PutIntoZoneTrigger.PutIntoZoneTrigger -> ObjectId.ObjectId -> Map.Map SlotName.SlotName Binding.Type.Binding
arrivalBindings t arrival = case PutIntoZoneTrigger.batching t of
  Batching.EachOccurrence -> Binding.setBecame arrival Map.empty
  Batching.OneOrMore -> Binding.setBecameGroup (Seq.singleton arrival) Map.empty

-- CR 603.6a: the slots an entry trigger stamps: the floor, then those bound
-- only sometimes.
--
-- A Self subject's entrant IS the bearer. It binds the host it entered attached
-- to as the trigger is placed, so a copy finds it even once the Aura has moved
-- on (Infinite Reflection's ruling, 2012-05-01), and by CR 608.2h's record
-- where CR 704.5m buried the Aura first
-- (data/scenarios/copy/cr-608-2h-infinite-reflection-buried-before-its-trigger-copies-its-dead-host.json).
--
-- A Matching subject binds the entrant, creature or not: whether it can RECEIVE
-- what the payload does is the payload's question (CR 120.1a). A OneOrMore
-- batch stamps a one-member GROUP, which batchBindings joins where a recipient
-- would keep only the first (CR 603.2c). It binds no player, since its entrants
-- may have several.
--
-- A single entrant the Filter requires to be attacking (CR 508.4) is also
-- Binding.attackingCreature, so CR 603.1b's "attacks or enters attacking"
-- shares one slot across both branches. Its controller is `triggerPlayer` and
-- who PUT it there Binding.putter, since CR 110.2a lets the two differ.
entersSlots :: EntersTrigger.EntersTrigger -> (Set.Set SlotName.SlotName, Set.Set SlotName.SlotName)
entersSlots t = case EntersTrigger.permanent t of
  ActingPermanent.Self -> (Set.empty, Set.singleton Binding.attachedHost)
  ActingPermanent.Matching f -> case EntersTrigger.batching t of
    Batching.EachOccurrence ->
      ( Set.fromList
          (Binding.became : Binding.triggerPlayer : Binding.putter : (Monad.guard (entersAttacking t f) *> [Binding.attackingCreature])),
        Set.empty
      )
    Batching.OneOrMore -> (Set.singleton Binding.became, Set.empty)

-- Does an Enters trigger name ONE entrant that its Filter requires to be
-- attacking? Only a conjunct proves it: under Or or Not a match need not be
-- attacking.
entersAttacking :: EntersTrigger.EntersTrigger -> Filter.Type.Filter keyword -> Bool
entersAttacking t f =
  let requiresAttacking g = case g of
        Filter.Type.IsAttacking _ -> True
        Filter.Type.And gs -> Foldable.any requiresAttacking gs
        _ -> False
   in EntersTrigger.batching t == Batching.EachOccurrence && requiresAttacking f

-- CR 603.6a: entersSlots, stamped off the entry eventBindings was reached past.
entersBindings :: Map.Map ObjectId.ObjectId (BattlefieldCandidate.BattlefieldCandidate PC.ProjectedCharacteristics) -> GameState.GameState -> GameState.GameState -> EntersTrigger.EntersTrigger -> Moved.Moved -> Map.Map SlotName.SlotName Binding.Type.Binding
entersBindings board atEvent gs t moved =
  let entrant = ZoneChange.object (Moved.change moved)
   in case EntersTrigger.permanent t of
        ActingPermanent.Self -> maybe Map.empty (\x -> Binding.setAttachedHost x Map.empty) (Game.hostWithLastKnown entrant gs)
        ActingPermanent.Matching f -> case EntersTrigger.batching t of
          Batching.EachOccurrence ->
            maybe id Binding.setTriggerPlayer (Filter.controller =<< postEventView board atEvent gs entrant)
              . maybe id Binding.setPutter (Moved.putBy moved)
              . (if entersAttacking t f then Binding.setAttackingCreature entrant else id)
              $ Binding.setBecame entrant Map.empty
          Batching.OneOrMore -> Binding.setBecameGroup (Seq.singleton entrant) Map.empty

-- CR 601.2c / 603.2c: the slots a becomes-targeted trigger binds, as (on every
-- match, only sometimes). `triggerPlayer` is the targeting object's controller
-- as it targeted, off the event and not the object, so a spell countered or
-- stolen since changes nothing (CR 702.21a) (Leyline of Combustion's scenario).
--
-- A Matching subject per permanent adds the permanent, only sometimes when the
-- subject also admits a player. A Self subject is the bearer, and a OneOrMore
-- batch's trigger event is the whole announcement.
becomesTargetedSlots :: BecomesTargetedTrigger.BecomesTargetedTrigger -> (Set.Set SlotName.SlotName, Set.Set SlotName.SlotName)
becomesTargetedSlots c =
  let subject = BecomesTargetedTrigger.subject c
      targeting = Set.fromList [Binding.targetingObject, Binding.triggerPlayer]
   in case (BecomesTargetedTrigger.batching c, TargetedSubject.permanentOf subject) of
        (Batching.OneOrMore, _) -> (targeting, Set.empty)
        (Batching.EachOccurrence, Nothing) -> (targeting, Set.empty)
        (Batching.EachOccurrence, Just ActingPermanent.Self) -> (targeting, Set.empty)
        (Batching.EachOccurrence, Just (ActingPermanent.Matching _))
          | Maybe.isJust (TargetedSubject.playerOf subject) -> (targeting, Set.singleton Binding.became)
          | otherwise -> (Set.insert Binding.became targeting, Set.empty)

-- CR 601.2c / 603.2c: becomesTargetedSlots, stamped off the announcement
-- eventBindings was reached past.
becomesTargetedBindings :: BecomesTargetedTrigger.BecomesTargetedTrigger -> BecameTarget.BecameTarget -> Map.Map SlotName.SlotName Binding.Type.Binding
becomesTargetedBindings c t =
  Binding.setTargetingObject (BecameTarget.source t)
    . Binding.setTriggerPlayer (BecameTarget.controller t)
    $ case (BecomesTargetedTrigger.batching c, TargetedSubject.permanentOf (BecomesTargetedTrigger.subject c)) of
      (Batching.OneOrMore, _) -> Map.empty
      (Batching.EachOccurrence, Nothing) -> Map.empty
      (Batching.EachOccurrence, Just ActingPermanent.Self) -> Map.empty
      (Batching.EachOccurrence, Just (ActingPermanent.Matching _)) -> maybe Map.empty (\x -> Binding.setBecame x Map.empty) (Recipient.objectOf (BecameTarget.targeted t))

-- CR 708.7 / 603.2: the slots a turned-face-up trigger binds, as (on every
-- match, only sometimes). A Self subject's empty floor is DELIBERATE, the
-- permanent being the bearer (Parun.TriggerSpec). Its X (CR 702.37f / 702.168e)
-- is bound only when the cost that turned it up had one, never when an effect
-- turned it up.
turnedFaceUpSlots :: ActingPermanent.ActingPermanent -> (Set.Set SlotName.SlotName, Set.Set SlotName.SlotName)
turnedFaceUpSlots subject = case subject of
  ActingPermanent.Self -> (Set.empty, Set.singleton Binding.variableX)
  ActingPermanent.Matching _ -> (Set.fromList [Binding.became, Binding.triggerPlayer], Set.empty)

-- CR 603.6c: the slots a leaves-the-battlefield trigger binds, as (on every
-- match, for some departures only), by subject and destination.
--
-- CR 603.10a's departed permanent for a bystander or bound subject: the
-- permanent as it last existed, which only CR 608.2h still answers for. Beside
-- it, CR 400.3's OWNER under `triggerPlayer`, always found: the zone-change
-- funnel files CR 608.2h's record in the same write that deletes the id. A Self
-- subject needs neither.
--
-- CR 400.7e's new object (`became`) is on the floor where every named
-- destination is public (CR 400.2), and only sometimes where the trigger admits
-- a hidden one or any departure at all (CR 603.6c's leaving the game reaches no
-- zone).
--
-- For an Attached subject `became` is instead CR 400.7f's: the AURA's own
-- incarnation in its owner's graveyard, on the floor where a destination is
-- named and sometimes where none is, since CR 800.4a can take the Aura from the
-- game with its host. The host's CR 400.7e arrival is `departedCard` there. An
-- EQUIPMENT bearer is over-claimed `became`: CR 704.5n leaves it standing, and
-- this per-CONDITION classification cannot see the bearer's subtypes. No
-- printed Equipment reads the slot there.
--
-- Nothing for a Haunted subject: CR 702.55b's ability speaks about the creature
-- it HAUNTS.
--
-- A OneOrMore batch binds each as a GROUP that batchBindings joins (CR 603.2c),
-- and only for a bystander subject; a singular slot would name one of several.
leavesSlots :: LeavesTrigger.LeavesTrigger -> (Set.Set SlotName.SlotName, Set.Set SlotName.SlotName)
leavesSlots t =
  let destinations = LeavesTrigger.destinations t
      public = fmap (not . Game.isHiddenZone . OwnedZone.zone) (Set.toList destinations)
      arrival slot
        | not (Foldable.null public) && Foldable.and public = (Set.singleton slot, Set.empty)
        | Foldable.null public || Foldable.or public = (Set.empty, Set.singleton slot)
        | otherwise = (Set.empty, Set.empty)
      (becameAlways, becameSometimes) = arrival Binding.became
      bystander = (Set.union (Set.fromList [Binding.departedPermanent, Binding.triggerPlayer]) becameAlways, becameSometimes)
      batch = (Set.insert Binding.departedPermanent becameAlways, becameSometimes)
   in if LeavesTrigger.batching t == Batching.OneOrMore
        then case LeavesTrigger.permanent t of
          LeavingPermanent.Matching _ -> batch
          LeavingPermanent.Bound _ -> batch
          LeavingPermanent.Chosen -> batch
          LeavingPermanent.Self -> (Set.empty, Set.empty)
          LeavingPermanent.Attached -> (Set.empty, Set.empty)
          LeavingPermanent.Haunted -> (Set.empty, Set.empty)
        else case LeavesTrigger.permanent t of
          LeavingPermanent.Haunted -> (Set.empty, Set.empty)
          LeavingPermanent.Attached ->
            let (always, sometimes) = arrival Binding.departedCard
             in if Set.null destinations
                  then (Set.insert Binding.departedPermanent always, Set.insert Binding.became sometimes)
                  else (Set.union (Set.fromList [Binding.became, Binding.departedPermanent]) always, sometimes)
          LeavingPermanent.Self -> arrival Binding.became
          LeavingPermanent.Matching _ -> bystander
          LeavingPermanent.Bound _ -> bystander
          LeavingPermanent.Chosen -> bystander

-- CR 603.6c: leavesSlots, stamped. `bearerBecame` is the bearer's own CR 400.7f
-- arrival, which an Attached subject binds as `became` in place of the event's
-- arrivals.
leavesBindings :: GameState.GameState -> Maybe ObjectId.ObjectId -> LeavesTrigger.LeavesTrigger -> GameEvent.GameEvent -> Map.Map SlotName.SlotName Binding.Type.Binding
leavesBindings gs bearerBecame t event =
  let aura = maybe Map.empty (\x -> Binding.setBecame x Map.empty) bearerBecame
      arrival slot m
        | Game.isHiddenZone (ZoneChange.to (Moved.change m)) = id
        | otherwise = setArrivals slot (Moved.arrivals m)
      departed oid = maybe id (Binding.setTriggerPlayer . LastKnown.owner) (Game.lastKnownOf oid gs) . Binding.setDepartedPermanent oid
      arrivals m
        | Game.isHiddenZone (ZoneChange.to (Moved.change m)) = id
        | otherwise = Binding.setBecameGroup (Moved.arrivals m)
      group oid = Map.singleton Binding.departedPermanent (Binding.toObjects (Seq.singleton oid))
   in if LeavesTrigger.batching t == Batching.OneOrMore
        then case (LeavesTrigger.permanent t, event) of
          (LeavingPermanent.Self, _) -> Map.empty
          (LeavingPermanent.Attached, _) -> Map.empty
          (LeavingPermanent.Haunted, _) -> Map.empty
          (_, GameEvent.Moved m) -> arrivals m (group (ZoneChange.departed (Moved.change m)))
          (_, GameEvent.LeftTheGame l) -> group (LeftTheGame.object l)
          _ -> Map.empty
        else case (LeavesTrigger.permanent t, event) of
          (LeavingPermanent.Haunted, _) -> Map.empty
          (LeavingPermanent.Attached, GameEvent.Moved m) -> Binding.setDepartedPermanent (ZoneChange.departed (Moved.change m)) (arrival Binding.departedCard m aura)
          (LeavingPermanent.Attached, GameEvent.LeftTheGame l) -> Binding.setDepartedPermanent (LeftTheGame.object l) aura
          (LeavingPermanent.Self, GameEvent.Moved m) -> arrival Binding.became m Map.empty
          (LeavingPermanent.Self, _) -> Map.empty
          (_, GameEvent.Moved m) -> departed (ZoneChange.departed (Moved.change m)) (arrival Binding.became m Map.empty)
          (_, GameEvent.LeftTheGame l) -> departed (LeftTheGame.object l) Map.empty
          _ -> Map.empty

-- CR 508.3b / 508.3e: the creatures declared attacking the event's target, for
-- CR 508.3e only the attacking player's, and only those the trigger's count
-- admits.
attackedBy :: Map.Map ObjectId.ObjectId (BattlefieldCandidate.BattlefieldCandidate PC.ProjectedCharacteristics) -> GameState.GameState -> GameState.GameState -> ObjectId.ObjectId -> PlayerId.PlayerId -> AttackedTrigger.AttackedTrigger -> BecameAttacked.BecameAttacked -> Seq.Seq ObjectId.ObjectId
attackedBy board atEvent gs bearer you t (BecameAttacked.MkBecameAttacked attacker target) =
  let admits oid d =
        AttackerDeclared.target d == target
          && (Maybe.isNothing (AttackedTrigger.attacker t) || AttackerDeclared.attackingPlayer d == attacker)
          && maybe True (\count -> admitsAttacker board atEvent gs bearer you (AttackCount.filter count) oid) (AttackedTrigger.attackers t)
   in Seq.fromList (Map.keys (Map.filterWithKey admits (declarations gs)))

-- CR 508.1b: the players these creatures were declared attacking, one attacking
-- a planeswalker or battle adding none. Off the declaration, so a creature that
-- has left combat still counts.
playersAttackedBy :: GameState.GameState -> Seq.Seq ObjectId.ObjectId -> Set.Set PlayerId.PlayerId
playersAttackedBy gs oids =
  let attacked d = case AttackerDeclared.target d of
        AttackTarget.OfPlayer player -> Set.singleton player
        AttackTarget.OfPlaneswalker _ -> Set.empty
        AttackTarget.OfBattle _ -> Set.empty
   in foldMap attacked (Map.restrictKeys (declarations gs) (Set.fromList (Foldable.toList oids)))

-- Count.declaredThisCombat, keyed by the creature.
declarations :: GameState.GameState -> Map.Map ObjectId.ObjectId AttackerDeclared.AttackerDeclared
declarations gs = Map.fromList (fmap (\d -> (AttackerDeclared.attacker d, d)) (Count.declaredThisCombat gs))

-- CR 508.3: attackSlots, stamped. A Source subject binds no "that player":
-- the match has already pinned the attacked to the bearer.
attackBindings :: Map.Map ObjectId.ObjectId (BattlefieldCandidate.BattlefieldCandidate PC.ProjectedCharacteristics) -> GameState.GameState -> GameState.GameState -> ObjectId.ObjectId -> PlayerId.PlayerId -> AttackTrigger.AttackTrigger -> GameEvent.GameEvent -> Map.Map SlotName.SlotName Binding.Type.Binding
attackBindings board atEvent gs bearer you trigger event = case (trigger, event) of
  (AttackTrigger.Attacker _, GameEvent.AttackerDeclared d) ->
    Binding.setTriggerPlayer (AttackerDeclared.defender d) (Binding.setAttackingCreature (AttackerDeclared.attacker d) Map.empty)
  (AttackTrigger.Attacked t, GameEvent.BecameAttacked payload@(BecameAttacked.MkBecameAttacked attacker target)) ->
    let attacked = case (AttackedTrigger.attacked t, target) of
          (AttackedSubject.Source, _) -> id
          (_, AttackTarget.OfPlayer player) -> Binding.setTriggerPlayer player
          _ -> id
        attacking = maybe id (const (Binding.setAttackingPlayer attacker)) (AttackedTrigger.attacker t)
     in attacking (attacked (Binding.setAttackingCreatures (attackedBy board atEvent gs bearer you t payload) Map.empty))
  (AttackTrigger.Declaration t, GameEvent.AttackersDeclared attacker) -> case DeclarationTrigger.attackers t of
    Nothing -> Binding.setAttackingPlayer attacker Map.empty
    Just count ->
      let admitted = admittedAttackers board atEvent gs bearer you (AttackCount.filter count) (declaringFor gs bearer you t attacker)
       in Binding.setAttackingPlayer attacker . Binding.setAttackingCreatures admitted $ Binding.setAttackedPlayers (playersAttackedBy gs admitted) Map.empty
  -- The whole band, whoever controls its members.
  (AttackTrigger.Banded _, GameEvent.BandDeclared members) -> Binding.setAttackingCreatures (Seq.fromList (Set.toList members)) Map.empty
  (AttackTrigger.Unblocked t, GameEvent.AttackerUnblocked u) -> case UnblockedTrigger.batching t of
    Batching.EachOccurrence -> Binding.setTriggerPlayer (AttackerUnblocked.defender u) (Binding.setAttackingCreature (AttackerUnblocked.attacker u) Map.empty)
    -- The controller off the sample the matcher read the Filter through,
    -- which batchPartition splits by.
    Batching.OneOrMore -> maybe id Binding.setAttackingPlayer (Filter.controller =<< postEventView board atEvent gs (AttackerUnblocked.attacker u)) Map.empty
  _ -> Map.empty

-- CR 508.5 / 802.2a: `moved`, reselected (CR 508.7), are now attacking `seat`
-- or a permanent of theirs, so each ability on the stack that one of them
-- triggered by attacking has `seat` as its "defending player" (Portal Mage's
-- ruling of 2017-08-25). Only the stack: an attack's triggers are on it before
-- anything can resolve and reselect.
--
-- Unprinted: a blocked or unblocked attacker's trigger would need the same of
-- an attack reselected after blockers are declared.
reseatDefendingPlayer :: Set.Set ObjectId.ObjectId -> PlayerId.PlayerId -> GameState.GameState -> GameState.GameState
reseatDefendingPlayer moved seat gs =
  let reseat obj = case Object.source obj of
        Source.OfTrigger triggered
          | namesDefendingPlayer (TriggeredAbility.condition (TriggeredAbilitySource.ability triggered)),
            Foldable.any (not . Set.disjoint moved) (Map.lookup Binding.attackingCreature (Binding.slotObjects (Object.bindings obj))) ->
              obj {Object.bindings = Binding.setTriggerPlayer seat (Object.bindings obj)}
        _ -> obj
   in gs {GameState.objects = Foldable.foldl' (flip (Map.adjust reseat)) (GameState.objects gs) (TurnRegisters.stack (GameState.turn gs))}

-- Whether attackBindings' "that player" is CR 508.5's defending player, who
-- moves with the attack. A trigger on attacking a PLAYER (CR 508.3a) names the
-- one announced instead (CR 508.7a; Kaalia of the Vast's ruling, 2020-08-07).
-- The AnyOf and Permanent arms are regression fences: no card reading "that
-- player" writes either.
namesDefendingPlayer :: TriggerCondition.TriggerCondition -> Bool
namesDefendingPlayer condition = case condition of
  TriggerCondition.AnyOf conditions -> Foldable.any namesDefendingPlayer conditions
  TriggerCondition.Attacks (AttackTrigger.Attacker t) -> case AttackerTrigger.target t of
    AttackerTarget.AnyTarget -> True
    AttackerTarget.Permanent _ -> True
    AttackerTarget.Defending _ -> False
    AttackerTarget.PlayerWho _ -> False
  _ -> False

-- CR 508.3: the creatures whose attacking was `event`, as `condition` reads it.
-- None for CR 508.3f's "attacks and isn't blocked", whose event is the
-- declaration of blockers
-- (docs/decisions/which-abilities-a-creature-attacking-causes-to-trigger.md).
attackCausers :: Map.Map ObjectId.ObjectId (BattlefieldCandidate.BattlefieldCandidate PC.ProjectedCharacteristics) -> GameState.GameState -> GameState.GameState -> ObjectId.ObjectId -> PlayerId.PlayerId -> TriggerCondition.TriggerCondition -> GameEvent.GameEvent -> Set.Set ObjectId.ObjectId
attackCausers board atEvent gs bearer you condition event = case condition of
  TriggerCondition.AnyOf conditions -> foldMap (\each -> attackCausers board atEvent gs bearer you each event) conditions
  TriggerCondition.Attacks trigger -> case (trigger, event) of
    (AttackTrigger.Attacker _, GameEvent.AttackerDeclared d) -> Set.singleton (AttackerDeclared.attacker d)
    (AttackTrigger.Attacked t, GameEvent.BecameAttacked payload) -> Set.fromList (Foldable.toList (attackedBy board atEvent gs bearer you t payload))
    (AttackTrigger.Declaration t, GameEvent.AttackersDeclared attacker) ->
      Set.fromList (Foldable.toList (admittedAttackers board atEvent gs bearer you (maybe (Filter.Type.And []) AttackCount.filter (DeclarationTrigger.attackers t)) (declaringFor gs bearer you t attacker)))
    (AttackTrigger.Banded count, GameEvent.BandDeclared members) -> Set.filter (admitsAttacker board atEvent gs bearer you (AttackCount.filter count)) members
    _ -> Set.empty
  _ -> Set.empty

-- CR 400.7e's arrival under `slot`; for a melded permanent the effect finds
-- both cards (CR 713.8c).
--
-- ONE arrival is bound as a recipient, TWO OR MORE as a GROUP. An ObjectRef
-- reads either (Parun.Engine.Resolve.Slots.objectRefObjects), while a bare
-- SlotName read through Parun.Engine.Resolve.Slots.legalOne reads only the
-- recipient. That reader hangs on a Matching Enters, which cannot split: only a
-- battlefield DEPARTURE can (CR 713.8), and its readers reach the whole group.
--
-- No arrival here is a CR 903.9c command-zone component: that split happens
-- only for a move to a hand or a library (CR 903.9b), where the callers bind
-- nothing. A CR 731.3e split's cards ARE here, in whatever zone each was sent
-- (CR 731.3c).
setArrivals :: SlotName.SlotName -> Seq.Seq ObjectId.ObjectId -> Map.Map SlotName.SlotName Binding.Type.Binding -> Map.Map SlotName.SlotName Binding.Type.Binding
setArrivals slot arrived = Map.insert slot $ case arrived of
  only :<| Seq.Empty -> Binding.toObject only
  every -> Binding.toObjects every

-- An activation's bindings, AbilityActivated's and AbilityWatch's alike.
eventBindingsOfActivation :: AbilityWasActivated.AbilityWasActivated -> Map.Map SlotName.SlotName Binding.Type.Binding
eventBindingsOfActivation activated =
  Binding.setTriggerPlayer (AbilityWasActivated.player activated) (Binding.setBecame (AbilityWasActivated.source activated) (maybe id Binding.setThatAbility (AbilityWasActivated.ability activated) (Binding.setLifePaid (AbilityWasActivated.lifePaid activated) (Binding.setSacrificed (AbilityWasActivated.sacrificed activated) Map.empty))))

-- An AbilityWatch watcher's bindings off a triggered ability's record: the
-- watched ability's source under CR 400.7e's slot, its controller (CR 603.3a), and
-- the ability itself where the record names its stack object.
watchedAbilityBindings :: AbilityTriggered.AbilityTriggered -> Map.Map SlotName.SlotName Binding.Type.Binding
watchedAbilityBindings record = case AbilityTriggered.source record of
  TriggerSource.Sourceless -> Map.empty
  TriggerSource.OfObject source -> maybe id Binding.setThatAbility (AbilityTriggered.stackObject record) (Binding.setBecame source (Binding.setTriggerPlayer (AbilityTriggered.controller record) Map.empty))

-- The slots eventBindings stamps for EVERY event a condition admits: the floor.
-- The card lint reads it (Parun.AbilitySlotLintSpec's "every slot a triggered
-- ability reads"): an effect naming a slot its condition does not bind would
-- place its trigger, miss the lookup and silently do nothing.
--
-- Exhaustive with no wildcard: defaulting a new CONDITION to "binds nothing"
-- would silently un-lint whatever slot it binds.
--
-- A parallel statement of eventBindings, kept in agreement by a test
-- (Parun.LeavesTriggerSpec's "names exactly the keys"): deriving it would mean
-- fabricating a GameEvent per condition. It classifies a CR 603 trigger
-- condition, never an ability's payload.
eventBindingSlots :: TriggerCondition.TriggerCondition -> Set.Set SlotName.SlotName
eventBindingSlots cond = case cond of
  -- CR 309.4c names only the room, which is in the condition.
  TriggerCondition.RoomEntered _ -> Set.empty
  -- The acting player. CR 701.68c's "blighted creature" is not this condition's
  -- to bind: the INSTRUCTING effect binds it (Parun.Types.Blight). A counted
  -- act binds its count too.
  TriggerCondition.PlayerActs t | Set.member (PlayerActed.action (PlayerActsTrigger.acted t)) Game.cardedActions -> Set.fromList [Binding.triggerPlayer, Binding.eventAmount, Binding.became]
  TriggerCondition.PlayerActs t | Set.member (PlayerActed.action (PlayerActsTrigger.acted t)) Game.countedActions -> Set.fromList [Binding.triggerPlayer, Binding.eventAmount]
  TriggerCondition.PlayerActs _ -> Set.singleton Binding.triggerPlayer
  -- CR 603.9's loser, Sengir, the Dark Baron's "that player's life total".
  TriggerCondition.PlayerLosesGame _ -> Set.singleton Binding.triggerPlayer
  -- CR 305.1's player and the land.
  TriggerCondition.PlayerPlaysLand _ -> Set.fromList [Binding.castSpell, Binding.triggerPlayer]
  -- CR 702.170a names an object, but Aloe Alchemist does not point at it.
  TriggerCondition.SelfBecomesPlotted -> Set.empty
  -- Under Self the actor IS the bearer (CR 113.7a), CR 701.43d's linked "it"
  -- included. A OneOrMore batch names no one actor.
  TriggerCondition.PermanentActs (PermanentActsTrigger.MkPermanentActsTrigger (PermanentActed.MkPermanentActed _ (ActingPermanent.Matching _) _ _ _ _) Batching.EachOccurrence) -> Set.singleton Binding.became
  TriggerCondition.PermanentActs _ -> Set.empty
  -- Empty as a floor: CR 701.62b fires even where nothing was put into the
  -- graveyard.
  TriggerCondition.PlayerManifestsDread _ -> Set.empty
  TriggerCondition.PlayerFacesDilemma _ -> Set.empty
  -- CR 700.13's player, Tarnation's "they".
  TriggerCondition.PlayerCommitsCrime _ -> Set.singleton Binding.triggerPlayer
  TriggerCondition.PlayerExpends _ -> Set.empty
  -- "The amount of mana they paid"; a cost declined has none.
  TriggerCondition.CostAnswered t -> if Maybe.isNothing (CostAnsweredTrigger.declined t) then Set.singleton Binding.eventAmount else Set.empty
  TriggerCondition.PlacesSticker _ -> Set.singleton Binding.became
  -- CR 706.2's number, on every event the condition admits (eventBindings' arm),
  -- and what a roll to visit is always rolled for.
  TriggerCondition.PlayerRollsResult t
    | RollTrigger.roll t == RollKind.ToVisit -> Set.fromList [Binding.eventAmount, Binding.rolledToVisit]
    | otherwise -> Set.singleton Binding.eventAmount
  TriggerCondition.Visit -> Set.empty
  TriggerCondition.ChaosEnsues -> Set.empty
  TriggerCondition.DaytimeChanges _ -> Set.empty
  -- Both bound given a match, either one possibly to nobody.
  TriggerCondition.PlayersFinishVoting -> Set.fromList [Binding.votedWithYou, Binding.votedOtherwise]
  TriggerCondition.GameBegins -> Set.empty
  TriggerCondition.PlayerRollsPlanarDie _ -> Set.empty
  -- CR 701.32b's scheme; a Self one is the bearer (CR 113.7a).
  TriggerCondition.TurnedUpOffDeck subject -> case subject of
    ActingPermanent.Self -> Set.empty
    ActingPermanent.Matching _ -> Set.singleton Binding.became
  TriggerCondition.SelfPlaneswalkedAwayFrom -> Set.empty
  TriggerCondition.FlipsCoin _ -> Set.empty
  -- CR 701.3a / 701.3d. A Host end's bearer is the host, and the attachment has
  -- no printed reader, so it is empty DELIBERATELY. The host is guaranteed
  -- because matchesTrigger declines a player host outright. A Neither end's
  -- bearer is neither object, so both earn a slot.
  TriggerCondition.AttachmentChanges (AttachmentTrigger.MkAttachmentTrigger end direction _) -> case (end, direction) of
    (AttachmentEnd.Host, _) -> Set.empty
    (AttachmentEnd.Attachment, AttachDirection.Attaches) -> Set.singleton Binding.attachedHost
    (AttachmentEnd.Attachment, AttachDirection.Unattaches) -> Set.singleton Binding.unattachedHost
    (AttachmentEnd.Neither _, AttachDirection.Attaches) -> Set.fromList [Binding.attachingObject, Binding.attachedHost]
    (AttachmentEnd.Neither _, AttachDirection.Unattaches) -> Set.fromList [Binding.attachingObject, Binding.unattachedHost]
  TriggerCondition.Enters t -> fst (entersSlots t)
  -- CR 603.2b names the active player, who need not be CR 109.5's "you".
  TriggerCondition.StepBegins {} -> Set.singleton Binding.triggerPlayer
  -- CR 603.8: a state trigger matches a game STATE, so no event contributes
  -- anything to one.
  TriggerCondition.StateIs _ -> Set.empty
  TriggerCondition.DealsDamage watched -> fst (damageSlots watched)
  -- CR 120.3's amount and recipient, and per occurrence CR 120.1's source.
  TriggerCondition.IsDealtDamage watched -> case PermanentIsDealtDamage.batching watched of
    Batching.EachOccurrence -> Set.fromList [Binding.became, Binding.combatDamager, Binding.eventAmount]
    Batching.OneOrMore
      | PermanentIsDealtDamage.wholeBatch watched -> Set.singleton Binding.eventAmount
      | otherwise -> Set.fromList [Binding.became, Binding.eventAmount]
  -- The damaged player only where no planeswalker can stand in for one.
  TriggerCondition.PlayerIsDealtDamage watched
    | PlayerIsDealtDamage.orTheirPlaneswalkers watched || PlayerIsDealtDamage.batching watched == Batching.OneOrMore -> Set.singleton Binding.eventAmount
    | otherwise -> Set.fromList [Binding.eventAmount, Binding.triggerPlayer]
  -- CR 603.2c splits a CR 510.2 step by the damagers' controller and the
  -- damaged player, so every member of an occurrence shares both. Under "or
  -- battle" the damaged player is bound only sometimes.
  TriggerCondition.PermanentsDealDamageToPlayer p ->
    Set.fromList
      ( [Binding.combatDamagers, Binding.eventAmount]
          <> ( do
                 Monad.guard (not (PermanentsDealDamageToPlayer.anyController p))
                 [Binding.damagersController]
             )
          <> (Monad.guard (not (PermanentsDealDamageToPlayer.orBattle p)) *> [if PermanentsDealDamageToPlayer.oneOrMorePlayers p then Binding.damagedPlayers else Binding.triggerPlayer])
      )
  -- CR 726.2 / 727.2: unconditional given a match, which admits only a creature
  -- in the event's sample, whose view always carries its controller.
  TriggerCondition.CreatureDealtCombatDamageToMonarch _ -> Set.singleton Binding.triggerSource
  TriggerCondition.CreaturesDealtCombatDamageToInitiative -> Set.fromList [Binding.triggerSource, Binding.damagersController]
  -- CR 727.2's taker is the ability's controller.
  TriggerCondition.PlayerTookInitiative -> Set.empty
  -- CR 702.94a's revealed card is the bearer, and its revealer the ability's
  -- controller (CR 113.8).
  TriggerCondition.SelfRevealedForMiracle -> Set.empty
  -- CR 607.2h's revealed card is not the bearer.
  TriggerCondition.RevealedThisWay _ -> Set.fromList [Binding.revealedThisWay, Binding.triggerPlayer]
  -- A Self discard's card is the bearer, and its discarder the controller.
  TriggerCondition.Discards trigger -> case (DiscardTrigger.subject trigger, DiscardTrigger.batching trigger) of
    (DiscardSubject.Discarder _, Batching.OneOrMore) -> Set.fromList [Binding.triggerPlayer, Binding.eventAmount, Binding.became]
    (DiscardSubject.Self, Batching.OneOrMore) -> Set.singleton Binding.eventAmount
    (DiscardSubject.Discarder _, Batching.EachOccurrence) -> Set.fromList [Binding.triggerPlayer, Binding.became]
    (DiscardSubject.Self, Batching.EachOccurrence) -> Set.empty
  TriggerCondition.Mills t -> millSlots t
  -- CR 121.1's drawing player, and the card drawn where it is described.
  TriggerCondition.PlayerDrawsNthCard t -> Set.insert Binding.triggerPlayer (if Maybe.isJust (PlayerDrawsNthCard.card t) then Set.singleton Binding.handArrival else Set.empty)
  TriggerCondition.Attacks t -> attackSlots t
  TriggerCondition.Leaves t -> fst (leavesSlots t)
  -- CR 509.3: guaranteed, since every such event carries both ids and
  -- matchesTrigger has already read the named creature's Filter. A OneOrMore
  -- batch stamps nothing.
  TriggerCondition.Blocks (BlockTrigger.MkBlockTrigger role _ count _ batching _) -> case batching of
    Batching.EachOccurrence -> blockSlots role count
    Batching.OneOrMore -> Set.empty
  TriggerCondition.LeavesZone t -> fst (leavesZoneSlots t)
  TriggerCondition.PutIntoZone t -> putIntoZoneSlots t
  -- Who controlled what was countered (CR 109.4). A card that says "exile it
  -- instead" must bind `became` here, for CR 400.7e's countered card in its
  -- owner's graveyard. A countered ability has no card (CR 405.1).
  TriggerCondition.Countered _ -> Set.singleton Binding.triggerPlayer
  -- CR 615.13's amount, which the event always carries.
  TriggerCondition.DamageToPlayerPrevented _ -> Set.singleton Binding.eventAmount
  -- CR 615.13's amount and CR 120.1's sources, which the event always carries.
  TriggerCondition.SelfPreventsDamage _ -> Set.fromList [Binding.eventAmount, Binding.preventedDamageSource]
  -- Nothing: "it" is the bearer, which every printing's payload names as itself.
  TriggerCondition.SelfRegenerates -> Set.empty
  -- CR 119.3's amount and the changing player, which both life events carry. A
  -- batch binds nothing: one CR 608.2f batch may hold a change for every seat,
  -- each its own number.
  TriggerCondition.LifeChanges lifeTrigger -> case LifeTrigger.batching lifeTrigger of
    Batching.EachOccurrence -> Set.fromList [Binding.eventAmount, Binding.triggerPlayer]
    Batching.OneOrMore -> Set.empty
  -- The object only where it is one permanent and not the bearer; where the
  -- holder admits players too, eventBindingSlotsSometimes claims it. A batch
  -- binds none: a printing whose payload said "it" would refute this. The kinds
  -- only where no player's counters can match.
  TriggerCondition.CountersChange counterTrigger ->
    let object = case (CounterTrigger.holder counterTrigger, CounterTrigger.grouping counterTrigger) of
          (CounterHolder.Permanent {}, CounterGrouping.EachCounter) | not (watchesPlayers counterTrigger) -> Set.singleton Binding.became
          (CounterHolder.Permanent {}, CounterGrouping.EachPermanent) | not (watchesPlayers counterTrigger) -> Set.singleton Binding.became
          (CounterHolder.Permanent {}, CounterGrouping.EachCounter) | watchesOnlyPlayers counterTrigger -> Set.singleton Binding.triggerPlayer
          (CounterHolder.Permanent {}, CounterGrouping.EachPermanent) | watchesOnlyPlayers counterTrigger -> Set.singleton Binding.triggerPlayer
          _ -> Set.empty
        amount = case CounterTrigger.grouping counterTrigger of
          CounterGrouping.EachCounter -> Set.empty
          _ -> Set.singleton Binding.eventAmount
        kinds = if watchesPlayers counterTrigger then Set.empty else Set.singleton Binding.thoseKinds
        putter = if heldByPutter counterTrigger then Set.singleton Binding.putter else Set.empty
        takers = case CounterTrigger.motion counterTrigger of
          CounterMotion.TakenOff _ -> Set.singleton Binding.counterTakers
          _ -> Set.empty
     in object <> amount <> kinds <> putter <> takers
  TriggerCondition.SelfBecomesClassLevel _ -> Set.empty
  TriggerCondition.TrackerChanges watched -> case TrackerTrigger.place watched of
    TrackerPlace.OfPlayer _ -> Set.singleton Binding.triggerPlayer
    TrackerPlace.Numbered _ -> Set.empty
    TrackerPlace.Worded _ -> Set.empty
  -- CR 709.5h's permanent is the bearer (CR 113.7a). The HALF is not bound: no
  -- printing says "that door".
  TriggerCondition.SelfHalfUnlocked _ -> Set.empty
  -- CR 709.5i's permanent need not be the bearer, but no printing reads it and
  -- eventBindings stamps nothing, so claiming a slot would promise one never
  -- filled.
  TriggerCondition.RoomFullyUnlocked _ -> Set.empty
  -- The INTERSECTION: a slot only one branch binds would be looked up on an
  -- event the other matched, silently doing nothing. The empty list matches no
  -- event, and no card writes one (Parun.CardSpec's modal lint).
  TriggerCondition.AnyOf conditions -> case fmap eventBindingSlots conditions of
    [] -> Set.empty
    slots : rest -> Foldable.foldl' Set.intersection slots rest
  TriggerCondition.CausedBy narrowed -> Set.insert Binding.causingController (eventBindingSlots (CausedBy.condition narrowed))
  TriggerCondition.TurnedFaceUp trigger -> fst (turnedFaceUpSlots (TurnedFaceUpTrigger.permanent trigger))
  -- CR 701.27f: a Self subject is the bearer (CR 113.7a), and the face it
  -- turned into is a NAME, not an object for a slot to hold.
  TriggerCondition.Transforms t -> case TransformTrigger.permanent t of
    ActingPermanent.Self -> Set.empty
    ActingPermanent.Matching _ -> Set.singleton Binding.became
  TriggerCondition.FaceDownPermanentLeavesRevealed -> Set.empty
  -- A deliberate empty: Valeron Wardens names no "it". A card that did would
  -- take CR 400.7e's slot, since CR 113.7a's source names the watcher.
  TriggerCondition.PermanentBecomesDesignated {} -> Set.empty
  -- CR 702.134c: neither the mentor nor the mentored creature is the bearer,
  -- and every Mentored event carries both.
  TriggerCondition.AttachedCreatureMentors -> Set.singleton Binding.mentoredCreature
  TriggerCondition.BecomesTapState watched -> case BecomesTapState.batching watched of
    Batching.EachOccurrence
      | BecomesTapState.status watched == TapState.Tapped && Maybe.isNothing (BecomesTapState.paying watched) -> Set.fromList [Binding.tappedPermanent, Binding.triggerPlayer]
      | otherwise -> Set.singleton (Binding.tapStatePermanent (BecomesTapState.status watched))
    Batching.OneOrMore -> Set.singleton Binding.eventAmount
  TriggerCondition.TappedForMana t -> case TappedForManaTrigger.permanent t of
    TappedPermanent.Attached -> Set.fromList [Binding.manaSource, Binding.producedMana]
    TappedPermanent.Matching _ -> Set.fromList [Binding.manaSource, Binding.producedMana, Binding.triggerPlayer]
  -- A deliberate empty: Caged Sun's "that color" is the bearer's chosen color,
  -- and it names no source. A card that did would take manaSource.
  TriggerCondition.AbilityAddsMana {} -> Set.empty
  -- No manaSource: the permanent is the bearer.
  TriggerCondition.SelfManaAbilityResolves -> Set.singleton Binding.eventAmount
  -- CR 702.110b: the exploited creature need not be the bearer, and every
  -- GameEvent.Exploited carries it.
  TriggerCondition.Exploits {} -> Set.singleton Binding.exploitedCreature
  -- CR 702.122e's crewers; on the crewer's side the Vehicle (CR 702.122b), the
  -- Mount (CR 702.171c) or the permanent stationed (CR 702.184a), and the
  -- crewer.
  TriggerCondition.Crews role -> case role of
    CrewRole.Vehicle _ -> Set.singleton Binding.crewers
    CrewRole.Crewer _ -> Set.fromList [Binding.crewedOrSaddled, Binding.tappedPermanent]
    CrewRole.Enlister _ -> Set.singleton Binding.tappedPermanent
  -- CR 701.21a's sacrificing player and CR 603.10a's departed permanent.
  -- CR 400.7e's new object is NOT guaranteed, so eventBindingSlotsSometimes
  -- claims it.
  TriggerCondition.PermanentSacrificed t -> case SacrificeTrigger.batching t of
    Batching.EachOccurrence -> Set.fromList [Binding.departedPermanent, Binding.triggerPlayer]
    Batching.OneOrMore -> Set.fromList [Binding.eventAmount, Binding.triggerPlayer]
  -- A Self subject's is a deliberate empty: the spell is the BEARER and the
  -- caster CR 109.5's "you".
  TriggerCondition.SpellCast c -> case SpellCast.spell c of
    ActingPermanent.Self -> Set.empty
    ActingPermanent.Matching _ -> Set.fromList [Binding.castSpell, Binding.castSpellTargets, Binding.castSpellX, Binding.triggerPlayer]
  -- `thatAbility` is claimed though an activation that put nothing on the stack
  -- leaves it unbound (eventBindings' arm).
  TriggerCondition.AbilityActivated _ -> Set.fromList [Binding.became, Binding.thatAbility, Binding.triggerPlayer]
  TriggerCondition.PutOntoStack _ -> Set.fromList [Binding.castSpell, Binding.triggerPlayer]
  TriggerCondition.BecomesTargeted c -> fst (becomesTargetedSlots c)
  -- Guaranteed given a match, as eventBindings' arm argues. A Resolves record
  -- names no ability, which has left the stack (CR 608.2n).
  TriggerCondition.AbilityWatch watch -> case AbilityWatch.ability watch of
    WatchedAbility.SagaFinalChapter ChapterMoment.Triggers -> Set.fromList [Binding.became, Binding.thatAbility, Binding.triggerPlayer]
    WatchedAbility.SagaFinalChapter ChapterMoment.Resolves -> Set.fromList [Binding.became, Binding.triggerPlayer]
    WatchedAbility.CausedByOwnAttack -> Set.fromList [Binding.became, Binding.thatAbility, Binding.triggerPlayer]
    WatchedAbility.CausedByEntry _ -> Set.fromList [Binding.became, Binding.thatAbility, Binding.triggerPlayer]
    WatchedAbility.OfBearer _ -> Set.fromList [Binding.became, Binding.thatAbility, Binding.triggerPlayer]
  -- CR 726.1's newly crowned player. A per-CONDITION set cannot depend on the
  -- relation, so under You it is a second name for CR 109.5's "you".
  TriggerCondition.PlayerBecomesMonarch _ -> Set.singleton Binding.triggerPlayer
  -- Empty by decision: the permanent is the bearer, or the one the condition's
  -- own SLOT already names, or one no printed effect names. A card printing
  -- "that player" would earn a slot for the OTHER player; nothing prints one.
  TriggerCondition.ControlChanges _ -> Set.empty
  -- Admits no event. What a reflexive knows about the resolution that made it
  -- comes from CR 603.7c's captured environment.
  TriggerCondition.Reflexive -> Set.empty

-- CR 603.8: the slots a state trigger binds as it triggers, which has no event
-- for eventBindingSlots to read: a bystander subject's object under `became`.
--
-- Unprinted: a CausedBy around a state trigger, which would need its `became`
-- read through the wrapper; Parun.FilterPositionLintSpec's anyOfOffends rejects
-- it.
stateBindingSlots :: TriggerCondition.TriggerCondition -> Set.Set SlotName.SlotName
stateBindingSlots cond = case cond of
  TriggerCondition.StateIs (StateTrigger.MkStateTrigger (ActingPermanent.Matching _) _) -> Set.singleton Binding.became
  _ -> Set.empty

-- The slots eventBindings stamps for SOME of a condition's events and not all.
-- Only the card lint may read this, unioned with the floor: a card may name a
-- slot bound for some events, and finding nothing is what CR 400.7e prescribes.
-- And Parun.Engine.Event.Delayed.force, which fills both with nothing. Every
-- other reader wants the floor.
--
-- The slots that turn on GAME STATE instead (an Attached Leaves' CR 400.7f
-- arrival, a bystander Leaves' owner by CR 608.2h) the floor claims outright,
-- for the reasons leavesSlots gives.
--
-- A WILDCARD is safe here: defaulting to "nothing extra" only makes the lint
-- STRICTER (Parun.LeavesTriggerSpec's "together name every key").
eventBindingSlotsSometimes :: TriggerCondition.TriggerCondition -> Set.Set SlotName.SlotName
eventBindingSlotsSometimes cond = case cond of
  -- The host a Self entrant entered attached to: entersSlots has it.
  TriggerCondition.Enters t -> snd (entersSlots t)
  -- CR 400.7e's and CR 400.7f's proviso: leavesSlots has the whole of it.
  TriggerCondition.Leaves t -> snd (leavesSlots t)
  -- CR 400.7e's new object: a CR 614.1 replacement can leave the batch's table
  -- without the row, and delayedPending scans no batch.
  TriggerCondition.PermanentSacrificed t -> case SacrificeTrigger.batching t of
    Batching.EachOccurrence -> Set.singleton Binding.became
    Batching.OneOrMore -> Set.empty
  -- The mana spent, which only a paid PayGate.marks act carries.
  TriggerCondition.PermanentActs (PermanentActsTrigger.MkPermanentActsTrigger _ Batching.EachOccurrence) -> Set.singleton Binding.paidMana
  -- Whichever the event's recipient is.
  TriggerCondition.PlayerIsDealtDamage watched
    | PlayerIsDealtDamage.orTheirPlaneswalkers watched && PlayerIsDealtDamage.batching watched == Batching.EachOccurrence -> Set.fromList [Binding.became, Binding.triggerPlayer]
  -- A recipient's slot where the trigger names the other kind too.
  TriggerCondition.DealsDamage watched -> snd (damageSlots watched)
  -- Whichever was hit.
  TriggerCondition.PermanentsDealDamageToPlayer p
    | PermanentsDealDamageToPlayer.orBattle p -> if PermanentsDealDamageToPlayer.oneOrMorePlayers p then Set.singleton Binding.damagedPlayers else Set.fromList [Binding.triggerPlayer, Binding.became]
  -- Where a planeswalker also answers the subject.
  TriggerCondition.Attacks (AttackTrigger.Attacked t)
    | AttackedTrigger.attacked t /= AttackedSubject.Source,
      not (attacksPlayersAlone (AttackedTrigger.attacked t)) ->
        Set.singleton Binding.triggerPlayer
  -- Bound when the move a destination-free condition matched reached a hand.
  TriggerCondition.LeavesZone t -> snd (leavesZoneSlots t)
  -- CR 603.1b's branches disagreeing: the ceiling minus the floor, each branch
  -- contributing its own ceiling.
  --
  -- WHAT THIS COSTS THE CARD LINT: a payload reading a slot only one branch
  -- binds passes. A printing reads nothing, or each branch's slot together
  -- through PlayerRef.HoldersOfBound, an unbound slot adding nobody; a lone
  -- read is slack, not a hole.
  TriggerCondition.AnyOf conditions ->
    Set.difference
      (Set.unions (fmap (\c -> Set.union (eventBindingSlots c) (eventBindingSlotsSometimes c)) conditions))
      (eventBindingSlots cond)
  TriggerCondition.CausedBy narrowed -> eventBindingSlotsSometimes (CausedBy.condition narrowed)
  TriggerCondition.TurnedFaceUp trigger -> snd (turnedFaceUpSlots (TurnedFaceUpTrigger.permanent trigger))
  -- CR 107.3e's X, only where the discard paid an X ability's cost.
  TriggerCondition.Discards (DiscardTrigger.MkDiscardTrigger DiscardSubject.Self _ Batching.EachOccurrence _) -> Set.singleton Binding.variableX
  -- CR 701.62a's cards put into the graveyard: a short library or a replacement
  -- can leave none.
  TriggerCondition.PlayerManifestsDread _ -> Set.singleton Binding.became
  -- CR 702.132a's other payer, only where one spent mana on the spell (Yume,
  -- Chronicler of Valor), and CR 601.2h's permanents sacrificed to pay, where
  -- some were; a copy was never paid for (CR 707.10).
  TriggerCondition.SpellCast c
    | ActingPermanent.Matching _ <- SpellCast.spell c, SpellCast.copies c /= Copies.OnlyCopies -> Set.fromList [Binding.assistingPlayer, Binding.sacrificedPermanent]
  -- CR 601.2h's life paid and permanents sacrificed, each only where some was.
  TriggerCondition.AbilityActivated _ -> Set.fromList [Binding.lifePaid, Binding.sacrificedPermanent]
  -- CR 706.2's highest result of a numbered roll and its results' total; the
  -- planar die has neither (CR 901.9d).
  TriggerCondition.PlayerActs t | PlayerActed.action (PlayerActsTrigger.acted t) == PlayerAction.RollDice -> Set.fromList [Binding.eventAmount, Binding.rollTotal]
  -- CR 706.1: what the die was rolled for, which a final result alone records.
  TriggerCondition.PlayerRollsResult t
    | RollTrigger.roll t == RollKind.AnyRoll && RollTrigger.reading t == RollReading.FinalResult -> Set.fromList [Binding.rolledFor, Binding.rolledToVisit]
  TriggerCondition.BecomesTargeted c -> snd (becomesTargetedSlots c)
  -- The holder, whichever got the counters, and the kinds, which only a
  -- permanent's counters bind (objectCounterKind).
  TriggerCondition.CountersChange counterTrigger
    | watchesPlayers counterTrigger && not (watchesOnlyPlayers counterTrigger) && CounterTrigger.grouping counterTrigger /= CounterGrouping.EachBatch -> Set.fromList [Binding.became, Binding.triggerPlayer, Binding.thoseKinds]
    | watchesPlayers counterTrigger && not (watchesOnlyPlayers counterTrigger) -> Set.singleton Binding.thoseKinds
  _ -> Set.empty

-- CR 603.2 / 120.1: the slots a DealsDamage trigger binds, as (always,
-- sometimes). A recipient's slot is always bound where every recipient the
-- trigger names is of its kind, and only sometimes where it names both kinds.
damageSlots :: DamageTrigger.DamageTrigger -> (Set.Set SlotName.SlotName, Set.Set SlotName.SlotName)
damageSlots watched =
  let (players, permanents) = namesRecipients watched
   in ( Set.fromList
          ( [Binding.combatDamager, Binding.eventAmount]
              <> (Monad.guard (DamageTrigger.actor watched /= ActingPermanent.Self) *> [Binding.damagersController])
              <> ( do
                     Monad.guard players
                     Monad.guard (not permanents)
                     [Binding.triggerPlayer]
                 )
              <> (Monad.guard (permanents && not players) *> [Binding.became])
          ),
        Set.fromList
          (Monad.guard (players && permanents) *> [Binding.triggerPlayer, Binding.became])
      )

-- Whether a DealsDamage trigger names a player recipient, and a permanent one.
namesRecipients :: DamageTrigger.DamageTrigger -> (Bool, Bool)
namesRecipients watched =
  let recipients = Set.toList (DamageTrigger.recipients watched)
      isPlayer r = case r of
        DamageRecipient.Player _ -> True
        DamageRecipient.Permanent {} -> False
   in (Foldable.any isPlayer recipients, not (Foldable.all isPlayer recipients))

-- CR 609.1: the spell or ability whose effect made this event, on the events
-- that record one. Every other event records no cause, so a CausedBy condition
-- never matches it.
causeOf :: GameEvent.GameEvent -> Maybe Cause.Cause
causeOf event = case event of
  GameEvent.Moved moved -> Moved.causedBy moved
  GameEvent.Discarded discarded -> Discarded.causedBy discarded
  GameEvent.LifeGained change -> LifeChange.causedBy change
  GameEvent.LifeLost change -> LifeChange.causedBy change
  GameEvent.PlayerActed acted -> PlayerActed.causedBy acted
  _ -> Nothing
