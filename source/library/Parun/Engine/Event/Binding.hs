{-# LANGUAGE Safe #-}

-- What a trigger condition binds off the event it matched (CR 603.2, CR
-- 603.10): the slot map a matched trigger carries onto the stack, read from the
-- event alone with no game state. Split out of Parun.Engine.Event.Core for size; it
-- sits below Parun.Engine.Event.Match and Parun.Engine.Event.Trigger.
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
import qualified Parun.Types.Copies as Copies
import qualified Parun.Types.CountedAct as CountedAct
import qualified Parun.Types.CounterChange as CounterChange
import qualified Parun.Types.CounterGrouping as CounterGrouping
import qualified Parun.Types.CounterHolder as CounterHolder
import qualified Parun.Types.CounterKind as CounterKind
import qualified Parun.Types.CounterMotion as CounterMotion
import qualified Parun.Types.CounterTrigger as CounterTrigger
import qualified Parun.Types.CountersPlaced as CountersPlaced
import qualified Parun.Types.CrewRole as CrewRole
import qualified Parun.Types.Crewing as Crewing
import qualified Parun.Types.Crowned as Crowned
import qualified Parun.Types.DamageEvent as DamageEvent
import qualified Parun.Types.DamageKind as DamageKind
import qualified Parun.Types.DamagePrevented as DamagePrevented
import qualified Parun.Types.DamageRecipient as DamageRecipient
import qualified Parun.Types.DamageTrigger as DamageTrigger
import qualified Parun.Types.DeclarationTrigger as DeclarationTrigger
import qualified Parun.Types.DieResult as DieResult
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
import qualified Parun.Types.KeywordFamily as KeywordFamily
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
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.PlayerIsDealtDamage as PlayerIsDealtDamage
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.ProjectedCharacteristics as PC
import qualified Parun.Types.PutIntoZoneTrigger as PutIntoZoneTrigger
import qualified Parun.Types.Recipient as Recipient
import qualified Parun.Types.Revealed as Revealed
import qualified Parun.Types.SacrificeTrigger as SacrificeTrigger
import qualified Parun.Types.Saddling as Saddling
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.Source as Source
import qualified Parun.Types.SpellCast as SpellCast
import qualified Parun.Types.SpellWasCast as SpellWasCast
import qualified Parun.Types.SpellWasCopied as SpellWasCopied
import qualified Parun.Types.StateTrigger as StateTrigger
import qualified Parun.Types.StepBegan as StepBegan
import qualified Parun.Types.StickerPut as StickerPut
import qualified Parun.Types.TapState as TapState
import qualified Parun.Types.TappedForMana as TappedForMana
import qualified Parun.Types.TappedForManaTrigger as TappedForManaTrigger
import qualified Parun.Types.TappedPermanent as TappedPermanent
import qualified Parun.Types.TappedToPay as TappedToPay
import qualified Parun.Types.TargetedSubject as TargetedSubject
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
import qualified Parun.Types.VoteFinished as VoteFinished
import qualified Parun.Types.WatchedAbility as WatchedAbility
import qualified Parun.Types.WhichCounters as WhichCounters
import qualified Parun.Types.Zone as Zone
import qualified Parun.Types.ZoneChange as ZoneChange

-- CR 603.2: the bindings the EVENT contributes to a trigger it has just fired --
-- the environment in which the ability's "that player" / "that creature" is read.
-- Called only for a pair `matchesTrigger` already accepted, so an arm may assume
-- its condition's shape matched; a mismatched pair contributes nothing.
--
-- Separate from `matchesTrigger` rather than folded into a `Maybe bindings`
-- return, the two having different customers: a DELAYED ability matches several
-- events at once and carries the environment captured when it was armed (CR
-- 603.7c). A sourceless inherent ability (Event.Trigger.inherentTriggers)
-- gets the same call, with an id naming no object as its bearer.
--
-- THE SECOND AND THIRD ARGUMENTS ARE NOT READ OFF THE EVENT, and are the two
-- data here that are not. Both come off the same CR 117.5 batch, which
-- `eventTriggers` scans once and hands in; `delayedPending` has no batch scan of
-- its own and hands in Nothing and the empty map. Kept here rather than unioned
-- in at the call site so that eventBindingSlots below stays the single statement
-- of which slots a condition makes available, which is what the card lint reads.
--
-- The SECOND is CR 400.7f's "the new object that each Aura enchanting that
-- permanent became in its owner's graveyard", a fact about the BEARER's own zone
-- change, which the event that fired the trigger says nothing about.
--
-- The THIRD is the batch's whole battlefield-to-public-zone arrival table, keyed
-- by the id that departed. CR 603.10a's look-back is what makes it necessary: a
-- sacrifice is recorded BEFORE the move, so GameEvent.PermanentSacrificed names
-- the pre-move id and CR 400.7e's new object is nowhere on the event. The
-- PermanentSacrificed arm below is the one reader, and the reason it is a MAP
-- rather than a second Maybe is that the permanent the event names is not the
-- bearer -- Prowling Geistcatcher watches other creatures die.
--
-- THE FOURTH AND FIFTH ARGUMENTS are the bearer and CR 109.5 / 603.3a's "you",
-- the ability's controller -- matchesTriggerGiven's own second and third
-- arguments, and read the same way at both call sites (eventTriggersGiven's `oid` and
-- `ctrl`, delayedPending's `DelayedTrigger.source` and
-- `DelayedTrigger.controller`). Most arms never read them; DamageToPlayerPrevented
-- below reads "you", to re-ask the condition's relation of a record a wider
-- shield stamped for more than one player (#3079), and a batch LeavesZone reads
-- both, to re-ask its subject of each card that left.
eventBindings :: GameState.GameState -> Maybe ObjectId.ObjectId -> Map.Map ObjectId.ObjectId (Seq.Seq ObjectId.ObjectId) -> ObjectId.ObjectId -> PlayerId.PlayerId -> TriggerCondition.TriggerCondition -> GameEvent.GameEvent -> Map.Map SlotName.SlotName Binding.Type.Binding
eventBindings gs = eventBindingsOver Map.empty gs gs

-- CR 107.3e / 601.2b: the X a spell on the stack was cast with, off its own
-- bindings while it is still there; 0 where it announced none.
castX :: GameState.GameState -> ObjectId.ObjectId -> Numeric.Natural.Natural
castX gs spell = Maybe.fromMaybe 0 (Game.lookupObject spell gs >>= Binding.amountOf Binding.variableX . Object.bindings)

-- CR 122: the object or player a counter event names and how many counters
-- moved, on or off. Each record exists only where its count changed
-- (GameEvent.CountersPut, GameEvent.PlayerCountersPut,
-- GameEvent.PlayerCountersRemoved, GameEvent.CountersRemoved), so the saturating difference is never 0.
countersMovedOn :: GameEvent.GameEvent -> Maybe (Either PlayerId.PlayerId ObjectId.ObjectId, Numeric.Natural.Natural)
countersMovedOn event = case event of
  GameEvent.CountersPut placed -> Just (Right (CountersPlaced.object placed), Natural.minusSaturating (CountersPlaced.after placed) (CountersPlaced.before placed))
  GameEvent.PlayerCountersPut placed -> Just (Left (PlayerCountersPlaced.player placed), Natural.minusSaturating (PlayerCountersPlaced.after placed) (PlayerCountersPlaced.before placed))
  GameEvent.PlayerCountersRemoved removed -> Just (Left (PlayerCountersRemoved.player removed), PlayerCountersRemoved.amount removed)
  GameEvent.CountersRemoved change -> Just (Right (CounterChange.object change), Natural.minusSaturating (CounterChange.before change) (CounterChange.after change))
  _ -> Nothing

-- CR 122.1: the kind of counter an event moved on or off an OBJECT, which
-- eventBindings' CountersChange arm binds under Binding.thoseKinds. A
-- player's counters are another type (CR 122.1's energy, poison) and bind none.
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

-- CR 122.6a / 603.2c: whether a counter trigger names one permanent that its
-- Filter requires the putter to control, Bold Plagiarist's "on a creature they
-- control". One permanent's counters may be put by several players at once
-- (Parun.Engine.Event.Trigger's `batchScoped`), but it has one controller, so
-- only then is the occurrence's putter one player. Only a conjunct proves it,
-- `entersAttacking`'s reason.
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
  -- CR 603.2b's "that player": the active player, on whose turn the step began.
  -- Shizuko, Caller of Autumn's "at the beginning of each player's upkeep, THAT
  -- PLAYER adds {G}{G}{G}" is the reader, and the seat it names is nobody the
  -- ability already has -- CR 109.5's "you" is Shizuko's controller, and CR
  -- 603.2b's step is each player's in turn.
  --
  -- Bound for EVERY TurnScope, not only @Relative AnyPlayer@, which is what
  -- eventBindingSlots' unconditional promise for this condition needs. It names
  -- the seat the turn began with; under the shared team turns option an ability that
  -- reads the slot is re-bound once per player whose step it is (CR 805.4d,
  -- Parun.Engine.Event.Trigger.stepTriggerPlayers), and a delayed ability keeps
  -- the seat its arming environment named (Parun.Engine.Event.Trigger.delayedPending).
  --
  -- Unconditional given a match: every GameEvent.StepBegan carries a PlayerId,
  -- CR 500.1 giving every step exactly one turn to belong to.
  (TriggerCondition.StepBegins {}, GameEvent.StepBegan ev) ->
    Binding.setTriggerPlayer (StepBegan.player ev) Map.empty
  -- CR 603.2 / 120.1's damage, three slots unconditional given a match, since
  -- every GameEvent.DamageDealt carries a source and an amount:
  --
  -- HOW MUCH: Questing Beast's "that much" and Shroofus Sproutsire's "that many"
  -- count the damage the event carried, under the slot CR 615.13's prevention
  -- and CR 119.9's life gain stamp (Binding.eventAmount), summed by
  -- batchBindings across a batch. The AMOUNT the event recorded and never the
  -- damager's power: CR 702.19b lets a trampler assign part of its power to a
  -- blocker, so the two come apart on Parun.TriggerSpec's shroofusSpec board.
  --
  -- The DAMAGER, CR 120.1's source: Aragorn, Hornburg Hero's "it", read off the
  -- field matchesTrigger applied the actor to, and what `batchPartition` splits
  -- a batch by.
  --
  -- And where the trigger names one, the RECIPIENT: the damaged player under
  -- `triggerPlayer` for a player recipient (CR 702.70a's and Larceny's "that
  -- player", neither the bearer's controller nor the damager's), the damaged
  -- permanent under `became` for a permanent one (Bellowing Fiend's "that
  -- creature's controller", Hooded Blightfang's "that planeswalker"). Each is
  -- bound only for the kind of recipient the event names, and only where the
  -- trigger admits that kind, so a batch naming no recipient binds neither.
  --
  -- The damager's CONTROLLER as it dealt the damage, for a bystander: Michiko
  -- Konda, Truth Seeker's "that player", whoever controls the source by
  -- resolution. A self-scoped trigger's is the ability's own.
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
  -- CR 603.2's "that many" and the "that creature" Binding.became holds, no zone
  -- change: how many counters moved, read off the event's own before/after pair,
  -- and on what. Chandra,
  -- Fire Artisan's "she deals that much damage" counts the loyalty that came off,
  -- not the damage that caused it (CR 306.8's removal saturates), and one CR
  -- 510.2 batch is one record. Auntie Ool, Cursewretch reads the creature.
  --
  -- The KIND and its number under `thoseKinds`, for an object's counters:
  -- Aragorn, Company Leader's "those kinds of counters", a batch's the sum per
  -- kind (batchBindings). The number is the event's own, after any replacement
  -- (CR 614.6).
  --
  -- Unconditional given a match, which is what eventBindingSlots' promise needs:
  -- every counter event carries its object and both counts. A batch's amount is
  -- its members' sum (batchBindings), Bioessence Hydra's "that many". The object
  -- needs one permanent the bearer does not name already (CR 113.7a's source
  -- slot does), so a batch stamps none (CR 603.2c) and neither does a Self
  -- holder. A player holder is stamped under `triggerPlayer` instead, the key
  -- batchPartition splits players by.
  --
  -- Who put them (CR 122.6a), where the holder's Filter makes it one player
  -- (heldByPutter): Bold Plagiarist's "they".
  --
  -- A DEAD ID IS POSSIBLE and is the payload's problem, `became`'s standing
  -- posture: matchesTrigger admits the CR 704.5f victim a -1/-1 counter made
  -- through postEventView.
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
         in withPutter (withKinds (withObject (withAmount Map.empty)))
  -- CR 603.2c's batch reading: the damagers' CONTROLLER, Norn's Decree's "that
  -- opponent", off the same `postEventView` the matcher read the Filter
  -- through, so "whose was it" and "did it qualify" come from one sample. And
  -- the DAMAGED PLAYER under `triggerPlayer`, Feline Sovereign's "that player
  -- controls". One seat each per member, and one each per trigger:
  -- `batchPartition` below is what splits the batch by both. For "to one or
  -- more players" (Forth Eorlingas!), whose occurrence spans every player the
  -- step damaged, the player joins Binding.damagedPlayers instead, which
  -- batchBindings unites into Breeches, Brazen Plunderer's "those opponents"
  -- and `batchPartition` never splits by. No
  -- controller where the filter names none (Witch-king of Angmar), whose
  -- occurrence spans every damager's controller likewise. A damaged battle
  -- (Zurgo and Ojutai's "or battle") goes under `became`, the key
  -- `batchPartition` splits it off by, per the card's 2023-04-14 ruling. The
  -- damager joins Binding.combatDamagers, which batchBindings appends into the
  -- occurrence's "those Dragons". The event's amount goes under
  -- Binding.eventAmount, which batchBindings sums to the damage the
  -- occurrence's members dealt (CR 120.1): Quartzwood Crasher's "the amount of
  -- damage those creatures dealt to that player".
  --
  -- Unconditional given a match: that matcher answers False for a damager with
  -- no view or a recipient the trigger does not name, and a permanent's view
  -- always carries its controller.
  --
  -- The sample is a regression fence here: no board in the suite changes a
  -- damager's controller between the damage and the scan.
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
  -- CR 726.2's "its controller becomes the monarch": the damaging creature,
  -- under the reserved trigger-source slot Effect.BecomeMonarch's
  -- ControllerOfSource reads. The abilities have no source (CR 726.2), and no
  -- card bears this condition, so Engine.placeBorne's restamp of that slot never
  -- meets it.
  (TriggerCondition.CreatureDealtCombatDamageToMonarch _, GameEvent.DamageDealt ev) -> Binding.setTriggerSource (DamageEvent.source ev) Map.empty
  -- CR 727.2's "the controller of those creatures": the damager under the slot
  -- Effect.TakeTheInitiative's ControllerOfSource reads, the monarch arm's
  -- reason, and its controller off the event's sample, which `batchPartition`
  -- splits the batch by. batchBindings keeps the FIRST member's trigger source,
  -- so the first damaging creature stands for the occurrence.
  (TriggerCondition.CreaturesDealtCombatDamageToInitiative, GameEvent.DamageDealt ev) ->
    let damager = DamageEvent.source ev
     in maybe id Binding.setDamagersController (Filter.controller =<< postEventView board atEvent gs damager) (Binding.setTriggerSource damager Map.empty)
  -- CR 400.7e off the CARD rather than off the move: Planar Void's "exile that
  -- card" acts on the one arrival its trigger matched, so this binds
  -- ZoneChange.object alone where the two arms above bind every arrival as a
  -- group. That is what makes a melded permanent's two triggers exile a card
  -- each instead of both exiling both. putIntoZoneSlots says which triggers.
  (TriggerCondition.PutIntoZone t, GameEvent.Moved m)
    | bindsArrival t -> arrivalBindings t (ZoneChange.object (Moved.change m))
  (TriggerCondition.PutIntoZone t, GameEvent.CardArrived zc)
    | bindsArrival t -> arrivalBindings t (ZoneChange.object zc)
  -- CR 603.6a: entersSlots' slots, off the entry matched.
  (TriggerCondition.Enters t, GameEvent.Moved moved) -> entersBindings board atEvent gs t moved
  -- CR 708.7 through CR 603.2. A Matching subject binds Pine Walker's "that
  -- creature" (CR 603.2): the permanent that was turned face up, which it
  -- untaps. The bearer is a bystander here -- CR 113.7a's source slot names the
  -- WATCHER, and on Pine Walker's own board the two are different permanents --
  -- so the subject needs a name of its own.
  --
  -- THE SAME SLOT the zone-change arms above stamp, deliberately widened rather
  -- than a fresh one. Turning face up is NOT a zone change: CR 708.8 restores the
  -- permanent's copiable values and leaves it on the battlefield, so CR 400.7
  -- mints no new id and nothing here is an incarnation a card became. What carries
  -- the widening is that CR 400.7e's slot is the printed word "it"/"that
  -- creature" -- the thing the event names, which the ability's source is not --
  -- and Resolve, where the slot is read, never learns which condition placed the
  -- ability, so a second slot would be two names for one notion kept apart by
  -- every reader for a distinction no rule draws. It is also the only choice that
  -- serves CR 603.1b's AnyOf, whose slots eventBindingSlots INTERSECTS: a fresh
  -- name would make the intersection with Matching Enters empty forever, and
  -- Case of the Pilfered Proof reads exactly that intersection.
  --
  -- Unconditional given a match, which is what eventBindingSlots' per-condition
  -- promise needs: every GameEvent.TurnedFaceUp carries exactly one permanent.
  -- Bound whatever the Filter admitted, for entersSlots' reason.
  --
  -- A Self subject gets no such slot: there the subject IS the bearer, whom CR
  -- 113.7a's source slot already names.
  --
  -- Nor does the X chosen for the cost ride on a Matching subject: CR 702.37f
  -- and CR 702.168e give it to "other abilities of THAT PERMANENT", and a
  -- watcher is another permanent.
  --
  -- A Self subject binds CR 702.37f / 702.168e's X instead: "the value of X in
  -- those abilities is equal to the value of X chosen as the [morph / disguise]
  -- special action was taken", bound where the X a spell announced is bound, so
  -- the trigger's target count (Parun.Engine.Engine.placeBorne) and its effects
  -- read it alike. Off the event and never off the permanent, which state-based
  -- actions may already have taken away (Parun.Types.TurnedFaceUp). Nothing when
  -- no X was chosen.
  (TriggerCondition.TurnedFaceUp trigger, GameEvent.TurnedFaceUp t) -> case TurnedFaceUpTrigger.permanent trigger of
    ActingPermanent.Self -> maybe Map.empty (\x -> Binding.fromChoices Map.empty (Just x) Seq.empty) (TurnedFaceUp.announcedX t)
    ActingPermanent.Matching _ -> Binding.setBecame (TurnedFaceUp.object t) Map.empty
  -- CR 701.27f's "put a +1/+1 counter on it" (Norn's Inquisitor): the
  -- permanent that transformed, a Matching TurnedFaceUp's slot for its reason.
  -- A Self subject IS the bearer, which CR 113.7a's source slot names.
  (TriggerCondition.Transforms (TransformTrigger.MkTransformTrigger (ActingPermanent.Matching _) _), GameEvent.Transformed t) ->
    Binding.setBecame (Transformed.object t) Map.empty
  -- Foe-Razer Regent's "put two +1/+1 counters on it": the actor, CR 400.7e's
  -- slot as the printed word, the Matching TurnedFaceUp reading above. Per
  -- occurrence only: a OneOrMore batch's one slot would name one of several
  -- actors (leavesSlots' reason). A Self actor is the bearer, CR 113.7a's
  -- source slot. Under either, the mana the act spent (Binding.paidMana):
  -- Balduvian Fallen's "spent this way".
  (TriggerCondition.PermanentActs (PermanentActsTrigger.MkPermanentActsTrigger watched Batching.EachOccurrence), GameEvent.PermanentActed acted) ->
    let actor = case PermanentActed.permanent watched of
          ActingPermanent.Matching _ -> Binding.setBecame (PermanentActed.permanent acted)
          ActingPermanent.Self -> id
     in actor (maybe Map.empty (\spent -> Binding.setPaidMana spent Map.empty) (PermanentActed.spent acted))
  -- CR 701.32b's "that scheme" (My Laughter Echoes): the scheme set in motion.
  -- No zone change need have happened, so CR 400.7e's slot is the printed word,
  -- CountersChange's reason.
  (TriggerCondition.TurnedUpOffDeck (ActingPermanent.Matching _), GameEvent.TurnedUpOffDeck e) ->
    Binding.setBecame (TurnedUpOffDeck.card e) Map.empty
  -- CR 123.3's "that creature": the object the sticker went on, which the event
  -- carries (Tusk and Whiskers). No zone change, so CR 400.7e's slot is the
  -- printed word, CountersChange's reason.
  (TriggerCondition.PlacesSticker _, GameEvent.StickerPut put) ->
    Binding.setBecame (StickerPut.object put) Map.empty
  -- "That player": the discarder, which CR 701.9a makes one player and the event
  -- carries directly. The same reserved slot CR 702.70a's poisonous uses, for the
  -- same reason -- a player the EVENT names, which CR 109.5's `you` cannot stand
  -- in for. "That card" is CR 400.7e's `became`, the card's new incarnation the
  -- event carries (Bag of Holding's "exile that card from your graveyard").
  --
  -- CR 603.2c's batch reading instead counts "that much" (Magmakin
  -- Artillerist): one card per Discarded event, summed across the group by
  -- batchBindings, beside the discarder batchPartition splits the group by.
  -- Its cards are a one-member `became` GROUP per event, which batchBindings
  -- joins (Toluz, Clever Conductor's "exile them"), arrivalBindings' reason.
  -- A Self discard stamps no object: its card is the bearer, whom
  -- CR 113.7a's source slot already names, and its discarder is the owner CR
  -- 113.8 and CR 108.4a make the controller, whom Binding.setYou names. It
  -- stamps CR 107.3e's X where the discard paid an X ability's cost
  -- (Discarded.announcedX): Webstrike Elite's "mana value X" is the cycling
  -- ability's X, data/scenarios/webstrike-elite-* the proof.
  (TriggerCondition.Discards trigger, GameEvent.Discarded (Discarded.MkDiscarded discarder card _ _ _ announcedX)) -> case (DiscardTrigger.subject trigger, DiscardTrigger.batching trigger) of
    (DiscardSubject.Discarder _, Batching.OneOrMore) -> Binding.setBecameGroup (Seq.singleton card) (Binding.setEventAmount 1 (Binding.setTriggerPlayer discarder Map.empty))
    (DiscardSubject.Self, Batching.OneOrMore) -> Binding.setEventAmount 1 Map.empty
    (DiscardSubject.Discarder _, Batching.EachOccurrence) -> Binding.setBecame card (Binding.setTriggerPlayer discarder Map.empty)
    (DiscardSubject.Self, Batching.EachOccurrence) -> maybe Map.empty (\x -> Binding.fromChoices Map.empty (Just x) Seq.empty) announcedX
  -- millSlots' slots: the miller where the trigger names one, and for a batch
  -- how many of the milled cards it admits (The Wise Mothman's "the number of
  -- nonland cards milled this way"), summed across millers by batchBindings.
  (TriggerCondition.Mills t, GameEvent.Milled milled) ->
    let miller = if Maybe.isJust (MillTrigger.player t) then Binding.setTriggerPlayer (Milled.player milled) else id
     in miller $ case MillTrigger.batching t of
          Batching.EachOccurrence -> Map.empty
          Batching.OneOrMore -> Binding.setEventAmount (Natural.length (admittedMilled gs bearer you t milled)) Map.empty
  -- The drawing player, a discarder's player slot for CR 121.1's draw (Underworld
  -- Dreams' "that player").
  (TriggerCondition.PlayerDrawsNthCard _, GameEvent.Drew (Drew.MkDrew drawer _ _)) ->
    Binding.setTriggerPlayer drawer Map.empty
  -- CR 607.2h's "that card": the card the linked static revealed (God-Eternal
  -- Kefnet's "copy that card"), beside the drawing player who revealed it (Sea
  -- of Sand's "that player").
  (TriggerCondition.RevealedThisWay _, GameEvent.Revealed revealed) ->
    Binding.setTriggerPlayer (Revealed.player revealed) (Map.singleton Binding.revealedThisWay (Binding.toObject (Revealed.card revealed)))
  -- The drawer alone when no reveal showed the card (CR 121.8).
  (TriggerCondition.RevealedThisWay _, GameEvent.KeptDrawUnrevealed unrevealed) ->
    Binding.setTriggerPlayer (KeptDrawUnrevealed.player unrevealed) Map.empty
  -- CR 701.62a's "a card you put into your graveyard this way" (Paranormal
  -- Analyst): the graveyard incarnations the event carries, under CR 400.7e's
  -- `became` -- one as the single binding, several (a CR 701.40f refusal sends
  -- both looked-at cards) as a group, and none binding nothing.
  (TriggerCondition.PlayerManifestsDread _, GameEvent.ManifestedDread ev) -> case ManifestedDread.cards ev of
    Seq.Empty -> Map.empty
    only :<| Seq.Empty -> Binding.setBecame only Map.empty
    every -> Binding.setBecameGroup every Map.empty
  -- CR 508.3: attackSlots' slots, off the event each arity matches.
  (TriggerCondition.Attacks t, _) -> attackBindings board atEvent gs bearer you t event
  -- CR 603.6c: leavesSlots' slots, off the departure matched.
  (TriggerCondition.Leaves t, _) -> leavesBindings gs bearerBecame t event
  -- CR 615.13's "that many": how much this prevention effect prevented, which is
  -- the whole reason the event carries a number. The first reserved slot holding
  -- an AMOUNT rather than a reference, read back by Quantity.InSlot off the stack
  -- object these bindings are stamped on (see Binding.eventAmount).
  --
  -- The PLAYER share of the record, not the whole of it: one application can
  -- cover a player and their permanents at once (Divine Deflection), and the
  -- printed sentence this condition spells says "damage that would be dealt to
  -- you", so what was stopped on the way to a permanent is no part of "that
  -- many".
  --
  -- RE-ASKED against the relation, exactly as matchesTrigger's own arm asks it
  -- (CR 109.5): a shield admitting more than one player (Synthetic Impartial
  -- Ward's "any player") stamps every one of their entries into one
  -- DamagePrevented record, and only the share addressed to a player THIS
  -- relation admits is "that much" -- a wider shield's other recipients are no
  -- part of it. `you` is the ability's controller, threaded in from the two
  -- call sites below exactly as matchesTriggerGiven already receives it.
  --
  -- The recipient is NOT bound alongside it. Every payload this CONDITION
  -- carries acts on the ability's own source (Selfless Squire counters itself),
  -- and the player the recipient names here is CR 109.5's "you", already bound.
  (TriggerCondition.DamageToPlayerPrevented relation, GameEvent.DamagePrevented prevented) ->
    Binding.setEventAmount
      ( Foldable.sum
          ( Map.filterWithKey
              (\recipient _ -> maybe False (PlayerRelation.holds (Game.teams gs) relation you) (Recipient.playerOf recipient))
              (Map.unionsWith (+) (DamagePrevented.amounts prevented))
          )
      )
      Map.empty
  -- CR 615.13's "that much" once more, off the same event and into the same
  -- reserved slot: the Vindicator deals what its own prevention stopped. The
  -- WHOLE record here where the arm above takes the player share, this condition
  -- being scoped to the applying instance rather than to a recipient.
  --
  -- The recipient is not bound alongside it for the arm above's reason -- the payload
  -- acts on a target it chooses, never on whoever the prevented damage was
  -- addressed to.
  --
  -- CR 120.1's SOURCES are, and they are the one thing this condition's payload
  -- can name that the arm above's cannot: New Way Forward's "that source's
  -- controller" points at the object that would have dealt the damage. EVERY
  -- source the condition's Filter admits is bound, together, and the amount is
  -- theirs: CR 615.13 fires once for one application however many sources it
  -- covered, so Judgment of Alexander's "that creature" over two prevented
  -- attackers names both, and a source the Filter refuses -- a noncreature one
  -- there -- is no part of either. Re-asked against the Filter here exactly as
  -- the match arm asks it (admittedPreventedSources). Not bound on the
  -- DamageToPlayerPrevented arm, whose printed sentences all speak about the
  -- recipient's side; a printing there that named the source would want the
  -- same stamp.
  (TriggerCondition.SelfPreventsDamage f, GameEvent.DamagePrevented prevented) ->
    let admitted = admittedPreventedSources (Projection.sourceContext gs (Just you) bearer) gs f prevented
     in Binding.setPreventedDamageSources (Map.keysSet admitted) (Binding.setEventAmount (Foldable.sum (fmap Foldable.sum admitted)) Map.empty)
  -- CR 603.2's "that much" and "that player": the amount the change recorded,
  -- never a life total (Sanguine Bond, Exquisite Blood), and the player whose
  -- life changed (False Cure, Mindcrank). Bound whichever relation matched, since
  -- eventBindingSlots promises per condition; under You the player slot is a
  -- second name for CR 109.5's "you". A batch binds neither (eventBindingSlots).
  (TriggerCondition.LifeChanges lifeTrigger, _)
    | LifeTrigger.batching lifeTrigger == Batching.EachOccurrence,
      Just (pid, amount) <- Game.lifeChangeOf (LifeTrigger.direction lifeTrigger) event ->
        Binding.setTriggerPlayer pid (Binding.setEventAmount amount Map.empty)
  -- CR 601.2i's "it": the spell that became cast, which the event names and
  -- which nothing else on the ability does. Presence of the Master's "whenever a
  -- player casts an enchantment spell, counter it" is the reader.
  --
  -- The STACK object, not a card in a hand or a library -- see GameEvent.SpellCast
  -- for why the two are different objects and why this is the one the rule is
  -- about. Guaranteed to be a real id when the binding is made: CR 601.2a leaves
  -- the spell on the stack "until it resolves, it's countered, or a rule or
  -- effect moves it elsewhere", and none of those can have happened before the
  -- gather, the cast being the last thing Parun.Engine.Cast does. By RESOLUTION
  -- it can be gone -- the case CR 608.2h is about -- which is the payload's
  -- business rather than this function's: CR 701.6a's funnel no-ops on a dead id.
  --
  -- The CASTER alongside it, under the reserved slot CR 701.9a's discard trigger
  -- and CR 702.70a's poisonous already stamp: Kambal, Consul of Allocation's
  -- "that player loses 2 life" is the reader, and CR 112.2 makes that player the
  -- spell's controller -- "by default, the player who put it on the stack".
  --
  -- A SLOT rather than a reader that derives the controller from the bound
  -- spell, and CR 608.2h is the argument: the spell can be GONE by the time this
  -- ability resolves (another trigger counters it first), and a derivation would
  -- then have to fall back to last known information for a fact the event
  -- carried outright. The LifeChanges arm binds both halves of its event for
  -- the same reason.
  --
  -- Bound whatever the Filter admitted, which is what eventBindingSlots'
  -- per-condition promise needs -- that function answers with no event and no
  -- Filter in hand, so a slot it names has to hold for every cast the condition
  -- can match. Both do: GameEvent.SpellCast carries an ObjectId and a PlayerId
  -- unconditionally, so no shape of the event withholds either.
  --
  -- A Self subject binds nothing (eventBindingSlots' arm says why), so it falls
  -- to the fallthrough.
  --
  -- The spell's targets too (Binding.castSpellTargets), read off the stack
  -- object now for the reason the caster is a slot: Storm, Windrider's "those
  -- creatures" are the ones the cast targeted. And the other player who helped
  -- pay, where one did (eventBindingSlotsSometimes).
  (TriggerCondition.SpellCast (SpellCast.MkSpellCast (ActingPermanent.Matching _) _ _ _ _ _ _ _ _), GameEvent.SpellCast (SpellWasCast.MkSpellWasCast caster spell _ _ _ _ _ _ _ _ _ _ _ _)) ->
    Binding.setAssistingPlayer (Game.assistantOf spell caster gs) (Binding.setTriggerPlayer caster (Binding.setCastSpellTargets (ProjectionView.targetsOfStackObject gs spell) (Binding.setCastSpellX (castX gs spell) (Binding.setCastSpell spell Map.empty))))
  -- Magecraft's "or copy" binds the same three off its own event (CR 707.10):
  -- the copy, the player who copied it, and the copy's targets.
  (TriggerCondition.SpellCast (SpellCast.MkSpellCast (ActingPermanent.Matching _) _ _ _ _ _ _ _ _), GameEvent.SpellCopied (SpellWasCopied.MkSpellWasCopied copier copy)) ->
    Binding.setTriggerPlayer copier (Binding.setCastSpellTargets (ProjectionView.targetsOfStackObject gs copy) (Binding.setCastSpellX (castX gs copy) (Binding.setCastSpell copy Map.empty)))
  -- CR 305.1's player and the land as it arrived (CR 400.7), the land under
  -- the cast spell's slot: under CR 603.1b's AnyOf "play a land or cast a
  -- spell", "it" and "that player" must be one slot for both branches
  -- (eventBindingSlots intersects) -- Cemetery Gatekeeper.
  (TriggerCondition.PlayerPlaysLand _, GameEvent.LandPlayed (LandPlayed.MkLandPlayed player land _ _ _)) ->
    Binding.setTriggerPlayer player (Binding.setCastSpell land Map.empty)
  -- CR 602.2b's "that ability" and "that player": the ability on the stack and
  -- its activator (CR 602.2a). Unconditional given a match. An activation that
  -- put nothing on the stack leaves "that ability" unbound, so a copy of it
  -- copies nothing
  -- (docs/decisions/whether-copying-an-activation-that-never-reached-the-stack-copies-anything.md).
  -- And CR 113.7's source under CR 400.7e's slot, the thing the event names,
  -- as watchedAbilityBindings binds it: Haunting Wind's "that artifact".
  -- And what was paid to activate it, where life was or a permanent was
  -- sacrificed (eventBindingSlotsSometimes).
  (TriggerCondition.AbilityActivated _, GameEvent.AbilityActivated activated) ->
    Binding.setTriggerPlayer (AbilityWasActivated.player activated) (Binding.setBecame (AbilityWasActivated.source activated) (maybe id Binding.setThatAbility (AbilityWasActivated.ability activated) (Binding.setLifePaid (AbilityWasActivated.lifePaid activated) (Binding.setSacrificed (AbilityWasActivated.sacrificed activated) Map.empty))))
  -- CR 601.2i / 602.2b / 603.3 / 707.10's arrival and its controller, the object under
  -- the cast spell's slot whichever kind it is: Grip of Chaos's "it" is one
  -- slot for every road (eventBindingSlots). A match leaves the arrival on the
  -- stack, so each road binds both.
  (TriggerCondition.PutOntoStack _, GameEvent.SpellCast cast) ->
    Binding.setTriggerPlayer (SpellWasCast.player cast) (Binding.setCastSpell (SpellWasCast.spell cast) Map.empty)
  (TriggerCondition.PutOntoStack _, GameEvent.SpellCopied copied) ->
    Binding.setTriggerPlayer (SpellWasCopied.player copied) (Binding.setCastSpell (SpellWasCopied.copy copied) Map.empty)
  (TriggerCondition.PutOntoStack _, GameEvent.AbilityActivated activated) ->
    Binding.setTriggerPlayer (AbilityWasActivated.player activated) (maybe id Binding.setCastSpell (AbilityWasActivated.ability activated) Map.empty)
  (TriggerCondition.PutOntoStack _, GameEvent.AbilityPutOntoStack put) ->
    Binding.setTriggerPlayer (AbilityPutOntoStack.controller put) (Binding.setCastSpell (AbilityPutOntoStack.ability put) Map.empty)
  -- CR 603.2's "that player": the player who acted, Ob Nixilis, Unshackled's
  -- searcher. Unconditional given a match.
  (TriggerCondition.PlayerActs _, GameEvent.PlayerActed acted) ->
    Binding.setTriggerPlayer (PlayerActed.player acted) Map.empty
  -- CR 603.9: the player who lost. Unconditional given a match.
  (TriggerCondition.PlayerLosesGame _, GameEvent.LostTheGame loser) ->
    Binding.setTriggerPlayer loser Map.empty
  -- CR 603.2 / 701.38a: "each opponent who voted for a choice you voted for" and
  -- "... you didn't vote for", off this vote's ballots alone (Grudge Keeper's
  -- ruling of 2014-05-29); an opponent with several votes can be in both
  -- (Erestor of the Council's of 2023-06-16). A departed voter stays in: CR
  -- 800.4i has a count find what they did, and an instruction skips them.
  (TriggerCondition.PlayersFinishVoting, GameEvent.VoteFinished vote) ->
    let -- An object by its id, since each ballot snapshots it anew.
        choiceOf ballot = fmap ObjectSnapshot.object (Ballot.choice ballot)
        (yours, others) = Seq.partition ((== you) . Ballot.voter) (VoteFinished.ballots vote)
        mine = Set.fromList (Foldable.toList (fmap choiceOf yours))
        theirs = Seq.filter (PlayerRelation.holds (Game.teams gs) PlayerRelation.Opponent you . Ballot.voter) others
        (alike, apart) = Seq.partition (\ballot -> Set.member (choiceOf ballot) mine) theirs
        votersOf ballots = Set.fromList (Foldable.toList (fmap Ballot.voter ballots))
     in Binding.setVotedWithYou (votersOf alike) (Binding.setVotedOtherwise (votersOf apart) Map.empty)
  -- And a counted act, with its count under the event amount: Curator of Sun's
  -- Creation's "for the same value", The Temporal Anchor's "that many", Farideh,
  -- Devil's Chosen's highest result of a numbered roll, whose total goes under
  -- Binding.rollTotal.
  (TriggerCondition.PlayerActs _, GameEvent.CountedAct counted) ->
    Binding.setTriggerPlayer (CountedAct.player counted) (Binding.setRollTotal (CountedAct.total counted) (Binding.setEventAmount (CountedAct.value counted) Map.empty))
  -- CR 601.2c / 603.2c: becomesTargetedSlots' slots, off the announcement
  -- matched.
  (TriggerCondition.BecomesTargeted c, GameEvent.BecameTarget t) -> becomesTargetedBindings c t
  -- CR 509.3a / 509.3e on the blocking side: Super-Soldier Serum's "it" is the
  -- blocker. Under CR 509.3a the attackers go unbound: no printing names them.
  --
  -- The pairwise count reads the other event, so it stamps nothing here, which
  -- keeps a pairwise branch of CR 603.1b's AnyOf from naming its own blocker.
  -- CR 603.2c: a OneOrMore batch binds nothing: Neyith of the Dire Hunt's
  -- payload names none of the creatures.
  (TriggerCondition.Blocks (BlockTrigger.MkBlockTrigger _ _ _ _ Batching.OneOrMore _), _) -> Map.empty
  -- CR 509.3e's count names the creatures it counted too, Godsend's "those
  -- creatures" (Binding.blockCreatures): the ones on the other side that its
  -- Filter admits, as the event left them.
  (TriggerCondition.Blocks (BlockTrigger.MkBlockTrigger BlockRole.Blocker _ count _ _ _), GameEvent.BlocksDeclared (BlocksDeclared.MkBlocksDeclared blocker blocked)) -> case count of
    BlockCount.Once -> Binding.setBlockingCreature blocker Map.empty
    BlockCount.AtLeast _ others -> Binding.setBlockingCreature blocker (blockCounted (Projection.sourceContext gs (Just you) bearer) board atEvent gs others blocked)
    BlockCount.EachCreature _ -> Map.empty
  -- CR 509.3b's "that creature": the ATTACKER on the very same declaration, which
  -- Loyal Sentry's payload destroys. CR 509.3d's "that creature": the blocker,
  -- which rule 702.25a's payload gives -1/-1 and CR 701.54c's sacrifices. The
  -- named creature is bound too, under Binding.blockingOrBlocked: Infinite
  -- Authority's "the first creature" is its host as the trigger saw it, not
  -- whatever the Aura is on later
  -- (data/scenarios/infinite-authority-counters-the-first-creature-after-the-aura-moves.json).
  --
  -- Guarded on the named end, so where the Filter admits the OTHER end this
  -- stamps nothing: under CR 603.1b's AnyOf the two roles are unioned off one
  -- event, and Thicket Basilisk's "that creature" would otherwise name the
  -- Basilisk itself
  -- (data/scenarios/thicket-basilisk-destroys-a-non-wall-at-end-of-combat.json),
  -- Venom's "the other creature" its host. Read outside CR 603.7c's frame, so a
  -- delayed trigger's slot atom in the Filter would stamp nothing; none in
  -- data/cards, 2026-11-03.
  (TriggerCondition.Blocks (BlockTrigger.MkBlockTrigger role creature (BlockCount.EachCreature _) _ _ _), GameEvent.BecameBlocking (BecameBlocking.MkBecameBlocking {BecameBlocking.attacker = attacker, BecameBlocking.blocker = blocker})) -> case role of
    BlockRole.Blocker
      | admittedAt (Projection.sourceContext gs (Just you) bearer) board atEvent gs blocker creature -> Binding.setBlockedCreature attacker (Binding.setBlockingOrBlocked blocker Map.empty)
    BlockRole.Attacker
      | admittedAt (Projection.sourceContext gs (Just you) bearer) board atEvent gs attacker creature -> Binding.setBlockingCreature blocker (Binding.setBlockingOrBlocked attacker Map.empty)
    _ -> Map.empty
  -- CR 509.3c: the blocked attacker is Somberwald Alpha's "it", and CR 702.130a's
  -- "defending player" (afflict) is CR 508.5's, which every writer of the event
  -- stamps -- Combat.declareBlockers, Combat.becomeBlocked (CR 509.1h's effect)
  -- and Combat.putOntoBattlefieldBlocking (CR 509.4).
  (TriggerCondition.Blocks (BlockTrigger.MkBlockTrigger BlockRole.Attacker _ BlockCount.Once _ _ _), GameEvent.AttackerBlocked (AttackerBlocked.MkAttackerBlocked attacker defending _)) ->
    Binding.setTriggerPlayer defending (Binding.setAttackingCreature attacker Map.empty)
  -- CR 509.3e's "that attacking creature" (Seifer, Balamb Rival), off both of
  -- that form's events: the becoming and an arrival at an attacker blocked
  -- already. Without the second the trigger fires with an empty binding map,
  -- which is why Parun.ZoneTriggerSpec's representativeEvents lists BOTH. The
  -- defending player goes unbound, since the arrival does not carry one.
  -- The arrival's blockers are the ones before it and itself, or on the effect
  -- road the producer's whole set after the change.
  (TriggerCondition.Blocks (BlockTrigger.MkBlockTrigger BlockRole.Attacker _ (BlockCount.AtLeast _ others) _ _ _), GameEvent.AttackerBlocked (AttackerBlocked.MkAttackerBlocked attacker _ blockers)) ->
    Binding.setAttackingCreature attacker (blockCounted (Projection.sourceContext gs (Just you) bearer) board atEvent gs others blockers)
  (TriggerCondition.Blocks (BlockTrigger.MkBlockTrigger BlockRole.Attacker _ (BlockCount.AtLeast _ others) _ _ _), GameEvent.BecameBlocking (BecameBlocking.MkBecameBlocking {BecameBlocking.attacker = attacker, BecameBlocking.blocker = blocker, BecameBlocking.producer = producer, BecameBlocking.blockersBefore = before})) ->
    let after = case producer of
          BlockProducer.ByEffect whole -> whole
          _ -> Set.insert blocker before
     in Binding.setAttackingCreature attacker (blockCounted (Projection.sourceContext gs (Just you) bearer) board atEvent gs others after)
  -- CR 701.3a's "that creature" read from the ATTACHMENT: the host the bearer
  -- went onto, which Enormous Energy Blade taps. A Host end has no arm here at
  -- all, and the two together are the pair -- whichever end of rule
  -- 701.3a's event is not the bearer is the one that earns a name.
  --
  -- Guaranteed given a match rather than conditional, which is what
  -- eventBindingSlots' per-condition promise needs: matchesTrigger has already
  -- declined every event whose host is a player, so Recipient.objectOf answers
  -- Just for every event that reaches here and the Map.empty branch is dead.
  (TriggerCondition.AttachmentChanges (AttachmentTrigger.MkAttachmentTrigger AttachmentEnd.Attachment AttachDirection.Attaches _), GameEvent.BecameAttached (BecameAttached.MkBecameAttached {BecameAttached.host = host})) ->
    maybe Map.empty (\y -> Binding.setAttachedHost y Map.empty) (Recipient.objectOf host)
  -- CR 701.3d's "that permanent": the host the bearer came OFF, which Grafted
  -- Wargear sacrifices. The arm above's mirror off the other event, guaranteed
  -- for the same reason.
  (TriggerCondition.AttachmentChanges (AttachmentTrigger.MkAttachmentTrigger AttachmentEnd.Attachment AttachDirection.Unattaches _), GameEvent.BecameUnattached (BecameUnattached.MkBecameUnattached {BecameUnattached.host = host})) ->
    maybe Map.empty (\y -> Binding.setUnattachedHost y Map.empty) (Recipient.objectOf host)
  -- CR 603.2 read by a bystander: both ends earn a name, Eriette, the
  -- Beguiler's "that permanent" and "that Aura". Guaranteed given a match for
  -- the arms above' reason: matchesTrigger declines a player host here too.
  (TriggerCondition.AttachmentChanges (AttachmentTrigger.MkAttachmentTrigger (AttachmentEnd.Neither _) AttachDirection.Attaches _), GameEvent.BecameAttached (BecameAttached.MkBecameAttached {BecameAttached.attachment = attachment, BecameAttached.host = host})) ->
    Binding.setAttachingObject attachment (maybe Map.empty (\y -> Binding.setAttachedHost y Map.empty) (Recipient.objectOf host))
  (TriggerCondition.AttachmentChanges (AttachmentTrigger.MkAttachmentTrigger (AttachmentEnd.Neither _) AttachDirection.Unattaches _), GameEvent.BecameUnattached (BecameUnattached.MkBecameUnattached {BecameUnattached.attachment = attachment, BecameUnattached.host = host})) ->
    Binding.setAttachingObject attachment (maybe Map.empty (\y -> Binding.setUnattachedHost y Map.empty) (Recipient.objectOf host))
  -- CR 702.134c's "that creature": the creature that was mentored, the event's
  -- second id -- Aegis of the Legion's shield counter goes on it. The MENTOR gets no
  -- slot: matchesTrigger has just proved it is the bearer's host, and no printed
  -- payload points at it.
  --
  -- Unconditional given a match, which is what eventBindingSlots' per-condition
  -- promise needs: every GameEvent.Mentored carries both ids.
  (TriggerCondition.AttachedCreatureMentors, GameEvent.Mentored (Mentored.MkMentored _ mentored)) ->
    Binding.setMentoredCreature mentored Map.empty
  -- CR 702.110b's "a creature": the creature that was exploited, the event's
  -- second id -- Profaner of the Dead's "the exploited creature's toughness"
  -- and Henry Wu, InGen Geneticist's "the exploited creature" read it. The
  -- EXPLOITER gets no slot: under Self, matchesTrigger has just proved it is
  -- the bearer, which Binding.triggerSource already answers, and under Matching
  -- no printed payload names it.
  --
  -- Unconditional given a match, which is what eventBindingSlots' per-condition
  -- promise needs: every GameEvent.Exploited carries both ids.
  (TriggerCondition.Exploits {}, GameEvent.Exploited (Exploited.MkExploited _ exploited)) ->
    Binding.setExploitedCreature exploited Map.empty
  -- CR 702.122b's "that Vehicle": the Vehicle the bearer just crewed, which
  -- Gearshift Ace's "that Vehicle gains first strike until end of turn" reads;
  -- CR 702.171c's Mount likewise, Canyon Vaulter's "that Mount or Vehicle".
  -- The CREWERS get no slot -- matchesTrigger has just proved the bearer is one
  -- of them, and no printed payload points at the others.
  --
  -- Gated on the watched keyword, so under CR 603.1b's AnyOf the other
  -- keyword's event falls through and stamps nothing. Unconditional given a
  -- match, which is what eventBindingSlots' per-condition promise needs: every
  -- GameEvent.Crewed carries a vehicle and every GameEvent.Saddled a mount.
  (TriggerCondition.Crews (CrewRole.Crewer KeywordFamily.Crew), GameEvent.Crewed ev) ->
    Binding.setCrewedOrSaddled (Crewing.vehicle ev) Map.empty
  (TriggerCondition.Crews (CrewRole.Crewer KeywordFamily.Saddle), GameEvent.Saddled ev) ->
    Binding.setCrewedOrSaddled (Saddling.mount ev) Map.empty
  -- CR 702.154c's enlisted creature, under enlist's own slot for "the
  -- tapped creature". Unconditional given a match: every GameEvent.Enlisted
  -- carries it.
  (TriggerCondition.Crews CrewRole.Enlister, GameEvent.Enlisted ev) ->
    Map.singleton Binding.tappedPermanent (Binding.toObject (Enlisted.enlisted ev))
  -- CR 702.122e's rider: the creatures that paid THAT activation's crew cost,
  -- which Mighty Servant of Leuk-o's intervening "if" counts. The event the
  -- rider is about is the one being matched, so taking the set off it is what
  -- makes "only creatures that were tapped to pay the cost of the crew ability
  -- that caused it to trigger" true of a Vehicle crewed twice in a turn. The
  -- VEHICLE gets no slot: it is the bearer, and Binding.triggerSource already
  -- names it.
  --
  -- Unconditional given a match, which is what eventBindingSlots' per-condition
  -- promise needs: every GameEvent.BecameCrewed carries the set, empty where the
  -- cost had no TapForTotalPower component. An empty set still binds, and the
  -- count reads 0 -- which is the rider's own answer, not an absent slot.
  (TriggerCondition.Crews (CrewRole.Vehicle _), GameEvent.BecameCrewed ev) ->
    Binding.setCrewers (Crewing.crewedBy ev) Map.empty
  -- CR 701.26a's permanent, bound because the attachment link is NOT enough:
  -- Blight's "destroy it" names the land that became tapped, which the Aura
  -- leaving the battlefield before its trigger resolves does not change.
  --
  -- Gated on the watched direction, so under CR 603.1b's AnyOf the other
  -- direction's event falls through and stamps nothing. Mesmeric Orb's "that
  -- permanent's controller" reads the untap direction's slot.
  --
  -- A OneOrMore batch names no one permanent, so it stamps CR 603.2c's "that
  -- many" alone: one per permanent, summed by batchBindings (The Millennium
  -- Calendar).
  (TriggerCondition.BecomesTapState watched, GameEvent.BecameTapped tapped)
    | BecomesTapState.batching watched == Batching.EachOccurrence && BecomesTapState.status watched == TapState.Tapped ->
        Binding.setTapStatePermanent TapState.Tapped (BecameTapped.permanent tapped) Map.empty
  (TriggerCondition.BecomesTapState watched, GameEvent.TappedToPay paid)
    | BecomesTapState.batching watched == Batching.EachOccurrence && BecomesTapState.status watched == TapState.Tapped ->
        Binding.setTapStatePermanent TapState.Tapped (TappedToPay.permanent paid) Map.empty
  (TriggerCondition.BecomesTapState watched, GameEvent.BecameUntapped untapped)
    | BecomesTapState.batching watched == Batching.EachOccurrence && BecomesTapState.status watched == TapState.Untapped ->
        Binding.setTapStatePermanent TapState.Untapped untapped Map.empty
  (TriggerCondition.BecomesTapState watched, GameEvent.BecameTapped _)
    | BecomesTapState.status watched == TapState.Tapped -> Binding.setEventAmount 1 Map.empty
  (TriggerCondition.BecomesTapState watched, GameEvent.TappedToPay _)
    | BecomesTapState.status watched == TapState.Tapped -> Binding.setEventAmount 1 Map.empty
  (TriggerCondition.BecomesTapState watched, GameEvent.BecameUntapped _)
    | BecomesTapState.status watched == TapState.Untapped -> Binding.setEventAmount 1 Map.empty
  -- CR 106.12a's permanent, bound for the BecomesTapState arm's reason: Wild
  -- Growth's "its controller" is the enchanted land's controller, and
  -- PlayerRef.HolderOfBound is how a card names it -- CR 109.5's "you" would
  -- answer the Aura's controller instead, which an Aura on an opponent's
  -- land makes a different seat.
  --
  -- Unconditional given a match, an Attached Leaves' claim and for its
  -- reason: matchesTrigger accepts only a GameEvent.TappedForMana whose
  -- permanent IS the bearer's host, so the id is always there.
  (TriggerCondition.TappedForMana (TappedForManaTrigger.MkTappedForManaTrigger TappedPermanent.Attached _ _), GameEvent.TappedForMana tapped) ->
    Binding.setProducedMana (TappedForMana.mana tapped) (Binding.setManaSource (TappedForMana.permanent tapped) Map.empty)
  -- The same slot for the bystander reading: Vernal Bloom's "its controller"
  -- reads it through PlayerRef.HolderOfBound. "That player" is the tapping
  -- player instead (Manabarbs, Mana Flare), who differs where an effect lets
  -- another player tap it (Piracy).
  --
  -- Unconditional given a match, the arm above's reason: matchesTrigger accepts
  -- only a GameEvent.TappedForMana, which carries the permanent and the player
  -- outright.
  (TriggerCondition.TappedForMana (TappedForManaTrigger.MkTappedForManaTrigger (TappedPermanent.Matching _) _ _), GameEvent.TappedForMana tapped) ->
    Binding.setTriggerPlayer (TappedForMana.player tapped) (Binding.setProducedMana (TappedForMana.mana tapped) (Binding.setManaSource (TappedForMana.permanent tapped) Map.empty))
  -- CR 605.1b's resolution read off the bearer's own mana ability: the permanent
  -- needs no slot -- it IS the bearer, whom Binding.triggerSource already names
  -- -- and what the payload reads instead is how much mana the activation made,
  -- which Tyvar the Bellicose's "equal to the amount of mana this creature
  -- produced" takes through Quantity.InSlot.
  --
  -- Unconditional given a match, an Attached TappedForMana's claim and for
  -- its reason: matchesTrigger accepts only a GameEvent.ManaAbilityResolved
  -- whose permanent IS the bearer, and the amount is on the event outright.
  (TriggerCondition.SelfManaAbilityResolves, GameEvent.ManaAbilityResolved resolved) ->
    Binding.setEventAmount (ManaAbilityResolved.amount resolved) Map.empty
  -- CR 726.1's newly crowned player: Garland, Royal Kidnapper's "that player",
  -- whose creature the trigger then targets and whose crown its duration watches.
  -- Bound whichever relation matched, for the reason the LifeChanges arm
  -- gives: eventBindingSlots answers per CONDITION with no relation in hand, so
  -- the slot has to hold for every relation this condition admits. Under You the
  -- crowned player is also CR 109.5's "you", which is a redundancy rather than a
  -- wrong answer.
  --
  -- Unconditional given a match: GameEvent.BecameMonarch carries a PlayerId
  -- outright, and CR 726.3 makes it exactly one.
  (TriggerCondition.PlayerBecomesMonarch _, GameEvent.BecameMonarch crowned) ->
    Binding.setTriggerPlayer (Crowned.player crowned) Map.empty
  -- CR 701.21a's sacrificing player: Vengeful Tracker's "this creature deals 2
  -- damage to THEM", a seat CR 109.5's "you" is not -- the condition's Opponent
  -- relation is what makes the two come apart.
  --
  -- Bound whichever relation matched, the PlayerBecomesMonarch arm's reason:
  -- eventBindingSlots answers per CONDITION with no relation in hand, so the slot
  -- has to hold for every relation this condition admits, and under You it is a
  -- redundant second name rather than a wrong one.
  --
  -- Unconditional given a match: GameEvent.PermanentSacrificed carries a PlayerId
  -- outright, CR 701.21a's sacrifice having exactly one performer.
  --
  -- CR 400.7e's new object BESIDE it -- the card Prowling Geistcatcher's "exile
  -- it" has to move -- and it is the reason this arm is
  -- handed the batch's arrival table at all: CR 603.10a records the sacrifice
  -- BEFORE the move (Event.sacrificeIn), so the id the event carries is the
  -- battlefield permanent CR 400.7 went on to delete and nothing on the event
  -- names what it became. `becameInPublicZone` is keyed by exactly that departed
  -- id, and holds every card a melded or merged permanent became (CR 713.8c,
  -- 731.3c).
  --
  -- In whichever public zone it reached: a CR 614.1 replacement sending it to
  -- exile (Rest in Peace) leaves the sacrifice recorded, and CR 400.7e's "the
  -- zone it moved to" is the exile, proved by Parun.TriggerSpec's "CR 400.7e a
  -- sacrifice redirected to exile is found there".
  --
  -- CONDITIONAL, so the slot is claimed by eventBindingSlotsSometimes rather than
  -- by the floor: a replacement can send the permanent to a HIDDEN zone (a
  -- library), which leaves the table without the row, and delayedPending scans
  -- no batch at all. A payload that then finds nothing is what CR 400.7e
  -- prescribes rather than the silent no-op the card lint exists to catch.
  --
  -- The BEARER's own arrival is not consulted, unlike an Attached Leaves': this is a bystander condition and the permanent the event names is
  -- somebody else's -- Prowling Geistcatcher's "another creature".
  --
  -- CR 603.10a's departed permanent BESIDE both, a bystander Leaves' second
  -- slot for leavesSlots' reason: one printed "it" is two objects, and which one a
  -- card means is the card's business. Prowling Geistcatcher's "if that creature
  -- was a token" is about the permanent as it last existed on the battlefield --
  -- CR 111.7 has since made the token cease to exist -- while its "exile it" is
  -- about the graveyard card. Unconditional, unlike the arrival above:
  -- GameEvent.PermanentSacrificed carries the pre-move id outright, so no shape
  -- of the event withholds it.
  -- A OneOrMore batch counts its sacrifices beside the sacrificer, as a
  -- OneOrMore Discards counts its cards: no one permanent is "it".
  (TriggerCondition.PermanentSacrificed (SacrificeTrigger.MkSacrificeTrigger _ Batching.OneOrMore _ _), GameEvent.PermanentSacrificed ev) ->
    Binding.setEventAmount 1 (Binding.setTriggerPlayer (PermanentWasSacrificed.player ev) Map.empty)
  (TriggerCondition.PermanentSacrificed (SacrificeTrigger.MkSacrificeTrigger _ Batching.EachOccurrence _ _), GameEvent.PermanentSacrificed ev) ->
    let arrival = maybe Map.empty (\arrived -> setArrivals Binding.became arrived Map.empty) (Map.lookup (PermanentWasSacrificed.permanent ev) becameInPublicZone)
     in Binding.setDepartedPermanent (PermanentWasSacrificed.permanent ev) $
          Binding.setTriggerPlayer (PermanentWasSacrificed.player ev) arrival
  -- CR 603.3b's second class, read for that Saga and that player:
  -- GameEvent.AbilityTriggered names the object the chapter ability hangs on
  -- (CR 113.7) and the player who controls it (CR 603.3a), and the watcher is
  -- neither of them. data/cards/synthetic-chronicle-warden.json reads both, and
  -- its Opponent relation is what makes the seat something CR 109.5's "you" is
  -- not.
  --
  -- The Saga under CR 400.7e's slot rather than one of its own, which is a
  -- Matching TurnedFaceUp's case above and settled there: one permanent, one
  -- id, two unrelated objects, and Parun.Engine.Resolve never learns which condition
  -- placed the ability whose slot it is reading, so a second slot would have to
  -- be kept apart by every reader for a distinction no rule draws.
  --
  -- Both unconditional given a match, which is what eventBindingSlots'
  -- per-condition promise needs: matchesTrigger's arm rejects
  -- TriggerSource.Sourceless outright for a Saga's chapter and an attack --
  -- CR 726.2's and CR 702.179d's abilities hang on no Saga -- so every record
  -- it accepts carries an ObjectId, and every record carries a controller.
  -- WatchedAbility.CausedByEntry accepts a sourceless record, Strict Proctor
  -- countering "a triggered ability", and binds nothing off it; no sourceless
  -- ability the rules state (CR 702.179d, CR 726.2, CR 727.2, CR 729.1, CR
  -- 901.8) triggers on an entry, so no record reaches that.
  --
  -- ChapterMoment.Resolves's event carries the same record, read the same way:
  -- Narci, Fable Singer's "that Saga's mana value" is the slot's reader.
  --
  -- And CR 707.10's "that ability" for a watcher of the ability TRIGGERING,
  -- Firebender Ascension's: the id Engine.reactions reserved for it, which
  -- every record that function mints carries.
  (TriggerCondition.AbilityWatch _, GameEvent.AbilityTriggered record) -> watchedAbilityBindings record
  (TriggerCondition.AbilityWatch _, GameEvent.TriggeredAbilityFinished record) -> watchedAbilityBindings record
  -- CR 120.3's "that much", read by the damage's RECIPIENT: Coalhauler Swine's
  -- "whenever this creature is dealt damage, it deals that much damage to each
  -- player". The same reserved slot CR 615.13's prevention and CR 119.9's life
  -- gain stamp (see Binding.eventAmount), and the same reading -- the AMOUNT the
  -- event recorded, never the damager's power or the bearer's: CR 702.19b lets a
  -- trampler split its power across a blocker and a player, and CR 120.2b admits
  -- noncombat damage whose amount its source's power never named at all.
  --
  -- ONE event's amount, which batchBindings sums under Batching.OneOrMore: two
  -- blockers' simultaneous damage (CR 510.2) is one trigger reading the total.
  -- data/scenarios/life-trigger/cr-603-2c-coalhauler-swine-reads-a-double-blocks-total-once.json
  -- proves the sum.
  --
  -- Unconditional given a match, which is what eventBindingSlots' per-condition
  -- promise needs: every GameEvent.DamageDealt carries a DamageEvent.amount,
  -- whichever of CR 120.2's damage kinds it is.
  --
  -- Under Batching.EachOccurrence the DAMAGER takes Binding.combatDamager
  -- beside it, which is CR 120.1's "an object that deals damage is the source
  -- of that damage" -- Belltower Sphinx's "that source's controller mills that
  -- many cards", read through PlayerRef.HolderOfBound. Also unconditional given
  -- a match: DamageEvent.source is an ObjectId outright, so there is nothing to
  -- fail. Not under OneOrMore, whose batch may name several sources.
  --
  -- The slot is not combat-scoped here even though its name is: CR 120.1 makes
  -- every damage event name a source, and Belltower Sphinx's trigger admits a
  -- Prodigal Sorcerer's ping as readily as a blocker's. Pinned by
  -- Parun.TriggerSpec's noncombat board.
  --
  -- The RECIPIENT under `became`, the object the event names: Death Pits of
  -- Rath's "destroy it". For a Self reading it is the bearer again. Also
  -- unconditional given a match, which admits only an object recipient. Not
  -- for a whole batch (Magmatic Galleon), which names no one recipient and
  -- which batchPartition therefore leaves whole.
  (TriggerCondition.IsDealtDamage watched, GameEvent.DamageDealt ev) ->
    let damager = case PermanentIsDealtDamage.batching watched of
          Batching.EachOccurrence -> Binding.setCombatDamager (DamageEvent.source ev)
          Batching.OneOrMore -> id
        recipient = if PermanentIsDealtDamage.wholeBatch watched then Nothing else Recipient.objectOf (DamageEvent.target ev)
        -- CR 120.10's "that excess damage" (Fall of Cair Andros) for an
        -- excess reading, which batchBindings sums to the permanent's excess.
        dealtAmount = if PermanentIsDealtDamage.excess watched then DamageEvent.excess ev else DamageEvent.amount ev
     in maybe id Binding.setBecame recipient (damager (Binding.setEventAmount dealtAmount Map.empty))
  -- CR 120.3's "that many" for a damaged player (Lich), summed across the
  -- batch by batchBindings, and the damaged player under `triggerPlayer`, which
  -- batchPartition splits the batch by. A damaged planeswalker (Vengeful
  -- Pharaoh's) goes under `became` instead, the key batchPartition splits it
  -- off by: it names no player for "that player" to read.
  -- A OneOrMore batch names no one recipient, so it stamps the amount alone.
  (TriggerCondition.PlayerIsDealtDamage watched, GameEvent.DamageDealt ev)
    | PlayerIsDealtDamage.batching watched == Batching.OneOrMore -> Binding.setEventAmount (DamageEvent.amount ev) Map.empty
  (TriggerCondition.PlayerIsDealtDamage _, GameEvent.DamageDealt ev) ->
    maybe id Binding.setTriggerPlayer (Recipient.playerOf (DamageEvent.target ev)) (maybe id Binding.setBecame (Recipient.objectOf (DamageEvent.target ev)) (Binding.setEventAmount (DamageEvent.amount ev) Map.empty))
  -- CR 603.2c's "that many" (Rakshasa Vizier): THIS event's contribution to the
  -- batch, the number of cards it moved that the condition admits. A meld's entry
  -- is one event moving two (CR 701.42a); every other move, one. batchBindings
  -- sums the contributions across the group. Unconditional given a match, which
  -- admits a zone change only.
  --
  -- Beside it, "those cards" (Spirit of Resilience): the admitted departures
  -- themselves under `departedPermanent`, a group batchBindings joins, each read
  -- by CR 608.2h's last known information, leavesZoneSlots' reason.
  (TriggerCondition.LeavesZone t, GameEvent.Moved m)
    | LeavesZoneTrigger.batching t == Batching.OneOrMore ->
        let admitted = admittedDepartures gs bearer you t m
         in departedGroup t admitted (Binding.setEventAmount (Natural.length admitted) Map.empty)
  -- CR 730.4a's crossing moves one card, which the match arm has admitted.
  (TriggerCondition.LeavesZone t, GameEvent.LeftTheGame l)
    | LeavesZoneTrigger.batching t == Batching.OneOrMore ->
        departedGroup t (Seq.singleton (LeftTheGame.object l)) (Binding.setEventAmount 1 Map.empty)
  -- The card a hand received, under Binding.handArrival rather than CR 400.7e's
  -- `became`, which a hidden destination withholds (CR 400.2). Kithkin
  -- Brinefarer, Volatile Rift and Veteran Ghoulcaller read it.
  (TriggerCondition.LeavesZone _, GameEvent.Moved m)
    | ZoneChange.to (Moved.change m) == Zone.Hand ->
        Binding.setHandArrival (ZoneChange.object (Moved.change m)) Map.empty
  -- CR 603.1b's multi-condition ability, bound as the UNION of what its branches
  -- stamp off this one event -- the only answer that fills a slot two branches
  -- name. Case of the Pilfered Proof's "whenever a Detective you control enters
  -- or is turned face up, put a +1/+1 counter on IT" is the reader: both branches
  -- stamp `became`, so the payload finds the subject whichever one matched.
  --
  -- A BRANCH THE EVENT DID NOT MATCH contributes nothing, this function casing on
  -- (condition, event) PAIRS: a branch watching another event class falls to the
  -- wildcard below. Two branches of one class both stamp, off the SAME event, so
  -- they agree on the id and Map.unions' left bias settles nothing.
  --
  -- Below eventBindingSlots' floor, never above it: that function INTERSECTS, and
  -- an intersection is a subset of every branch's stamps, so every slot it
  -- promises is stamped by whichever branch matched. The slots only some branch
  -- binds are eventBindingSlotsSometimes' AnyOf arm.
  (TriggerCondition.AnyOf conditions, _) ->
    Map.unions (fmap (\c -> eventBindingsOver board atEvent gs bearerBecame becameInPublicZone bearer you c event) conditions)
  -- CR 609.1's causer's controller, Karmic Justice's "that opponent", beside
  -- what the narrowed condition binds. A matched event records a cause
  -- (Event.Match's CausedBy arm), so the slot is claimed unconditionally.
  (TriggerCondition.CausedBy narrowed, _) ->
    maybe id (Binding.setCausingController . Cause.controller) (causeOf event) $
      eventBindingsOver board atEvent gs bearerBecame becameInPublicZone bearer you (CausedBy.condition narrowed) event
  -- CR 706.2: the number the condition compared, Mr. House, President and CEO's
  -- "if you rolled 6 or higher".
  (TriggerCondition.PlayerRollsResult _, GameEvent.DieResultSettled settled) -> Binding.setEventAmount (DieResult.result settled) Map.empty
  (TriggerCondition.PlayerRollsResult _, GameEvent.RolledToVisit rolled) -> Binding.setEventAmount (DieResult.result rolled) Map.empty
  -- The CR 701/702 keyword-action conditions reach this fallthrough and
  -- stamp nothing, deliberately: no card in the pool reads the scrying player,
  -- the plotted card, the explorer or the forager, and
  -- a self-scoped PermanentActs batch's "it" is the bearer, which CR 113.7a's source slot
  -- already names. eventBindingSlots claims nothing for any of them; see that
  -- function's arms.
  --
  -- CR 705.2's FlipsCoin reaches it too, under either outcome, on the
  -- same reasoning: the winner or loser is CR 109.5's "you", whom Binding.setYou
  -- already names, and Tavern Scoundrel's "create two Treasure tokens" and
  -- Karplusan Minotaur's targeted damage read nothing else off the flip.
  --
  -- CR 603.12's Reflexive reaches it NECESSARILY rather than by choice: it
  -- admits no event at all, so delayedPending never calls this for one and there
  -- is nothing an arm could read. What such an ability knows comes from CR
  -- 603.7c's captured environment instead.
  _ -> Map.empty

-- CR 603.2c's second sentence inside one batch: the seats and objects that
-- split a batch-scoped condition's group into several occurrences, read off the
-- bindings eventBindings stamped for one member. Empty for every other
-- batch-scoped condition, whose group is one occurrence whole.
--
-- For PermanentsDealDamageToPlayer, the damagers' controller and the
-- damaged player. The controller where the printing names it -- "you
-- control", "an opponent controls" -- since Norn's Decree's "one or
-- more creatures AN OPPONENT controls" is one occurrence per opponent whose
-- creatures connected, CR 727.2's "a player controls" grouped the same way
-- below. The damaged player because CR
-- 506.2a and CR 508.1b let one CR 510.2 step damage several players, and "to
-- a player" is one occurrence per player hit: Feline Sovereign's "that player
-- controls" and The Raven's Warning's "that player's hand" name one seat. "Or
-- battle" adds one per battle hit, keyed by the battle under `became`.
-- Not for "to one or more players" (Forth Eorlingas!), whose eventBindings arm
-- stamps no `triggerPlayer`, nor for a filter naming no controller (Witch-king
-- of Angmar), whose arm stamps no controller.
-- data/scenarios/card-trigger/cr-603-2c-feline-sovereign-triggers-once-per-player-its-cats-hit.json
-- proves the split, and
-- data/scenarios/card-trigger/cr-603-2c-witch-king-triggers-once-whoever-controls-the-damagers.json
-- the whole.
batchPartition :: TriggerCondition.TriggerCondition -> Map.Map SlotName.SlotName Binding.Type.Binding -> Seq.Seq (Either PlayerId.PlayerId ObjectId.ObjectId)
batchPartition cond bindings =
  let seat slot = maybe Seq.empty (Seq.singleton . Left) (Map.lookup slot (Binding.playerSlots bindings))
      object slot = maybe Seq.empty (Seq.singleton . Right) (Map.lookup slot (Binding.objectSlots bindings))
   in case cond of
        -- One occurrence per damager: Noble Purpose's "a creature you control deals
        -- combat damage" fires for each creature that connected in the CR 510.2 step,
        -- and Spirit Link's "deals damage" for its host's one damage event. A Self
        -- reading has one damager, the bearer, so the split leaves it whole, and a
        -- trigger naming a recipient is batch-scoped only for the first time each
        -- turn (Stensia) or for "one or more" (Briarbridge Patrol), split per
        -- damager the same way.
        TriggerCondition.DealsDamage _ -> object Binding.combatDamager
        TriggerCondition.PermanentsDealDamageToPlayer _ -> seat Binding.damagersController <> seat Binding.triggerPlayer <> object Binding.became
        -- CR 727.2's "one or more creatures A PLAYER controls": one occurrence per
        -- damagers' controller. The damaged player is the holder, one seat already.
        TriggerCondition.CreaturesDealtCombatDamageToInitiative -> seat Binding.damagersController
        -- CR 603.2c: one occurrence per damaged player, and per damaged planeswalker
        -- beside it -- Vengeful Pharaoh's ruling (2011-09-22) that damage to you and
        -- a planeswalker you control at once triggers it twice.
        -- data/scenarios/card-trigger/cr-603-2c-vengeful-pharaoh-triggers-once-for-you-and-once-per-planeswalker.json
        -- proves the split.
        -- OneOrMore is the whole batch (Fblthp, Impossibly Lost): its eventBindings
        -- arm stamps neither key.
        TriggerCondition.PlayerIsDealtDamage _ -> seat Binding.triggerPlayer <> object Binding.became
        -- One occurrence per damaged permanent: Death Pits of Rath's "a creature is
        -- dealt damage" destroys each creature a batch damaged, and Ripjaw Raptor's
        -- Self reading has one. A whole batch (Magmatic Galleon's "one or more
        -- creatures") stamps no `became`, so the split leaves it whole.
        TriggerCondition.IsDealtDamage _ -> object Binding.became
        -- CR 601.2c: one occurrence per targeting object, each its own announcement,
        -- even where several land in one group -- Hive Mind's copies, made inside its
        -- ForEach's bracket. data/scenarios/leyline-of-combustion-burns-once-per-hive-mind-copy.json
        -- proves the split.
        TriggerCondition.BecomesTargeted c | BecomesTargetedTrigger.batching c == Batching.OneOrMore -> object Binding.targetingObject
        -- The branch that matched is the one that stamped, eventBindings' AnyOf arm's
        -- reading.
        TriggerCondition.AnyOf conditions -> Maybe.fromMaybe Seq.empty (Foldable.find (not . Seq.null) (fmap (\x -> batchPartition x bindings) conditions))
        TriggerCondition.CausedBy narrowed -> batchPartition (CausedBy.condition narrowed) bindings
        -- CR 508.3b / 603.2c: one occurrence per attacked player, however many
        -- attacking players' BecameAttacked name them -- Garruk, Curse Breaker's
        -- creatures attacking bob and carol in one declaration are two. A Source
        -- subject stamps no player: its one target is the bearer.
        -- data/scenarios/garruk-curse-breaker-triggers-once-per-opponent-attacked.json
        -- proves the split.
        TriggerCondition.Attacks (AttackTrigger.Attacked _) -> seat Binding.triggerPlayer
        -- CR 603.2c: "one or more creatures an opponent controls" is one occurrence
        -- per attacking player (CR 805.10a allows several).
        -- data/scenarios/coveted-jewel-triggers-once-for-each-attacking-opponent.json
        -- proves the split.
        TriggerCondition.Attacks (AttackTrigger.Unblocked _) -> seat Binding.attackingPlayer
        -- CR 603.2c: "a player discards one or more cards" is one occurrence per
        -- discarder -- Tinybones, Pocket Nuisance's enters trigger making bob and
        -- carol discard at once is two.
        -- data/scenarios/tinybones-pocket-nuisance-makes-each-opponent-discard-and-pings-them-once-per-discarding-player.json
        -- proves the split.
        TriggerCondition.Discards _ -> seat Binding.triggerPlayer
        -- CR 603.2c: "a player mills one or more creature cards" (Zellix, Sanity
        -- Flayer) is one occurrence per miller. A trigger naming no player stamps
        -- none, so The Wise Mothman's batch stays whole (its ruling).
        TriggerCondition.Mills _ -> seat Binding.triggerPlayer
        -- CR 603.2c: an EachPermanent is one occurrence per permanent, and per
        -- player (All Will Be One's ruling), its kinds' and putters' records joined
        -- (batchBindings sums "that many"). A Self holder and an EachBatch stamp
        -- neither key, so the split leaves them whole.
        TriggerCondition.CountersChange _ -> object Binding.became <> seat Binding.triggerPlayer
        -- A wildcard where batchScoped is exhaustive: a batch condition splits only
        -- where an arm above says by what.
        _ -> Seq.empty

-- CR 603.2c's FIRST sentence, read back: a batch-scoped condition's trigger event
-- is the whole Parun.Types.EventGroup (one `batchPartition` key's share of it),
-- so its bindings are the JOIN of what each member it matched contributes, in
-- log order. Binding.amount ADDS across members -- "that many" counts the batch,
-- not its first event -- Binding.objects appends, and Binding.kinds adds per
-- kind ("those kinds of counters" are the batch's). Binding.targets unites under
-- Binding.damagedPlayers alone, the one slot whose members name different
-- players of one occurrence; every other slot and field keeps
-- Binding.mergeBinding's left bias. Called by both gatherers, eventTriggers and delayedPending, with the
-- per-member eventBindings of every matching member.
--
-- Parun.LeavesTriggerSpec's Rakshasa Vizier group proves the sum: two cards
-- exiled from one graveyard in one group are two Moved events.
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
-- Filter is read in (Parun.Types.BlockTrigger's frame). Counterpart frames it by `named`, the
-- creature the trigger's own Filter admitted, as the event's board sample shows
-- it (postEventView, CR 603.10 and 509.3f): its controller is "you", its
-- measures the source's. No Quarter's scenarios in data/scenarios are the proof.
counterpartContext :: Filter.Context -> Map.Map ObjectId.ObjectId (BattlefieldCandidate.BattlefieldCandidate PC.ProjectedCharacteristics) -> GameState.GameState -> GameState.GameState -> PairwiseFrame.PairwiseFrame -> ObjectId.ObjectId -> Filter.Context
counterpartContext context board atEvent gs frame named = case frame of
  PairwiseFrame.Source -> context
  PairwiseFrame.Counterpart ->
    let view = postEventView board atEvent gs named
     in Projection.withCharacteristicsFrom view named gs (Filter.contextIn gs (view >>= Filter.controller) (Just named))

-- CR 509.3: the slots eventBindings stamps for a block trigger. The blocker for
-- CR 509.3a / 509.3e's blocking side (Super-Soldier Serum's "it"), the other
-- creature for CR 509.3b / 509.3d (Loyal Sentry's attacker, flanking's
-- blocker) with the named creature beside it (Infinite Authority's "first
-- creature"), the attacker and CR 508.5's defending player for CR 509.3c
-- (afflict), and the attacker alone for CR 509.3e's attacking side (Seifer,
-- Balamb Rival), whose arrivals carry no defending player. Both CR 509.3e
-- sides add the creatures counted (Godsend's "those creatures").
blockSlots :: BlockRole.BlockRole -> BlockCount.BlockCount -> Set.Set SlotName.SlotName
blockSlots role count = case (role, count) of
  (BlockRole.Blocker, BlockCount.Once) -> Set.singleton Binding.blockingCreature
  (BlockRole.Blocker, BlockCount.AtLeast {}) -> Set.fromList [Binding.blockingCreature, Binding.blockCreatures]
  (BlockRole.Blocker, BlockCount.EachCreature _) -> Set.fromList [Binding.blockedCreature, Binding.blockingOrBlocked]
  (BlockRole.Attacker, BlockCount.Once) -> Set.fromList [Binding.attackingCreature, Binding.triggerPlayer]
  (BlockRole.Attacker, BlockCount.AtLeast {}) -> Set.fromList [Binding.attackingCreature, Binding.blockCreatures]
  (BlockRole.Attacker, BlockCount.EachCreature _) -> Set.fromList [Binding.blockingCreature, Binding.blockingOrBlocked]

-- CR 603.10's first sentence: `oid` as the event's own board sample shows it
-- (Projection.sampledView), and CR 608.2h's last known information for an id
-- the sample does not hold -- one gone before the sample was taken, or any id
-- when the caller has no sample (an empty board).
postEventView :: Map.Map ObjectId.ObjectId (BattlefieldCandidate.BattlefieldCandidate PC.ProjectedCharacteristics) -> GameState.GameState -> GameState.GameState -> ObjectId.ObjectId -> Maybe Filter.View
postEventView board atEvent gs oid = case Map.lookup oid board of
  Just candidate -> Just (Projection.sampledView board atEvent oid candidate gs)
  Nothing -> Projection.viewWithLastKnown oid gs oid

-- CR 726.2 / CR 727.2: the creature that dealt this event's COMBAT damage to
-- `victim`, paired with who controlled it. Nothing for any other event, and
-- Nothing for a source that was not a creature then.
--
-- Read off `board`, the event's CR 603.10 sample (Event.Trigger.battlefieldAt),
-- and never last known information: the damager is judged as it stood
-- immediately after the damage, and the CR 704.5g destruction that kills a
-- trampler its blocker traded with is a LATER event, which changeZone answers
-- with a fresh id. Proved by Parun.InitiativeSpec's "CR 727.2 a trampler that
-- trades with its blocker still hands the initiative over".
--
-- Both halves come from the ONE sample, so "was it a creature?" and "whose was
-- it?" cannot be answered about two different boards.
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
-- admits, read off CR 608.2h's last known information: by the time CR 603.10
-- checks, each is gone from the zone it left. Every departure is asked, not
-- only ZoneChange.departed, since a meld's entry is one event for several cards
-- (CR 701.42a). The zones and the turn are Match.leavesZone's questions, not
-- this one's.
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
  -- CR 400.1: "your graveyard" is the pile the card LEFT, off CR 608.2h's
  -- record -- its owner's except between an ownership change and the move that
  -- follows it (Tempest Efreet), where the owner names the wrong seat.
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
-- Filter admits, each with its per-recipient share, read off CR 608.2h's last
-- known information, zone included, since a source may have left by now. A
-- source whose share is 0 is not admitted: rule 615.13 fires where some damage
-- "is prevented", and CR 615.12's inert application prevented none of that
-- source's. `context` is the caller's, so the match arm can pass the delayed
-- ability's slot objects (CR 603.7c).
admittedPreventedSources :: Filter.Context -> GameState.GameState -> Filter.Type.Filter Keyword.Type.Keyword -> DamagePrevented.DamagePrevented -> Map.Map ObjectId.ObjectId (Map.Map Recipient.Recipient Numeric.Natural.Natural)
admittedPreventedSources context gs f =
  let admits damager share =
        Foldable.sum share > 0 && maybe False (\view -> Filter.matches context (Count.lastZoned gs damager view) f) (Projection.viewWithLastKnown damager gs damager)
   in Map.filterWithKey admits . DamagePrevented.amounts

-- The attackers the declaring players declared that the Filter admits, CR
-- 508.3c's "a creature that player controls" read off the declaration's
-- attacking players (`declaringPlayers`) and each viewed as admitsAttacker
-- views it, framed by the bearer: each of Count.declaredThisCombat, so one that
-- left after the attack is counted.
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
-- occurrence however many of its members declared? Where its batching says so
-- ("whenever one or more creatures attack", Lightmine Field), or its player
-- reads as the team: "your team attacks" (Valor's Reach) or a planar "you" under
-- CR 901.12c (City of the Daleks).
combinedDeclaration :: Filter.Context -> DeclarationTrigger.DeclarationTrigger -> Bool
combinedDeclaration context t =
  DeclarationTrigger.batching t == Batching.OneOrMore
    || Filter.readRelation context (DeclarationTrigger.player t) == PlayerRelation.YourTeam

-- declaringPlayers framed by the bearer, admitsAttacker's context.
declaringFor :: GameState.GameState -> ObjectId.ObjectId -> PlayerId.PlayerId -> DeclarationTrigger.DeclarationTrigger -> PlayerId.PlayerId -> PlayerId.PlayerId -> Bool
declaringFor gs bearer you t = declaringPlayers gs bearer (Projection.sourceContext gs (Just you) bearer) t you

-- Whether the Filter admits this declared attacker, viewed off `board`, the
-- event's CR 603.10 sample (`postEventView`), and framed by the bearer:
-- admittedAttackers' reading. A state-based action after the attack (CR
-- 704.5m burying an Aura) changes nothing it admits: data/scenarios's
-- rigo-streetwise-mentor-draws-nothing-when-the-small-attacker-shrinks-only-after-the-attack
-- proves it; Count.declaredThisCombat keeps one that leaves.
admitsAttacker :: Map.Map ObjectId.ObjectId (BattlefieldCandidate.BattlefieldCandidate PC.ProjectedCharacteristics) -> GameState.GameState -> GameState.GameState -> ObjectId.ObjectId -> PlayerId.PlayerId -> Filter.Type.Filter Keyword.Type.Keyword -> ObjectId.ObjectId -> Bool
admitsAttacker board atEvent gs bearer you f oid = maybe False (\view -> Filter.matches (Projection.sourceContext gs (Just you) bearer) view f) (postEventView board atEvent gs oid)

-- CR 508.3: the slots eventBindings stamps for an attack trigger, each off the
-- event its arity matches. A declared or unblocked attacker and CR 508.5's
-- defending player (annihilator's "defending player", exalted's "that
-- creature"); the attacked player under the reserved "that player" slot
-- (Seifer, Balamb Rival's "that player controls"), where the attacked is a
-- player, and CR 508.3e's attacking player beside it (Archnemesis' "attach
-- this Aura to that player") and the creatures attacking it (Garruk, Curse
-- Breaker's "those creatures"); and the declaring player, with the creatures a
-- count admitted (Tyvar the Bellicose's "they") and the players those attack
-- (Zurzoth, Chaos Rider's "those players"). A batch of unblocked attackers
-- names their controller alone (Coveted Jewel's "that player").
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
  AttackTrigger.Unblocked t -> case UnblockedTrigger.batching t of
    Batching.EachOccurrence -> Set.fromList [Binding.attackingCreature, Binding.triggerPlayer]
    Batching.OneOrMore -> Set.singleton Binding.attackingPlayer

-- Whether every target the subject admits is a player, so that "that player"
-- is bound for each match. A subject a planeswalker answers too (Rigo,
-- Streetwise Mentor's "a player or planeswalker") binds it only when a player
-- was attacked, which eventBindingSlotsSometimes claims.
attacksPlayersAlone :: AttackedSubject.AttackedSubject -> Bool
attacksPlayersAlone subject = case subject of
  AttackedSubject.Related _ kinds -> kinds == Set.singleton AttackTargetKind.OfPlayer
  AttackedSubject.NamedBySource _ kinds -> kinds == Set.singleton AttackTargetKind.OfPlayer
  AttackedSubject.Source -> False
  AttackedSubject.PlayerWho _ -> True

-- CR 400.7: what eventBindings stamps for a LeavesZone, as (guaranteed given
-- a match, bound for some matches only). CR 400.7e's `became` is never bound:
-- the trigger admits hidden destinations (CR 400.2), and no payload in the pool
-- names the card. A batch binds CR 603.2c's "that many" (Rakshasa Vizier), each
-- event's share summed by batchBindings, and, for a Matching subject, "those
-- cards" (Spirit of Resilience's "from among those cards") under
-- `departedPermanent`, Leaves' batch slot: the departed ids, read by CR
-- 608.2h's last known information, bound whatever the destination (CR 603.10a
-- looks back at the cards as they left). A single card that reached a hand is
-- bound under Binding.handArrival (Kithkin Brinefarer's "that card"),
-- guaranteed when the trigger pins the destination to a hand and bound only
-- sometimes when it names none. A Self subject binds the same less the group:
-- the bearer is the card that left, which the source slot already names.
leavesZoneSlots :: LeavesZoneTrigger.LeavesZoneTrigger -> (Set.Set SlotName.SlotName, Set.Set SlotName.SlotName)
leavesZoneSlots t = case LeavesZoneTrigger.batching t of
  Batching.OneOrMore -> case LeavesZoneTrigger.card t of
    ActingPermanent.Matching _ -> (Set.fromList [Binding.eventAmount, Binding.departedPermanent], Set.empty)
    ActingPermanent.Self -> (Set.singleton Binding.eventAmount, Set.empty)
  Batching.EachOccurrence -> case LeavesZoneTrigger.to t of
    Just Zone.Hand -> (Set.singleton Binding.handArrival, Set.empty)
    Just _ -> (Set.empty, Set.empty)
    Nothing -> (Set.empty, Set.singleton Binding.handArrival)

-- CR 603.6: what eventBindings stamps for a PutIntoZone, each guaranteed given a
-- match. CR 400.7e's arrival under `became` (Planar Void's "exile THAT CARD")
-- where `bindsArrival` says so, and nothing otherwise.
putIntoZoneSlots :: PutIntoZoneTrigger.PutIntoZoneTrigger -> Set.Set SlotName.SlotName
putIntoZoneSlots t
  | bindsArrival t = Set.singleton Binding.became
  | otherwise = Set.empty

-- Does a PutIntoZone bind CR 400.7e's arrival? Only a Matching card's, and
-- only into a public zone, which that rule's proviso asks (CR 400.2): Dutiful
-- Knowledge Seeker's library names no card. A Self subject's bearer already IS
-- the arriving incarnation, which the source slot names (Narcomoeba, Serra
-- Avatar's "shuffle IT").
bindsArrival :: PutIntoZoneTrigger.PutIntoZoneTrigger -> Bool
bindsArrival t = case PutIntoZoneTrigger.card t of
  ActingPermanent.Self -> False
  ActingPermanent.Matching _ -> not (Game.isHiddenZone (PutIntoZoneTrigger.to t))

-- CR 400.7e's arrival, as bindsArrival admits it. Per occurrence the one card;
-- a OneOrMore batch stamps it as a one-member GROUP, which batchBindings joins
-- across the batch (CR 603.2c), entersBindings' reason: Hedge Shredder's "put
-- them onto the battlefield tapped" names every land card milled at once.
arrivalBindings :: PutIntoZoneTrigger.PutIntoZoneTrigger -> ObjectId.ObjectId -> Map.Map SlotName.SlotName Binding.Type.Binding
arrivalBindings t arrival = case PutIntoZoneTrigger.batching t of
  Batching.EachOccurrence -> Binding.setBecame arrival Map.empty
  Batching.OneOrMore -> Binding.setBecameGroup (Seq.singleton arrival) Map.empty

-- CR 603.6a: the slots an entry trigger stamps, by subject: the floor, then
-- those bound only sometimes.
--
-- A Self subject's entrant IS the bearer, so CR 113.7a's source slot already
-- names it and `became` would be a second name for one object. It binds the
-- host it entered attached to ("enters attached to a creature"), as the trigger
-- is placed, so Infinite Reflection copies it even once the Aura has moved on
-- (its ruling, 2012-05-01): through CR 608.2h's record where CR 704.5m buried
-- the Aura before the trigger was placed (CR 704.3), which data/scenarios/copy's
-- Infinite Reflection scenario proves. Only sometimes, since only an entrant
-- attached to an object has one; data/cards/infinite-reflection.json is the
-- reader.
--
-- A Matching subject binds CR 400.7e's `became` in the ENTRY direction: the
-- object that moved is the entrant, and what it became is the permanent now on
-- the battlefield -- ZoneChange.object, the field leavesBindings reads for the
-- same reason. The SAME slot as a death's, CR 400.7e being one rule with two
-- readings. What differs is which object CR 113.7a's source happens to be, a
-- fact about the CONDITION rather than the slot: a self death matches the
-- departing incarnation, so `triggerSource` and `became` are two incarnations of
-- one card, while here the bearer is another permanent entirely. Two slots
-- would have to be kept apart by every reader for a distinction no rule draws
-- -- and Resolve, where the slot is read, never learns which condition placed
-- the ability. The public-zone proviso holds by construction, `to ==
-- Battlefield` having already been required. Bound whatever the Filter admits,
-- creature or not: whether the entrant can RECEIVE what the payload does is the
-- payload's question (CR 120.1a for damage), and a binding that existed only
-- for creatures would make the slot's presence depend on the entrant, which
-- eventBindingSlots cannot express. On the floor, so guaranteed given a match.
--
-- A OneOrMore batch stamps the same entrant as a one-member GROUP, so
-- batchBindings' append joins the whole entry event's entrants under one slot
-- (CR 603.2c) where a recipient would keep only the first: Dunbarrow
-- Revivalist's boon attaches its Role to "one of them", which a choice among the
-- group reads.
--
-- A single entrant the Filter requires to be attacking (CR 508.4) is also bound
-- under Binding.attackingCreature, the slot a declared attacker's is, so CR
-- 603.1b's "attacks or enters attacking" shares one "that creature" across
-- both branches: data/cards/arni-metalbrow.json is the reader.
--
-- A single entrant's controller is CR 603.2's "that player", under
-- Binding.triggerPlayer, off the sample the match read: Confounding Conundrum's
-- "if that player had another land enter ... they return a land" is the
-- reader. Guaranteed given a match, a permanent always having a controller (CR
-- 108.4). Who PUT it there is its own slot, Binding.putter, since CR
-- 110.2a lets the two differ. A OneOrMore batch binds neither: its entrants may
-- have several.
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

-- CR 601.2c / 603.2c: which slots a becomes-targeted trigger binds on every
-- match (eventBindingSlots' floor) and which only sometimes. Every one binds the
-- targeting object and, under `triggerPlayer`, its controller as it targeted,
-- both guaranteed given a match: every GameEvent.BecameTarget carries them, so
-- unlike a departure's `became` there is no shape of the event that withholds
-- either.
--
-- The event's player rather than the object's holder, so a spell countered or
-- stolen before the trigger resolves changes nothing: ward's "unless that
-- player pays" (CR 702.21a), Ashenmoor Liege's and Thunderbreak Regent's "that
-- player". A card saying "its controller" reads the targeting object instead.
--
-- A Self subject binds nothing else. The TARGETED object is the bearer, already
-- bound as CR 113.7a's source, so it gets no second name.
--
-- A Matching subject per permanent adds CR 601.2c's "that creature" read by a
-- bystander: the permanent that became the target, which Cowardice returns to
-- its owner's hand, and only sometimes when a subject including a player may
-- admit the player instead (Unsettled Mariner). The targeting object beside it
-- is Diffusion Sliver's "counter that spell or ability unless its controller
-- pays {2}".
--
-- A Player subject per occurrence binds nothing else, as a Self one does: Amulet
-- of Safekeeping's "counter that spell or ability unless its controller pays
-- {1}". With a PLAYER targeted there is no bearer-shaped slot that would already
-- name it. Dormant Gomazoa's "untap this creature" reads the
-- bearer and never this slot; a slot promised but unread is harmless.
--
-- A OneOrMore batch adds nothing: CR 603.2c makes the whole announcement the
-- trigger event, so no one permanent it named is the thing the condition is
-- about. Its "that player" is Leyline of Combustion's, whose scenario's
-- Aethersnatch proves the event's player is read. The targeting object is what
-- batchPartition splits a group by.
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

-- CR 708.7 through CR 603.2: which slots a turned-face-up trigger binds on
-- every match (eventBindingSlots' floor) and which only sometimes.
--
-- A Self subject's floor is a DELIBERATE empty rather than an arm nobody wrote:
-- the event names the permanent, and CR 113.7a's source slot already names it.
-- eventBindings' fallthrough would answer the same for a condition that had been
-- forgotten, which is exactly why it is spelled out here: Parun.TriggerSpec pins
-- the two against each other. Its CR 702.37f / 702.168e X is bound only when the
-- cost that turned the permanent up had an X in it (Warbreak Trumpeter's morph
-- {X}{X}{R}), and never down an effect's road up, which chose none.
--
-- A Matching subject is the same event read by a bystander, and here the floor
-- is NOT empty. CR 113.7a's source slot names the WATCHER rather than the
-- permanent that turned over, so the subject needs a slot of its own, and Pine Walker's "untap that
-- creature" is the printing that reads it. The zone-change slot, widened; see
-- eventBindings' arm for why it is that slot and not a new one.
--
-- ALWAYS bound and never sometimes, which is what Binding.became's own contract
-- demands: GameEvent.TurnedFaceUp carries one ObjectId unconditionally, so
-- unlike CR 400.7e's hidden-destination case (eventBindingSlotsSometimes)
-- there is no shape of this event that withholds it.
turnedFaceUpSlots :: ActingPermanent.ActingPermanent -> (Set.Set SlotName.SlotName, Set.Set SlotName.SlotName)
turnedFaceUpSlots subject = case subject of
  ActingPermanent.Self -> (Set.empty, Set.singleton Binding.variableX)
  ActingPermanent.Matching _ -> (Set.singleton Binding.became, Set.empty)

-- CR 603.6c: which slots a leaves-the-battlefield trigger is GUARANTEED to bind
-- given a match (eventBindingSlots' floor), and which only for some of its
-- departures (eventBindingSlotsSometimes), by subject and destination.
--
-- CR 603.10a's departed permanent (`departedPermanent`) for a bystander or bound
-- subject: one printed "it" is two objects, and a card names whichever its
-- sentence means -- Cleopatra, Exiled Pharaoh's counters and Resourceful
-- Defense's "if it had counters" are the permanent as it last existed, which
-- only CR 608.2h still answers for. Every zone change carries
-- ZoneChange.departed, and a departure from the game carries the id itself.
-- Beside it, CR 400.3's OWNER under `triggerPlayer`, Warped Devotion's "that
-- player discards a card": the zone-change funnel files CR 608.2h's record of the
-- departing id in the same write that deletes it, so it survives CR 704.5d
-- taking a token away. A self subject needs neither: it IS the source.
--
-- CR 400.7e's new object (`became`) where the destination is public (CR 400.2):
-- Promise of Tomorrow's "exile it", Whippoorwill's "exile the creature". The
-- floor where every named destination is public, and only sometimes where the
-- trigger admits a hidden one or any departure at all (CR 603.6c's leaving the
-- game reaches no zone); synthetic-persistent-roaches.json is that reader.
--
-- For an Attached subject `became` is instead CR 400.7f's: the AURA's own
-- incarnation in its owner's graveyard (Screams from Within's "return this
-- card"), on the floor where a destination is named and sometimes where none
-- is, since CR 800.4a can take the Aura from the game with its host. The
-- host's CR 400.7e arrival is `departedCard` there, on `became`'s terms for a
-- Self subject (Journey to Eternity's "return it").
--
-- Not implemented: the EQUIPMENT bearer of an Attached subject, which CR 704.5n
-- leaves standing, so CR 400.7f mints no incarnation for it and the floor
-- over-claims `became`. The classification is per CONDITION and cannot see the
-- bearer's subtypes; nothing in the pool reads the slot there (Skullclamp's
-- payload names none) (#3153).
--
-- Nothing for a Haunted subject (rule 702.55b's ability speaks about the
-- creature it HAUNTS, never the deceased).
--
-- A OneOrMore batch binds `departedPermanent`, and `became` on the terms above,
-- each as a GROUP per departure that batchBindings joins across the batch (CR
-- 603.2c), and only for a bystander subject, entersBindings' reason: The
-- Skullspore Nexus's "the total power of those creatures", each read by CR
-- 608.2h's last known information, and Rinoa, Angel Wing's "return one of
-- them". No singular slot: one naming one of several departed permanents is no
-- partial binding but a wrong one.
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
-- arrivals. eventBindings is reached only past a match, so the event is one
-- the trigger admitted.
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
-- 508.3e only the attacking player's (Garruk, Curse Breaker's "those
-- creatures"), and only those the trigger's count admits (Attuma, Atlantean
-- Warlord's "Merfolk you control"), each off Count.declaredThisCombat as
-- admittedAttackers reads them.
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
  (AttackTrigger.Unblocked t, GameEvent.AttackerUnblocked u) -> case UnblockedTrigger.batching t of
    Batching.EachOccurrence -> Binding.setTriggerPlayer (AttackerUnblocked.defender u) (Binding.setAttackingCreature (AttackerUnblocked.attacker u) Map.empty)
    -- The controller off the sample the matcher read the Filter through,
    -- which batchPartition splits by.
    Batching.OneOrMore -> maybe id Binding.setAttackingPlayer (Filter.controller =<< postEventView board atEvent gs (AttackerUnblocked.attacker u)) Map.empty
  _ -> Map.empty

-- CR 508.5 / 802.2a: `moved`, reselected (CR 508.7), are now attacking `seat`
-- or a permanent of theirs, so each ability on the stack that one of them
-- triggered by attacking has `seat` as its "defending player" (Portal Mage's
-- ruling of 2017-08-25 on a target the defending player controls). Beside
-- attackBindings, whose stamp it rewrites. Only the stack: an attack's triggers
-- are on it before anything can resolve and reselect.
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
-- moves with the attack, for this condition. A trigger on attacking a PLAYER
-- (CR 508.3a's second sentence) names the one announced instead, whom the
-- creature is still considered to have attacked (CR 508.7a; Kaalia of the
-- Vast's ruling of 2020-08-07). The AnyOf and Permanent arms are regression
-- fences: no card reading "that player" writes either.
namesDefendingPlayer :: TriggerCondition.TriggerCondition -> Bool
namesDefendingPlayer condition = case condition of
  TriggerCondition.AnyOf conditions -> Foldable.any namesDefendingPlayer conditions
  TriggerCondition.Attacks (AttackTrigger.Attacker t) -> case AttackerTrigger.target t of
    AttackerTarget.AnyTarget -> True
    AttackerTarget.Permanent _ -> True
    AttackerTarget.Defending _ -> False
    AttackerTarget.PlayerWho _ -> False
  _ -> False

-- CR 508.3: the creatures whose attacking was `event`, as `condition` reads
-- it: the declared attacker (CR 508.3a), the creatures attacking the event's
-- target (CR 508.3b / 508.3e), and the creatures the declaration named (CR
-- 508.3c / 508.3d), a count's being those it admits. None for CR 508.3f's
-- "attacks and isn't blocked", whose event is the declaration of blockers
-- (docs/decisions/which-abilities-a-creature-attacking-causes-to-trigger.md).
attackCausers :: Map.Map ObjectId.ObjectId (BattlefieldCandidate.BattlefieldCandidate PC.ProjectedCharacteristics) -> GameState.GameState -> GameState.GameState -> ObjectId.ObjectId -> PlayerId.PlayerId -> TriggerCondition.TriggerCondition -> GameEvent.GameEvent -> Set.Set ObjectId.ObjectId
attackCausers board atEvent gs bearer you condition event = case condition of
  TriggerCondition.AnyOf conditions -> foldMap (\each -> attackCausers board atEvent gs bearer you each event) conditions
  TriggerCondition.Attacks trigger -> case (trigger, event) of
    (AttackTrigger.Attacker _, GameEvent.AttackerDeclared d) -> Set.singleton (AttackerDeclared.attacker d)
    (AttackTrigger.Attacked t, GameEvent.BecameAttacked payload) -> Set.fromList (Foldable.toList (attackedBy board atEvent gs bearer you t payload))
    (AttackTrigger.Declaration t, GameEvent.AttackersDeclared attacker) ->
      Set.fromList (Foldable.toList (admittedAttackers board atEvent gs bearer you (maybe (Filter.Type.And []) AttackCount.filter (DeclarationTrigger.attackers t)) (declaringFor gs bearer you t attacker)))
    _ -> Set.empty
  _ -> Set.empty

-- CR 400.7e's arrival under `slot` (`became`, or an Attached Leaves'
-- Binding.departedCard), in the plural CR 713.8c asks for: "if an effect
-- can find the new object that a melded permanent becomes as it leaves the
-- battlefield, it finds both cards... If that effect causes actions to be taken
-- upon those cards, the same actions are taken upon each of them."
--
-- ONE arrival is bound exactly as it always was -- Binding.toObject, a recipient
-- -- so every ordinary move produces the byte-identical binding it did before
-- this rule landed, and no reader of the slot in data/cards/ can tell the
-- difference. TWO OR MORE are bound as a GROUP (Binding.toObjects), which is
-- the shape Parun.Types.Binding documents for "every object one instruction
-- produced or acted on" and which Parun.Engine.Resolve.Slots.objectRefObjects reads
-- ahead of the recipient path for ObjectRef.InSlot.
--
-- The shape is conditional because the two readers are: an ObjectRef reads
-- either, while a bare SlotName read through Parun.Engine.Resolve's legalOne
-- (Unstable Shapeshifter) reads only the recipient. That reader hangs on a
-- Matching Enters, which cannot split. Every condition that can carry a split
-- is a battlefield DEPARTURE -- CR 713.8's own scope -- and its readers reach the
-- whole group: Promise of Tomorrow, Yedora Grave Gardener and Endless
-- Cockroaches spend the slot as an ObjectRef, and rule 702.55a's haunt
-- (Effect.ExileHaunting under a self death) reads it group first. Screams from
-- Within is NOT among these: its `became` comes from an Attached Leaves, which
-- binds the AURA's own incarnation (`bearerBecame`) there, and no Aura is a meld
-- component; that form's host arrivals go to Binding.departedCard.
--
-- No arrival here is a CR 903.9c command-zone component: that split happens
-- only under CR 903.9b's replacement, for a move to a hand or a library, and
-- every arm above that can see such a move binds nothing for a hidden
-- destination (CR 400.7e). A CR 731.3e split's cards ARE here, in whatever zone
-- the row sent them: CR 731.3c's effect finds all of the new objects.
setArrivals :: SlotName.SlotName -> Seq.Seq ObjectId.ObjectId -> Map.Map SlotName.SlotName Binding.Type.Binding -> Map.Map SlotName.SlotName Binding.Type.Binding
setArrivals slot arrived = Map.insert slot $ case arrived of
  only :<| Seq.Empty -> Binding.toObject only
  every -> Binding.toObjects every

-- An AbilityWatch watcher's bindings off either event's record: the watched
-- ability's source under CR 400.7e's slot, its controller (CR 603.3a), and
-- the ability itself where the record names its stack object.
watchedAbilityBindings :: AbilityTriggered.AbilityTriggered -> Map.Map SlotName.SlotName Binding.Type.Binding
watchedAbilityBindings record = case AbilityTriggered.source record of
  TriggerSource.Sourceless -> Map.empty
  TriggerSource.OfObject source -> maybe id Binding.setThatAbility (AbilityTriggered.stackObject record) (Binding.setBecame source (Binding.setTriggerPlayer (AbilityTriggered.controller record) Map.empty))

-- Which slots eventBindings above can stamp for a condition, as a set. A
-- CLASSIFICATION of a rule 603 trigger condition -- the sibling of
-- zonesTriggeredFrom below, which asks the other structural question about the
-- same closed type -- so it never reaches an ability's payload and no reader of
-- it learns what any effect IS.
--
-- Its customer is the card lint (CardSpec's "every slot a triggered ability
-- reads is bound for its condition"): an effect naming CR 400.7e's `became` or
-- CR 702.70a's `thatPlayer` under a condition that binds neither would place its
-- trigger, miss the lookup and silently do nothing, which is the worst failure
-- mode card data has.
--
-- Exhaustive with no wildcard, deliberately unlike eventBindings' own
-- `_ -> Map.empty`: that case is over (condition, event) PAIRS, where a wildcard
-- is the only way to say "this pair does not match", while a new CONDITION here
-- must force a decision rather than defaulting to "binds nothing" -- the default
-- that would silently un-lint whatever slot the new condition binds.
--
-- A PARALLEL STATEMENT, PINNED BY A TEST. This says in one dimension what
-- eventBindings says in two, so the two can drift out of agreement. Deriving
-- this from that would mean fabricating a representative GameEvent per condition
-- inside the rules core, which is fixture work the engine has no other use for;
-- the agreement is therefore pinned from the test side instead, by TriggerSpec's
-- "CR 603.2 eventBindingSlots names exactly the keys eventBindings stamps for
-- EVERY event a condition admits", which runs every condition against the events
-- that genuinely fire it and intersects the Map.keysSet of each result against
-- the answer here.
--
-- Every slot named here is GUARANTEED given a match, the only reading that makes a
-- per-CONDITION set sound: the answer must hold for every event the condition
-- admits, the card lint having no event in hand. For most conditions the readings
-- coincide, matchesTrigger having already pinned the destination or recipient.
-- A Leaves admitting a hidden destination is where they come apart, and gets
-- the floor.
--
-- Exhaustive, not over Parun.Engine.Children: a classification of the slots an
-- event binds, not a walk of the slots a condition reads.
eventBindingSlots :: TriggerCondition.TriggerCondition -> Set.Set SlotName.SlotName
eventBindingSlots cond = case cond of
  -- CR 309.4c names nothing but the room, and the room is in the condition rather
  -- than in the event's bindings. The dungeon card itself arrives under CR 113.7a's
  -- reserved source slot, which every borne trigger gets at placement.
  TriggerCondition.RoomEntered _ -> Set.empty
  -- The acting player, Ob Nixilis, Unshackled's "that player". CR 701.68c's
  -- "blighted creature" is not this condition's to bind: the INSTRUCTING
  -- effect binds it (Parun.Types.Blight). CR 706.2's result is bound only
  -- sometimes (eventBindingSlotsSometimes). A counted act binds its count too:
  -- CR 701.57b's discover its N, CR 701.22a's scry the cards it looked at, and
  -- a scry's bottoming how many it put there, and CR 701.30d's clash 1 for a
  -- win.
  TriggerCondition.PlayerActs t | Set.member (PlayerActed.action (PlayerActsTrigger.acted t)) Game.countedActions -> Set.fromList [Binding.triggerPlayer, Binding.eventAmount]
  TriggerCondition.PlayerActs _ -> Set.singleton Binding.triggerPlayer
  -- CR 603.9's loser, Sengir, the Dark Baron's "that player's life total".
  TriggerCondition.PlayerLosesGame _ -> Set.singleton Binding.triggerPlayer
  -- CR 305.1's player and the land, every event the condition admits carrying
  -- both (eventBindings' arm).
  TriggerCondition.PlayerPlaysLand _ -> Set.fromList [Binding.castSpell, Binding.triggerPlayer]
  -- Nothing: CR 702.170a names an object, but Aloe Alchemist targets a creature
  -- of its controller's choosing rather than pointing at it.
  TriggerCondition.SelfBecomesPlotted -> Set.empty
  -- Under Self the actor IS the bearer, which CR 113.7a's source slot already
  -- names -- Renegade Krasis' and Savior of Ollenbock's "this creature", and
  -- Glory-Bound Initiate's linked "it" (CR 701.43d), read as Filter.IsSource.
  -- Under a Filter, one occurrence's actor is CR 400.7e's slot, as a Matching
  -- TurnedFaceUp's is (Foe-Razer Regent's "it"); a OneOrMore batch binds
  -- nothing, eventBindings' arm's reason.
  TriggerCondition.PermanentActs (PermanentActsTrigger.MkPermanentActsTrigger (PermanentActed.MkPermanentActed _ (ActingPermanent.Matching _) _ _ _ _) Batching.EachOccurrence) -> Set.singleton Binding.became
  TriggerCondition.PermanentActs _ -> Set.empty
  -- Empty as a floor: CR 701.62b fires on a manifest dread that put nothing into
  -- the graveyard, which binds nothing. The `became` it binds otherwise is
  -- eventBindingSlotsSometimes'.
  TriggerCondition.PlayerManifestsDread _ -> Set.empty
  TriggerCondition.PlayerFacesDilemma _ -> Set.empty
  TriggerCondition.PlayerCommitsCrime _ -> Set.empty
  TriggerCondition.PlayerExpends _ -> Set.empty
  -- The object the sticker went on, for Tusk and Whiskers' "that creature".
  TriggerCondition.PlacesSticker _ -> Set.singleton Binding.became
  -- CR 706.2's number, on every event the condition admits (eventBindings' arm).
  TriggerCondition.PlayerRollsResult _ -> Set.singleton Binding.eventAmount
  TriggerCondition.Visit -> Set.empty
  TriggerCondition.ChaosEnsues -> Set.empty
  TriggerCondition.DaytimeChanges -> Set.empty
  -- Both bound given a match, either one possibly to nobody.
  TriggerCondition.PlayersFinishVoting -> Set.fromList [Binding.votedWithYou, Binding.votedOtherwise]
  TriggerCondition.GameBegins -> Set.empty
  TriggerCondition.PlayerRollsPlanarDie _ -> Set.empty
  -- CR 701.32b's "that scheme" under a Matching subject, guaranteed given a
  -- match; a Self one names the bearer, CR 113.7a's source slot.
  TriggerCondition.TurnedUpOffDeck subject -> case subject of
    ActingPermanent.Self -> Set.empty
    ActingPermanent.Matching _ -> Set.singleton Binding.became
  TriggerCondition.SelfPlaneswalkedAwayFrom -> Set.empty
  TriggerCondition.FlipsCoin _ -> Set.empty
  -- Empty DELIBERATELY. CR 701.3a's event names two objects, and the bearer is
  -- one of them -- CR 113.7a's source slot already names the host. The other,
  -- the attachment, has no printed reader: Bramble Elemental says "create two
  -- 1\/1 green Saproling creature tokens" and names no "it". Enormous Energy
  -- Blade's "tap that creature" reads the event from the other end, the
  -- Attachment end.
  --
  -- That other end DOES earn a slot: there the bearer is the attachment, so CR
  -- 113.7a's source slot names it and the host is a second object. Guaranteed
  -- given a match -- matchesTrigger declines a player host outright. CR 701.3d's
  -- mirror is on its own slot for Parun.Engine.Binding.unattachedHost's reason.
  --
  -- A Neither end's bearer is neither object, so both earn a slot.
  TriggerCondition.AttachmentChanges (AttachmentTrigger.MkAttachmentTrigger end direction _) -> case (end, direction) of
    (AttachmentEnd.Host, _) -> Set.empty
    (AttachmentEnd.Attachment, AttachDirection.Attaches) -> Set.singleton Binding.attachedHost
    (AttachmentEnd.Attachment, AttachDirection.Unattaches) -> Set.singleton Binding.unattachedHost
    (AttachmentEnd.Neither _, AttachDirection.Attaches) -> Set.fromList [Binding.attachingObject, Binding.attachedHost]
    (AttachmentEnd.Neither _, AttachDirection.Unattaches) -> Set.fromList [Binding.attachingObject, Binding.unattachedHost]
  -- CR 603.6a: entersSlots has the whole of it.
  TriggerCondition.Enters t -> fst (entersSlots t)
  -- CR 603.2b's step beginning names no OBJECT -- but it names the active player,
  -- and the active player is not what CR 109.5's `you` means, so "that player"
  -- needs a slot of its own. Shizuko, Caller of Autumn is the reader.
  --
  -- Unconditional, as this classification has to be: every GameEvent.StepBegan
  -- carries a PlayerId, whatever the TurnScope.
  TriggerCondition.StepBegins {} -> Set.singleton Binding.triggerPlayer
  -- CR 603.8: a state trigger matches a game STATE rather than an event
  -- (matchesTrigger's StateIs arm answers False for every event), so no event
  -- contributes anything to one.
  TriggerCondition.StateIs _ -> Set.empty
  -- The eventBindings arm's slots: the amount and the damager always, a
  -- bystander's damager's controller, and a recipient's slot where every
  -- recipient the trigger names is of its kind.
  TriggerCondition.DealsDamage watched -> fst (damageSlots watched)
  -- CR 120.3's amount for enrage, which Coalhauler Swine's "it deals that much
  -- damage to each player" reads: the same slot CR 615.13's prevention and CR
  -- 119.9's life gain stamp, and guaranteed given a match -- every DamageDealt
  -- event carries an amount, whichever of CR 120.2's two damage kinds this
  -- condition admitted.
  --
  -- Plus, per source, CR 120.1's source, which Belltower Sphinx's "that
  -- source's controller" reads, and equally guaranteed -- every DamageDealt
  -- event carries one. And the recipient under `became`, which Death Pits of
  -- Rath's "destroy it" reads. See the eventBindings arm above.
  TriggerCondition.IsDealtDamage watched -> case PermanentIsDealtDamage.batching watched of
    Batching.EachOccurrence -> Set.fromList [Binding.became, Binding.combatDamager, Binding.eventAmount]
    Batching.OneOrMore
      | PermanentIsDealtDamage.wholeBatch watched -> Set.singleton Binding.eventAmount
      | otherwise -> Set.fromList [Binding.became, Binding.eventAmount]
  -- The damaged player only where no planeswalker can stand in for one.
  TriggerCondition.PlayerIsDealtDamage watched
    | PlayerIsDealtDamage.orTheirPlaneswalkers watched || PlayerIsDealtDamage.batching watched == Batching.OneOrMore -> Set.singleton Binding.eventAmount
    | otherwise -> Set.fromList [Binding.eventAmount, Binding.triggerPlayer]
  -- The damagers' CONTROLLER and the damaged player where DealsDamage binds
  -- three: the trigger event is a whole CR 510.2 step split by both (CR
  -- 603.2c), so they are the seats every member of an occurrence shares. Norn's
  -- Decree's "that opponent" reads the first, Feline Sovereign's "that player"
  -- the second. "To one or more players" names no one damaged player, so it
  -- binds them all as a group, and no controller for a filter naming none. The
  -- damagers always, as a group (Zurgo and Ojutai's "those Dragons"), and
  -- their damage's amount (Quartzwood Crasher). Under
  -- "or battle" the damaged player is only sometimes bound
  -- (eventBindingSlotsSometimes).
  TriggerCondition.PermanentsDealDamageToPlayer p ->
    Set.fromList
      ( [Binding.combatDamagers, Binding.eventAmount]
          <> ( do
                 Monad.guard (not (PermanentsDealDamageToPlayer.anyController p))
                 [Binding.damagersController]
             )
          <> (Monad.guard (not (PermanentsDealDamageToPlayer.orBattle p)) *> [if PermanentsDealDamageToPlayer.oneOrMorePlayers p then Binding.damagedPlayers else Binding.triggerPlayer])
      )
  -- CR 726.2's damaging creature, and CR 727.2's with its controller beside it:
  -- both unconditional given a match, which admits only a creature in the
  -- event's sample, whose view always carries its controller.
  TriggerCondition.CreatureDealtCombatDamageToMonarch _ -> Set.singleton Binding.triggerSource
  TriggerCondition.CreaturesDealtCombatDamageToInitiative -> Set.fromList [Binding.triggerSource, Binding.damagersController]
  -- CR 727.2's taker is the ability's controller, whom Binding.setYou already
  -- names.
  TriggerCondition.PlayerTookInitiative -> Set.empty
  -- CR 702.94a's revealed card is the bearer itself, already bound as CR 113.7's
  -- source, and the revealing player is its owner -- the same seat CR 113.8 makes
  -- the ability's controller, whom Binding.setYou already names.
  TriggerCondition.SelfRevealedForMiracle -> Set.empty
  -- CR 607.2h's "that card": the card the linked static revealed, which is not
  -- the bearer (God-Eternal Kefnet), and the drawing player who revealed it.
  TriggerCondition.RevealedThisWay _ -> Set.fromList [Binding.revealedThisWay, Binding.triggerPlayer]
  -- eventBindings' Discards arm, slot for slot: a Self discard's card is the
  -- bearer, already bound as CR 113.7's source; a Discarder's is CR 400.7e's
  -- `became` (Bag of Holding's "that card") beside the discarding player, whom
  -- the bearer does not name (Megrim's "that player"); a batch counts cards
  -- beside its discarder, and a Discarder's batch groups them under `became`.
  TriggerCondition.Discards trigger -> case (DiscardTrigger.subject trigger, DiscardTrigger.batching trigger) of
    (DiscardSubject.Discarder _, Batching.OneOrMore) -> Set.fromList [Binding.triggerPlayer, Binding.eventAmount, Binding.became]
    (DiscardSubject.Self, Batching.OneOrMore) -> Set.singleton Binding.eventAmount
    (DiscardSubject.Discarder _, Batching.EachOccurrence) -> Set.fromList [Binding.triggerPlayer, Binding.became]
    (DiscardSubject.Self, Batching.EachOccurrence) -> Set.empty
  TriggerCondition.Mills t -> millSlots t
  -- CR 121.1's drawing player, a discarder's player slot: Underworld Dreams' "that
  -- player" is the opponent who drew.
  TriggerCondition.PlayerDrawsNthCard {} -> Set.singleton Binding.triggerPlayer
  -- CR 508.3: what eventBindings stamps, as a function of the arity and
  -- fields, each guaranteed given a match.
  TriggerCondition.Attacks t -> attackSlots t
  TriggerCondition.Leaves t -> fst (leavesSlots t)
  -- CR 509.3: what eventBindings stamps, as a function of the role and count,
  -- each guaranteed given a match -- every such event carries both ids, and
  -- matchesTrigger has already read the named creature's Filter. A OneOrMore
  -- batch stamps nothing.
  TriggerCondition.Blocks (BlockTrigger.MkBlockTrigger role _ count _ batching _) -> case batching of
    Batching.EachOccurrence -> blockSlots role count
    Batching.OneOrMore -> Set.empty
  TriggerCondition.LeavesZone t -> fst (leavesZoneSlots t)
  TriggerCondition.PutIntoZone t -> putIntoZoneSlots t
  -- CR 701.6a's countering names two objects and a player and this binds none of
  -- them -- eventBindings has no arm for it. Empty by decision rather than
  -- default: both ids are dead by the time the trigger resolves, and CR 400.7e
  -- would name the countered card in its owner's graveyard. A card that says
  -- "exile it instead" is the one that must bind `became` here.
  --
  -- For an Ability kind it is empty by the RULE rather than by decision: CR
  -- 701.6a removes a countered ability from the stack and CR 405.1 gives it no
  -- card, so there is no `became` for CR 400.7e to withhold or grant. The
  -- countered ability's CR 113.7 source permanent is a slot that could be bound,
  -- and nothing reads it: the printings that want it -- Green Slime, Teferi's
  -- Response, Trickbind -- take it off their own resolution's Counter slot, not
  -- off a trigger.
  TriggerCondition.Countered _ -> Set.empty
  -- CR 615.13's amount, guaranteed given a match: the event carries a Natural
  -- unconditionally, so unlike a departure's `became` there is no
  -- shape of the event that withholds it.
  TriggerCondition.DamageToPlayerPrevented _ -> Set.singleton Binding.eventAmount
  -- The same slot the arm above declares, off the same event: this condition's
  -- payload reads "that much" too. And CR 120.1's source beside it, guaranteed
  -- for the amount's reason -- Parun.Types.DamagePrevented carries an ObjectId
  -- unconditionally, so no shape of the event withholds it.
  TriggerCondition.SelfPreventsDamage _ -> Set.fromList [Binding.eventAmount, Binding.preventedDamageSource]
  -- Nothing: "it" is the bearer, which every printing's payload names as itself.
  TriggerCondition.SelfRegenerates -> Set.empty
  -- CR 119.3's amount and the changing player, guaranteed given a match: both
  -- life events carry a Natural and a PlayerId unconditionally, under every
  -- relation. A batch binds nothing, CountersChange's answer: one CR 608.2f
  -- batch may hold a change for every seat, each its own number (Synthetic
  -- Communal Vigil draws a card; CR 702.179d's "your speed" is Binding.setYou's).
  TriggerCondition.LifeChanges lifeTrigger -> case LifeTrigger.batching lifeTrigger of
    Batching.EachOccurrence -> Set.fromList [Binding.eventAmount, Binding.triggerPlayer]
    Batching.OneOrMore -> Set.empty
  -- eventBindings' CountersChange arm, field by field: the amount per permanent
  -- or per batch, the object where it is not the bearer and is one permanent, and
  -- never where the holder admits players, whose events bind a player instead,
  -- always so for a player's kind. A batch binds no object, a OneOrMore Leaves'
  -- answer: Cloaked Cadet names none of the permanents, and a printing whose
  -- payload said "it" would refute this.
  -- The kinds always, where no player's counters can match, and the putter
  -- where heldByPutter makes it one.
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
     in object <> amount <> kinds <> putter
  TriggerCondition.SelfBecomesClassLevel _ -> Set.empty
  -- CR 709.5h names the permanent and the half, and CR 113.7a's source slot
  -- already names the permanent. The HALF is not bound: no printing says "that
  -- door", so there is nothing for a payload to read it as.
  TriggerCondition.SelfHalfUnlocked _ -> Set.empty
  -- CR 709.5i names a permanent the bearer does not have to be, so a slot for it
  -- would be honest -- but no printing reads one ("each opponent loses 1 life"
  -- names nothing about the Room), and eventBindings stamps nothing for this
  -- condition, so claiming one would promise a slot that is never filled.
  TriggerCondition.RoomFullyUnlocked _ -> Set.empty
  -- The INTERSECTION, because this function answers the guaranteed FLOOR: a slot
  -- named here has to be bound for every event the condition admits, and an AnyOf
  -- admits every event any of its branches does. A UNION would promise a slot only
  -- one branch binds, and Parun.Engine.Resolve would look it up on an event the
  -- other branch matched and silently do nothing.
  --
  -- Set.empty for the empty list, which is the floor read literally: an AnyOf
  -- with no branches matches no event, so there is no event for which a slot
  -- could fail to be bound -- but there is also no payload that could ever read
  -- one, and the empty intersection is the only answer a Set can give. No card
  -- writes one; Parun.CardSpec's modal lint is what would notice the ability that
  -- can never fire.
  TriggerCondition.AnyOf conditions -> case fmap eventBindingSlots conditions of
    [] -> Set.empty
    slots : rest -> Foldable.foldl' Set.intersection slots rest
  TriggerCondition.CausedBy narrowed -> Set.insert Binding.causingController (eventBindingSlots (CausedBy.condition narrowed))
  TriggerCondition.TurnedFaceUp trigger -> fst (turnedFaceUpSlots (TurnedFaceUpTrigger.permanent trigger))
  -- A Self subject binds nothing: CR 701.27f's event names the permanent that
  -- transformed, which CR 113.7a's source slot already names, and the face it
  -- turned into is a NAME rather than an object for a slot to hold. A Matching
  -- one binds the permanent (eventBindings' arm), Norn's Inquisitor's "it".
  TriggerCondition.Transforms t -> case TransformTrigger.permanent t of
    ActingPermanent.Self -> Set.empty
    ActingPermanent.Matching _ -> Set.singleton Binding.became
  TriggerCondition.FaceDownPermanentLeavesRevealed -> Set.empty
  -- A deliberate empty: Valeron Wardens draws a card and names no "it", so there
  -- is no subject to claim a slot for. A Matching TurnedFaceUp
  -- (turnedFaceUpSlots) is the worked example of what a card reading the
  -- designated permanent would take -- CR 400.7e's slot, since the event names
  -- one object and CR 113.7a's source names the watcher.
  TriggerCondition.PermanentBecomesDesignated {} -> Set.empty
  -- NOT empty, unlike PermanentActs above, and the pair CR 702.134c names is why:
  -- neither the mentor nor the mentored creature is the bearer, so Aegis of the
  -- Legion's "that creature" has no other name to be read under. Guaranteed given a
  -- match, as this classification has to be: every Mentored event carries both ids.
  TriggerCondition.AttachedCreatureMentors -> Set.singleton Binding.mentoredCreature
  -- The permanent that became tapped or untapped, which the arm above stamps
  -- for every match: Blight destroys it and Mesmeric Orb reads its controller.
  -- A OneOrMore batch binds "that many" instead, eventBindings' arm.
  TriggerCondition.BecomesTapState watched -> case BecomesTapState.batching watched of
    Batching.EachOccurrence -> Set.singleton (Binding.tapStatePermanent (BecomesTapState.status watched))
    Batching.OneOrMore -> Set.singleton Binding.eventAmount
  -- The permanent tapped for mana and the mana it produced, which the arm above
  -- stamps for every match: Wild Growth reads the first through
  -- PlayerRef.HolderOfBound, C.A.M.P. the second. The same slots for the
  -- bystander reading and the tapping player beside them.
  TriggerCondition.TappedForMana t -> case TappedForManaTrigger.permanent t of
    TappedPermanent.Attached -> Set.fromList [Binding.manaSource, Binding.producedMana]
    TappedPermanent.Matching _ -> Set.fromList [Binding.manaSource, Binding.producedMana, Binding.triggerPlayer]
  -- A deliberate empty: Caged Sun's "that color" is the bearer's chosen color,
  -- and it names no source. A card that did would take manaSource.
  TriggerCondition.AbilityAddsMana {} -> Set.empty
  -- The amount the resolving mana ability produced, which the arm above stamps
  -- for every match. No manaSource beside it: the permanent is the bearer.
  TriggerCondition.SelfManaAbilityResolves -> Set.singleton Binding.eventAmount
  -- NOT empty, for AttachedCreatureMentors' reason and not PermanentActs': rule
  -- 702.110b's event names the exploiter, which Binding.triggerSource already
  -- answers, and a SECOND creature besides -- Profaner of the Dead's "the
  -- exploited creature's toughness". Guaranteed given a match, every
  -- GameEvent.Exploited carrying both ids. Either exploiter.
  TriggerCondition.Exploits {} -> Set.singleton Binding.exploitedCreature
  -- NOT empty, unlike PermanentActs above: rule 702.122e's event names the Vehicle,
  -- which Binding.triggerSource already answers, but its rider makes the CREWERS
  -- a subject of their own -- Mighty Servant of Leuk-o's "if it was crewed by
  -- exactly two creatures". Guaranteed given a match, every
  -- GameEvent.BecameCrewed carrying the set.
  --
  -- CR 702.122b's crewer side DOES name somebody the bearer does not: the
  -- Vehicle it crewed, Gearshift Ace's "that Vehicle", or (CR 702.171c) the
  -- Mount it saddled. Guaranteed given a match, every GameEvent.Crewed
  -- carrying a vehicle and every GameEvent.Saddled a mount.
  TriggerCondition.Crews role -> case role of
    CrewRole.Vehicle _ -> Set.singleton Binding.crewers
    CrewRole.Crewer _ -> Set.singleton Binding.crewedOrSaddled
    CrewRole.Enlister -> Set.singleton Binding.tappedPermanent
  -- CR 701.21a's event names a player and a permanent, and this claims the
  -- PLAYER: Vengeful Tracker's "deals 2 damage to them" reads the seat that
  -- sacrificed, which the eventBindings arm stamps for every match.
  --
  -- CR 400.7e's new object is NOT guaranteed and so is no member here; it is
  -- claimed by eventBindingSlotsSometimes below, and the eventBindings arm says
  -- what withholds it.
  --
  -- CR 603.10a's departed permanent beside it, guaranteed the same way: the event
  -- carries the pre-move id outright, which is what lets Prowling Geistcatcher's
  -- "if that creature was a token" read a permanent CR 111.7 has already ended.
  -- A OneOrMore batch names no one permanent: its count beside its sacrificer.
  TriggerCondition.PermanentSacrificed t -> case SacrificeTrigger.batching t of
    Batching.EachOccurrence -> Set.fromList [Binding.departedPermanent, Binding.triggerPlayer]
    Batching.OneOrMore -> Set.fromList [Binding.eventAmount, Binding.triggerPlayer]
  -- CR 601.2i's spell, the object the event names and nobody the bearer already
  -- does. Guaranteed given a match for the reason CR 615.13's amount is:
  -- GameEvent.SpellCast carries an ObjectId unconditionally, so no shape of the
  -- event withholds it, and unlike a departure's `became` there is
  -- no CR 400.7e proviso to fail. Presence of the Master's "counter it" is what
  -- reads it.
  --
  -- And the CASTER, whom CR 112.2 makes the spell's controller: Kambal, Consul
  -- of Allocation's "that player loses 2 life" reads it, and under that card's
  -- Opponent-scoped Filter the player is not the "you" Binding.setYou names.
  -- Guaranteed for the reason the spell is -- GameEvent.SpellCast carries a
  -- PlayerId unconditionally -- so the promise holds for every cast the Filter
  -- can admit.
  --
  -- A Self subject's is a deliberate empty rather than a default: the spell the
  -- event names is the BEARER, which every ability already reaches as its own
  -- source, and the caster is CR 109.5's "you", whom Binding.setYou already
  -- names. A slot would be a second name for each. eventBindings has no arm for
  -- that subject and its fallthrough answers the same.
  TriggerCondition.SpellCast c -> case SpellCast.spell c of
    ActingPermanent.Self -> Set.empty
    ActingPermanent.Matching _ -> Set.fromList [Binding.castSpell, Binding.castSpellTargets, Binding.castSpellX, Binding.triggerPlayer]
  -- The activated ability, its source and its activator, each on every event
  -- the condition admits.
  TriggerCondition.AbilityActivated _ -> Set.fromList [Binding.became, Binding.thatAbility, Binding.triggerPlayer]
  -- The arrival and its controller, on every event the condition admits.
  TriggerCondition.PutOntoStack _ -> Set.fromList [Binding.castSpell, Binding.triggerPlayer]
  TriggerCondition.BecomesTargeted c -> fst (becomesTargetedSlots c)
  -- CR 715.2d's watcher names two things and binds both: CR 113.7's Saga,
  -- which the chapter ability hangs on, under CR 400.7e's slot for the reason
  -- eventBindings' arm gives, and CR 603.3a's controller of that chapter ability
  -- under the reserved player slot. Synthetic Chronicle Warden reads both and
  -- Narci, Fable Singer the Saga; Historian's Boon reads neither and is
  -- unaffected by the slots being available.
  --
  -- Both guaranteed given a match: matchesTrigger's arm rejects
  -- TriggerSource.Sourceless, so the record it accepts always carries an
  -- ObjectId, and every record carries a controller. Claimed for the CONDITION
  -- rather than for the printing, which is what a per-condition set means.
  -- CausedByEntry's arm accepts a sourceless record, which binds none of the
  -- three, but no sourceless ability triggers on an entry (eventBindings' arm).
  --
  -- And the ability itself for a watcher of its TRIGGERING, the record
  -- Engine.reactions mints always naming its stack object; CR 608.2n's record
  -- names none, the ability having left the stack.
  TriggerCondition.AbilityWatch watch -> case AbilityWatch.ability watch of
    WatchedAbility.SagaFinalChapter ChapterMoment.Triggers -> Set.fromList [Binding.became, Binding.thatAbility, Binding.triggerPlayer]
    WatchedAbility.SagaFinalChapter ChapterMoment.Resolves -> Set.fromList [Binding.became, Binding.triggerPlayer]
    WatchedAbility.CausedByOwnAttack -> Set.fromList [Binding.became, Binding.thatAbility, Binding.triggerPlayer]
    WatchedAbility.CausedByEntry _ -> Set.fromList [Binding.became, Binding.thatAbility, Binding.triggerPlayer]
  -- CR 726.1's newly crowned player -- Garland, Royal Kidnapper watches an
  -- OPPONENT take the crown, so the seat is one nothing else on the ability
  -- names. Under the You relation it is also CR 109.5's "you", a second name for
  -- one player and no wrong answer; a per-CONDITION set cannot depend on the
  -- relation.
  --
  -- Unconditional: GameEvent.BecameMonarch carries a PlayerId outright.
  TriggerCondition.PlayerBecomesMonarch _ -> Set.singleton Binding.triggerPlayer
  -- Empty by decision under every direction and subject: the permanent the event
  -- names is the bearer, which the ability already names, or the one the
  -- condition's own SLOT already names, and Ray of Command's "tap it" reads that
  -- slot rather than anything the event bound. A Matching subject's permanent is one Zidane,
  -- Tantalus Thief's effect never names. A slot for the OTHER player is what a card
  -- printing "that player" would earn; nothing prints one, and Risky Move chooses
  -- its opponent anew.
  TriggerCondition.ControlChanges _ -> Set.empty
  -- Empty NECESSARILY rather than by choice: this condition admits no event, so
  -- there is none to read a slot out of. What a reflexive knows about the
  -- resolution that made it comes from CR 603.7c's captured environment instead,
  -- which Parun.Engine.Resolve stamps into the entry as it is armed.
  TriggerCondition.Reflexive -> Set.empty

-- CR 603.8: the slots a state trigger binds as it triggers, which has no event
-- for eventBindingSlots to read: a bystander subject's object under `became`,
-- Bomb Squad's "it" and "that creature" (Event.Trigger.stateTriggersOn).
--
-- Unprinted: a CausedBy around a state trigger, which would need its `became`
-- read through the wrapper; Parun.FilterPositionLintSpec's anyOfOffends rejects
-- it.
stateBindingSlots :: TriggerCondition.TriggerCondition -> Set.Set SlotName.SlotName
stateBindingSlots cond = case cond of
  TriggerCondition.StateIs (StateTrigger.MkStateTrigger (ActingPermanent.Matching _) _) -> Set.singleton Binding.became
  _ -> Set.empty

-- The slots eventBindings stamps for SOME of a condition's events and not for
-- all of them -- what the classification above deliberately leaves out, since a
-- floor may promise only what every admitted event supplies.
--
-- ONE customer, the card lint, which unions this with the floor. A slot bound
-- for some events is a slot a card may legitimately name, because CR 400.7e is
-- itself the rule that withholds it ("if that zone is a public zone"): the
-- payload finding nothing for the other destination is what the rule
-- PRESCRIBES, not the silent no-op the lint exists to catch. Every other reader
-- wants the floor, a slot bound sometimes being no guarantee at all.
--
-- Its arms are a fact about eventBindings above rather than a convenience.
-- Leaves carries CR 400.7e's public-zone proviso and CR 400.7f's Aura that CR
-- 800.4a can take from the game with its host (leavesSlots). PermanentSacrificed
-- is where CR 400.7e's new object is not on the event at all and the arrival
-- table may not carry it -- see that arm. CR 603.1b's AnyOf is where what parts
-- the ceiling from the floor is the BRANCHES disagreeing rather than any one
-- event's shape. LeavesZone with no destination has a Binding.handArrival
-- that turns on the event's `to`. A Self TurnedFaceUp's X only a cost carrying
-- one binds, a Self Discards' X likewise, and PlayerManifestsDread's cards CR
-- 701.62b fires without. The conditional slots that turn on GAME STATE
-- instead -- an Attached Leaves with a destination on CR 400.7f's arrival, a bystander Leaves' owner on CR 608.2h's
-- record -- the floor claims outright, for the reasons leavesSlots gives.
--
-- A WILDCARD here where eventBindingSlots forbids one, the asymmetry being which
-- way each default fails. Defaulting a new condition to "binds nothing" there
-- would silently un-lint a slot it does bind; defaulting to "nothing extra" here
-- only makes the lint STRICTER, and a card rejected at the corpus sweep fails
-- loudly. Pinned even so, by Parun.LeavesTriggerSpec's "CR 603.2 eventBindingSlots
-- and eventBindingSlotsSometimes together name every key eventBindings stamps",
-- which unions where the floor's pin intersects.
eventBindingSlotsSometimes :: TriggerCondition.TriggerCondition -> Set.Set SlotName.SlotName
eventBindingSlotsSometimes cond = case cond of
  -- The host a Self entrant entered attached to: entersSlots has it.
  TriggerCondition.Enters t -> snd (entersSlots t)
  -- CR 400.7e's and CR 400.7f's proviso where the trigger admits a hidden
  -- destination or none: leavesSlots has the whole of it.
  TriggerCondition.Leaves t -> snd (leavesSlots t)
  -- CR 400.7e's new object again, withheld for a different reason: this event is
  -- CR 603.10a's look-back, recorded before the move, so the arrival is not on it
  -- and eventBindings has to be handed the batch's table instead. A CR 614.1
  -- replacement that redirects the sacrifice leaves the table without the row,
  -- and delayedPending scans no batch at all. data/cards/prowling-geistcatcher.json
  -- is the reader.
  TriggerCondition.PermanentSacrificed t -> case SacrificeTrigger.batching t of
    Batching.EachOccurrence -> Set.singleton Binding.became
    Batching.OneOrMore -> Set.empty
  -- The mana an act spent, which only a paid PayGate.marks act carries
  -- (Balduvian Fallen).
  TriggerCondition.PermanentActs (PermanentActsTrigger.MkPermanentActsTrigger _ Batching.EachOccurrence) -> Set.singleton Binding.paidMana
  -- The damaged player for damage to them, the damaged planeswalker for damage
  -- to one: eventBindings' arm binds whichever the event's recipient is. Nothing
  -- in data/cards/ names either under it.
  TriggerCondition.PlayerIsDealtDamage watched
    | PlayerIsDealtDamage.orTheirPlaneswalkers watched && PlayerIsDealtDamage.batching watched == Batching.EachOccurrence -> Set.fromList [Binding.became, Binding.triggerPlayer]
  -- A recipient's slot where the trigger also names a recipient of the other
  -- kind, bound for that kind's damage alone. Garruk's Harbinger admits both
  -- and reads neither.
  TriggerCondition.DealsDamage watched -> snd (damageSlots watched)
  -- The damaged player for damage to one, the damaged battle for damage to
  -- one, under "to a player or battle": the arm binds whichever was hit.
  TriggerCondition.PermanentsDealDamageToPlayer p
    | PermanentsDealDamageToPlayer.orBattle p -> if PermanentsDealDamageToPlayer.oneOrMorePlayers p then Set.singleton Binding.damagedPlayers else Set.fromList [Binding.triggerPlayer, Binding.became]
  -- The attacked player under a subject a planeswalker also answers
  -- (attacksPlayersAlone). Neither Rigo, Streetwise Mentor nor Tenuous Truce
  -- reads it.
  TriggerCondition.Attacks (AttackTrigger.Attacked t)
    | AttackedTrigger.attacked t /= AttackedSubject.Source,
      not (attacksPlayersAlone (AttackedTrigger.attacked t)) ->
        Set.singleton Binding.triggerPlayer
  -- Binding.handArrival, bound when the move a destination-free condition
  -- matched reached a hand. Nothing in data/cards/ names it under one.
  TriggerCondition.LeavesZone t -> snd (leavesZoneSlots t)
  -- CR 603.1b's branches disagreeing with each other, which is a fourth way for a
  -- slot to be bound for some of a condition's events and not all: eventBindings
  -- stamps whatever the MATCHED branch does, while the floor above intersects.
  -- Balemurk Leech is the pool's shape -- a Matching Enters binds CR 400.7e's
  -- `became` and RoomFullyUnlocked binds nothing, so a room unlocking leaves the
  -- slot empty and a matching enchantment entering fills it.
  --
  -- The ceiling minus the floor, each branch contributing its own ceiling, so a
  -- branch that itself binds a slot only sometimes is carried through.
  --
  -- WHAT THIS COSTS THE CARD LINT: a payload reading `became` under an AnyOf
  -- only one branch binds it for now passes. "It" has to name something under
  -- BOTH halves of a rule 603.1b sentence, so a printing either reads nothing
  -- (Balemurk Leech, Bartered Cow) or reads each branch's slot together through
  -- PlayerRef.HoldersOfBound, an unbound slot adding nobody (Haunting Wind's
  -- "that artifact's controller"); a lone read is slack, not a hole.
  TriggerCondition.AnyOf conditions ->
    Set.difference
      (Set.unions (fmap (\c -> Set.union (eventBindingSlots c) (eventBindingSlotsSometimes c)) conditions))
      (eventBindingSlots cond)
  TriggerCondition.CausedBy narrowed -> eventBindingSlotsSometimes (CausedBy.condition narrowed)
  TriggerCondition.TurnedFaceUp trigger -> snd (turnedFaceUpSlots (TurnedFaceUpTrigger.permanent trigger))
  -- CR 107.3e's X, which only a discard paying an X ability's cost binds
  -- (eventBindings' Discards arm).
  TriggerCondition.Discards (DiscardTrigger.MkDiscardTrigger DiscardSubject.Self _ Batching.EachOccurrence _) -> Set.singleton Binding.variableX
  -- CR 701.62a's cards put into the graveyard, which an empty or one-card
  -- library, or a replacement sending the card elsewhere, leaves without any.
  -- data/cards/paranormal-analyst.json is the reader, and finding nothing there
  -- is the rule's own answer.
  TriggerCondition.PlayerManifestsDread _ -> Set.singleton Binding.became
  -- CR 702.132a's other payer, only where one spent mana on the spell (Yume,
  -- Chronicler of Valor); a copy was never paid for (CR 707.10).
  TriggerCondition.SpellCast c
    | ActingPermanent.Matching _ <- SpellCast.spell c, SpellCast.copies c /= Copies.OnlyCopies -> Set.singleton Binding.assistingPlayer
  -- CR 601.2h's life paid (Verrak, Warped Sengir) and permanents sacrificed
  -- (Ashnod the Uncaring) to activate the ability, each only where some was.
  TriggerCondition.AbilityActivated _ -> Set.fromList [Binding.lifePaid, Binding.sacrificedPermanent]
  -- CR 706.2's highest result of a numbered roll and its results' total
  -- (Common.rolledDice), which the planar die has none of (CR 901.9d).
  -- data/cards/farideh-devils-chosen.json reads the one and
  -- data/cards/vexing-puzzlebox.json the other.
  TriggerCondition.PlayerActs t | PlayerActed.action (PlayerActsTrigger.acted t) == PlayerAction.RollDice -> Set.fromList [Binding.eventAmount, Binding.rollTotal]
  TriggerCondition.BecomesTargeted c -> snd (becomesTargetedSlots c)
  -- The holder a counter trigger watching players too names: the permanent
  -- under `became`, the player under `triggerPlayer`, whichever got the
  -- counters (eventBindings' CountersChange arm). All Will Be One reads neither.
  -- And the kinds, which only a permanent's counters bind (objectCounterKind).
  TriggerCondition.CountersChange counterTrigger
    | watchesPlayers counterTrigger && not (watchesOnlyPlayers counterTrigger) && CounterTrigger.grouping counterTrigger /= CounterGrouping.EachBatch -> Set.fromList [Binding.became, Binding.triggerPlayer, Binding.thoseKinds]
    | watchesPlayers counterTrigger && not (watchesOnlyPlayers counterTrigger) -> Set.singleton Binding.thoseKinds
  _ -> Set.empty

-- CR 603.2 / 120.1: the slots a DealsDamage trigger's eventBindings arm binds,
-- as (always, sometimes). The amount and the damager always, and the damager's
-- controller for a bystander, whose match read a view of it; `triggerPlayer`
-- and `became` always where every recipient the trigger names is a player or
-- every one a permanent, sometimes where it names both kinds, and never where
-- it names none.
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

-- CR 609.1: the spell or ability whose effect made this
-- event, on the five events that record one. Every other event records no
-- cause, so a CausedBy condition never matches it: a card whose condition
-- reads a cause off another event would add its field here.
causeOf :: GameEvent.GameEvent -> Maybe Cause.Cause
causeOf event = case event of
  GameEvent.Moved moved -> Moved.causedBy moved
  GameEvent.Discarded discarded -> Discarded.causedBy discarded
  GameEvent.LifeGained change -> LifeChange.causedBy change
  GameEvent.LifeLost change -> LifeChange.causedBy change
  GameEvent.PlayerActed acted -> PlayerActed.causedBy acted
  _ -> Nothing
