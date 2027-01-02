{-# LANGUAGE Safe #-}

module Parun.Engine.Sba where

import qualified Control.Monad as Monad
import qualified Control.Monad.Trans.State.Strict as State
import qualified Data.Bifunctor as Bifunctor
import qualified Data.Containers.ListUtils as ListUtils
import qualified Data.Foldable as Foldable
import qualified Data.List as List
import Data.List.NonEmpty (NonEmpty ((:|)))
import qualified Data.List.NonEmpty as NonEmpty
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Numeric.Natural as Natural.Type
import qualified Parun.Engine.Archenemy as Archenemy
import qualified Parun.Engine.AttachRestriction as AttachRestriction
import qualified Parun.Engine.Battle as Battle
import qualified Parun.Engine.Card as Card
import qualified Parun.Engine.Commander as Commander
import qualified Parun.Engine.Contraption as Contraption
import qualified Parun.Engine.CounterLimit as CounterLimit
import qualified Parun.Engine.Decide as Decide
import qualified Parun.Engine.Departure as Departure
import qualified Parun.Engine.Dungeon as Dungeon
import qualified Parun.Engine.Event.Action as Event
import qualified Parun.Engine.Event.Caused as Event
import qualified Parun.Engine.Event.Core as Event
import qualified Parun.Engine.Event.Counters as Event
import qualified Parun.Engine.Event.Damage as Event
import qualified Parun.Engine.Event.Destruction as Event
import qualified Parun.Engine.Event.Leave as Event
import qualified Parun.Engine.Event.Limit as Event
import qualified Parun.Engine.Event.Record as Event
import qualified Parun.Engine.Event.Trigger as Trigger
import qualified Parun.Engine.Game as Game
import qualified Parun.Engine.ObjectRestriction as ObjectRestriction
import qualified Parun.Engine.Planechase as Planechase
import qualified Parun.Engine.PlayerEffect as PlayerEffect
import qualified Parun.Engine.Prepare as Prepare
import qualified Parun.Engine.Projection as Projection
import qualified Parun.Engine.Projection.View as Projection
import qualified Parun.Engine.Replacement as Replacement
import qualified Parun.Engine.Replay as Replay
import qualified Parun.Engine.Saga as Saga
import qualified Parun.Engine.Snapshot as Snapshot
import qualified Parun.Engine.SpaceSculptor as SpaceSculptor
import qualified Parun.Engine.Speed as Speed
import qualified Parun.Engine.Target as Target
import qualified Parun.Extra.Int as Int
import qualified Parun.Extra.Natural as Natural
import qualified Parun.Types.Asked as Asked
import qualified Parun.Types.Bookkeeping as Bookkeeping
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.CheckAnswer as CheckAnswer
import qualified Parun.Types.CommandZoneDecision as CommandZoneDecision
import qualified Parun.Types.CounterKind as CounterKind
import qualified Parun.Types.DamageEvent as DamageEvent
import qualified Parun.Types.Departure as Departure.Type
import qualified Parun.Types.DestructionCause as DestructionCause
import qualified Parun.Types.Game as Game.Type
import qualified Parun.Types.GameOutcome as GameOutcome
import qualified Parun.Types.GameSettings as GameSettings
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.LethalDamage as LethalDamage
import qualified Parun.Types.ListedSubtype as ListedSubtype
import qualified Parun.Types.ListedSupertype as ListedSupertype
import qualified Parun.Types.LossCause as LossCause
import qualified Parun.Types.MatchScope as MatchScope
import qualified Parun.Types.Object as Object
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.PendingReplacementEffect as PendingReplacementEffect
import qualified Parun.Types.PlaneswalkAway as PlaneswalkAway
import qualified Parun.Types.PlaneswalkCause as PlaneswalkCause
import qualified Parun.Types.Player as Player
import qualified Parun.Types.PlayerCounterKind as PlayerCounterKind
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.Pool as Pool
import qualified Parun.Types.Program as Program
import qualified Parun.Types.ProjectedCharacteristics as PC
import qualified Parun.Types.Prompt as Prompt
import qualified Parun.Types.RangeOfInfluence as RangeOfInfluence
import qualified Parun.Types.Recipient as Recipient
import qualified Parun.Types.Regenerability as Regenerability
import qualified Parun.Types.Removal as Removal
import qualified Parun.Types.Scratch as Scratch
import qualified Parun.Types.Settle as Settle
import qualified Parun.Types.SlotCount as SlotCount
import qualified Parun.Types.Source as Source
import qualified Parun.Types.StateBasedAction as StateBasedAction
import qualified Parun.Types.Status as Status
import qualified Parun.Types.StoredEffects as StoredEffects
import qualified Parun.Types.Subtype as Subtype
import qualified Parun.Types.Supertype as Supertype
import qualified Parun.Types.TargetCount as TargetCount
import qualified Parun.Types.TargetSlot as TargetSlot
import qualified Parun.Types.Teams as Teams
import qualified Parun.Types.TurnRegisters as TurnRegisters
import qualified Parun.Types.Zone as Zone

-- CR 704.5a, CR 704.5b, CR 704.5c and CR 704.6c / CR 903.10a, and The Countering
-- Runner's psychic damage.
--
-- CR 704.6a / 810.8c: Game.adjustLife keeps a team's shared total on each
-- member, so CR 704.5a takes the whole team at once. Poison is shared only in
-- Two-Headed Giant (CR 810.10, 904.13c), where Game.counterSharers keeps the
-- team's count on each member, so CR 704.6b's team at fifteen is every member
-- at fifteen (lostToPoison).
--
-- CR 704.5a's disjunct alone is waived for a player an effect says doesn't
-- lose for having 0 or less life (Lich); CR 810.8a's example asks it of the
-- team, which PlayerEffect.precludes does.
--
-- A player no state-based action applies to loses to none, nor does their
-- team to the two that count the team's life and poison (CR 704.6a, 704.6b;
-- Rules Lawyer's ruling).
lossCauses :: GameState.GameState -> PlayerId.PlayerId -> [LossCause.LossCause]
lossCauses gs pid = case Map.lookup pid (GameState.players gs) of
  Nothing -> []
  Just player ->
    let exempt = PlayerEffect.exemptFromStateBasedActions pid gs
        teamExempt = Foldable.any (\member -> PlayerEffect.exemptFromStateBasedActions member gs) (PlayerEffect.losingWith pid gs)
        -- Asked of a cause met, so a check nobody loses to walks no effects.
        applies cause = not $ case cause of
          LossCause.NoLife -> teamExempt
          LossCause.EmptyLibrary -> exempt
          LossCause.Poison -> teamExempt
          LossCause.CommanderDamage -> exempt
          LossCause.PsychicDamage -> exempt
     in filter applies $
          (Monad.guard (Player.life player <= 0 && not (PlayerEffect.precludes GameOutcome.LoseForZeroLife pid gs)) *> [LossCause.NoLife])
            <> ( do
                   Monad.guard (Set.member pid (GameState.drewFromEmpty gs) && not (PlayerEffect.precludes GameOutcome.LoseForEmptyLibrary pid gs))
                   [LossCause.EmptyLibrary]
               )
            <> ( do
                   Monad.guard (lostToPoison gs pid player)
                   [LossCause.Poison]
               )
            <> (Monad.guard (Commander.lethalDamage pid gs) *> [LossCause.CommanderDamage])
            -- "A player who's been dealt 20 psychic damage loses the game."
            <> (Monad.guard (Player.psychicDamage player >= 20) *> [LossCause.PsychicDamage])

-- A player still in the game who meets any of lossCauses' state-based actions.
-- A departed player keeps the state they left with, drewFromEmpty included
-- (checkOnce), so lossCauses also says why a player who lost left.
losesNow :: GameState.GameState -> PlayerId.PlayerId -> Bool
losesNow gs pid =
  maybe False ((== Status.Playing) . Player.status) (Map.lookup pid (GameState.players gs))
    && not (Foldable.null (lossCauses gs pid))

-- CR 704.5c: ten poison counters; CR 704.6b / 810.8d in Two-Headed Giant, where
-- CR 704.5c is ignored, a team's fifteen, and CR 810.11 five more for each
-- member beyond the second. A player's poison tolerance adds to either, and a
-- team's members' together
-- (docs/decisions/whose-poison-tolerance-a-two-headed-giant-team-has.md).
lostToPoison :: GameState.GameState -> PlayerId.PlayerId -> Player.Player -> Bool
lostToPoison gs pid player =
  let held = Map.findWithDefault 0 PlayerCounterKind.Poison (Player.counters player)
      teams = Teams.unwrap (Game.teams gs)
      (most, sharing) = case Map.lookup pid teams of
        Just team
          | GameSettings.twoHeadedGiant (MatchScope.settings (GameState.match gs)) ->
              let members = Map.keys (Map.filter (== team) teams)
               in (15 + 5 * Int.toNaturalSaturating (Foldable.length members - 2), members)
        _ -> (10, [pid])
   in -- Tolerance only once it matters, so a check walks no effects for it.
      held >= most && held >= most + Foldable.sum (fmap (\member -> PlayerEffect.poisonTolerance member gs) sharing)

-- CR 704.5h. "Deathtouch source" is read from the event's deal-time bit (CR
-- 702.2e), NOT re-derived now, so a source that has since lost deathtouch or
-- left is judged by what it was.
--
-- By object, not by the tag it was dealt damage under: an attacked
-- planeswalker that is a creature is dealt damage as both (CR 120.3;
-- cr-704-5h-deathtouch-destroys-a-creature-planeswalker-it-attacked).
woundedByDeathtouch :: GameState.GameState -> ObjectId.ObjectId -> Bool
woundedByDeathtouch gs oid =
  let hits ev =
        Recipient.objectOf (DamageEvent.target ev) == Just oid
          && DamageEvent.amount ev > 0
          && DamageEvent.dealtByDeathtouch ev
   in Foldable.any hits (Event.unscannedDamage gs)

-- CR 704.5f: a put-into-graveyard, NOT a destruction, so ungated by
-- indestructible and NOT saved by regeneration (CR 701.19a).
zeroToughness :: GameState.GameState -> PC.ProjectedCharacteristics -> ObjectId.ObjectId -> Bool
zeroToughness gs pc oid =
  Set.member CardType.Creature (PC.cardTypes pc)
    && case PC.toughness pc of
      Nothing -> False
      Just t -> t <= 0
    && unexempted StateBasedAction.ZeroToughness gs oid

-- Whether no effect says this action doesn't apply to the permanent.
unexempted :: StateBasedAction.StateBasedAction -> GameState.GameState -> ObjectId.ObjectId -> Bool
unexempted action gs oid = case Projection.controllerOf oid gs of
  Nothing -> True
  Just controller -> not (PlayerEffect.stateBasedActionDoesntApplyTo action gs controller oid)

-- CR 704.5i / 306.9: a put-into-graveyard and NOT a destruction, so ungated by
-- indestructible and not saved by regeneration (CR 701.19a).
--
-- Takes the GameState as well as the projection because CR 306.5c puts a
-- permanent's loyalty in its COUNTERS, which no layer projects
-- (Projection.loyaltyOf). A planeswalker that never received counters reads 0
-- here and is buried.
--
-- The card-type guard is load-bearing: absent it every creature on the
-- battlefield would read as having loyalty 0 and be buried (CR 122.1e).
zeroLoyalty :: GameState.GameState -> PC.ProjectedCharacteristics -> ObjectId.ObjectId -> Bool
zeroLoyalty gs pc oid =
  Set.member CardType.Planeswalker (PC.cardTypes pc)
    && case Game.lookupObject oid gs of
      Nothing -> False
      Just obj -> Projection.loyaltyOf pc obj == 0
    && unexempted StateBasedAction.ZeroLoyalty gs oid

-- CR 704.5g/h: a DESTRUCTION -- indestructible-gated (CR 702.12b) and
-- regeneration-interceptable (CR 701.19a). Excludes CR 704.5f (zeroToughness),
-- so toughness here is > 0.
--
-- The marked damage is measured by Projection.lethalDamageMeasure, so under
-- Zilortha, Strength Incarnate a creature of power 0 or less dies once any
-- damage is marked on it, and not before (its rulings). Under
-- LethalDamage.DealtByOneSource only one source's share counts, while a
-- deathtouch source's damage still destroys (CR 704.5h;
-- ogre-enforcer-survives-two-blockers-whose-damage-is-lethal-only-together,
-- ogre-enforcer-dies-to-a-deathtouch-blocker).
destroyedBySba :: GameState.GameState -> PC.ProjectedCharacteristics -> ObjectId.ObjectId -> Bool
destroyedBySba gs pc oid =
  let isCreature = Set.member CardType.Creature (PC.cardTypes pc)
      indestructible = Map.member Keyword.Indestructible (PC.keywords pc)
   in isCreature && not indestructible && case PC.toughness pc of
        Nothing -> False
        Just toughness ->
          toughness > 0
            && ( ( case (Game.lookupObject oid gs, Projection.lethalDamageMeasure pc) of
                     (Just obj, Just measure) ->
                       let lethal n = n > 0 && toInteger n >= measure
                        in if Set.member LethalDamage.DealtByOneSource (PC.lethalDamage pc)
                             then Foldable.any lethal (Object.damageBySource obj)
                             else lethal (Object.damage obj)
                     _ -> False
                 )
                   || woundedByDeathtouch gs oid
               )

-- CR 704.5n. "Illegal" is CR 301.5 for an Equipment (only a creature) and CR
-- 301.6 for a Fortification (only a land). `pcs` answers a host that is gone
-- too, an object no longer on the battlefield having no entry in it.
--
-- A permanent carrying BOTH subtypes must satisfy BOTH: rule 301.5 and rule
-- 301.6 each state their own "can't legally be attached", and CR 101.2 makes
-- neither yield to the other. Reading the shared pre-pass projection (a
-- per-object project here would reintroduce the cubic sweep) means an Equipment
-- whose creature dies THIS pass detaches on the NEXT one.
--
-- CR 704.5n's "or to a player" clause is expressible but has no producer: a
-- player host yields `Nothing` from Recipient.objectOf, so it detaches.
--
-- Guarded on the PROJECTED subtypes, so a permanent that stops being an Equipment
-- or a Fortification while attached stops matching here; cannotBeAttached below
-- is the CR 704.5p branch that detaches it instead.
--
-- CR 702.16d's second sentence is the other disjunct:
-- Parun.Engine.AttachRestriction is the answer Attach.attachmentFor would have
-- refused the equip or the fortify by, so an Equipment or Fortification whose
-- host LATER gained protection from its quality detaches on this pass.
--
-- CR 801.9 is the third (outOfReach below).
becomesUnattached :: Map.Map ObjectId.ObjectId PC.ProjectedCharacteristics -> [Projection.ControlGrant] -> GameState.GameState -> ObjectId.ObjectId -> Bool
becomesUnattached pcs grants gs oid = case Game.lookupObject oid gs of
  Nothing -> False
  Just obj -> case Object.attachedTo obj of
    Nothing -> False
    Just host ->
      let subtypeOf subtype = case Map.lookup oid pcs of
            Nothing -> False
            Just pc -> Set.member subtype (PC.subtypes pc)
          isEquipment = subtypeOf (Subtype.Listed ListedSubtype.Equipment)
          isFortification = subtypeOf (Subtype.Listed ListedSubtype.Fortification)
          hostCardType cardType = case Recipient.objectOf host >>= (\h -> Map.lookup h pcs) of
            Nothing -> False
            Just pc -> Set.member cardType (PC.cardTypes pc)
          hostIsCreature = hostCardType CardType.Creature
          hostIsLand = hostCardType CardType.Land
          hostIsIllegal = (isEquipment && not hostIsCreature) || (isFortification && not hostIsLand)
          hostRefuses = Maybe.maybe False (\h -> AttachRestriction.removesGiven pcs oid h gs) (Recipient.objectOf host)
       in (isEquipment || isFortification) && (hostIsIllegal || hostRefuses || outOfReach grants gs oid host)

-- CR 801.8 / CR 801.9: is this attachment's host outside its controller's range
-- of influence? Always False in a game without CR 801's option, which is
-- answered before the control walk, so such a game never forces `grants`.
outOfReach :: [Projection.ControlGrant] -> GameState.GameState -> ObjectId.ObjectId -> Recipient.Recipient -> Bool
outOfReach grants gs oid host
  | Map.null (RangeOfInfluence.unwrap (GameSettings.rangeOfInfluence (MatchScope.settings (GameState.match gs)))) = False
  | otherwise = case Projection.controllerOfGiven grants oid gs of
      Nothing -> False
      Just you -> not (Target.inRangeGiven grants you host gs)

-- CR 704.5p: may the attached permanent be attached to ANYTHING at all? CR
-- 704.5n's becomesUnattached asks whether the HOST is still legal. An
-- Equipment animated while equipping a perfectly legal creature is the case
-- only this one catches (CR 301.5c). A reconfigure Equipment stops being a
-- creature while attached (CR 702.151b), so it never reaches this branch
-- (data/scenarios/aura's "CR 702.151b an attached Rabbit Battery is not a
-- creature and stays attached").
--
-- Read off the PROJECTED characteristics, since CR 613's layer 4 changes the
-- types this cases on.
--
-- The BATTLE clause is written out, though nothing reaches it: CR 310.10
-- forbids attaching one and no effect in the pool tries.
--
-- CR 303.4d's second clause is enforced here: an Aura that is also a creature
-- detaches HERE and CR 704.5m's fallsOff buries it on the next pass.
cannotBeAttached :: Map.Map ObjectId.ObjectId PC.ProjectedCharacteristics -> GameState.GameState -> ObjectId.ObjectId -> Bool
cannotBeAttached pcs gs oid = case Game.lookupObject oid gs of
  Nothing -> False
  Just obj -> case Object.attachedTo obj of
    Nothing -> False
    Just _ -> case Map.lookup oid pcs of
      Nothing -> False
      Just pc ->
        let isBattle = Set.member CardType.Battle (PC.cardTypes pc)
            isCreature = Set.member CardType.Creature (PC.cardTypes pc)
            isAura = Set.member (Subtype.Listed ListedSubtype.Aura) (PC.subtypes pc)
            isEquipment = Set.member (Subtype.Listed ListedSubtype.Equipment) (PC.subtypes pc)
            isFortification = Set.member (Subtype.Listed ListedSubtype.Fortification) (PC.subtypes pc)
         in -- Written as the rule's two sentences, though
            -- `isBattle || isCreature || not (isAura || isEquipment || isFortification)`
            -- is equivalent, so each can be checked against the CR on its own.
            isBattle || isCreature || (not isBattle && not isCreature && not isAura && not isEquipment && not isFortification)

-- CR 702.103b: is this object bestowed? The designation Parun.Engine.Cast stamps
-- and Parun.Engine.Projection.bestowGathered mints from, read off the object
-- rather than off `pcs`, because it is a record of a choice made while casting
-- and no CR 613 layer computes it.
isBestowed :: GameState.GameState -> ObjectId.ObjectId -> Bool
isBestowed gs oid = maybe False Object.bestowed (Game.lookupObject oid gs)

-- CR 704.5m: an Aura that is unattached, attached to an id that is no longer a
-- permanent, attached to one its own enchant ability no longer admits, or
-- attached to one that refuses it by another effect (CR 303.4c).
--
-- Card.foldEnchant is the conjunction of every enchant instance (CR 702.5c),
-- read off the shared `pcs` pre-pass, the only list that holds a GRANTED
-- enchant (CR 613.1f; data/scenarios/aura's "CR 704.5m: Cloudform is buried
-- with the creature its granted enchant ability let it hold").
--
-- The third clause goes through stillLegalEnchant below, never `gather` PER
-- Aura, which is O(permanents^3).
--
-- CR 303.4d's first clause -- an Aura can't enchant itself -- is the `oid ==
-- self` arm, unreachable in this pool. Its SECOND clause is the "unattached"
-- arm here plus cannotBeAttached above, on successive passes.
--
-- A put-into-graveyard, NOT a destruction, so neither indestructible (CR
-- 702.12b) nor a regeneration shield (CR 701.19a) is consulted.
--
-- An AURA only, read off the projected subtypes: a permanent that keeps an
-- enchant ability after a text change took its Aura subtype (CR 612.1) is CR
-- 704.5p's (Parun.AuraSpec's "CR 612.2 an Aura swap on Wings changed to
-- Background still offers the Auras").
--
-- CR 702.103f's EXCEPTION is subtracted by performStateBasedActions, not here:
-- a bestowed Aura matching here ceases to be bestowed instead of being buried.
fallsOff :: Target.Pools -> ObjectId.ObjectId -> Bool
fallsOff pools oid =
  let Snapshot.MkSnapshot {Snapshot.state = gs, Snapshot.projected = pcs, Snapshot.grants = grants} = Target.board pools
   in case Map.lookup oid pcs of
        Nothing -> False
        Just pc | Set.notMember (Subtype.Listed ListedSubtype.Aura) (PC.subtypes pc) -> False
        Just pc -> case Card.foldEnchant (PC.enchant pc) of
          -- CR 303.4 / 702.5a: with no enchant ability it can legally enchant
          -- nothing (Immovable Rod's ruling, 2021-07-23;
          -- aura/cr-704-5m-an-aura-that-loses-its-enchant-ability-is-buried).
          Nothing -> True
          Just slot -> case Game.lookupObject oid gs of
            Nothing -> False
            Just obj -> case Object.attachedTo obj of
              Nothing -> True
              Just recipient ->
                Recipient.objectOf recipient == Just oid
                  || not (stillLegalEnchant pools oid slot recipient || Foldable.any (staysOnCommander pcs oid gs) (Recipient.objectOf recipient))
                  -- CR 303.4c's "and other applicable effects":
                  -- the HOST's own prohibition on what may
                  -- enchant it (Consecrate Land's ruling). CR
                  -- 702.16c's protection rides the same clause
                  -- (Parun.Engine.Keyword.mintedAttachRestrictionsFor).
                  || Maybe.maybe False (\host -> AttachRestriction.removesGiven pcs oid host gs) (Recipient.objectOf recipient)
                  -- CR 702.16c for a PLAYER host, off the CR 613.10 player
                  -- axis, a player having no keywords. Asked only of an Aura
                  -- attached to a player, since PlayerEffect.applying gathers
                  -- from the board rather than `pcs`.
                  || Maybe.maybe False (\pid -> PlayerEffect.protectedFrom oid pid gs) (Recipient.playerOf recipient)
                  -- CR 801.8.
                  || outOfReach grants gs oid recipient

-- Commander enchantment (Taught by Serra): off the battlefield, its Aura stays on
-- a commander creature wherever that lies face up, whoever owns it, where the
-- enchant slot admits only your own in the command zone.
staysOnCommander :: Map.Map ObjectId.ObjectId PC.ProjectedCharacteristics -> ObjectId.ObjectId -> GameState.GameState -> ObjectId.ObjectId -> Bool
staysOnCommander pcs aura gs host =
  Projection.hasKeywordGiven pcs Keyword.CommanderEnchantment aura gs
    && Game.zoneOf host gs /= Just Zone.Battlefield
    && Commander.isFaceUpCommander host gs
    && Set.member CardType.Creature (Projection.cardTypesOf host gs)

-- CR 303.4c: is `recipient` still one the enchanting Aura `source`'s enchant slot
-- ADMITS? Admission, NOT target legality: shroud and hexproof do not detach, and
-- protection does so by its own clause (CR 702.16c, fallsOff above).
--
-- Pool.Creatures with no Filter, the common shape, reduces EXACTLY to a
-- Map.lookup on `pcs` plus one owner check. Matched on the PAIR of slot and tag:
-- a recipient of any other shape falls through rather than being read as an
-- object id it is not. Every other shape goes to Target.stillAdmitted, against
-- the pass's OWN projection rather than one gather per filtered Aura
-- (data/scenarios/aura's "CR 704.5m whole cards: Control Magic steals the
-- enchanted creature").
stillLegalEnchant :: Target.Pools -> ObjectId.ObjectId -> TargetSlot.TargetSlot -> Recipient.Recipient -> Bool
stillLegalEnchant pools source slot recipient =
  let Snapshot.MkSnapshot {Snapshot.state = gs, Snapshot.projected = pcs, Snapshot.grants = grants} = Target.board pools
   in case (slot, recipient) of
        (TargetSlot.MkTargetSlot Pool.Creatures Nothing count Nothing Nothing Nothing _ _ _ _ _ _ _, Recipient.ToCreature target) | count == SlotCount.Printed TargetCount.one ->
          case Map.lookup target pcs of
            Nothing -> False
            Just pc ->
              Set.member CardType.Creature (PC.cardTypes pc)
                && case Game.lookupObject target gs of
                  Nothing -> False
                  Just obj -> Foldable.elem (Object.owner obj) (Game.stillPlaying gs)
        -- The Aura is on the battlefield when this SBA asks, so its controller is
        -- live -- the CR 608.2b case this perspective exists for cannot arise here.
        _ -> Target.stillAdmitted pools (Projection.controllerOfGiven grants source gs) source recipient slot

-- CR 704.5j: the same-named legendary groups one player controls, each with
-- two or more members. Read from the PROJECTION, so a Clone is caught (CR
-- 707.2).
--
-- ONE ENTRY PER NAME the permanent has, since a permanent with two names is
-- same-named as anything sharing either (CR 709.4a): a Room with both doors
-- unlocked under Leyline of Singularity.
--
-- Deduplicated ON THE MEMBER SET: two fully unlocked Rooms are keyed under
-- both names, and asking twice about the SAME pair would let two independent
-- answers bury both.
--
-- Deduplicated, NOT merged where groups overlap: Rooms unlocked {left},
-- {both}, {right} are two same-named sets, and keeping the first and third
-- buries only the second. CR 704.3's repeat re-groups the survivors.
--
-- Spider-Verse's rulings (2025-09-19) keep an `exempt` Spider out of its name's
-- group, neither counted nor offered.
legendGroups :: Map.Map ObjectId.ObjectId PC.ProjectedCharacteristics -> GameState.GameState -> [(PlayerId.PlayerId, NonEmpty.NonEmpty ObjectId.ObjectId)]
legendGroups pcs gs =
  let exempt = PlayerEffect.stateBasedActionDoesntApplyTo StateBasedAction.LegendRule gs
      legendary oid = case Map.lookup oid pcs of
        Nothing -> []
        Just pc
          | Set.member (Supertype.Listed ListedSupertype.Legendary) (PC.supertypes pc) ->
              case Projection.controllerOf oid gs of
                Nothing -> []
                Just controller
                  | exempt controller oid -> []
                  | otherwise -> fmap (\name -> ((controller, name), [oid])) (Set.toList (PC.names pc))
          | otherwise -> []
      keyed = Foldable.concatMap legendary (Set.toList (GameState.battlefield gs))
      byKey = Map.fromListWith (<>) keyed
      -- Sorted so the prompt's order is stable rather than an accident of how
      -- Map.fromListWith accumulated it.
      toGroup ((controller, _), oids) = case List.sort oids of
        first : rest@(_ : _) -> Just (controller, first :| rest)
        _ -> Nothing
   in -- Sorted above, so two keys over the same permanents produce EQUAL pairs
      -- and nubOrd collapses them. A member has one controller, so equal member
      -- lists cannot carry different controllers.
      ListUtils.nubOrd (Maybe.mapMaybe toGroup (Map.toList byKey))

-- CR 704.5j: ask one same-named group's controller which to keep, answering it
-- beside the rest.
--
-- Also, given the source of the limit, which of a player's commanders stays in
-- the command zone (PlayerEffect.commanderLimit).
--
-- Asks but does not move: every state-based action is performed at once (CR
-- 704.3), so the choice is made against the state as the pass began, a member
-- another action is ALSO about to bury included. Asked through
-- Game.chooseAmong, since an answer outside the group would otherwise bury all
-- of it.
chooseLegend :: Maybe ObjectId.ObjectId -> PlayerId.PlayerId -> NonEmpty.NonEmpty ObjectId.ObjectId -> Seq.Seq (PlayerId.PlayerId, CheckAnswer.CheckAnswer) -> Game.Type.Game (Maybe CheckAnswer.CheckAnswer)
chooseLegend source controller candidates earlier = do
  kept <- Game.chooseAmong (\decider who offered -> Prompt.ChooseLegend decider who source offered earlier) controller (NonEmpty.toList candidates)
  pure (fmap (\oid -> CheckAnswer.KeptLegend oid (Set.fromList (NonEmpty.filter (/= oid) candidates))) kept)

-- CR 101.4 / 805.6: one state-based action check's questions, put player by
-- player: the active player answers every one of theirs first, and each is
-- told what the questions before it were answered (CR 101.4b). A player's own
-- stay in the order given, which CR 101.4c leaves to them but nothing can tell
-- apart: all are judged on the board the check began on
-- (cr-805-6-the-active-team-orders-its-state-based-choices).
askInTurn :: [(PlayerId.PlayerId, Seq.Seq (PlayerId.PlayerId, CheckAnswer.CheckAnswer) -> Game.Type.Game (Maybe CheckAnswer.CheckAnswer))] -> Seq.Seq (PlayerId.PlayerId, CheckAnswer.CheckAnswer) -> Game.Type.Game (Seq.Seq (PlayerId.PlayerId, CheckAnswer.CheckAnswer))
askInTurn questions answered = do
  gs <- State.get
  let put pid earlier question = maybe earlier (\answer -> earlier Seq.|> (pid, answer)) <$> question earlier
      theirs pid = fmap snd (filter ((== pid) . fst) questions)
  Event.inActiveTeamOrder
    (\_ _ -> True)
    (Replacement.bySeat gs Just (ListUtils.nubOrd (fmap fst questions)))
    (\pid earlier -> Foldable.foldlM (put pid) earlier (theirs pid))
    answered

-- CR 704.5k's clock: world-ness is DERIVED (CR 613.1d) while the clock must be
-- STORED, so this samples it into Object.worldSince at every settle and after
-- every action of a resolution (Resolve.Common.observeAction). It both WRITES
-- and CLEARS: a stamp-only version would leave a permanent that lost the
-- supertype and regained it claiming the older clock. ONE fresh timestamp for
-- the whole pass, so permanents that became world simultaneously compare
-- equal. `pcs` is the current state's whole-board projection.
sampleWorldSince :: Map.Map ObjectId.ObjectId PC.ProjectedCharacteristics -> Game.Type.Game ()
sampleWorldSince pcs = do
  gs <- State.get
  let isWorld oid = maybe False (Set.member (Supertype.Listed ListedSupertype.World) . PC.supertypes) (Map.lookup oid pcs)
      isStamped oid = Maybe.isJust (Game.lookupObject oid gs >>= Object.worldSince)
      ids = Set.toList (GameState.battlefield gs)
      toStamp = filter (\oid -> isWorld oid && not (isStamped oid)) ids
      toClear = filter (\oid -> isStamped oid && not (isWorld oid)) ids
      write since = Foldable.foldr (Map.adjust (\obj -> obj {Object.worldSince = since}))
      cleared = write Nothing (GameState.objects gs) toClear
  case toStamp of
    [] -> Monad.unless (Foldable.null toClear) (State.put gs {GameState.objects = cleared})
    _ -> do
      let (ts, gs1) = Game.freshTimestamp gs
      State.put gs1 {GameState.objects = write (Just ts) cleared toStamp}

-- CR 704.5k: a tie buries all, and is REACHABLE because sampleWorldSince stamps
-- everything that became world since the last sample with ONE timestamp.
--
-- The CLOCK is Object.worldSince and NOT Object.timestamp: a permanent that
-- entered EARLIER but became world LATER (CR 613.1d) is the survivor
-- (data/scenarios/damage's "CR 704.5k the clock is when it became world, not
-- when it entered").
--
-- An unstamped world permanent is not a candidate: sampleWorldSince runs ahead
-- of every pass, so anything world has a stamp. Deliberately NOT defaulted to
-- Object.timestamp.
--
-- Read off the PROJECTION: CR 707.2 makes a copy of a world permanent world
-- too.
--
-- CR 801.12: each world permanent is compared only against those within its
-- controller's range of influence (data/scenarios/range-of-influence's "CR
-- 801.12 the world rule compares only world permanents within range").
worldVictims :: Map.Map ObjectId.ObjectId PC.ProjectedCharacteristics -> GameState.GameState -> [ObjectId.ObjectId]
worldVictims pcs gs =
  let stamped oid = case Map.lookup oid pcs of
        Nothing -> Nothing
        Just pc
          | Set.member (Supertype.Listed ListedSupertype.World) (PC.supertypes pc) ->
              fmap (\ts -> (ts, oid)) (Game.lookupObject oid gs >>= Object.worldSince)
          | otherwise -> Nothing
      worlds = Maybe.mapMaybe stamped (Set.toList (GameState.battlefield gs))
      grants = Projection.controlGrants gs
      rivalsOf oid =
        let controller = Projection.controllerOfGiven grants oid gs
         in filter (\(_, other) -> other == oid || Foldable.all (\you -> Projection.objectInRangeGiven grants you other gs) controller) worlds
      buried (ts, oid) = case fmap fst (rivalsOf oid) of
        [] -> False
        [_] -> False
        t : rest ->
          -- The SHORTEST amount of time is the LARGEST timestamp.
          let newest = Foldable.foldl' max t rest
           in ts /= newest || Foldable.length (filter (== newest) (t : rest)) > 1
   in fmap snd (filter buried worlds)

-- CR 704.5z / 303.7a. CR 613.7e restamps every attachment (Event.attach). CR
-- 613.7m makes timestamps distinct (Parun.Engine.Restamp); the object id only
-- makes the order total.
roleVictims :: Map.Map ObjectId.ObjectId PC.ProjectedCharacteristics -> [Projection.ControlGrant] -> GameState.GameState -> [ObjectId.ObjectId]
roleVictims pcs grants gs =
  let exempt = PlayerEffect.stateBasedActionDoesntApplyTo StateBasedAction.RoleRule gs
      keyed oid = do
        pc <- Map.lookup oid pcs
        Monad.guard (Set.member (Subtype.Listed ListedSubtype.Role) (PC.subtypes pc))
        obj <- Game.lookupObject oid gs
        host <- Recipient.objectOf =<< Object.attachedTo obj
        controller <- Projection.controllerOfGiven grants oid gs
        -- "Any number of Roles can be attached to" the host (Maeve).
        Monad.guard (not (Foldable.any (\holder -> exempt holder host) (Projection.controllerOfGiven grants host gs)))
        pure ((host, controller), [(Object.timestamp obj, oid)])
      groups = Map.fromListWith (<>) (Maybe.mapMaybe keyed (Set.toList (GameState.battlefield gs)))
      older members = fmap snd (List.delete (Foldable.maximum members) members)
   in Foldable.concatMap older (Map.elems groups)

-- CR 704.3: repeat until no state-based action is performed. ONE pass here, with
-- the repeat living in Engine's CR 117.5 settle loop. A single pass is NOT
-- sufficient IN GENERAL -- CR 704.5m's Aura falls off, and CR 704.5n's
-- Equipment detaches, only on the pass AFTER the creature dies -- so a caller
-- wanting a settled board should use settleForPriority.
checkStateBasedActions :: (PendingReplacementEffect.PendingReplacementEffect -> Game.Type.Game ()) -> Game.Type.Game ()
checkStateBasedActions instead = Monad.void (performStateBasedActions instead)

-- One SBA pass, also reporting whether any state-based action was PERFORMED.
-- CR 704.3: the caller repeats the check while that flag is True, which spares
-- the settle loop a deep GameState comparison.
--
-- The whole pass is ONE event (CR 704.3), stamped by Event.simultaneously, and
-- each classification below is computed from the SAME pre-pass board. So for
-- CR 603.10a's look-back, a permanent this pass buries is on the board a
-- permanent it buries alongside is read against.
--
-- `instead` runs the effects a replacement put in place of a loss this pass
-- meets (Lich's Mirror's reset),
-- Parun.Engine.Resolve.Effect.runDamageRewriteEffect, which this module cannot
-- import: they run INSIDE the pass (CR 614.1a), before the pass moves anything
-- (checkOnce says why). Also answers the Snapshot the pass judged by.
performStateBasedActions :: (PendingReplacementEffect.PendingReplacementEffect -> Game.Type.Game ()) -> Game.Type.Game (Bool, Snapshot.Snapshot)
performStateBasedActions = performStateBasedActionsGiven Nothing

-- performStateBasedActions, judging by `given`, a Projection.projectBoard that
-- reads as the current state's would (Engine.projectsLike). What runs here
-- ahead of checkOnce writes Scratch.causing, Scratch.arrivals,
-- Bookkeeping.eventGroupDepth, Snapshots.boardAfterEvent and
-- Snapshots.heldBoards, none of which a projection reads.
performStateBasedActionsGiven :: Maybe (Map.Map ObjectId.ObjectId PC.ProjectedCharacteristics, Map.Map ObjectId.ObjectId PC.ProjectedCharacteristics) -> (PendingReplacementEffect.PendingReplacementEffect -> Game.Type.Game ()) -> Game.Type.Game (Bool, Snapshot.Snapshot)
performStateBasedActionsGiven given instead = Event.causedBy Nothing $ do
  -- CR 704.1 / 704.2: a state-based action is a game rule's, never the effect
  -- (CR 609.1) of a spell resolving around a mid-resolution check (CR 725.1c;
  -- tamiyo-collector-of-tales-lets-an-opponents-time-stop-*).
  --
  -- CR 603.4 and CR 603.8: the board the events before this check left, which
  -- the check can change before their triggers are placed (CR 704.3), and
  -- which a state trigger may be armed on (data/scenarios/trigger's
  -- cr-603-4-lone-revenant-* and
  -- cr-603-8-a-state-trigger-matched-before-a-state-based-action-*).
  State.modify' Trigger.fileBoards
  -- CR 800.4a's fourth clause comes "Then", after the departures this pass
  -- performs, so it runs once the pass's event has closed
  -- (Departure.leaveTogether).
  (acted, judged, thenExile) <- Event.simultaneously (checkOnce given instead)
  thenExile
  pure (acted, judged)

-- The objects `act` moves out of their zones, run on `gs` and discarded: what
-- a destruction's replacement in a check would move, which a loss's
-- replacement in it contests (checkOnce). A question the run raises (CR 616.1)
-- takes Replay.defaultAnswer: the real run asks it.
--
-- Unprinted: a destruction replacement whose own effects ask before they move
-- (a "may"), where the answer decides what moves; Parun.EffectLintSpec's "CR
-- 614.1a no destruction replacement asks before it moves" keeps it out of card
-- data.
wouldMove :: Game.Type.Game () -> GameState.GameState -> Set.Set ObjectId.ObjectId
wouldMove act gs =
  let after = Program.foldProgram (Replay.defaultAnswer . Asked.prompt) (State.execStateT act gs)
   in Set.fromList (filter (\oid -> Game.zoneOf oid after /= Game.zoneOf oid gs) (Map.keys (GameState.objects gs)))

-- The pass itself, which is one event; `performStateBasedActions` above says why
-- CR 800.4a's fourth clause is handed back rather than run here.
checkOnce :: Maybe (Map.Map ObjectId.ObjectId PC.ProjectedCharacteristics, Map.Map ObjectId.ObjectId PC.ProjectedCharacteristics) -> (PendingReplacementEffect.PendingReplacementEffect -> Game.Type.Game ()) -> Game.Type.Game (Bool, Snapshot.Snapshot, Game.Type.Game ())
checkOnce given instead = do
  gs <- State.get
  let -- CR 704.3: every action is judged against the state BEFORE any of them
      -- apply, the whole board projected once (one gather) rather than per
      -- object.
      (pcs, offBoard) = Maybe.fromMaybe (Projection.projectBoard gs) given
      -- `grants` and `pools` are shared because fallsOff's filtered-enchant
      -- fallthrough would otherwise take a fresh gather, control-grant walk and
      -- base-pool build PER Aura. Both stay THUNKS: a board with no filtered
      -- Aura on it forces neither.
      grants = Projection.controlGrants gs
      snapshot = Snapshot.given pcs offBoard grants gs
      pools = Target.poolsOf snapshot
      -- Rules Lawyer: no state-based action applies to this permanent. Asked of
      -- each action's few victims rather than of the board.
      exempt = PlayerEffect.stateBasedActionDoesntApplyTo StateBasedAction.Every gs
      applies oid = not (Foldable.any (\controller -> exempt controller oid) (Projection.controllerOfGiven grants oid gs))
      classify oid = case Map.lookup oid pcs of
        Nothing -> Nothing
        Just pc
          -- CR 704.5f wins when both apply.
          | zeroToughness gs pc oid -> Just False
          | zeroLoyalty gs pc oid -> Just False
          | destroyedBySba gs pc oid -> Just True
          | otherwise -> Nothing
      onBattlefield = Set.toList (GameState.battlefield gs)
      toGraveyard = filter (\oid -> classify oid == Just False && applies oid) onBattlefield
      toDestroy = filter (\oid -> classify oid == Just True && applies oid) onBattlefield
      -- CR 704.5q / 122.3. Net P/T is preserved, so it can neither cause nor
      -- prevent a death, whatever the order.
      annihilateOne oid = case Game.lookupObject oid gs of
        Nothing -> Nothing
        Just obj ->
          let cs = Object.counters obj
              plus = Map.findWithDefault 0 CounterKind.PlusOnePlusOne cs
              minus = Map.findWithDefault 0 CounterKind.MinusOneMinusOne cs
              n = min plus minus
           in if n > 0 then Just (oid, n) else Nothing
      annihilations = filter (applies . fst) (Maybe.mapMaybe annihilateOne onBattlefield)
      -- CR 704.5r / 122.4.
      overLimit = do
        oid <- onBattlefield
        (kind, n) <- CounterLimit.excess oid gs
        Monad.guard (applies oid)
        pure (oid, kind, n)
      -- CR 704.5m: an Aura whose creature dies THIS pass survives it and falls
      -- off the next.
      unattachedAuras = filter (\oid -> fallsOff pools oid && not (isBestowed gs oid) && applies oid) onBattlefield
      -- CR 702.103f: a bestowed Aura "ceases to be bestowed" instead, the
      -- exception to CR 704.5m, so the CONDITION is unattachedAuras's. What
      -- reaches it is a host still there that the Aura can no longer enchant,
      -- or an Aura with no enchant ability left; a host that leaves unbestows
      -- it as it goes (Event.Caused.unbestowFrom).
      unbestowing = filter (\oid -> fallsOff pools oid && isBestowed gs oid && applies oid) onBattlefield
      -- CR 704.5n and CR 704.5p.
      detaching = filter (\oid -> (becomesUnattached pcs grants gs oid || cannotBeAttached pcs gs oid) && applies oid) onBattlefield
      -- CR 704.5h's window is "since the last SBA check", so the watermark is the
      -- log length AS THIS PASS BEGAN: every 704.5h victim was computed from that
      -- same pre-pass state, and the Moved events this pass itself appends carry
      -- no damage.
      watermark :: Natural.Type.Natural
      watermark = Natural.length (TurnRegisters.events (GameState.turn gs))
      -- CR 704.5j. Deliberately NOT filtered against the buries below: see
      -- chooseLegend for why a member that is dying anyway must stay on
      -- the ballot.
      legendsToResolve = legendGroups pcs gs
      -- Spice Rack's limit, a state-based action its text adds, asked only where
      -- there is an excess:
      -- docs/decisions/whether-spice-rack-stops-a-second-commander-returning-to-the-command-zone.md.
      crowded = do
        pid <- Game.stillPlaying gs
        -- Counted first, so that few boards walk the effects.
        first : rest@(_ : _) <- [Commander.inCommandZone pid gs]
        source <- Maybe.maybeToList (PlayerEffect.commanderLimit pid gs)
        Monad.guard (not (PlayerEffect.exemptFromStateBasedActions pid gs))
        pure (source, pid, first :| rest)
      -- CR 704.5k.
      worldLosers = filter applies (worldVictims pcs gs)
      -- CR 704.5z.
      supersededRoles = filter applies (roleVictims pcs grants gs)
      -- CR 704.5aa.
      revving = filter (\pid -> not (PlayerEffect.exemptFromStateBasedActions pid gs)) (Speed.startingEngines pcs gs)
      -- CR 704.5t / 309.6. Like CR 704.5s it reads the unscanned event log: the
      -- rule exempts a dungeon whose room ability has triggered but not yet
      -- left the stack, and this pass runs before placePendingTriggers puts a
      -- new trigger there.
      finishedDungeons = Dungeon.finished gs
      -- The Unstable FAQ's unassembled Contraption, put into its owner's
      -- graveyard with the batch below: Event.toJunkyard then sends a
      -- Contraption card on to the scrapyard, and any other card -- a copy's --
      -- stays in the graveyard, as the FAQ says.
      unassembled = filter applies (Contraption.unassembled pcs gs)
      -- Grusilda, Monster Masher's ruling: a permanent with augment that isn't
      -- combined with a host is put into its owner's graveyard.
      uncombined = filter (\oid -> Foldable.any Projection.isUncombined (Map.lookup oid pcs) && applies oid) onBattlefield
      -- CR 704.6e / 314.6.
      spentSchemes = Archenemy.abandonedBySba gs
      -- CR 704.6f / 312.7, reading the unscanned events for CR 704.5t's reason.
      spentPhenomena = Planechase.spentPhenomena (Trigger.eventTriggers (Event.unscannedGrouped gs) gs) gs
      -- CR 704.5s / 715.4, reading the unscanned events for CR 704.5t's reason.
      -- See Saga.awaitingChapter.
      --
      -- CR 101.2's prohibition is subtracted HERE and not left to the funnel's
      -- own gate, for TERMINATION: a finished Saga that can't be sacrificed
      -- would keep `acted` True forever while moving nothing.
      -- data/scenarios/saga's "CR 101.2 a finished Saga that cannot be
      -- sacrificed is left where it stands" reaches this line, but proves only
      -- the outcome, the funnel refusing the move either way.
      --
      -- Event.causedActProhibited's refusal needs no subtraction: this pass
      -- runs with no cause (performStateBasedActions).
      told =
        filter
          (\(_, oid) -> not (ObjectRestriction.cantBeSacrificed oid gs) && applies oid)
          (Saga.sacrificing (\oid -> Projection.controllerOf oid gs) pcs (Event.unscannedEvents gs) gs)
      -- CR 704.5v / 310.7 and CR 704.5w / 310.8. What has triggered off the
      -- unscanned log is an input for CR 704.5t's reason, CR 704.5v exempting
      -- a SIEGE that is the source of ANY such ability. CR 704.5w exempts
      -- nothing. See Battle.awaitingAbility.
      routed = filter applies (Battle.defeated pcs (Event.triggeredSources gs) gs)
      -- CR 704.5x / 704.5y / 310.11. A battle whose protector is a player this
      -- pass is about to remove is judged against the board the pass began in
      -- (CR 704.3).
      undefendedOne oid = do
        pc <- Map.lookup oid pcs
        Monad.guard (Battle.isBattle pc && applies oid)
        controller <- Projection.controllerOf oid gs
        Monad.guard (Battle.needsProtector (Game.teams gs) pc controller (Game.stillPlaying gs) (Battle.isBeingAttacked oid gs) (Object.protector =<< Game.lookupObject oid gs))
        pure (oid, pc, controller)
      undefended = Maybe.mapMaybe undefendedOne onBattlefield
  -- The state-based actions that ASK: CR 704.5j's legend rule, CR 704.5x and
  -- 704.5y's protectors, CR 704.5u's sectors, CR 903.9a's offer of the
  -- command zone and Spice Rack's limit on it. All ask BEFORE anything below
  -- moves (CR 704.3), and all in
  -- ONE turn order (askInTurn, CR 101.4), proved by
  -- cr-101-4-the-active-player-makes-every-state-based-choice-before-*.
  --
  -- CR 702.158c: a space sculptor's controller assigns sectors after everybody
  -- without one, so theirs wait for a second round:
  -- docs/decisions/when-a-space-sculptors-controller-makes-its-other-state-based-choices.md.
  --
  -- A permanent this pass is ALSO about to move is still asked about: the
  -- actions are simultaneous. A protector's stamp is then erased by
  -- Object.newIncarnation when the move lands.
  let sectorless = filter (applies . snd)
      (sectorsFirst, sectorsLast) = Bifunctor.bimap sectorless sectorless (SpaceSculptor.owed pcs gs)
      askLegend (pid, candidates) = (pid, chooseLegend Nothing pid candidates)
      askCrowded (source, pid, held) = (pid, chooseLegend source pid held)
      askProtector (oid, pc, controller) = (controller, fmap (fmap (CheckAnswer.ChoseProtector oid)) . Battle.designateProtector pc controller oid)
      askSector (pid, oid) = (pid, const (Nothing <$ SpaceSculptor.assign Event.recordEvent pid oid))
      askCommander (owner, oid) = (owner, fmap (Just . CheckAnswer.AnsweredCommander oid) . Game.choose . Prompt.ReturnCommander (Decide.deciderFor owner gs) owner oid)
  answers <-
    fmap snd . Foldable.toList
      <$> ( askInTurn (fmap askLegend legendsToResolve <> fmap askProtector undefended <> fmap askSector sectorsFirst <> fmap askCommander (Commander.returnable (Event.unscannedSbaEvents gs) gs) <> fmap askCrowded crowded) Seq.empty
              >>= askInTurn (fmap askSector sectorsLast)
          )
  let -- The legends and the commanders not kept.
      legendVictims = do
        CheckAnswer.KeptLegend _ lost <- answers
        Set.toList lost
      protectors = Map.fromList $ do
        CheckAnswer.ChoseProtector oid protector <- answers
        pure (oid, protector)
      redesignated = fmap (\(oid, _, _) -> (oid, Map.lookup oid protectors)) undefended
      returningCommanders = do
        CheckAnswer.AnsweredCommander oid CommandZoneDecision.Returns <- answers
        pure oid
      sectored = not (Foldable.null sectorsFirst && Foldable.null sectorsLast)
  -- The chosen protectors are stamped BEFORE the batch below moves anything, so a
  -- battle that found one is not also read as one that did not. Not a zone change
  -- and not an event (CR 310.9a).
  State.modify' (\g -> g {GameState.objects = Foldable.foldl' (\m (oid, picked) -> Map.adjust (\o -> o {Object.protector = picked}) oid m) (GameState.objects g) redesignated})
  -- CR 310.11's second sentence: a battle no player can protect. NOT EXERCISED
  -- by any test, and no board can exercise it: neither of CR 310.9a's
  -- candidate lists empties in a running game (CR 104.2a, CR 800.4a). Kept
  -- because the alternative is a battle re-asked and unanswerable every pass.
  let undefendable = Maybe.mapMaybe (\(oid, picked) -> if Maybe.isNothing picked then Just oid else Nothing) redesignated
      -- CR 616.1: where the batches below ask what replaces a member's move,
      -- destruction or sacrifice, they ask in APNAP order
      -- (cr-616-1-two-players-destructions-are-replaced-in-turn-order).
      inTurn = Replacement.bySeat gs (\oid -> Projection.controllerOfGiven grants oid gs)
      buried = inTurn (ListUtils.nubOrd (toGraveyard <> legendVictims <> worldLosers <> supersededRoles <> unattachedAuras <> undefendable <> routed <> unassembled <> uncombined))
      -- CR 104.3 / 810.8a: a player an effect says can't lose the game stays
      -- in, life, library and poison where they are. Asked of the pre-pass
      -- board for CR 704.3's reason, so a Platinum Angel this same pass buries
      -- still protects its controller until the next check.
      leaving = filter (\pid -> losesNow gs pid && not (PlayerEffect.precludes GameOutcome.Lose pid gs)) (Game.stillPlaying gs)
  -- CR 704.5g/h: destruction through the funnel. Regenerable (CR 701.19a).
  -- ByRule, since no effect is destroying anything, so CR 122.1c's shield
  -- counter does not save the permanent.
  --
  -- A permanent this pass puts into a graveyard is excluded: those are not
  -- destructions, so none may consume a shield here.
  --
  -- Settled HERE, on the SAME pre-pass board as the put-into-graveyard batch
  -- (CR 704.3), and BEFORE a reset in place of a loss runs: a destruction a
  -- shield replaces leaves its permanent where it is, so the permanent does
  -- not contest the reset's move (Lich's Mirror's ruling;
  -- cr-616-1-lich-s-mirror-s-reset-takes-a-regenerating-blocker-unasked). What
  -- a destruction's replacement queued -- Crackling Emergence's sacrifice,
  -- umbra armor's destruction of its Aura -- runs with the losses' below.
  queued <- State.gets (Seq.length . (StoredEffects.pendingReplacementEffects . GameState.stored))
  standing <- Event.destructionsStanding gs DestructionCause.ByRule Regenerability.Regenerable (inTurn (filter (\item -> Foldable.notElem item buried) toDestroy))
  replaced <- State.gets (Seq.length . (StoredEffects.pendingReplacementEffects . GameState.stored))
  -- CR 104.3 / 614.1a: each loss is offered to the replacements that watch it
  -- BEFORE anything below moves, in REVERSE of `leaving`: CR 800.4a's fourth
  -- clause emits zone changes and CR 726.4 hands the crown along, so who goes
  -- first is observable.
  departing <- Departure.losing (Just gs) True Departure.Type.Lost (List.reverse leaving)
  insteads <- State.gets (Seq.drop queued . (StoredEffects.pendingReplacementEffects . GameState.stored))
  -- CR 704.5b's window is "since the last time state-based actions were
  -- checked", so this check spends every attempt it saw by a player it leaves
  -- in the game: one a can't-lose effect kept in does not lose to it once that
  -- effect ends. A departed player's flag stays as the record of why they left.
  -- Spent BEFORE the effects below run, so an attempt they make -- a reset's
  -- draw from too small a library -- waits for the next check.
  let staying = filter (\pid -> Foldable.notElem pid (fmap snd departing)) (Game.stillPlaying gs)
      spent = Set.intersection (GameState.drewFromEmpty gs) (Set.fromList staying)
  State.modify' $ \g ->
    g
      { GameState.stored = (GameState.stored g) {StoredEffects.pendingReplacementEffects = Seq.take queued (StoredEffects.pendingReplacementEffects (GameState.stored g))},
        GameState.drewFromEmpty = Set.difference (GameState.drewFromEmpty g) spent
      }
  -- CR 614.1a: what replaced a loss or a destruction (Crackling Emergence's
  -- sacrifice) happens INSTEAD of it, so inside this pass's one event and
  -- before its moves, where CR 603.10a looks back to the pre-pass board, with
  -- every object the pass moves contested (Scratch.contested): Lich's Mirror's
  -- ruling has its reset and the check compete for such an object, and its
  -- controller choose which move happens. Kept, the object stays for the moves
  -- below; taken, the moves below find it gone (CR 614.7's shape, as for any
  -- member another action already moved;
  -- cr-616-1-lich-s-mirror-*-a-blocker-dying-in-the-same-check).
  --
  -- What a destruction's replacement moves is the check's too, so a loss's
  -- effects run first and contest it as well, and the destruction's run after,
  -- finding a taken object gone or a kept one where it was. The
  -- cr-616-1-lich-s-mirror-*-crackling-emergence-* pair proves both.
  let moving = Set.fromList (buried <> standing <> fmap snd told <> returningCommanders)
      (spared, lost) = Seq.splitAt (replaced - queued) insteads
      contesting pending = Map.fromSet (const (Just (PendingReplacementEffect.source pending)))
      -- What replaced a destruction is part of this pass's event, on its
      -- board and by rule (CR 704.5g/h; Hyena Umbra's ruling): Event.asPartOf.
      partOf = Event.asPartOf gs DestructionCause.ByRule
  sparedMoves <- State.gets (\now -> foldMap (\pending -> wouldMove (partOf (instead pending)) now) spared)
  -- CR 603.8 / 614.1a: a loss's replacement is instructions followed in order,
  -- so a state trigger can be armed between two of them
  -- (docs/decisions/a-state-between-a-lost-games-replacement-instructions-triggers.md);
  -- a destruction's are part of this pass's event.
  Foldable.for_ (fmap (\pending -> (pending, moving <> sparedMoves, id, Bookkeeping.eventGroupDepth . GameState.bookkeeping)) lost <> fmap (\pending -> (pending, moving, partOf, const 0)) spared) $ \(pending, contested, within, brackets) -> do
    State.modify' (\g -> g {GameState.scratch = (GameState.scratch g) {Scratch.contested = contesting pending contested, Scratch.bracketsAroundReplacement = brackets g}})
    within (instead pending)
  State.modify' (\g -> g {GameState.scratch = (GameState.scratch g) {Scratch.contested = Map.empty, Scratch.bracketsAroundReplacement = 0}})
  -- Every put-into-graveyard this pass performs, as ONE deduplicated batch.
  -- None of them is a destruction, so none consults indestructible or a
  -- regeneration shield.
  --
  -- Deduplicated because the sets overlap: a legend at 0 toughness whose
  -- controller kept a DIFFERENT copy is named by CR 704.5f and 704.5j alike,
  -- and moving it twice would emit a second zone-change event and fire its
  -- dies-triggers again.
  --
  -- Moved as a BATCH on the pre-pass state (CR 704.3): each member's CR 616.1
  -- loop collects its replacement candidates from the board the pass began in,
  -- so an animated Rest in Peace this pass is itself burying still exiles the
  -- rest of the batch.
  Foldable.traverse_ (\oid -> Event.changeZoneInBatch Settle.none gs oid Zone.Graveyard) buried
  -- CR 903.9a's ACTION half. A real zone change (CR 400.7), so it goes through
  -- the same batch funnel as the buries above rather than editing the zone
  -- sets: anything watching for one must see it.
  Foldable.traverse_ (\oid -> Event.changeZoneInBatch Settle.none gs oid Zone.Command) returningCommanders
  -- CR 704.5n / 704.5p. Not a zone change, but it does record CR 701.3d's own
  -- event.
  --
  -- CR 702.103f shares the action, Event.detachIn ending the bestowed state of
  -- whatever it detaches. `gs` is the board the event looks back to, since
  -- this pass may already have buried the host.
  Foldable.traverse_ (Event.detachIn gs) (ListUtils.nubOrd (detaching <> unbestowing))
  -- CR 704.5g/h: the destructions settled above go to their graveyards, with
  -- the put-into-graveyard batch's board for CR 704.3's reason. A member Lich's
  -- Mirror's reset took is gone, and the move finds nothing (CR 614.7).
  Foldable.traverse_ (\oid -> Event.removing Removal.Destruction oid (Event.changeZoneInBatch Settle.none gs oid Zone.Graveyard)) standing
  -- CR 704.5s / 715.4: the Saga's controller SACRIFICES it (CR 701.21a),
  -- neither a put-into-graveyard nor a destruction.
  --
  -- ONE batch on the SAME pre-pass board as the two above (CR 704.3), so a
  -- replacement effect belonging to a Saga this pass is itself sacrificing is
  -- still in force for the rest of the batch (Parun.SagaSpec's "CR 704.3 /
  -- 715.4 two Sagas finishing together are sacrificed as one event").
  --
  -- The funnel's own existence check drops a Saga some other action this pass
  -- already moved.
  Event.sacrificeInBatch Settle.none gs (Replacement.bySeat gs (Just . fst) told)
  -- CR 104.2a/800.4a: the losers whose loss stood leave together (CR 704.3).
  thenExile <- Departure.leaveAll (Just gs) departing
  departed <- State.get
  let -- CR 704.5d and CR 704.5e, with CR 723.3c's exile. ONE pass, because CR
      -- 704.3 makes the whole check one event.
      --
      -- Computed from the post-bury state, so a token that just died or was
      -- redirected (Rest in Peace -> exile) is removed here; its move already
      -- emitted a zone-change event, so a dies-trigger still sees it (CR
      -- 111.7).
      isVanishing oid = case Game.lookupObject oid departed of
        Nothing -> False
        -- CR 704.5d, asked through the predicate the zone-change funnel refuses
        -- a move on (CR 111.8), so the token this pass removes and the token
        -- that can no longer move are the same token by construction.
        Just obj | Game.tokenHasLeftTheBattlefield obj -> True
        Just obj -> case Object.source obj of
          -- CR 704.5e / 707.10a. What reaches it is the copy's own resolution
          -- (CR 608.2n), CR 725.1b's exile and CR 701.6a's countering.
          Source.OfSpellCopy _ -> Object.zone obj /= Zone.Stack
          -- CR 704.5e's SECOND sentence; CR 723.3c, or the effect that created
          -- it there, adds exile for as long as its condition holds
          -- (Prepare.copyStands). The condition is read live here, so this pass
          -- is also what ENDS the copy (Parun.PreparationSpec's "CR 723.3c the
          -- copy leaves exile when the Aviator leaves the battlefield").
          Source.OfCardCopy _
            | Object.zone obj == Zone.Exile -> not (Prepare.copyStands oid departed)
            | otherwise -> Foldable.notElem (Object.zone obj) [Zone.Stack, Zone.Battlefield]
          _ -> False
      vanishing = filter isVanishing (Map.keys (GameState.objects departed))
      -- CR 603.10a / 608.2h: each files its record as it ceases, so a trigger
      -- looking back at the move that took it there still finds the arrival
      -- (kaya-spirits-justice-triggers-when-a-token-creature-is-exiled).
      vanished = Foldable.foldl' Event.forgetObject departed vanishing
      outcome = Departure.outcomeAfterLeaving leaving departed
      drained =
        vanished
          { GameState.turn =
              (GameState.turn vanished)
                { TurnRegisters.damageScannedThrough = watermark
                }
          }
      -- CR 704.5q's removal goes through CR 122.3's funnel, and records
      -- GameEvent.CountersRemoved for Protean Hydra's trigger to read. Run over
      -- `drained`, so a permanent this pass already buried records nothing.
      --
      -- ONE RECORD PER PERMANENT PER KIND, whatever N is: CR 704.3 makes the
      -- whole check one event, so Protean Hydra's trigger fires once.
      annihilate g (oid, n) = Foldable.foldl' (\h kind -> Event.removeCountersPure Nothing oid kind n h) g [CounterKind.PlusOnePlusOne, CounterKind.MinusOneMinusOne]
      annihilated = Foldable.foldl' annihilate drained annihilations
      -- CR 704.5r's removal through the same funnel, one record per permanent
      -- per kind for the reason above.
      recorded = Foldable.foldl' (\g (oid, kind, n) -> Event.removeCountersPure Nothing oid kind n g) annihilated overLimit
      -- CR 704.5aa. Applied LATE to players classified from the pre-pass board,
      -- so a permanent this same pass destroyed still starts its controller's
      -- engines (CR 704.3).
      revved = Foldable.foldl' (flip Speed.startEngines) recorded revving
      -- CR 704.5t / 309.6 and CR 704.6e.
      undungeoned = Foldable.foldl' (flip Archenemy.toBottom) (Foldable.foldl' (flip Dungeon.remove) revved finishedDungeons) spentSchemes
      -- A state-based action was performed iff any of the classifications above
      -- named something. A regenerated creature still counts as destroyed,
      -- which the CR 704.3 settle loop re-checks and -- because the regen
      -- healed the damage -- terminates.
      acted = not (Foldable.null buried) || not (Foldable.null toDestroy) || not (Foldable.null leaving) || not (Foldable.null vanishing) || not (Foldable.null annihilations) || not (Foldable.null overLimit) || not (Foldable.null unbestowing) || not (Foldable.null detaching) || not (Foldable.null revving) || not (Foldable.null told) || not (Foldable.null undefended) || not (Foldable.null returningCommanders) || not (Foldable.null finishedDungeons) || not (Foldable.null spentSchemes) || not (Foldable.null spentPhenomena) || sectored
  -- CR 104.1: a game ends the moment a result is reached, so a later pass may
  -- not replace one: Departure.settle keeps an existing result.
  State.put undungeoned
  Departure.settle outcome
  -- CR 704.6f's planar controller, as the board stands once the rest of the
  -- pass has applied: in Grand Melee each spent phenomenon's
  -- (Plane.planarControllerOf).
  Monad.unless (Foldable.null spentPhenomena) $ do
    settled <- State.get
    let walkers = ListUtils.nubOrd (Maybe.mapMaybe (\item -> Planechase.controllerOfFaceUp item settled) spentPhenomena)
    Foldable.for_ walkers (Planechase.planeswalk PlaneswalkCause.Phenomenon PlaneswalkAway.FromEveryCard Nothing)
  pure (acted, snapshot, thenExile)
