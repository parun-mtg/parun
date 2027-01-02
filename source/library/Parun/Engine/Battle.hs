{-# LANGUAGE Safe #-}

-- | CR 310, battles: the defense a battle enters with (CR 310.4b), the protector
-- designated as it enters (CR 310.9a / 310.12a) and the state-based actions that
-- repair that designation (CR 704.5x / 704.5y), the intrinsic abilities CR 310.12b
-- gives a Siege and a Control Point's text gives it, and the state-based
-- actions performed on a battle at defense 0 (CR 310.7 / 704.5v, 310.8 /
-- 704.5w).
--
-- Kept apart from Parun.Engine.Sba, which owns WHEN a state-based action is
-- checked, not what any one of them means.
--
-- Casing on a battle type here is casing on the RULEBOOK (CR 310.12), never on
-- an EFFECT. Control Point, the playtest type no rule covers, is read off its
-- cards' reminder text.
--
-- Imports no Parun.Engine.Projection: Projection imports THIS module, for
-- `protectorOf` (CR 310.9, CR 506.4e), so every function here takes the
-- projection it needs as an argument.
--
-- What a protector is FOR lives in Parun.Engine.Combat (CR 310.5, 310.9b) and
-- Defender.playerOf (CR 310.9d, 508.5). CR 310.6's damage removing defense
-- counters is CR 120.3h's, in Parun.Engine.Damage.
module Parun.Engine.Battle where

import qualified Control.Monad.Trans.State.Strict as State
import qualified Data.Foldable as Foldable
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified Numeric.Natural as Natural
import qualified Parun.Engine.Binding as Binding
import qualified Parun.Engine.Game as Game
import qualified Parun.Engine.Mint as Mint
import qualified Parun.Engine.Players as Players
import qualified Parun.Types.AbilityKind as AbilityKind
import qualified Parun.Types.AttackTarget as AttackTarget
import qualified Parun.Types.Card as Card
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.CastObligation as CastObligation
import qualified Parun.Types.CastOffer as CastOffer
import qualified Parun.Types.CastRepetition as CastRepetition
import qualified Parun.Types.CheckAnswer as CheckAnswer
import qualified Parun.Types.ChoosePlayer as ChoosePlayer
import qualified Parun.Types.Combat as Combat
import qualified Parun.Types.CounterGrouping as CounterGrouping
import qualified Parun.Types.CounterHolder as CounterHolder
import qualified Parun.Types.CounterKind as CounterKind
import qualified Parun.Types.CounterMotion as CounterMotion
import qualified Parun.Types.CounterTrigger as CounterTrigger
import qualified Parun.Types.Effect as Effect
import qualified Parun.Types.EntryController as EntryController
import qualified Parun.Types.EntryRiders as EntryRiders
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.Game as Game.Type
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.GrantedAbility as GrantedAbility
import qualified Parun.Types.LibraryPlacement as LibraryPlacement
import qualified Parun.Types.ListedSubtype as ListedSubtype
import qualified Parun.Types.ManaSpending as ManaSpending
import qualified Parun.Types.MoveToZone as MoveToZone
import qualified Parun.Types.Object as Object
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.ObjectRef as ObjectRef
import qualified Parun.Types.OfferCast as OfferCast
import qualified Parun.Types.PermissionVerb as PermissionVerb
import qualified Parun.Types.Piling as Piling
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.PlayerScope as PlayerScope
import qualified Parun.Types.ProjectedCharacteristics as PC
import qualified Parun.Types.Prompt as Prompt
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.Source as Source
import qualified Parun.Types.Subtype as Subtype
import qualified Parun.Types.Teams as Teams
import qualified Parun.Types.TriggerCondition as TriggerCondition
import qualified Parun.Types.TriggerFrequency as TriggerFrequency
import qualified Parun.Types.TriggeredAbility as TriggeredAbility
import qualified Parun.Types.TriggeredAbilitySource as TriggeredAbilitySource
import qualified Parun.Types.TurnRegisters as TurnRegisters
import qualified Parun.Types.TurnScope as TurnScope
import qualified Parun.Types.UnlistedSubtype as UnlistedSubtype
import qualified Parun.Types.WhichCounters as WhichCounters
import qualified Parun.Types.Zone as Zone

-- CR 310, off the PROJECTED card types, so a permanent that became a battle is
-- judged as one and a paper-only one is not.
isBattle :: PC.ProjectedCharacteristics -> Bool
isBattle = Set.member CardType.Battle . PC.cardTypes

-- CR 310.9 / 310.9e. Nothing is a board CR 310.11's state-based action has yet
-- to repair, or an object that is no battle.
--
-- Stored rather than derived (CR 310.9a's choice is made once, CR 310.9f moves
-- it afterwards). Every reader asks it fresh, so a designation that moves while
-- an attack stands moves the defending player with it (CR 310.9d).
protectorOf :: ObjectId.ObjectId -> GameState.GameState -> Maybe PlayerId.PlayerId
protectorOf oid gs = Object.protector =<< Game.lookupObject oid gs

-- CR 310.5 / CR 704.5x, off the live record and NOT CR 508.8's historical
-- Combat.attacked: a creature removed from combat (CR 506.4) stops attacking
-- the battle, while the historical set keeps the entry forever.
--
-- CR 506.4e: a planeswalker announcement counts too, since a planeswalker that
-- is also a battle is a battle being attacked
-- (data/scenarios/planeswalker-combat/cr-506-4e-704-5x-whole-cards-becoming-a-battle-mid-combat-he-gets-no-protector-so.json).
-- An attacker recorded as attacking nothing (CR 506.4c) is not attacking it;
-- that exclusion is a regression fence, no test reaching it.
--
-- Reads Parun.Types.Combat directly because Parun.Engine.Combat imports this
-- module.
isBeingAttacked :: ObjectId.ObjectId -> GameState.GameState -> Bool
isBeingAttacked oid gs =
  let c = TurnRegisters.combat (GameState.turn gs)
      names target = target == AttackTarget.OfBattle oid || target == AttackTarget.OfPlaneswalker oid
   in Foldable.any names (Map.elems (Map.withoutKeys (Combat.attackers c) (Combat.attackingNothing c)))

-- CR 205.3q: the battle types this battle has, NOT all its subtypes: a
-- permanent that is a battle and a creature has creature types too, and CR
-- 310.9a asks only about the battle ones.
battleTypes :: PC.ProjectedCharacteristics -> Set.Set Subtype.Subtype
battleTypes = Set.intersection (Set.fromList [siege, controlPoint]) . PC.subtypes

-- CR 310.12.
siege :: Subtype.Subtype
siege = Subtype.Listed ListedSubtype.Siege

-- Occupation of Kulrath's battle type.
controlPoint :: Subtype.Subtype
controlPoint = Subtype.Unlisted UnlistedSubtype.ControlPoint

-- CR 310.9a / 310.12a. `playing` is Game.stillPlaying, a departed protector
-- being no candidate (CR 704.5x); the controller is filtered against it too.
--
-- A Control Point is protected as a battle of no type is, by its controller
-- alone: "any opponent may attack this battle" (Occupation of Llanowar; CR
-- 310.9b).
--
-- Order is the caller's seating order, and the head is what an interpreter that
-- declines to answer gets (Replay.defaultAnswer). An empty list means the rules
-- leave no legal protector.
protectorCandidates ::
  Teams.Teams ->
  PC.ProjectedCharacteristics ->
  PlayerId.PlayerId ->
  [PlayerId.PlayerId] ->
  [PlayerId.PlayerId]
protectorCandidates teams pc controller playing
  | Set.member siege (battleTypes pc) = filter (Teams.areOpponents teams controller) playing
  | otherwise = filter (== controller) playing

-- CR 704.5x / CR 704.5y: does this battle's protector designation need
-- repairing?
--
-- Two arms because the rules differ on the rider: CR 704.5x (no protector)
-- applies only while no creature is attacking the battle, and CR 704.5y (a
-- protector who can't be one) carries no rider. Rule 704 governs over CR
-- 310.11's shorter statement, which defers to it
-- (data/scenarios/battle/cr-704-5y-whole-cards-a-protector-who-steals-the-battle-stops-being-its-protector.json).
--
-- The rider suspends the re-choice rather than cancelling it (Gatherer's
-- ruling), which a state-based action re-asked every check does.
needsProtector ::
  Teams.Teams ->
  PC.ProjectedCharacteristics ->
  PlayerId.PlayerId ->
  [PlayerId.PlayerId] ->
  Bool ->
  Maybe PlayerId.PlayerId ->
  Bool
needsProtector teams pc controller playing attacked designated = case designated of
  Nothing -> not attacked
  Just pid
    -- CR 704.5x again: a designated player who has LEFT is no player in the game
    -- designated as its protector, so the rider covers this too.
    | Foldable.notElem pid playing -> not attacked
    -- CR 704.5y, no rider.
    | otherwise -> Foldable.notElem pid (protectorCandidates teams pc controller playing)

-- CR 310.9a. Nothing means the rules offer no legal protector, which both
-- callers answer by putting the battle into its owner's graveyard (CR 704.5x,
-- 704.5y).
--
-- Shared by CR 310.9a's as-enters designation
-- (Parun.Engine.Event.Entry.designateProtector) and Parun.Engine.Sba's
-- re-choice, which must offer exactly what the entry choice offered.
--
-- Over the players within the controller's range (CR 801.5a;
-- data/scenarios/range-of-influence/cr-801-5a-a-siege-s-protector-is-chosen-only-from-opponents-within-range.json).
--
-- `earlier` is what the players asked before in the same check answered (CR
-- 101.4b), empty as the battle enters.
designateProtector ::
  PC.ProjectedCharacteristics ->
  PlayerId.PlayerId ->
  ObjectId.ObjectId ->
  Seq.Seq (PlayerId.PlayerId, CheckAnswer.CheckAnswer) ->
  Game.Type.Game (Maybe PlayerId.PlayerId)
designateProtector pc controller oid earlier = do
  gs <- State.get
  Game.chooseAmong
    (\decider asked offered -> Prompt.ChooseProtector decider asked oid offered earlier)
    controller
    (protectorCandidates (Game.teams gs) pc controller (Players.table (Just controller) gs))

-- CR 310.12b. Handed to the ordinary CR 603 machinery, so CR 704.5v's exemption
-- is about a real ability on a real stack.
--
-- One Mandatory clause: the "you may" governs only the casting, and it is the
-- offer's own prompt (Prompt.OfferedCast), not CR 603.5 optionality.
--
-- Two effects joined by a slot, because CR 400.7 makes the two "it"s two
-- objects: what may be cast is the card the move minted in exile,
-- Binding.became, which Parun.Engine.Resolve reads live, since a resolving
-- ability's target map is fixed before its effect fold begins.
siegeDefeat :: TriggeredAbility.TriggeredAbility Card.Card (GrantedAbility.GrantedAbility Card.Card)
siegeDefeat =
  let -- The choices made for the battle go with the cast, the two faces being
      -- one card
      -- (docs/decisions/whether-a-siege-cast-transformed-keeps-its-choices.md).
      --
      -- CR 608.2g's cast during a resolution, with CR 712.8a's face rider and CR
      -- 118.9's alternative cost. Both riders come from the OFFER, so nothing
      -- downstream learns that CR 310.12b is what wrote them.
      offer =
        Effect.OfferCast
          OfferCast.MkOfferCast
            { OfferCast.ref = Just (ObjectRef.InSlot Binding.became),
              OfferCast.outsideTheGame = Nothing,
              OfferCast.caster = PlayerRef.Relative PlayerRelation.You,
              OfferCast.optionality = CastObligation.Optional,
              OfferCast.offer = CastOffer.MkCastOffer {CastOffer.transformed = True, CastOffer.withoutPayingManaCost = True, CastOffer.payingManaValue = Nothing, CastOffer.payingInstead = Nothing, CastOffer.spending = ManaSpending.AsProduced, CastOffer.restriction = Nothing, CastOffer.offeredBy = Nothing, CastOffer.faceDown = Nothing, CastOffer.payableFromSpent = False, CastOffer.reduction = 0, CastOffer.additionalMana = Nothing, CastOffer.x = Nothing, CastOffer.additionalModes = 0, CastOffer.withoutExtraTurns = False},
              OfferCast.repetition = CastRepetition.Once,
              OfferCast.copied = False,
              OfferCast.verb = PermissionVerb.Cast,
              OfferCast.controlWhileResolving = False,
              OfferCast.handingChoices = True,
              OfferCast.targeting = Nothing,
              OfferCast.slot = Nothing
            }
   in Mint.trigger (lastDefenseCounter (CounterMotion.Removed Nothing)) (Seq.fromList [exileDefeated, offer])

-- A Control Point's "when an opponent defeats it, exile it, then return it to
-- the battlefield under their control". Who defeated it, and which of several
-- its controller picks:
-- docs/decisions/which-opponent-defeats-a-control-point.md.
--
-- It is a new object (CR 400.7), so CR 310.4b gives it its printed defense: the
-- 4 counters Occupation of Llanowar names.
controlPointDefeat :: TriggeredAbility.TriggeredAbility Card.Card (GrantedAbility.GrantedAbility Card.Card)
controlPointDefeat =
  let chosen = SlotName.MkSlotName (Text.pack "defeater")
      choose =
        Effect.ChoosePlayer
          ChoosePlayer.MkChoosePlayer
            { ChoosePlayer.scope = PlayerScope.Related PlayerRelation.AnyPlayer,
              ChoosePlayer.who = Just (Filter.IsBound Binding.counterTakers),
              ChoosePlayer.slot = chosen,
              ChoosePlayer.excluding = Nothing,
              ChoosePlayer.attaching = Nothing,
              ChoosePlayer.linked = False,
              ChoosePlayer.secret = False,
              ChoosePlayer.chooser = PlayerRef.Relative PlayerRelation.You,
              ChoosePlayer.perspective = PlayerRef.Relative PlayerRelation.You
            }
      returnIt =
        Effect.MoveToZone
          ( MoveToZone.MkMoveToZone
              (ObjectRef.InSlot Binding.became)
              Zone.Battlefield
              EntryRiders.defaultValue {EntryRiders.under = EntryController.Stated (Just (PlayerRef.InSlot chosen))}
              Nothing
              Nothing
              LibraryPlacement.defaultValue
              Nothing
              Piling.Unpiled
          )
   in Mint.trigger (lastDefenseCounter (CounterMotion.TakenOff PlayerRelation.Opponent)) (Seq.fromList [exileDefeated, choose, returnIt])

-- CR 310.12b's event: the last defense counter moving off this permanent.
lastDefenseCounter :: CounterMotion.CounterMotion -> TriggerCondition.TriggerCondition
lastDefenseCounter motion = TriggerCondition.CountersChange (CounterTrigger.MkCounterTrigger (Right (WhichCounters.OfKind CounterKind.Defense)) motion CounterHolder.Self (Just 0) CounterGrouping.EachPermanent TriggerFrequency.EveryTime (TurnScope.PlayersTurn (PlayerRef.Relative PlayerRelation.AnyPlayer)))

-- "Exile it": the permanent the ability triggered from, which CR 113.7 binds
-- under Binding.triggerSource. CR 400.7 makes the card in exile another object,
-- found under Binding.became.
exileDefeated :: Effect.Effect Card.Card (GrantedAbility.GrantedAbility Card.Card)
exileDefeated =
  Effect.MoveToZone
    ( MoveToZone.MkMoveToZone
        (ObjectRef.InSlot Binding.triggerSource)
        Zone.Exile
        EntryRiders.defaultValue
        (Just Binding.became)
        Nothing
        LibraryPlacement.defaultValue
        Nothing
        Piling.Unpiled
    )

-- The intrinsic triggered abilities CR 310 gives a permanent, off the
-- projection (CR 613.1d). A CR 613.1f wipe takes them (PC.lostAbilities;
-- data/scenarios/battle/cr-613-1f-a-stripped-siege-at-defense-0-is-buried-with-no-offer.json).
triggeredAbilitiesOf :: PC.ProjectedCharacteristics -> [TriggeredAbility.TriggeredAbility Card.Card (GrantedAbility.GrantedAbility Card.Card)]
triggeredAbilitiesOf pc =
  if Set.member AbilityKind.NonManaAbility (PC.lostAbilities pc)
    then []
    else Maybe.mapMaybe (\(battleType, ability) -> if Set.member battleType (battleTypes pc) then Just ability else Nothing) [(siege, siegeDefeat), (controlPoint, controlPointDefeat)]

-- CR 122.1g / 310.4c. Zero for an object the game does not hold.
defenseOn :: ObjectId.ObjectId -> GameState.GameState -> Natural.Natural
defenseOn oid gs = case Game.lookupObject oid gs of
  Nothing -> 0
  Just obj -> Map.findWithDefault 0 CounterKind.Defense (Object.counters obj)

-- CR 704.5v's exemption: is this battle "the source of an ability that has
-- triggered but not yet left the stack"? Asked by `defeated` of a Siege,
-- and of a Control Point, whose own ability exiles it; CR 704.5w carries no
-- such clause.
--
-- Two halves, because Engine.performSettle runs the CR 704.5 pass before
-- placePendingTriggers: a battle taken to defense 0 by combat damage meets this
-- check with CR 310.12b's ability still in the unscanned event log, and without
-- the pending half it would be buried rather than exiled.
--
-- The stack half compares object ids, so a battle that flickered is not the
-- source of the old one's ability (CR 400.7).
--
-- Any ability counts, not only CR 310.12b's
-- (data/scenarios/battle/cr-704-5v-whole-card-a-siege-at-defense-0-waits-for-its-own-enters-ability.json).
--
-- The pending sources arrive as an argument (Event.triggeredSources), because
-- Parun.Engine.Event.Core owns the watermark and the CR 603 matcher, and this
-- module sits below it.
awaitingAbility :: Set.Set ObjectId.ObjectId -> GameState.GameState -> ObjectId.ObjectId -> Bool
awaitingAbility pending gs oid =
  let onStack sid = case fmap Object.source (Game.lookupObject sid gs) of
        Just (Source.OfTrigger triggered) -> TriggeredAbilitySource.source triggered == oid
        _ -> False
   in Foldable.any onStack (Game.allStacks gs) || Set.member oid pending

-- CR 310.7 / CR 704.5v and CR 310.8 / CR 704.5w. Takes the pre-pass projection
-- so Parun.Engine.Sba judges it against the same board as every other CR 704.5
-- clause (CR 704.3).
--
-- Gated on the battle type (Battle.battleTypes) and NOT on whether CR 310.12b's
-- ability survives: CR 704.5v keys on "a Siege battle", so a Siege whose
-- abilities layer 6 removed still gets the exemption.
--
-- The card-type guard is load-bearing: Object.counters is keyed by kind for
-- every permanent, so without it every creature on the battlefield would read
-- as defense 0 (CR 122.1g).
--
-- A battle that never received counters reads 0 here and is buried, which is
-- the rule (CR 310.4b). Ascending, so a transcript is deterministic.
defeated :: Map.Map ObjectId.ObjectId PC.ProjectedCharacteristics -> Set.Set ObjectId.ObjectId -> GameState.GameState -> [ObjectId.ObjectId]
defeated pcs pending gs =
  let gone oid = case Map.lookup oid pcs of
        Nothing -> Nothing
        Just pc
          | isBattle pc,
            defenseOn oid gs == 0,
            Set.null (battleTypes pc) || not (awaitingAbility pending gs oid) ->
              Just oid
          | otherwise -> Nothing
   in Maybe.mapMaybe gone (Set.toAscList (GameState.battlefield gs))
