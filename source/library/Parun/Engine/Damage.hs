{-# LANGUAGE Safe #-}

module Parun.Engine.Damage where

import qualified Control.Monad as Monad
import qualified Control.Monad.Trans.State.Strict as State
import qualified Data.Containers.ListUtils as ListUtils
import qualified Data.Either as Either
import qualified Data.Foldable as Foldable
import qualified Data.List as List
import qualified Data.List.NonEmpty as NonEmpty
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Data.Traversable as Traversable
import qualified Numeric.Natural as Natural.Type
import qualified Parun.Engine.Battle as Battle
import qualified Parun.Engine.Combat as Combat
import qualified Parun.Engine.Commander as Commander
import qualified Parun.Engine.Decide as Decide
import qualified Parun.Engine.Defender as Defender
import qualified Parun.Engine.Event.Core as Event
import qualified Parun.Engine.Event.Counters as Event
import qualified Parun.Engine.Event.Damage as Event
import qualified Parun.Engine.Event.Deal as Event
import qualified Parun.Engine.Event.Life as Event
import qualified Parun.Engine.Event.Propose as Event
import qualified Parun.Engine.Event.Record as Event
import qualified Parun.Engine.Event.Status as Event
import qualified Parun.Engine.Game as Game
import qualified Parun.Engine.Projection as Projection
import qualified Parun.Engine.Projection.View as Projection
import qualified Parun.Engine.Quantity as Quantity
import qualified Parun.Engine.Replacement as Replacement
import qualified Parun.Engine.RulePermission as RulePermission
import qualified Parun.Engine.Turn as Turn
import qualified Parun.Extra.Integer as Integer
import qualified Parun.Extra.Natural as Natural
import qualified Parun.Types.AttackTarget as AttackTarget
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.Combat as Combat.Type
import qualified Parun.Types.CombatDamageObligation as CombatDamageObligation
import qualified Parun.Types.CombatDamageOption as CombatDamageOption
import qualified Parun.Types.ControllerGrant as ControllerGrant
import qualified Parun.Types.CounterCause as CounterCause
import qualified Parun.Types.CounterChange as CounterChange
import qualified Parun.Types.CounterKind as CounterKind
import qualified Parun.Types.DamageEvent as DamageEvent
import qualified Parun.Types.DamageKind as DamageKind
import qualified Parun.Types.DamagePrevented as DamagePrevented
import qualified Parun.Types.ExcessDestination as ExcessDestination
import qualified Parun.Types.Game as Game.Type
import qualified Parun.Types.GameEvent as GameEvent
import qualified Parun.Types.GameSettings as GameSettings
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.LifeLossCause as LifeLossCause
import qualified Parun.Types.Links as Links
import qualified Parun.Types.MatchScope as MatchScope
import qualified Parun.Types.Measure as Measure
import qualified Parun.Types.Object as Object
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.OptionalDecision as OptionalDecision
import qualified Parun.Types.Player as Player
import qualified Parun.Types.PlayerCounterKind as PlayerCounterKind
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.Prevention as Prevention
import qualified Parun.Types.Prompt as Prompt
import qualified Parun.Types.Recipient as Recipient
import qualified Parun.Types.RuleWaiver as RuleWaiver
import qualified Parun.Types.Settle as Settle
import qualified Parun.Types.StoredEffects as StoredEffects
import qualified Parun.Types.Teams as Teams
import qualified Parun.Types.TurnRegisters as TurnRegisters
import qualified Parun.Types.TurnUpEvent as TurnUpEvent

-- CR 514.2: during the cleanup step, all damage marked on permanents is
-- removed.
--
-- Every object, not just battlefield ones: CR 514.2 covers phased-out
-- permanents too. The one exception is a RuleWaiver.CleanupDamage permission in
-- force (Ancient Adamantoise), asked of the battlefield, so a phased-out
-- permanent neither keeps its damage nor gives one (CR 702.26b). Scenario
-- ancient-adamantoise-keeps-its-damage-through-cleanup proves it.
removeAllDamage :: GameState.GameState -> GameState.GameState
removeAllDamage gs =
  let kept = Set.map fst (Set.filter ((== RuleWaiver.CleanupDamage) . snd) (Map.keysSet (RulePermission.waivers (Set.toList (GameState.battlefield gs)) gs)))
      clear oid obj = if Set.member oid kept then obj else Object.removeDamage obj
   in gs {GameState.objects = Map.mapWithKey clear (GameState.objects gs)}

-- CR 506.4: the liveness test every combat-damage read shares, because the
-- combat record outlives the objects it names. Not mere existence:
-- Event.destroy leaves the object in the graveyard.
--
-- Battlefield MEMBERSHIP and not Object.zone, which differ for CR 702.26b's
-- phased-out permanents: they are treated as not existing while their zone
-- still reads Zone.Battlefield (CR 702.26d).
onBattlefield :: ObjectId.ObjectId -> GameState.GameState -> Bool
onBattlefield oid gs = Set.member oid (GameState.battlefield gs)

-- CR 510.1e, one of the rule's two halves: an answer is well formed iff it totals
-- the creature's power and names only recipients it was offered. Both questions
-- are about THIS creature's answer alone, which is what separates them from the
-- trample gates below -- rule 510.1e's own parenthesis, "not solely the damage
-- assignment of any individual attacking or blocking creature", is about those.
wellFormedAssignment :: Map.Map Recipient.Recipient Natural.Type.Natural -> Natural.Type.Natural -> Map.Map Recipient.Recipient Natural.Type.Natural -> Bool
wellFormedAssignment thresholds power answer =
  Foldable.sum (Map.elems answer) == power
    && Foldable.all (\r -> Map.member r thresholds) (Map.keys answer)

-- Which of CR 702.19b's gates a recipient sits behind: the blocking creatures,
-- then what the creature is attacking, then -- only under CR 702.19c -- that
-- planeswalker's controller.
--
-- Recipient.ToObject is ungated: combat never builds one (CR 510.1b-d).
tier :: Recipient.Recipient -> Int
tier r = case r of
  Recipient.ToCreature _ -> 0
  Recipient.ToObject _ -> 0
  Recipient.ToPlaneswalker _ -> 1
  Recipient.ToBattle _ -> 1
  Recipient.ToPlayer _ -> 2
  -- Unreachable, and the same for every arm this module writes for it: CR
  -- 406.4's pile is a candidate at CR 601.2c that Parun.Engine.Target.drawFromPiles
  -- replaces before a target is recorded, so no damage ever names one.
  Recipient.ToPile _ -> 0

-- CR 510.1e's other half: the gates the trample rules stack, as ORDERED TIERS:
--
-- - CR 702.19b: nothing may go past the blocking creatures until EVERY one of
--   them is at its lethal threshold. Not a per-blocker floor: a blocker may be
--   under-assigned as long as nothing spills past it.
-- - CR 702.19c: the attacked planeswalker's CONTROLLER sits behind a second
--   gate, that planeswalker's own threshold (its loyalty).
--
-- Vacuous for every attacker but a trampler: attackerAssignment gives the
-- attacked permanent threshold 0 without trample over planeswalkers, and never
-- offers the defending player beside a planeswalker (CR 702.19f).
--
-- WHETHER a gate is cleared is asked of `assigned`, what every attacking
-- creature is assigning in this combat damage step, as CR 702.19b and CR
-- 702.19c say. The THRESHOLD stays this creature's own reading, since the
-- damage already marked is knowable when the division is offered and the rest
-- of the step's is not.
--
-- `lethal` is CR 702.2c's: a creature that some nonzero deathtouch assignment
-- named is AT its bar whatever the number, for every creature assigning this
-- step.
--
-- `assigned` and `lethal` are keyed by `thresholds`' own recipients
-- (assignedTo, deathtouchedRecipients), so a permanent that is both a blocker
-- and the attacked planeswalker has two bars and one total (CR 702.19c). The
-- scenario
-- cr-702-19c-a-planeswalker-blocking-its-own-attacker-is-owed-lethal-damage-and-loyalty-once
-- proves it.
tiersCleared :: Map.Map Recipient.Recipient Natural.Type.Natural -> Map.Map Recipient.Recipient Natural.Type.Natural -> Set.Set Recipient.Recipient -> Map.Map Recipient.Recipient Natural.Type.Natural -> Bool
tiersCleared thresholds assigned lethal answer =
  let -- Every recipient in a STRICTLY EARLIER tier is at its threshold. Vacuously
      -- true at tier 0, which is CR 702.19b's "need not assign lethal damage to
      -- all those blocking creatures".
      earlierTiersMet t =
        Foldable.all
          (\(r, threshold) -> Set.member r lethal || Map.findWithDefault 0 r assigned >= threshold)
          (filter (\(r, _) -> tier r < t) (Map.toList thresholds))
   in Foldable.all (\(r, n) -> n == 0 || earlierTiersMet (tier r)) (Map.toList answer)

-- CR 702.2c: which blockers among `thresholds` these events have given lethal
-- damage by being made at all.
--
-- A CREATURE only: a planeswalker's bar is a count of loyalty counters (CR
-- 306.5c) that deathtouch says nothing about. The events are read by object,
-- since a creature attacked as a planeswalker is a creature assigned damage:
-- the scenario
-- cr-702-2c-deathtouch-damage-to-an-attacked-planeswalker-is-lethal-to-it-as-a-blocker
-- proves it.
--
-- Read off the announced events, so it uses the same
-- DamageEvent.dealtByDeathtouch rider the CR 704.5h SBA will.
deathtouchedRecipients :: [DamageEvent.DamageEvent] -> Map.Map Recipient.Recipient a -> Set.Set Recipient.Recipient
deathtouchedRecipients events thresholds = Set.fromList $ do
  event <- events
  Monad.guard (DamageEvent.dealtByDeathtouch event)
  -- Every combat event is built with amount > 0 (CR 510.1a), so this is a
  -- fence on "nonzero" rather than a reachable filter.
  Monad.guard (DamageEvent.amount event > 0)
  recipient <- filter (Recipient.sameReferent (DamageEvent.target event)) (Map.keys thresholds)
  case recipient of
    Recipient.ToCreature _ -> [recipient]
    Recipient.ToObject _ -> []
    Recipient.ToPlaneswalker _ -> []
    Recipient.ToBattle _ -> []
    Recipient.ToPlayer _ -> []
    Recipient.ToPile _ -> []

-- CR 702.19b-c / 702.2c: how much of each threshold these announced events
-- already pay -- their damage to the recipient, capped at its threshold, or
-- the whole of it where a deathtouch event names it. tiersCleared over the
-- events plus an answer is tiersCleared over the answer plus this, so a
-- division leaning on damage announced earlier in the step can be offered.
-- A recipient paid nothing is absent.
paidBy :: [DamageEvent.DamageEvent] -> Map.Map Recipient.Recipient Natural.Type.Natural -> Map.Map Recipient.Recipient Natural.Type.Natural
paidBy events thresholds =
  let totals = assignedTo events thresholds
      lethal = deathtouchedRecipients events thresholds
      paid r threshold
        | Set.member r lethal = threshold
        | otherwise = min threshold (Map.findWithDefault 0 r totals)
   in Map.filter (> 0) (Map.mapWithKey paid thresholds)

-- CR 702.19b-c: the damage these events assign to each recipient `thresholds`
-- names, by object, so a blocker's bar counts what it is assigned as an attacked
-- planeswalker. The scenario
-- cr-702-19b-damage-to-an-attacked-planeswalker-counts-toward-its-lethal-damage-as-a-blocker
-- proves it.
assignedTo :: [DamageEvent.DamageEvent] -> Map.Map Recipient.Recipient a -> Map.Map Recipient.Recipient Natural.Type.Natural
assignedTo events thresholds =
  let totals = Map.mapKeysWith (+) Recipient.referent (totalsOf events)
   in Map.mapWithKey (\r _ -> Map.findWithDefault 0 (Recipient.referent r) totals) thresholds

-- Each recipient's total damage across these events, as they tag it.
totalsOf :: [DamageEvent.DamageEvent] -> Map.Map Recipient.Recipient Natural.Type.Natural
totalsOf events = Map.fromListWith (+) (fmap (\ev -> (DamageEvent.target ev, DamageEvent.amount ev)) events)

-- CR 702.19b / 702.2c / 120.4a: what is lethal to this creature from this
-- source: lethalRemaining, but only 1 from a source with deathtouch (0 if the
-- creature is already at lethal, marked damage counting).
--
-- For a trampler, THIS attacker's own reading of the bar, at which the division
-- is OFFERED. Another creature's deathtouch damage clears the same bar for
-- everyone (tiersCleared's `lethal`), but only once the whole step has been
-- announced; what is announced before the offer rides beside it as paid
-- (paidBy).
lethalFrom :: GameState.GameState -> ObjectId.ObjectId -> ObjectId.ObjectId -> Natural.Type.Natural
lethalFrom gs source creature =
  let lethal = lethalRemaining gs creature
   in if lethal > 0 && Projection.hasKeyword Keyword.Deathtouch source gs
        then 1
        else lethal

-- CR 120.6: how much more damage this creature can take before "the total damage
-- marked on [it] is greater than or equal to its toughness" -- toughness minus
-- what is already marked, floored at 0. Read through the projection the way the
-- CR 704.5g SBA reads it: Projection.lethalDamageMeasure (power under Zilortha,
-- Strength Incarnate), and at least 1 while nothing is marked, CR 704.5g's "it
-- has damage marked on it" (Zilortha's rulings: a 0-power creature).
lethalRemaining :: GameState.GameState -> ObjectId.ObjectId -> Natural.Type.Natural
lethalRemaining gs oid =
  let marked = maybe 0 Object.damage (Game.lookupObject oid gs)
   in case Projection.lethalDamageMeasure (Projection.project oid gs) of
        Nothing -> 0
        Just t -> max (if marked > 0 then 0 else 1) (Integer.toNaturalSaturating (t - toInteger marked))

-- CR 510.1b: what an attacking creature assigns its combat damage TO, or
-- Nothing when it is not currently attacking anything and so assigns none.
--
-- The arms answer to different rules. A player who left is still being
-- attacked, and the damage is what goes missing (CR 800.4e). A planeswalker is
-- REMOVED FROM COMBAT (CR 506.4), so the creature keeps attacking nothing at
-- all (CR 506.4c, Combat.stillAttacked).
--
-- CR 702.19e is the exception to that second arm: a creature with trample over
-- planeswalkers assigns to the defending player instead. A recipient and not a
-- rewritten attack target, since the creature is not attacking that player, so
-- Combat.attackers still names the planeswalker.
--
-- The defending player is Defender.playerOf's answer for the very target the
-- attacker is recorded against, never the head of Defender.defendingPlayers (CR
-- 802.2a, 508.5). Its view lookup is the one attackerAssignment's `defending`
-- passes, so the CR 702.19c threshold map and this recipient cannot name
-- different seats.
-- data/scenarios/planeswalker-combat/cr-802-2a-the-removed-planeswalker-*
-- proves it at three seats.
--
-- Read at ASSIGNMENT and never as a filter over the finished batch, which would
-- let the attacker's controller assign trample excess to something that cannot
-- take it and then lose that damage.
combatRecipient :: GameState.GameState -> ObjectId.ObjectId -> AttackTarget.AttackTarget -> Maybe Recipient.Recipient
combatRecipient gs attacker target =
  let -- CR 800.4e: a player who has left the game is nobody to assign to.
      stillPlaying pid =
        if Foldable.elem pid (Game.stillPlaying gs)
          then Just (Recipient.ToPlayer pid)
          else Nothing
      -- CR 506.4c: this attacker's target has not ALREADY been removed from
      -- combat. Asked alongside the live derivation and not instead of it,
      -- because rule 506.4 names events -- see Parun.Types.Combat's
      -- attackingNothing.
      notNotedAsAttackingNothing =
        Set.notMember attacker (Combat.Type.attackingNothing (TurnRegisters.combat (GameState.turn gs)))
   in case target of
        AttackTarget.OfPlayer defender -> stillPlaying defender
        AttackTarget.OfPlaneswalker oid
          | notNotedAsAttackingNothing,
            Combat.stillAttacked oid gs ->
              Just (Recipient.ToPlaneswalker oid)
          -- CR 506.4e: one that stopped being a planeswalker but is still a
          -- battle is still being attacked, as a battle.
          | notNotedAsAttackingNothing,
            Combat.targetStillAttacked target gs ->
              Just (Recipient.ToBattle oid)
          | Projection.hasKeyword Keyword.TrampleOverPlaneswalkers attacker gs ->
              stillPlaying =<< Defender.defenderOfAttack Projection.viewWithLastKnownAnywhere attacker target gs
          | otherwise -> Nothing
        -- CR 310.5 / 506.4: a battle that has left the battlefield stops being
        -- attacked, so CR 510.1b gives the creature nothing to assign to. CR
        -- 702.19e names a planeswalker only.
        --
        -- CR 506.4e: one that stopped being a battle but is still a
        -- planeswalker is still being attacked, as a planeswalker (Combat's
        -- targetStillAttacked).
        AttackTarget.OfBattle oid
          | notNotedAsAttackingNothing,
            Combat.stillAttackedBattle oid gs ->
              Just (Recipient.ToBattle oid)
          | notNotedAsAttackingNothing,
            Combat.targetStillAttacked target gs ->
              Just (Recipient.ToPlaneswalker oid)
          | otherwise -> Nothing

-- What one attacking creature ANNOUNCES it assigns, as damage events, paired
-- with the thresholds its CR 702.19b/702.19c gates are stated over. A creature
-- that would assign 0 or less assigns none (CR 510.1a).
--
-- Not the finished assignment: the gates are a question about the whole step
-- (tiersCleared), which gatherCombatDamage asks once every attacker has
-- announced. The thresholds are empty wherever the assignment was FORCED and no
-- gate can bite.
--
-- `amount` is what it assigns, its power unless an effect says otherwise
-- (Projection.combatDamageAmountOf).
--
-- `contested` is whether another creature assigning damage this step can reach
-- one of the recipients a threshold is stated over (contestedAssignment). The
-- two forced arms below are sound only without one: a division this creature
-- could not clear alone may be one the step clears between them, so then the
-- question is asked.
attackerAssignment :: GameState.GameState -> Maybe Integer -> [DamageEvent.DamageEvent] -> Bool -> (ObjectId.ObjectId, AttackTarget.AttackTarget) -> Game.Type.Game Assignment
attackerAssignment gs amount announced contested (attacker, target) = case amount of
  Nothing -> pure (Nothing, Right [], Map.empty)
  Just p ->
    if p <= 0
      then pure (Nothing, Right [], Map.empty)
      else do
        let power :: Natural.Type.Natural
            power = Integer.toNaturalSaturating p
            -- CR 702.19c makes trample over planeswalkers a VARIANT of trample --
            -- it assigns "as described in rule 702.19b, with one exception" -- and
            -- CR 702.19d names the two side by side, so the variant tramples
            -- whether or not the creature also has plain trample. Not separately
            -- observable in the pool: Thrasta, its only printing, has both.
            overPlaneswalkers = Projection.hasKeyword Keyword.TrampleOverPlaneswalkers attacker gs
            trample = overPlaneswalkers || Projection.hasKeyword Keyword.Trample attacker gs
            -- CR 510.1b: what this creature is attacking, if it is still
            -- attacking anything. Reachable both ways in the pool -- a defending
            -- player conceding mid-combat (CR 800.4e), and an attacked
            -- planeswalker burned off the battlefield (CR 506.4).
            attacked = combatRecipient gs attacker target
            -- CR 508.5 / CR 310.9d, shared with the landwalk reading in
            -- Defender.defenderOfAttack so the two cannot drift. Read once, for CR
            -- 702.19c's third recipient below and for CR 702.22j's chooser.
            defending = Defender.defenderOfAttack Projection.viewWithLastKnownAnywhere attacker target gs
            -- Who assigns this creature's combat damage in place of its
            -- controller `pid`: the player it is attacking, while that player
            -- controls ControllerGrant.AssignsAttackersCombatDamage (Defensive
            -- Formation), trample's division and every alternative assignment
            -- included (the card's ruling). Keyed on the attack's target, not
            -- `attacked`: an attacker of a planeswalker or a battle is not
            -- attacking its controller, even once CR 702.19e sends its damage
            -- there.
            assignerFor pid = case target of
              AttackTarget.OfPlayer you
                | Quantity.grantedToController (Projection.fullView gs) gs ControllerGrant.AssignsAttackersCombatDamage you -> you
              _ -> pid
            -- CR 702.19b: the trample-through recipient is whatever the
            -- creature is attacking, at threshold 0.
            --
            -- CR 702.19c raises that threshold to the attacked planeswalker's
            -- LOYALTY (CR 306.5c) and puts its controller behind it at
            -- threshold 0. CR 702.19f keeps every other attacker from getting
            -- the player entry. The threshold ignores what other creatures are
            -- assigning, which tiersCleared counts when it CHECKS the bar.
            defenderEntries :: [(Recipient.Recipient, Natural.Type.Natural)]
            defenderEntries = case attacked of
              Just recipient@(Recipient.ToPlaneswalker oid)
                | overPlaneswalkers ->
                    (recipient, Projection.loyaltyOn oid gs)
                      : fmap (\pid -> (Recipient.ToPlayer pid, 0)) (Maybe.maybeToList defending)
              _ -> fmap (\recipient -> (recipient, 0)) (Maybe.maybeToList attacked)
        -- Whether it is BLOCKED and WHO is blocking it are two questions.
        -- Blocked-ness is a status that survives every blocker leaving (CR
        -- 509.1h, Combat.isBlocked, the attacker's key in the map); CR 510.1c
        -- gives damage only to the creatures CURRENTLY blocking. Reading an
        -- empty `recorded` as unblocked would let the attacker hit the
        -- defending player.
        let recorded = Combat.blockersOf attacker gs
            allToAttacked :: [DamageEvent.DamageEvent]
            allToAttacked =
              fmap (\recipient -> Event.damageEvent gs DamageKind.Combat Nothing attacker recipient power) (Maybe.maybeToList attacked)
            -- With no blocker left to gate, everything the creature assigns
            -- goes to what it is attacking -- except under CR 702.19c, where
            -- the attacked planeswalker's controller stands behind it and the
            -- split is a real choice.
            --
            -- Forced, and so not asked, with one recipient, and with a
            -- planeswalker whose loyalty is at least the creature's power while
            -- nothing else this step can pay part of that loyalty.
            toDefender :: Game.Type.Game Assignment
            toDefender = case defenderEntries of
              _ : _ : _
                | contested || power > Foldable.sum (fmap snd defenderEntries) ->
                    case Projection.controllerOf attacker gs of
                      Nothing -> pure (Nothing, Right [], Map.empty)
                      -- No blocker, so CR 702.22j's inversion cannot apply and CR
                      -- 702.19c's "as the attacking creature's controller chooses"
                      -- stands unqualified; assignerFor cannot apply to an
                      -- attacker of a planeswalker.
                      Just pid -> divide pid defenderEntries
              _ -> pure (Nothing, Right allToAttacked, Map.empty)
            divide = divideAssignment gs announced attacker power
            live = filter (\oid -> onBattlefield oid gs) (Set.toList recorded)
            -- CR 702.22j: a banding creature among these blockers, or two that
            -- band with each other.
            banded blockers = Foldable.any (\b -> Projection.hasKeyword Keyword.Banding b gs) blockers || not (Foldable.null (Combat.bandingWithOther blockers gs))
            -- The assigner's "you may", asked just before the creature
            -- assigns (Siege Behemoth's ruling). An assignment it was asked
            -- for is that player's, so CR 510.1e's return asks it again. A
            -- forced option (Outmaneuver) leaves nothing to ask, banding or not.
            offer option pid exercised declined = case Projection.combatDamageObligation option attacker gs of
              Just CombatDamageObligation.Mandatory -> exercised
              _ -> do
                answer <- Game.choose (Prompt.ChooseCombatDamageOption (Decide.deciderFor pid gs) pid attacker option)
                (who, division, thresholds) <- case answer of
                  OptionalDecision.Exercises -> exercised
                  OptionalDecision.Declines -> declined
                pure (Just (Maybe.fromMaybe pid who), division, thresholds)
            -- Cunning Giant: all of it to one creature its defending player
            -- controls, whether or not it is attacking anything: its text
            -- overrides CR 510.1b and 506.4c (CR 101.1), and two players have
            -- one defending player (CR 506.2). With several, see
            -- docs/decisions/which-defending-player-cunning-giant-attacking-nothing-reads.md.
            defendingCreatures = foldMap (\pid -> filter (\y -> Projection.isCreatureOf y gs) (Projection.controls pid gs)) defending
            unblocked = case Projection.controllerOf attacker gs of
              Just pid
                | Projection.hasCombatDamageOption CombatDamageOption.ToDefendingCreature attacker gs,
                  not (Foldable.null defendingCreatures) ->
                    offer CombatDamageOption.ToDefendingCreature (assignerFor pid) (toCreature (assignerFor pid)) toDefender
              _ -> toDefender
            toCreature pid = do
              chosen <- Game.chooseAmong (\decider who pool -> Prompt.ChoosePermanent decider who attacker pool Seq.empty Nothing) pid defendingCreatures
              case chosen of
                Just creature -> pure (Nothing, Right [Event.damageEvent gs DamageKind.Combat Nothing attacker (Recipient.ToCreature creature) power], Map.empty)
                Nothing -> toDefender
            -- Lone Wolf: all of it to what it is attacking, or nothing when it
            -- attacks nothing (CR 510.1b), never split with its blockers (the
            -- card's ruling). Asked only where that differs from CR 510.1c and
            -- CR 702.19d's own answer. With a banding blocker, CR 702.22j's
            -- defending player decides (the card's ruling).
            asThoughUnblocked blocked = case Projection.controllerOf attacker gs of
              Just pid
                | Projection.hasCombatDamageOption CombatDamageOption.AsThoughUnblocked attacker gs,
                  not (Foldable.null live) || (not trample && Maybe.isJust attacked) ->
                    offer CombatDamageOption.AsThoughUnblocked (if banded live then Maybe.fromMaybe pid defending else assignerFor pid) toDefender blocked
              _ -> blocked
            -- Butcher Orgg: divided among its defending player and any number
            -- of creatures that player controls, blocked or not, but only where
            -- the creature assigns at all (wouldAssign, the card's ruling), nor
            -- for one attacking nothing
            -- (docs/decisions/whether-butcher-orgg-attacking-nothing-may-divide-its-damage.md).
            -- Not asked where the division's lone recipient, the defending
            -- player, is what it would assign everything to anyway. With a
            -- banding blocker, CR 702.22j's defending player decides, as for
            -- Lone Wolf.
            dividedAmongDefender normal = case (Projection.controllerOf attacker gs, defending) of
              (Just pid, Just them)
                | Projection.hasCombatDamageOption CombatDamageOption.DividedAmongDefender attacker gs,
                  wouldAssign gs amount (Left (attacker, target)),
                  not (Foldable.null defendingCreatures && Foldable.null live && attacked == Just (Recipient.ToPlayer them)) ->
                    let chooser = if banded live then them else assignerFor pid
                        entries :: [(Recipient.Recipient, Natural.Type.Natural)]
                        entries = (Recipient.ToPlayer them, 0) : fmap (\c -> (Recipient.ToCreature c, 0)) defendingCreatures
                     in offer CombatDamageOption.DividedAmongDefender chooser (divide chooser entries) normal
              _ -> normal
        if not (Combat.isBlocked attacker gs)
          then -- CR 510.1b, or its option: never blocked.
            dividedAmongDefender unblocked
          else dividedAmongDefender . asThoughUnblocked $ case live of
            -- Blocked, but nothing is blocking it now. CR 702.19d: a trampler
            -- assigns everything to the defending player. CR 510.1c: anything
            -- else assigns no combat damage at all -- not damage addressed to an
            -- object that is not there, which would still be recorded in the CR
            -- 608.2i history even though marking it is a no-op.
            [] -> if trample then toDefender else pure (Nothing, Right [], Map.empty)
            -- CR 510.1c / 702.19b: a single blocker with no trample -- or trample
            -- but no power past its threshold, and nothing else this step able to
            -- pay part of that threshold -- is forced: all onto the blocker. So is
            -- a trampler attacking nothing any more (CR 506.4c, 702.19f), whose
            -- excess has nowhere else to go. Any other single trample blocker WITH
            -- excess falls to the prompt arm.
            [blocker]
              | not trample || Foldable.null defenderEntries || (not contested && power <= lethalFrom gs attacker blocker) ->
                  pure (Nothing, Right [Event.damageEvent gs DamageKind.Combat Nothing attacker (Recipient.ToCreature blocker) power], Map.empty)
            blockers -> case Projection.controllerOf attacker gs of
              Nothing -> pure (Nothing, Right [], Map.empty)
              -- CR 702.19b: the attacker's controller chooses how to assign the
              -- excess -- unless CR 702.22j or assignerFor moves the choice.
              Just pid -> do
                -- CR 702.22j: with a banding creature among the blockers, or a
                -- [quality] creature with "bands with other [quality]" and
                -- another [quality] creature, the DEFENDING player divides the
                -- attacking creature's damage. Trample's thresholds and CR
                -- 510.1e's check are untouched, and the division may pass the
                -- blockers; see
                -- docs/decisions/who-sends-a-tramplers-excess-past-a-banding-blocker.md.
                -- CR 702.22k's mirror is blockerChooser, below.
                --
                -- The fallback to the attacker's controller is for a battle
                -- still on the battlefield designating nobody: its protector
                -- left mid-combat, and CR 704.5x withholds the repair while it
                -- is being attacked. An attacker whose planeswalker or battle
                -- has left still reads its defending player off the combat
                -- record (CR 508.5, 506.4c).
                let chooser = if banded blockers then Maybe.fromMaybe pid defending else assignerFor pid
                    thresholdOf b = if trample then lethalFrom gs attacker b else 0
                    blockerEntries = fmap (\b -> (Recipient.ToCreature b, thresholdOf b)) blockers
                divide chooser (blockerEntries <> (if trample then defenderEntries else []))

-- CR 702.22k: with a banding creature among the creatures it is blocking, or a
-- [quality] creature with "bands with other [quality]" and another [quality]
-- creature, the ACTIVE player rather than the blocking creature's controller
-- divides its damage. An exception to CR 510.1d alone, so it moves WHO is asked
-- and nothing else.
--
-- CR 805.9: under the shared team turns option "the active player" is one
-- active player, chosen by the banding creature's controller among those still
-- playing and within the chooser's range (CR 801.5a). Banding creatures with
-- different controllers leave that choice to the team's primary player (CR
-- 805.2), cut to the union of the controllers' ranges
-- (docs/decisions/whose-range-of-influence-cuts-a-teams-choice.md; the range
-- scenario "CR 801.5a / 805.9 banding creatures of two controllers offer an
-- active player in either range" proves it). The team scenario "CR 805.9 the
-- banding creature's controller names the active player who divides" and its "a
-- departed teammate is not offered" sibling prove the rest.
blockerChooser :: GameState.GameState -> [ObjectId.ObjectId] -> PlayerId.PlayerId -> Game.Type.Game PlayerId.PlayerId
blockerChooser gs attackers controller =
  let banding = filter (\attacker -> Projection.hasKeyword Keyword.Banding attacker gs) attackers <> Combat.bandingWithOther attackers gs
   in case (banding, ListUtils.nubOrd (Maybe.mapMaybe (\x -> Projection.controllerOf x gs) banding)) of
        ([], _) -> pure controller
        (source : _, controllers) ->
          let chooser = case controllers of
                [one] -> one
                _ -> Game.primaryOf gs (TurnRegisters.activePlayer (GameState.turn gs))
              live = filter (\pid -> Foldable.elem pid (Game.stillPlaying gs) && Foldable.any (\c -> Game.inRangeOf c pid gs) controllers) (Turn.activePlayers gs)
           in fmap (Maybe.fromMaybe (TurnRegisters.activePlayer (GameState.turn gs))) (Game.chooseAmong (\decider asked -> Prompt.ChoosePlayer decider asked source) chooser live)

-- CR 510.1d: a blocking creature assigns combat damage to the creatures it's
-- blocking, and none at all if it isn't currently blocking any.
--
-- That second sentence is the liveness filter on the ATTACKER. It belongs HERE
-- and not in Departure.objectsLeaveWith: Combat.blockers is keyed by the
-- attacker, and its key IS the record of blocked-ness that CR 509.1h protects.
-- Without the filter a blocker emits a DamageEvent addressed to an object off
-- the battlefield, which enters the CR 608.2i history and runs its own CR 616.1
-- loop, where it could spend a one-shot shield on damage never assigned.
--
-- Keyed by the BLOCKER: one blocking two attackers divides its damage among
-- them. With one attacker blocked the rule forces the whole assignment and asks
-- nothing.
blockerAssignment :: GameState.GameState -> Maybe Integer -> (ObjectId.ObjectId, Set.Set ObjectId.ObjectId) -> Game.Type.Game Assignment
blockerAssignment gs amount (blocker, attackers) = case amount of
  Nothing -> pure (Nothing, Right [], Map.empty)
  Just p
    | p <= 0 -> pure (Nothing, Right [], Map.empty)
    | otherwise ->
        let power = Integer.toNaturalSaturating p
         in case filter (\attacker -> onBattlefield attacker gs) (Set.toList attackers) of
              [] -> pure (Nothing, Right [], Map.empty)
              [attacker] -> pure (Nothing, Right [Event.damageEvent gs DamageKind.Combat Nothing blocker (Recipient.ToCreature attacker) power], Map.empty)
              blocked -> case Projection.controllerOf blocker gs of
                Nothing -> pure (Nothing, Right [], Map.empty)
                -- Every threshold is 0: CR 510.1d's division is unconstrained,
                -- as CR 510.1c's is without trample, where CR 702.19b's has to
                -- clear lethal damage first. Trample is an attacker's keyword and
                -- reaches nothing here.
                -- tiersCleared over an all-zero map is vacuous, so a blocking
                -- creature's division has no gate for the step's other
                -- assignments to clear, and gatherCombatDamage leaves it out.
                Just pid -> do
                  chooser <- blockerChooser gs blocked pid
                  divideAssignment gs [] blocker power chooser $
                    fmap (\attacker -> (Recipient.ToCreature attacker, 0)) blocked

-- CR 510.1c-d / 702.19b: ask `chooser` to divide `source`'s `power` over
-- `entries`. An answer that does not total power, or that names a recipient it
-- was not offered, comes back as itself (Left), for gatherCombatDamage's CR
-- 510.1e check to ask again.
--
-- Only wellFormedAssignment here: the trample gates cannot be asked of one
-- creature's answer, so this hands back the thresholds they are stated over and
-- gatherCombatDamage asks them of the whole step.
--
-- `announced` is what the step's other attacking creatures have announced so
-- far, offered as the part of each threshold it pays (paidBy). A blocking
-- creature's thresholds are all 0, so it passes none.
divideAssignment :: GameState.GameState -> [DamageEvent.DamageEvent] -> ObjectId.ObjectId -> Natural.Type.Natural -> PlayerId.PlayerId -> [(Recipient.Recipient, Natural.Type.Natural)] -> Game.Type.Game Assignment
divideAssignment gs announced source power chooser entries = do
  let thresholds = Map.fromList entries
      -- A pre-fill hint only: a creature's own lethal damage from this source
      -- whether or not trample constrains it, else its threshold (a
      -- planeswalker's or battle's tier bar; a player's 0).
      hint = Map.mapWithKey (\recipient threshold -> case recipient of Recipient.ToCreature c -> lethalFrom gs source c; _ -> threshold) thresholds
  chosen <- Game.choose (Prompt.AssignCombatDamage (Decide.deciderFor chooser gs) chooser source thresholds (paidBy announced thresholds) hint power)
  let toEvent (recipient, n) = Event.damageEvent gs DamageKind.Combat Nothing source recipient n
  pure
    ( Just chooser,
      if wellFormedAssignment thresholds power chosen
        then Right (fmap toEvent (filter (\(_, n) -> n > 0) (Map.toList chosen)))
        else Left chosen,
      thresholds
    )

-- One creature's combat damage assignment: the events it announces, or the
-- answer that was not a division of its power (CR 510.1c-d).
type Division = Either (Map.Map Recipient.Recipient Natural.Type.Natural) [DamageEvent.DamageEvent]

-- One creature's combat damage assignment: who divided it, Nothing where the
-- rules forced it, the division, and the thresholds its gates are stated over.
type Assignment = (Maybe PlayerId.PlayerId, Division, Map.Map Recipient.Recipient Natural.Type.Natural)

-- A creature assigning combat damage: an attacker and what it attacks, or a
-- blocker and the attackers it blocks.
type Assigning = Either (ObjectId.ObjectId, AttackTarget.AttackTarget) (ObjectId.ObjectId, Set.Set ObjectId.ObjectId)

-- What a division deals: nothing, for one that was not one.
divisionEvents :: Division -> [DamageEvent.DamageEvent]
divisionEvents = Either.fromRight []

-- CR 510.2: gather all combat damage before applying any of it (simultaneity).
--
-- The blocking side is INVERTED out of Combat.blockers, which is keyed by
-- attacker: CR 510.1d assigns per blocking creature.
--
-- CR 510.1e: the attacking creatures' announcements are gathered FIRST and then
-- checked TOGETHER, which is how CR 702.19b's and 702.19c's damage from other
-- creatures reaches a gate: two attackers blocked by one Palace Guard owe it
-- one lethal bar between them, not two.
gatherCombatDamage :: (ObjectId.ObjectId -> Bool) -> Game.Type.Game [DamageEvent.DamageEvent]
gatherCombatDamage assigns = do
  gs <- State.get
  let combat = TurnRegisters.combat (GameState.turn gs)
      attackers = filter (assigns . fst) (Map.toList (Combat.Type.attackers combat))
      blocking =
        Map.toList . Map.fromListWith Set.union $ do
          (attacker, blockers) <- Map.toList (Combat.Type.blockers combat)
          blocker <- Set.toList blockers
          Monad.guard (assigns blocker)
          pure (blocker, Set.singleton attacker)
      -- CR 703.4k / CR 802.5: each player in APNAP order announces for the
      -- attacking or blocking creatures THEY CONTROL. Partitioned by controller
      -- rather than by role: attackers-then-blockers is APNAP order only while
      -- every blocker belongs to one nonactive player (CR 802.2).
      --
      -- CR 703.4k gives no order WITHIN a player. Anything whose controller is
      -- not a seat in the game is announced LAST rather than dropped: a
      -- creature CR 800.4a has not removed still assigns its damage.
      seats = Game.apnapOrder gs
      controllerOfEntry entry = Projection.controllerOf (fst entry) gs
      order owned =
        fmap (\pid -> filter (\entry -> controllerOfEntry entry == Just pid) owned) seats
          <> [filter (Maybe.maybe True (\pid -> Foldable.notElem pid seats) . controllerOfEntry) owned]
      -- Every creature's assignment, in the order CR 703.4k asks for them,
      -- grouped by who announces together: each player, or under CR 805.10f
      -- each team. A group past the seats is the creatures no seat controls.
      waves = zipWith (\mine theirs -> fmap Left mine <> fmap Right theirs) (order attackers) (order blocking)
      together a b =
        GameSettings.sharedTeamTurns (MatchScope.settings (GameState.match gs)) && Teams.sameTeam (Game.teams gs) a b
      groups = fmap (Foldable.concatMap snd) (List.groupBy (\(a, _) (b, _) -> Maybe.fromMaybe False (together <$> a <*> b)) (zip (fmap Just seats <> [Nothing]) waves))
      -- Each creature's assignment reads the board as its turn to assign comes,
      -- which differs from `gs` only where an earlier creature turned face up
      -- as it assigned (turnUpToAssign).
      --
      -- `others` is every other announcement standing as it is asked: an
      -- attacking creature's division is offered with what theirs pay
      -- (divideAssignment).
      --
      -- A measure chosen while it was face down stands once it turns up
      -- (docs/decisions/whether-a-combat-damage-measure-chosen-face-down-stands-once-turned-up.md).
      -- An assignment its controller was asked for is that player's, so CR
      -- 510.1e's return asks it again.
      assignOne others entry = do
        let creature = either fst fst entry
        facing <- chooseMeasure entry
        turnUpToAssign facing entry
        chosen <- maybe (chooseMeasure entry) (pure . Just) facing
        now <- State.get
        let amount = Projection.combatDamageAmountOf chosen creature now
        (who, division, thresholds) <- case entry of
          Left x -> attackerAssignment now amount (announcedBy others) (contestedAssignment now attackers x) x
          Right y -> blockerAssignment now amount y
        pure (Monad.mplus who (chosen *> Projection.controllerOf creature now), division, thresholds)
      announcedBy others =
        Foldable.concat
          ( do
              (Left _, (_, division, _)) <- others
              pure (divisionEvents division)
          )
      choosing group (_, (chooser, _, _)) = maybe False (\z -> Foldable.elem z group) chooser
      -- CR 510.1e: the choosers whose assignment the total makes illegal --
      -- a division that is not one, or an attacking creature's that fails a
      -- CR 702.19b-c gate over every attacking creature's announcement so far,
      -- which is what both rules' last sentences take into account.
      illegal :: [(Assigning, Assignment)] -> [PlayerId.PlayerId]
      illegal current =
        let attacking = do
              (i, (Left _, (_, division, thresholds))) <- zip [0 :: Int ..] current
              pure (i, (divisionEvents division, thresholds))
            kept = Set.fromList (fmap fst (settledAnnouncements attacking))
         in do
              (i, (entry, (Just chooser, division, _))) <- zip [0 :: Int ..] current
              Monad.guard (Either.isLeft division || (Either.isLeft entry && Set.notMember i kept))
              pure chooser
      -- Who goes back to before they began assigning: the chooser, or under
      -- CR 805.10f the whole team, which announces as one.
      rewound pid = filter (\other -> other == pid || together pid other) seats
      -- CR 510.1e: once a group has announced, an illegal total so far returns
      -- the game to before its chooser began, which asks them again. Nothing
      -- the asking wrote stands but CR 104.4b's stamp, so asking again IS the
      -- return. Only the chooser's own divisions are asked again, a banding
      -- creature's (CR 702.22j-k) not being its controller's. A repeated
      -- illegal answer is kept, as Combat.attemptBlockDeclaration keeps a
      -- repeated declaration, and settleAssignments drops what it must.
      settle :: Set.Set ([PlayerId.PlayerId], [Division]) -> [(Assigning, Assignment)] -> Game.Type.Game (Set.Set ([PlayerId.PlayerId], [Division]), [(Assigning, Assignment)])
      settle rejected current =
        let answersOf group = do
              (_, (Just chooser, division, _)) <- current
              Monad.guard (Foldable.elem chooser group)
              pure division
            due =
              do
                pid <- seats
                Monad.guard (Foldable.elem pid (illegal current))
                let group = rewound pid
                Monad.guard (Set.notMember (group, answersOf group) rejected)
                pure (group, answersOf group)
         in case due of
              [] -> pure (rejected, current)
              (group, answers) : _ -> do
                let redo done items = case items of
                      [] -> pure done
                      item@(entry, _) : rest
                        | choosing group item -> do
                            fresh <- assignOne (done <> filter (not . choosing group) rest) entry
                            redo (done <> [(entry, fresh)]) rest
                        | otherwise -> redo (done <> [item]) rest
                redone <- redo [] current
                settle (Set.insert (group, answers) rejected) redone
  let announce (rejected, sofar) group = do
        asked <- Foldable.foldlM (\done entry -> fmap (\fresh -> done <> [(entry, fresh)]) (assignOne done entry)) sofar group
        settle rejected asked
  (_, settled) <- Foldable.foldlM announce (Set.empty, []) groups
  pure
    ( settleAssignments
        ( do
            (Left _, (_, division, thresholds)) <- settled
            pure (divisionEvents division, thresholds)
        )
        <> Foldable.concat
          ( do
              (Right _, (_, division, _)) <- settled
              pure (divisionEvents division)
          )
    )

-- CR 614.1a / Illusionary Mask: "would assign ... damage ..., instead it's
-- turned face up and assigns ... damage". Asked as the creature's own
-- assignment comes up, so the active player's attackers have announced against
-- a face-down blocker before it turns up (CR 510.1's order): an attacker
-- tramples over it at the 2\/2's lethal damage.
--
-- No ProposedEvent carries CR 510.1's assignment, because no other replacement
-- effect reaches it, so applying it here is CR 616.1's loop with one candidate.
turnUpToAssign :: Maybe Measure.Measure -> Assigning -> Game.Type.Game ()
turnUpToAssign chosen entry = do
  gs <- State.get
  let creature = either fst fst entry
  Monad.when
    (Event.turnsUpBefore TurnUpEvent.AssignsCombatDamage creature gs && wouldAssign gs (Projection.combatDamageAmountOf chosen creature gs) entry)
    (Event.turnFaceUpByStatus creature)

-- Which measure this creature assigns combat damage equal to, its controller's
-- choice where several effects contend (Projection.combatDamageMeasures).
-- Nothing where the choice changes no damage: the numbers agree, or it has
-- nothing to assign to.
chooseMeasure :: Assigning -> Game.Type.Game (Maybe Measure.Measure)
chooseMeasure entry = do
  gs <- State.get
  let creature = either fst fst entry
      -- CR 510.1a: 0 or less is no damage.
      offered = Map.toList (fmap Integer.toNaturalSaturating (Projection.combatDamageMeasures creature gs))
      differ = Set.size (Set.fromList (fmap snd offered)) > 1
  case (Projection.controllerOf creature gs, NonEmpty.nonEmpty offered) of
    (Just pid, Just some)
      | differ, hasRecipient gs entry -> fmap Just (Game.choose (Prompt.ChooseCombatDamageMeasure (Decide.deciderFor pid gs) pid creature some))
    _ -> pure Nothing

-- Would this creature, assigning this amount, assign any combat damage on this
-- board? CR 510.1a's amount above 0, and a recipient.
wouldAssign :: GameState.GameState -> Maybe Integer -> Assigning -> Bool
wouldAssign gs amount entry = maybe False (> 0) amount && hasRecipient gs entry

-- Has this creature anything to assign combat damage to, read the way
-- attackerAssignment and blockerAssignment read it (CR 510.1c-d)? An attacker
-- that may or must assign as though unblocked has (Siege Behemoth grants a
-- face-down creature that). Cunning Giant's option counts too, a regression
-- fence: a face-down creature cannot have it (CR 708.2, 613.2b). Butcher Orgg's
-- needs no clause: attackerAssignment offers it only where wouldAssign.
hasRecipient :: GameState.GameState -> Assigning -> Bool
hasRecipient gs entry = case entry of
  Left (attacker, target) ->
    let attacked = Maybe.isJust (combatRecipient gs attacker target)
        trample = Projection.hasKeyword Keyword.Trample attacker gs || Projection.hasKeyword Keyword.TrampleOverPlaneswalkers attacker gs
        blocking = Foldable.any (\x -> onBattlefield x gs) (Combat.blockersOf attacker gs)
        asThoughUnblocked = Projection.hasCombatDamageOption CombatDamageOption.AsThoughUnblocked attacker gs
        toCreature =
          Projection.hasCombatDamageOption CombatDamageOption.ToDefendingCreature attacker gs
            && Foldable.any (\pid -> Foldable.any (\x -> Projection.isCreatureOf x gs) (Projection.controls pid gs)) (Defender.defenderOfAttack Projection.viewWithLastKnownAnywhere attacker target gs)
     in if Combat.isBlocked attacker gs then blocking || ((trample || asThoughUnblocked) && attacked) else attacked || toCreature
  Right (_, blocked) -> Foldable.any (\x -> onBattlefield x gs) blocked

-- Can any OTHER attacking creature assigning damage this step pay part of a bar
-- this one is gated by (CR 702.19b, 702.19c)? The ways it can:
--
-- - a blocker they share, whose lethal damage either may put in.
-- - a blocker of either that the other is attacking, a creature that is also
--   the attacked planeswalker or battle being one recipient (assignedTo). The
--   scenarios
--   cr-702-19b-a-trampler-with-only-lethal-power-is-asked-when-another-attacks-its-blocker
--   and
--   cr-702-19c-damage-to-a-blocking-planeswalker-counts-toward-the-loyalty-owed-it
--   prove each way round.
-- - the same attacked PLANESWALKER, whose loyalty either may pay down. The
--   other two attack targets carry threshold 0. A blocked creature that may or
--   must assign as though unblocked reaches it through this same test.
-- - any blocker of this one, for an unblocked creature that may assign to a
--   creature its defending player controls (Cunning Giant), or for any creature
--   that may divide among them (Butcher Orgg).
--
-- An amount of 0 or less is nobody's contribution (CR 510.1a); one still to be
-- chosen counts where any it may choose is more.
--
-- Deliberately an over-approximation: the creature it names may announce
-- nothing toward the shared bar after all. That is the safe direction, since it
-- asks.
contestedAssignment :: GameState.GameState -> [(ObjectId.ObjectId, AttackTarget.AttackTarget)] -> (ObjectId.ObjectId, AttackTarget.AttackTarget) -> Bool
contestedAssignment gs attackers (attacker, target) =
  let blockersFor oid = Set.filter (\b -> onBattlefield b gs) (Combat.blockersOf oid gs)
      mine = blockersFor attacker
      attackedPlaneswalker = case target of
        AttackTarget.OfPlaneswalker _ -> True
        AttackTarget.OfPlayer _ -> False
        AttackTarget.OfBattle _ -> False
      aimedAmong aim blockers = case aim of
        AttackTarget.OfPlaneswalker oid -> Set.member oid blockers
        AttackTarget.OfBattle oid -> Set.member oid blockers
        AttackTarget.OfPlayer _ -> False
      assigning oid = Foldable.any (> 0) (Projection.combatDamageAmountOf Nothing oid gs) || Foldable.any (> 0) (Projection.combatDamageMeasures oid gs)
      redirects other =
        (not (Combat.isBlocked other gs) && Projection.hasCombatDamageOption CombatDamageOption.ToDefendingCreature other gs)
          || Projection.hasCombatDamageOption CombatDamageOption.DividedAmongDefender other gs
      shares (other, otherTarget) =
        other /= attacker
          && assigning other
          && ( (attackedPlaneswalker && otherTarget == target)
                 || not (Set.disjoint mine (blockersFor other))
                 || aimedAmong otherTarget mine
                 || (attackedPlaneswalker && aimedAmong target (blockersFor other))
                 || (redirects other && not (Set.null mine))
             )
   in Foldable.any shares attackers

-- CR 510.1e: keep the attacking creatures' announcements whose CR 702.19b /
-- 702.19c gates the whole step's damage clears.
--
-- A FIXPOINT, because dropping one announcement lowers the totals the others
-- were checked against. Monotone, so each round either drops something or is
-- the answer. The loop is a regression fence: gatherCombatDamage asks an
-- illegal assignment again, so what this drops is only a repeated illegal
-- answer.
settleAssignments :: [([DamageEvent.DamageEvent], Map.Map Recipient.Recipient Natural.Type.Natural)] -> [DamageEvent.DamageEvent]
settleAssignments = Foldable.concatMap (fst . snd) . settledAnnouncements . fmap ((,) ())

-- settleAssignments' fixpoint, over announcements each carrying a tag that
-- says which it is.
settledAnnouncements :: [(a, ([DamageEvent.DamageEvent], Map.Map Recipient.Recipient Natural.Type.Natural))] -> [(a, ([DamageEvent.DamageEvent], Map.Map Recipient.Recipient Natural.Type.Natural))]
settledAnnouncements announced =
  let everything = Foldable.concatMap (fst . snd) announced
      -- CR 702.2c, read off the SAME round's events as the totals beside it: an
      -- announcement this round drops takes its deathtouch damage with it, so a
      -- gate only that damage cleared closes again.
      cleared (events, thresholds) = tiersCleared thresholds (assignedTo everything thresholds) (deathtouchedRecipients everything thresholds) (totalsOf events)
      kept = filter (cleared . snd) announced
   in if Foldable.length kept == Foldable.length announced
        then kept
        else settledAnnouncements kept

-- CR 120.1a: damage can't be dealt to an object that's not a battle, a
-- creature, or a planeswalker. Nothing means no damage event is proposed, so
-- nothing downstream sees an event that never happened.
--
-- Asked of every object as the damage is dealt, whatever tag it was chosen
-- under: a prevention's additional effect (CR 615.5) and a delayed ability (CR
-- 603.7c) name an object remembered from earlier, which may since have changed
-- its card types, left, or phased out (CR 702.26b). The divine-deflection-*
-- scenarios and
-- quenchable-fire-marks-its-later-damage-on-a-planeswalker-that-became-a-creature
-- prove it.
--
-- Replacement.liveDestination settles only WHICH tag a permanent with several
-- of those card types is given, never what damage does to it:
-- Projection.damagedCardTypes reads its projected card types as the damage is
-- applied.
damageRecipient :: GameState.GameState -> Recipient.Recipient -> Maybe Recipient.Recipient
damageRecipient gs recipient = case Recipient.objectOf recipient of
  Nothing -> recipient <$ Recipient.playerOf recipient
  Just oid -> Replacement.liveDestination gs oid

-- CR 615.1 / 611.2a: the recipient a prevention or redirection effect bakes as it
-- is created: the player, or the permanent whatever it is then, since only the
-- damage event asks whether it can be dealt damage (CR 120.1a). The scenario
-- kiora-the-crashing-wave-shields-a-land-that-becomes-a-creature-later proves it.
-- Nothing for an object no longer on the battlefield (CR 400.7, 702.26b).
watchedRecipient :: GameState.GameState -> Recipient.Recipient -> Maybe Recipient.Recipient
watchedRecipient gs recipient = case Recipient.objectOf recipient of
  Nothing -> recipient <$ Recipient.playerOf recipient
  Just oid -> Recipient.referent recipient <$ Monad.guard (Set.member oid (GameState.battlefield gs))

-- CR 120.4a: the bar a permanent's own characteristics set, below which none of
-- an effect's damage to it is EXCESS. One entry per CR 120.1a card type the
-- recipient HAS, read off Projection.damagedCardTypes so this and CR 120.3's
-- results agree: a creature's lethal damage (lethalFrom), a planeswalker's
-- loyalty counters (CR 306.5c), a battle's defense counters (CR 310.4c).
--
-- The MINIMUM of those, because the rule takes the greatest excess among them.
-- data/scenarios/damage/'s CR 120.4a scenarios cast Flame Spill at a Jace
-- Beleren that is several at once.
--
-- Nothing when the recipient has none of them, a player or an object no longer
-- there to project, and then the damage is dealt as the effect otherwise says.
--
-- Unprinted: "damage from other sources that would be dealt at the same time".
-- An instruction stating excess has one dealer, Parun.Codec.DealDamage refusing
-- several, so every event in one of these batches comes from the same source.
excessThreshold :: GameState.GameState -> ObjectId.ObjectId -> Recipient.Recipient -> Maybe Natural.Type.Natural
excessThreshold gs source recipient = do
  oid <- Recipient.objectOf recipient
  let types = Projection.damagedCardTypes gs recipient
      bars =
        fmap
          snd
          ( filter
              (\(cardType, _) -> Set.member cardType types)
              [ (CardType.Creature, lethalFrom gs source oid),
                (CardType.Planeswalker, Projection.loyaltyOn oid gs),
                (CardType.Battle, Battle.defenseOn oid gs)
              ]
          )
  Monad.guard (not (Foldable.null bars))
  pure (Foldable.minimum bars)

-- CR 120.4a: the damage events with the excess of each dealt to the stated
-- destination instead. Ahead of applyDamage, so the CR 120.4b replacement and
-- prevention loop sees the split events: a prevention effect protecting the
-- redirected player applies to the redirected half alone.
--
-- Nothing (the effect stated no destination) means no rewrite. The redirected
-- half is built through damageEvent, so it carries the same source and the same
-- deal-time riders (CR 702.2e, 702.15c).
--
-- Answers beside them how much excess it moved, which prevention has yet to
-- touch: Megatron, Destructive Force's "if excess damage WOULD be dealt".
-- data/scenarios/damage/cr-120-4a-megatron-converts-though-the-excess-is-prevented.json
-- proves it.
redirectExcess :: GameState.GameState -> Maybe ExcessDestination.ExcessDestination -> [DamageEvent.DamageEvent] -> ([DamageEvent.DamageEvent], Natural.Type.Natural)
redirectExcess gs destination events = case destination of
  Nothing -> (events, 0)
  -- "Excess damage is dealt to that creature's controller instead", read off the
  -- damaged permanent rather than off the card, which names no one.
  Just ExcessDestination.ToRecipientController ->
    let split = fmap (splitExcess gs) events
     in (Foldable.concatMap fst split, Foldable.sum (fmap snd split))

-- One event, split into what the permanent can take and what its controller
-- takes instead, with how much that is. Unsplit whenever any part of the
-- rewrite has no answer: a recipient with no bar (excessThreshold), no excess
-- to move, or a permanent whose controller cannot be read.
--
-- The permanent's half DROPS when its bar is 0, rather than being dealt as a 0
-- (CR 120.8).
--
-- Unprinted: an unpreventable instruction (CR 615.12) stating an excess
-- destination, whose redirected half this builds without the flag.
-- Parun.Codec.DealDamage refuses it.
splitExcess :: GameState.GameState -> DamageEvent.DamageEvent -> ([DamageEvent.DamageEvent], Natural.Type.Natural)
splitExcess gs event =
  Maybe.fromMaybe ([event], 0) $ do
    oid <- Recipient.objectOf (DamageEvent.target event)
    bar <- excessThreshold gs (DamageEvent.source event) (DamageEvent.target event)
    let excess = Natural.minusSaturating (DamageEvent.amount event) bar
    Monad.guard (excess > 0)
    player <- Projection.controllerOf oid gs
    pure
      ( (if bar > 0 then [event {DamageEvent.amount = bar}] else [])
          -- The same instruction deals it, so the same cause's targets.
          <> [(Event.damageEvent gs (DamageEvent.kind event) Nothing (DamageEvent.source event) (Recipient.ToPlayer player) excess) {DamageEvent.causeTargets = DamageEvent.causeTargets event}],
        excess
      )

-- CR 120.10: how much excess damage an instruction dealt its own recipients, from
-- what it settled (CR 120.4b), so prevention shrinks it and a replacement grows it,
-- against the bars of the board it was dealt on. A recipient is the one the
-- instruction aimed at: damage a replacement dealt elsewhere (CR 614.9) is not
-- dealt "to that creature", and a player has no bar.
excessDealt :: GameState.GameState -> ObjectId.ObjectId -> [Recipient.Recipient] -> [DamageEvent.DamageEvent] -> Natural.Type.Natural
excessDealt before source aimed settled =
  let excessOn recipient = do
        bar <- excessThreshold before source recipient
        pure (Natural.minusSaturating (Foldable.sum (fmap DamageEvent.amount (filter (Recipient.sameReferent recipient . DamageEvent.target) settled))) bar)
   in Foldable.sum (Maybe.mapMaybe excessOn (ListUtils.nubOrdOn Recipient.referent aimed))

-- CR 120.10: each event's share of the excess damage its batch dealt a
-- permanent, against the bar of the board the batch is dealt on, so damage
-- already marked counts. "Those sources together": the bar is the lowest
-- excessThreshold over the batch's sources to the permanent, so one deathtouch
-- source makes 1 lethal (Aegar, the Freezing Flame's rulings). The shares fill
-- the bar in event order and sum to the permanent's excess; which event carries
-- it is unobservable, since a trigger on it reads the batch.
settleExcess :: GameState.GameState -> [DamageEvent.DamageEvent] -> [DamageEvent.DamageEvent]
settleExcess board events =
  let hit ev = Recipient.objectOf (DamageEvent.target ev)
      bars =
        Map.fromListWith
          min
          ( do
              ev <- events
              Just oid <- [hit ev]
              Just bar <- [excessThreshold board (DamageEvent.source ev) (DamageEvent.target ev)]
              pure (oid, bar)
          )
      share dealtSoFar ev = case hit ev >>= \oid -> fmap ((,) oid) (Map.lookup oid bars) of
        Nothing -> (dealtSoFar, ev)
        Just (oid, bar) ->
          let before = Map.findWithDefault 0 oid dealtSoFar
              after = before + DamageEvent.amount ev
           in (Map.insert oid after dealtSoFar, ev {DamageEvent.excess = Natural.minusSaturating after (max bar before)})
   in snd (Traversable.mapAccumL share Map.empty events)

-- CR 120.3: carry out a batch of damage events' results AND record each event
-- into TurnRegisters.events. The change-and-emit funnel for combat's two waves
-- and resolving effects alike.
--
-- CR 615 / 616: EACH event in the batch runs its OWN CR 616.1 loop (CR 614.5,
-- 615.10), and the survivors are applied together. The whole batch goes through
-- Event.resolveDamageBatch at once: a prevent-the-next-N shield is ONE resource
-- allocated across simultaneous events (CR 615.7), two players can owe a choice
-- at the same time (CR 616.1's APNAP clause), and CR 615.13 counts preventions
-- per batch.
--
-- CR 120.4b and CR 120.4c only: redirectExcess above has already split any
-- event whose effect stated where its excess goes (CR 120.4a).
--
-- Two halves, so a caller that brackets the batch as one event can keep CR
-- 702.15e's separate life gain events OUT of the bracket: `processDamage` is
-- the batch, and `recordLifelinkGains` lands its gains after it. This
-- composition is every noncombat caller's: CR 608.2f makes one instruction's
-- damage one Parun.Types.EventGroup, which
-- data/scenarios/card-trigger/cr-608-2f-horned-cheetah-dealing-damage-to-each-other-creature-triggers-once.json
-- proves.
--
-- Answers the events the batch actually DEALT (CR 120.4b), after prevention and
-- redirection. `settle` is Event.drawSeries', for the draws Lich makes in place
-- of a gain the batch causes (CR 614.11a).
applyDamage :: Settle.Settle -> [DamageEvent.DamageEvent] -> Game.Type.Game [DamageEvent.DamageEvent]
applyDamage settle events = Event.holdingDraws settle $ do
  (dealt, gains) <- Event.simultaneously (processDamage settle events)
  recordLifelinkGains gains
  pure dealt

-- applyDamage minus lifelink's gain RECORDS, returning the events dealt and the
-- SETTLED gains so the caller can record those where its own bracket does not
-- reach. The gain itself is written here, since CR 120.4c processes it with the
-- damage's other results (see the note on `lost`).
--
-- Settled and not the raw damage: a LifeGainR row resizes a gain, and the
-- record has to name what the player actually gained.
processDamage :: Settle.Settle -> [DamageEvent.DamageEvent] -> Game.Type.Game ([DamageEvent.DamageEvent], [(PlayerId.PlayerId, Natural.Type.Natural)])
processDamage settle events = do
  (resolved, prevented) <- Event.resolveDamageBatch events
  -- The state the whole batch is read against: recipients are classified off it
  -- (Projection.damagedCardTypes), the commander tally is asked of it, and `counterResults`
  -- reads each source's controller out of it. CR 510.2's simultaneity, which no
  -- event in the batch may disturb for the next.
  board <- State.get
  let -- The events CR 120.4b deals, each carrying its CR 120.10 excess.
      -- CR 120.3's recipient card types and controller stamped too, read off
      -- the same board, so a later "dealt damage to another creature" or "an
      -- opponent controlled" reads what it was.
      survivors = fmap (\ev -> ev {DamageEvent.recipientCardTypes = Projection.damagedCardTypes board (DamageEvent.target ev), DamageEvent.recipientController = Recipient.objectOf (DamageEvent.target ev) >>= (\x -> Projection.controllerOf x board), DamageEvent.recipientToughness = toughnessOf ev}) (settleExcess board resolved)
      -- CR 120.4b: read before `counterResults` lowers it:
      -- docs/decisions/when-a-damage-trigger-reads-the-damaged-creatures-toughness.md.
      toughnessOf ev = do
        oid <- Recipient.objectOf (DamageEvent.target ev)
        Monad.guard (Set.member CardType.Creature (Projection.damagedCardTypes board (DamageEvent.target ev)))
        Projection.toughnessOf oid board
      -- CR 120.3e: mark the damage. CR 120.3d's -1/-1 counters are in
      -- `counterResults` below, since they go through CR 122.6's funnel and
      -- this fold is pure.
      --
      -- "Wither and/or infect" is this creature arm's ALONE: CR 120.3a's
      -- life-loss exception names infect and not wither, so markOne's ToPlayer
      -- arm below stays infect-only.
      markCreature ev oid g =
        if DamageEvent.dealtByInfect ev || DamageEvent.dealtByWither ev
          then g
          else
            let hurt obj = obj {Object.damage = Object.damage obj + DamageEvent.amount ev, Object.damageBySource = Map.insertWith (+) (DamageEvent.source ev) (DamageEvent.amount ev) (Object.damageBySource obj)}
             in g {GameState.objects = Map.adjust hurt oid (GameState.objects g)}
      -- CR 306.8 / 120.3c and CR 310.6 / 120.3h: the loyalty or defense
      -- counters the `counterLosses` pass below settled, removed. Floored at 0,
      -- because Object.counters is Natural, and destroying nothing (CR 120.5):
      -- CR 704.5i and CR 704.5v are what read the 0.
      --
      -- Modification.LoyaltyIsToughness's loyalty is toughness, so the loss
      -- lowers that instead, Event.removeCountersPure's redirect.
      removeCounters g (oid, kind, n)
        | n > 0 && Event.loyaltyAsToughness oid kind g = Event.moveToughness oid (negate (toInteger n)) g
        | otherwise =
            let have obj = Map.findWithDefault 0 kind (Object.counters obj)
                strip obj = obj {Object.counters = Map.insert kind (Natural.minusSaturating (have obj) n) (Object.counters obj)}
             in g {GameState.objects = Map.adjust strip oid (GameState.objects g)}
      -- CR 120.3e's mark. CR 120.3c's and CR 120.3h's counters are
      -- `counterLosses` below, so a permanent that is both a creature and a
      -- planeswalker takes the mark AND loses loyalty counters from one event.
      --
      -- `board` is the state the batch is applied AGAINST and not the
      -- accumulator, so every event in one batch classifies its recipient off
      -- the same board (CR 510.2).
      onPermanent ev oid g =
        if Set.member CardType.Creature (damagedTypesOf ev) then markCreature ev oid g else g
      -- CR 120.3c and CR 120.3h: the card type that earns each counter result,
      -- and the kind it removes.
      counterResultKinds = [(CardType.Planeswalker, CounterKind.Loyalty), (CardType.Battle, CounterKind.Defense)]
      -- The counters of `kind` the whole batch's damage removes from `oid`,
      -- summed over every surviving event whose recipient `board` gives the card
      -- type: CR 510.2's simultaneous damage is one removal, so a replacement
      -- reading "would result in all loyalty counters on it being removed"
      -- (Deification) sees the batch's total.
      counterLossOf oid (cardType, kind) =
        ( oid,
          kind,
          Foldable.sum
            (fmap DamageEvent.amount (filter (\ev -> (permanentHit ev == Just oid) && Set.member cardType (damagedTypesOf ev)) survivors))
        )
      -- onPermanent's classification, hoisted so `counterResults` below shares it:
      -- CR 120.3d's counters go to a CREATURE recipient, the same card type CR
      -- 120.3e's mark answers to, so the two readings of "is this a creature" must
      -- be one reading.
      damagedTypesOf = DamageEvent.recipientCardTypes
      markOne g ev = case DamageEvent.target ev of
        -- Every object-shaped recipient goes through one arm, INCLUDING
        -- Recipient.ToObject: onPermanent asks the projection for CR 120.1a's
        -- card types rather than trusting the tag. The ToObject arm is
        -- defensive, damageRecipient above having narrowed the tag first; what
        -- it must not be is a silent drop.
        Recipient.ToCreature oid -> onPermanent ev oid g
        Recipient.ToPlaneswalker oid -> onPermanent ev oid g
        Recipient.ToBattle oid -> onPermanent ev oid g
        Recipient.ToObject oid -> onPermanent ev oid g
        Recipient.ToPile _ -> g
        -- CR 120.3a's life loss is NOT here. It is the one result of CR 120.3 a
        -- replacement effect can rewrite (CR 120.4c, Worship), so it goes through
        -- Event.resolveLifeLoss and the CR 616.1 loop -- a Game action, where this
        -- fold is pure. The `lost` pass below performs it, exactly as
        -- `counterResults` below performs CR 120.3b/d/g's counters, and for the
        -- same reason.
        Recipient.ToPlayer _ -> g
      -- CR 903.10a: the running tally of COMBAT damage each commander has dealt
      -- each player, kept under the commander itself (Player.commanderDamage),
      -- since CR 702.124d counts a partner deck's two separately.
      --
      -- A pass of its own rather than a line inside markOne: the tally is not
      -- one of CR 120.3's results, so no arm of markOne may turn it off. Asked
      -- of `board`, the pre-batch state, so every event in one batch reads the
      -- same answer to "was the source a commander" (CR 510.2). Over
      -- `survivors`, since the rule counts damage DEALT.
      tallyOne g ev = case DamageEvent.target ev of
        Recipient.ToPlayer pid
          | DamageEvent.kind ev == DamageKind.Combat ->
              -- Each of the commanders the source is: Brisela is both (CR 903.3b).
              let count player (_, identity) =
                    player
                      { Player.commanderDamage =
                          Map.insertWith (+) identity (DamageEvent.amount ev) (Player.commanderDamage player)
                      }
                  counted player = Foldable.foldl' count player (Commander.commanderCardsOf (DamageEvent.source ev) board)
               in g {GameState.players = Map.adjust counted pid (GameState.players g)}
        _ -> g
      -- CR 119.2: damage dealt to a player CAUSES that player to lose that much
      -- life, so the loss is recorded here and never by Resolve's LoseLife arm.
      --
      -- A separate pass because markOne runs BEFORE either record is appended:
      -- a life loss written there would be logged ahead of the damage that
      -- caused it, and CR 603.3a's control sample taken too early.
      --
      -- Only where life was actually lost: infect replaces the loss with poison
      -- counters (CR 120.3b), and wither does not (CR 120.3a; DamageSpec's
      -- Wither group). The amount is the one the `lost` pass below settled and
      -- wrote, never the damage: under Worship a player dealt 10 at 5 life
      -- loses 4.
      lifeLostBy ev losing = case DamageEvent.target ev of
        Recipient.ToPlayer pid
          | not (DamageEvent.dealtByInfect ev),
            losing > 0 ->
              [Event.lifeLost LifeLossCause.ByDamage pid losing]
        _ -> []
      -- CR 120.3h's and CR 120.3c's counter removals, recorded so a trigger
      -- watching counters come off has an event to fire off (CR 310.12b,
      -- Chandra, Fire Artisan).
      --
      -- ONE record per PERMANENT per kind and not one per damage event (CR
      -- 510.2): two attackers that between them take a defense-5 battle to 0
      -- removed its last defense counter ONCE, and with a record each neither
      -- would reach 0.
      --
      -- A BEFORE/AFTER pair off the two boards rather than summed out of the
      -- events, so the record describes what actually came off past
      -- removeCounters' floor. Not a call to Event.removeCounters, CR 122's
      -- funnel, which would emit one event per damage event.
      --
      -- Every PERMANENT a surviving event named, whatever its tag: whether a
      -- counter came off is what the pair answers.
      permanentHit ev = Recipient.objectOf (DamageEvent.target ev)
      -- Battle.defenseOn generalized over the kind, which is the whole change: it
      -- is that function's body with CounterKind.Defense taken as an argument.
      countersOn kind oid gs = maybe 0 (Map.findWithDefault 0 kind . Object.counters) (Game.lookupObject oid gs)
      removalOn kind before after oid =
        let was = countersOn kind oid before
            now = countersOn kind oid after
         in case Projection.objectSnapshot oid before of
              Just snapshot | was > now -> [GameEvent.CountersRemoved (CounterChange.MkCounterChange oid kind was now snapshot Nothing)]
              _ -> []
      -- The `was > now` guard above already subsumes the card-type classification,
      -- so this folds both kinds over every hit permanent rather than asking which
      -- of CR 120.3's results the recipient earned: a creature has neither kind on
      -- it and yields neither record.
      removalsBetween before after =
        Foldable.concatMap
          (\oid -> Foldable.concatMap (\kind -> removalOn kind before after oid) [CounterKind.Loyalty, CounterKind.Defense])
          (ListUtils.nubOrd (Maybe.mapMaybe permanentHit survivors))
      -- CR 120.3b / 702.90b, CR 120.3d / 702.90c / 702.80a and CR 120.3g /
      -- 702.164c: the counters a damage event CAUSES, placed through CR 122.6's
      -- funnels so a counter replacement reaches them. One event's shares, each
      -- under its recipient and cause; `addedUp` below makes the batch's
      -- placements of them. Not an arm of markOne, because those funnels are
      -- Game actions and the fold above is pure.
      --
      -- The PUTTER is the damage SOURCE's controller, read through
      -- controllerWithLastKnown since a source may have killed itself to deal
      -- the damage (Ghitu Fire-Eater, CR 608.2h).
      --
      -- CounterCause.ByRule and not ByEffect: CR 120.3's results are dictated
      -- by the rules, so a clause naming a player (Vorinclex) reaches these,
      -- and CR 614.16's own subject (Doubling Season) does not.
      --
      -- Read against `board`, so every event in the batch answers off one state
      -- (CR 510.2). Parun.EntryReplacementSpec's "Counters damage causes" group
      -- proves it.
      counterResults ev =
        let poison =
              -- CR 120.3b's poison REPLACES the life loss and CR 120.3g's is IN
              -- ADDITION to the damage's other results, so a source with both
              -- gives the sum. Toxic is scoped to COMBAT damage.
              --
              -- ONE placement and not two:
              -- docs/decisions/whether-infect-and-toxic-from-one-source-give-poison-once.md.
              -- No printing has both keywords, but Tainted Strike gives infect
              -- to a toxic creature (DamageSpec hand-builds the event).
              (if DamageEvent.dealtByInfect ev then DamageEvent.amount ev else 0)
                + case DamageEvent.kind ev of
                  DamageKind.Combat -> DamageEvent.dealtByToxic ev
                  DamageKind.Noncombat -> 0
            -- CR 120.3d's "wither and/or infect", the same disjunction markCreature
            -- reads, and gated on the recipient being a CREATURE by the same
            -- classification -- damage to a planeswalker by an infect source is CR
            -- 120.3c's business and nothing else's.
            minusOnes =
              if (DamageEvent.dealtByInfect ev || DamageEvent.dealtByWither ev)
                && Set.member CardType.Creature (damagedTypesOf ev)
                then DamageEvent.amount ev
                else 0
         in case Projection.controllerWithLastKnown (DamageEvent.source ev) board of
              Nothing -> []
              Just putter ->
                let cause = CounterCause.ByRule putter
                    onObject oid = [Left (oid, Map.singleton cause minusOnes)]
                 in case DamageEvent.target ev of
                      -- markOne's arms, one for one: every object-shaped recipient
                      -- routes through onObject, whose own gate is the card types.
                      -- Written out rather than left to a wildcard, so a sixth
                      -- Recipient cannot join the object arms by default.
                      Recipient.ToCreature oid -> onObject oid
                      Recipient.ToPlaneswalker oid -> onObject oid
                      Recipient.ToBattle oid -> onObject oid
                      Recipient.ToObject oid -> onObject oid
                      Recipient.ToPlayer pid -> [Right (pid, Map.singleton cause poison)]
                      Recipient.ToPile _ -> []
      -- CR 510.2: the batch's counters on one recipient are one placement, by
      -- each putter's share, so a replacement applies to it once (CR 614.5;
      -- Vizier of Remedies' ruling of 2017-04-18). In first-appearance order.
      -- The scenarios
      -- cr-510-2-vizier-of-remedies-saves-one-counter-from-two-infect-blockers and
      -- cr-510-2-winding-constrictor-adds-one-poison-counter-for-two-infect-attackers
      -- prove it for a creature and for a player.
      --
      -- A zero is dropped: raising one would let a Uses.Once counter
      -- replacement be spent on an event that never happened -- a regression
      -- fence, no printing having one to spend.
      addedUp kind shares =
        let totals = fmap (Map.filter (> 0)) (Map.fromListWith (Map.unionWith (+)) shares)
         in Maybe.mapMaybe
              (\key -> (,) key . fmap (Map.singleton kind) <$> Monad.mfilter (not . Map.null) (Map.lookup key totals))
              (ListUtils.nubOrd (fmap fst shares))
  -- CR 120.3f: lifelink damage gains its source's controller that much life, IN
  -- ADDITION to the damage's other results, whatever it was dealt to (CR
  -- 702.15b). A pass of its own, so no edit to an arm of `markOne` can turn it
  -- into "instead". Over `survivors`, so CR 615.6's prevented event gains
  -- nobody anything.
  --
  -- Performed HERE because CR 120.4c processes the damage into ALL of its
  -- results as one event, and the life-loss pass that follows reads the
  -- resulting total off the live board (see the note on `lost`). Gaining
  -- afterwards would let a floor row (Worship) fire on a drain a simultaneous
  -- gain covered.
  --
  -- The loss pass gathers its rows off `board`, so a row's condition reading a
  -- life total (Elderscale Wurm's) is judged before the event, not on this
  -- gain; only the floor reads the running total (Replacement.changesLoss). The
  -- scenarios data/scenarios/life-replacement/cr-120-4c-elderscale-wurm-*.json
  -- prove both directions.
  --
  -- One proposal per (source, gainer) rather than per damage event (CR
  -- 702.15e), so a LifeGainR row is spent on it once (CR 614.5). The SETTLED
  -- amount is what moves the total and what the record names.
  --
  -- Lich's draws in a gain's place wait for the rest of the event (CR 121.7,
  -- Event.holdingDraws), its own queued rewrites included. `settle` then runs
  -- between them (CR 614.11a). data/scenarios/replacement's
  -- cr-614-11a-forbidden-crypt-s-loss-meets-lich-s-mirror-between-lifelink-draws
  -- and
  -- cr-120-4b-kill-suit-cultist-s-destruction-lands-before-lich-s-lifelink-draws
  -- prove both.
  gains <-
    Traversable.for (lifelinkGains survivors) $ \(pid, total) -> do
      settled <- Event.resolveLifeGain settle pid total
      Monad.when (settled > 0) (State.modify' (Game.adjustLife pid (toInteger settled)))
      pure (pid, settled)
  -- CR 120.4c's processing of damage into its results, for CR 120.3a's life
  -- loss; the counter half is `counterResults` below.
  --
  -- A monadic pass rather than an arm of `markOne`, because
  -- Event.resolveLifeLoss runs the CR 616.1 loop and that fold is pure. It runs
  -- BEFORE the fold; the two touch disjoint maps, and nothing observes the
  -- board in between.
  --
  -- The guard is CR 120.3a's own wording, and it is `lifeLostBy`'s below: infect
  -- replaces the life loss with poison (CR 120.3b), which `counterResults` places.
  -- WITHER IS ABSENT ON PURPOSE -- CR 120.3d pairs it with infect for a CREATURE
  -- recipient only, so a wither source drains a player like any other. A 0-damage
  -- event needs no guard here: Event.resolveLifeLoss declines a zero itself.
  --
  -- ONE proposal per player, of the batch's whole damage to them (CR 120.4d's
  -- Worship example), so a replacement applies to it once (CR 614.5) and judges
  -- "would be reduced to 0 or less" on the sum. Per source, Enduring Angel
  -- would turn once per lethal hit.
  --
  -- The proposal reads the live board, and that is why CR 120.3f's gain is
  -- written ABOVE rather than in the fold below: the board has to be the one
  -- the WHOLE damage event's results leave, gains included (CR 120.4d's second
  -- Example).
  -- data/scenarios/life-replacement/cr-120-4c-a-simultaneous-life-gain-keeps-the-same-event-off-the-floor.json
  -- proves it with a lifelink blocker.
  --
  -- The DAMAGE is untouched: the lifelink gain pass, `tallyOne` and the
  -- DamageDealt record below all still read DamageEvent.amount. CR 120.4b dealt it, and this
  -- replaces a RESULT of it -- Worship's ruling, "any damage rendered useless by
  -- Worship was still dealt".
  --
  -- And ONE loss per player, replaced or not: the rulings of Vampire Scrivener
  -- (2024-11-08, "just once for each ... life-losing event") and Ob Nixilis,
  -- Captive Kingpin (2023-05-12, three 1/1s connecting are a loss of 3) read the
  -- batch's damage to a player as one life-loss event; only lifelink's gain is
  -- split per source (CR 702.15e). The settled amount goes on the player's first
  -- event and the rest record nothing. Proved by the scenario
  -- `exquisite-blood-triggers-once-for-two-simultaneous-attackers`.
  --
  -- Teammates sharing a life total are dealt their damage in the same event, so
  -- each one's loss counts for the other's floor (Event.settleLosses). The
  -- scenarios
  -- `cr-120-4d-worship-judges-both-teammates-combat-damage-to-the-shared-life-total-together`
  -- prove it.
  --
  -- `lost` is aligned with `survivors` by position, so the fold below can zip the two.
  let losingTo ev = case DamageEvent.target ev of
        Recipient.ToPlayer pid | not (DamageEvent.dealtByInfect ev) -> Just pid
        _ -> Nothing
      damageTo =
        Map.fromListWith
          (+)
          ( do
              ev <- survivors
              Just pid <- [losingTo ev]
              pure (pid, DamageEvent.amount ev)
          )
  -- CR 614.4: with what the same event already took.
  settledLoss <- Map.fromList <$> Event.settleLosses settle (Game.eventBoard board) LifeLossCause.ByDamage damageTo
  let shareOf (seen, acc) ev = case losingTo ev of
        Just pid
          | Set.notMember pid seen -> (Set.insert pid seen, Map.findWithDefault 0 pid settledLoss : acc)
        _ -> (seen, 0 : acc)
      lost = reverse (snd (Foldable.foldl' shareOf (Set.empty, []) survivors))
  -- CR 120.4c's counter half for a permanent: CR 120.3c's loyalty and CR
  -- 120.3h's defense counters, each removal settled through
  -- Event.resolveCounterLoss, the CR 616.1 loop, so a CounterLossR row
  -- (Deification) shrinks it. A monadic pass ahead of the fold for `lost`'s
  -- reason. The DAMAGE is untouched: lifelink, `tallyOne` and the DamageDealt
  -- record all still read DamageEvent.amount, Deification's ruling.
  counterLosses <-
    Traversable.for
      ( do
          oid <- ListUtils.nubOrd (Maybe.mapMaybe permanentHit survivors)
          result <- counterResultKinds
          pure (counterLossOf oid result)
      )
      ( \(oid, kind, n) -> do
          settled <- Event.resolveCounterLoss settle (Just (Game.eventBoard board)) oid kind n
          pure (oid, kind, settled)
      )
  -- CR 608.2i: each surviving event is RECORDED, not enqueued. Sba consumes by
  -- bumping TurnRegisters.damageScannedThrough; the record survives the check.
  --
  -- CR 615.13's preventions are recorded FIRST, the order they happened in. All
  -- of it lands inside one CR 117.5 boundary, so this fixes only the canonical
  -- order the CR 603.3b prompt indexes into.
  --
  -- One record per APPLICATION, carrying the whole per-source, per-recipient
  -- map so a trigger scoped to one of them can read its share. Only the
  -- applications that PREVENTED something: Replacement.preventionBy lists CR
  -- 615.12's inert one at an amount of 0 so that its CR 615.5 rider still
  -- queues below, which is why the gate is here rather than on the list.
  -- Phyrexian Vindicator's trigger staying silent against Spider-Punk's
  -- unpreventable damage proves it (Parun.ReplacementSpec).
  State.modify'
    ( \gs ->
        let marked = Foldable.foldl' removeCounters (Foldable.foldl' markOne gs survivors) counterLosses
            tallied = Foldable.foldl' tallyOne marked survivors
            noted = Foldable.foldl' (\g p -> tallyPrevention p (Event.recordEvent (GameEvent.DamagePrevented (DamagePrevented.MkDamagePrevented (Prevention.by p) (Prevention.amounts p))) g)) tallied (filter (\p -> Foldable.sum (fmap Foldable.sum (Prevention.amounts p)) > 0) prevented)
            dealt = Foldable.foldl' (\g ev -> Event.recordEvent (GameEvent.DamageDealt ev) g) noted survivors
         in -- CR 119.2's life loss is recorded AFTER the damage that caused it,
            -- CR 119.2's life loss, and CR 120.3c's and CR 310.6's counter
            -- removals, are recorded AFTER the damage that caused them, a
            -- canonical order alone.
            --
            -- CR 120.3f's gain is NOT here: recordLifelinkGains lands it
            -- outside any bracket the caller put around the batch, because CR
            -- 702.15e makes each source's gain an event of its own.
            --
            -- `marked` is the board markOne left, which is what makes the pair
            -- the removal that actually happened.
            Foldable.foldl'
              (\g record -> Event.recordEvent (record g) g)
              dealt
              (Foldable.concatMap (uncurry lifeLostBy) (zip survivors lost) <> fmap const (removalsBetween board marked))
    )
  -- CR 120.3's counter results, run AFTER the records above:
  -- putCountersTogether records CR 122.6's own CountersPut, and a cause reads
  -- before its consequence.
  --
  -- The placements are simultaneous with the damage, so this reads `board`
  -- rather than the state it is running against.
  let (onObjects, onPlayers) = Either.partitionEithers (Foldable.concatMap counterResults survivors)
  Monad.void (Event.putSharesTogether Nothing (addedUp CounterKind.MinusOneMinusOne onObjects))
  Event.putPlayerCounters (addedUp PlayerCounterKind.Poison onPlayers)
  -- CR 615.5: "the rest of the effect takes place immediately afterward".
  -- Parun.Engine.Resolve depends on this module, so the applications that carry
  -- an additional effect are QUEUED and Resolve drains them, which both of this
  -- function's callers do before anything else can observe the board.
  --
  -- Filtered on the RIDER and not on the amount: an application that prevented
  -- 0 owes its rider just the same (CR 615.12). One scaled by the damage
  -- "prevented this way" then reads 0 through Binding.eventAmount (Test of
  -- Faith), and one scaled by "that damage" reads the whole of it through
  -- Binding.offeredDamage (Polukranos, Unchained).
  State.modify' $ \gs ->
    gs {GameState.stored = (GameState.stored gs) {StoredEffects.pendingPreventionRiders = StoredEffects.pendingPreventionRiders (GameState.stored gs) <> Seq.fromList (filter (Maybe.isJust . Prevention.rider) prevented)}}
  pure (survivors, gains)

-- CR 615.5: adds one application to the tally Quantity.DamagePreventedThisWay
-- reads, under the object printing the effect (Replacement.printedBy) and
-- nothing for a minted row.
tallyPrevention :: Prevention.Prevention -> GameState.GameState -> GameState.GameState
tallyPrevention p gs = case Replacement.printedBy (Prevention.by p) of
  Nothing -> gs
  Just printer -> gs {GameState.links = (GameState.links gs) {Links.damagePreventedBy = Map.insertWith (+) printer (Foldable.sum (fmap Foldable.sum (Prevention.amounts p))) (Links.damagePreventedBy (GameState.links gs))}}

-- CR 120.3f's gain, RECORDED -- processDamage performs it and hands back what
-- it settled -- so that "whenever you gain life" sees lifelink (CR 702.15b).
--
-- Run AFTER processDamage and so after any bracket a caller puts around it,
-- because CR 702.15e makes each lifelink source's gain a life gain EVENT of its
-- own; inside dealWave's bracket two attackers' gains would fuse into one
-- trigger event. A bracket an outer caller left open would take them all.
--
-- ONE record per SOURCE: two sources are two events, and one source dealing
-- damage to several recipients at once is one. First-appearance order.
-- data/scenarios/life-trigger's "CR 702.15e two lifelink attackers connecting
-- at once are two life gain events" and "CR 119.9 one lifelink source damaging
-- two blockers at once is one life gain event" prove both directions.
--
-- CR 119.9's zero guard is live: a rewrite that resized a gain to nothing
-- leaves a 0 here.
recordLifelinkGains :: [(PlayerId.PlayerId, Natural.Type.Natural)] -> Game.Type.Game ()
recordLifelinkGains gains =
  State.modify' $ \gs ->
    Foldable.foldl'
      (\g (pid, total) -> Event.recordEvent (Event.lifeGained pid total g) g)
      gs
      (filter ((> 0) . snd) gains)

-- One (source, gainer) pair's damage, summed, in the order the sources first
-- appear in the batch. What processDamage proposes, one entry per CR 702.15e
-- life gain event.
lifelinkGains :: [DamageEvent.DamageEvent] -> [(PlayerId.PlayerId, Natural.Type.Natural)]
lifelinkGains survivors =
  let keyed =
        Maybe.mapMaybe
          ( \ev -> case DamageEvent.dealtByLifelink ev of
              Just pid | DamageEvent.amount ev > 0 -> Just ((DamageEvent.source ev, pid), DamageEvent.amount ev)
              _ -> Nothing
          )
          survivors
      totals = Map.fromListWith (+) keyed
   in fmap (\key -> (snd key, Map.findWithDefault 0 key totals)) (ListUtils.nubOrd (fmap fst keyed))

-- Deal one combat damage step, returning True iff this was the FIRST of two,
-- i.e. a second combat damage step must be spliced (CR 510.4).
--
-- Which creatures assign is read LIVE off the projection at this boundary,
-- never precomputed, and only creatures still on the battlefield assign.
-- `struckFirst` both routes the wave and records CR 510.4's "had first strike
-- or double strike as the first step began" snapshot. `settle` is
-- applyDamage's.
dealCombatDamage :: Settle.Settle -> Game.Type.Game Bool
dealCombatDamage settle = do
  gs <- State.get
  let combat = TurnRegisters.combat (GameState.turn gs)
      -- CR 510.4's "attacking or blocking creature": Combat.blockingNothing's
      -- count (CR 509.1g).
      participants = Combat.combatants combat
      striking oid = Projection.hasKeyword Keyword.FirstStrike oid gs || Projection.hasKeyword Keyword.DoubleStrike oid gs
      strikers = Set.filter striking participants
      alive oid = onBattlefield oid gs
  case Combat.Type.struckFirst combat of
    Nothing
      -- CR 510.4 does not apply: no striker, so one step and everyone deals.
      | Set.null strikers -> do
          dealWave settle alive
          pure False
      -- CR 510.4: a striker is present. This is the first of two steps; only
      -- first strikers and double strikers deal, and a second step follows.
      | otherwise -> do
          State.modify'
            ( \g ->
                g
                  { GameState.turn =
                      (GameState.turn g)
                        { TurnRegisters.combat = (TurnRegisters.combat (GameState.turn g)) {Combat.Type.struckFirst = Just strikers}
                        }
                  }
            )
          dealWave settle (\oid -> alive oid && Set.member oid strikers)
          pure True
    -- CR 510.4 second step: those that had neither first strike nor double strike
    -- as the first step began (not in the snapshot), plus those that currently
    -- have double strike -- and are still on the battlefield.
    Just snapshot -> do
      dealWave settle (\oid -> alive oid && (Set.notMember oid snapshot || Projection.hasKeyword Keyword.DoubleStrike oid gs))
      pure False

-- Gather this wave's damage under `assigns` and apply it.
--
-- ONE Parun.Types.EventGroup for the whole wave's damage (CR 510.2), which CR
-- 603.2c's batch conditions read, with the life loss and counter removals
-- processDamage records inside it. Lifelink's gains land once the bracket has
-- closed (CR 702.15e). Per WAVE and not per combat: a double striker that
-- connects in both steps is two occurrences (CR 510.4).
--
-- A creature blocked by the planeswalker it attacks assigns it damage as each
-- (CR 702.19b), which is one event, joined ahead of its replacements (CR 614.5;
-- docs/decisions/whether-one-instruction-naming-a-recipient-twice-deals-one-damage-event.md).
-- The scenario
-- torbran-adds-to-a-trampler-s-damage-to-the-planeswalker-blocking-it-once
-- proves it.
dealWave :: Settle.Settle -> (ObjectId.ObjectId -> Bool) -> Game.Type.Game ()
dealWave settle assigns = do
  assignment <- gatherCombatDamage assigns
  Monad.void (applyDamage settle (Replacement.oneEventPerRecipient assignment))
