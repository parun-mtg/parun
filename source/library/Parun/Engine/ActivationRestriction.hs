{-# LANGUAGE Safe #-}

-- CR 602.5: the reader of Parun.Types.ActivationRestriction -- does every clause
-- of an ability's printed "activate only ..." rider permit activating it right
-- now?
--
-- ITS OWN module, below Parun.Engine.Cost, because CR 605.3a's windows are served
-- from there: Parun.Engine.Activate refuses a mana ability outright (CR 605.3b),
-- so a rider printed on one is asked at Cost.manaActivations instead, and that
-- module cannot import Parun.Engine.Activate. Every window an arm reads is
-- Parun.Engine.Turn's for the same reason:
-- Parun.Engine.Combat imports Parun.Engine.Cost, so the two combat-record readers
-- CR 506.8g and CR 508.3b share with the casting side moved down to
-- Parun.Engine.Turn, beside the other two windows these arms ask about.
-- Two arms read no window at all: CR 602.5's board condition, which imports
-- Parun.Engine.Condition and Parun.Engine.Projection, neither of which reaches back
-- here, and CR 602.5b's two counted riders, which read what this source has
-- already activated -- for the whole game, off the object, and for this turn,
-- off TurnRegisters.activatedThisTurn.
--
-- The only module that may CASE on Parun.Types.ActivationRestriction, exactly as
-- Parun.Engine.CombatRestriction is of the type it names. Casing on the arms is a
-- classification, not an effect's identity.
module Parun.Engine.ActivationRestriction where

import qualified Data.Foldable as Foldable
import qualified Data.List as List
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import Data.Sequence ((|>))
import qualified Data.Set as Set
import qualified Numeric.Natural as Natural
import qualified Parun.Engine.Condition as Condition
import qualified Parun.Engine.Count as Count
import qualified Parun.Engine.Filter as Filter
import qualified Parun.Engine.Game as Game
import qualified Parun.Engine.Keyword as Keyword
import qualified Parun.Engine.Players as Players
import qualified Parun.Engine.Projection as Projection
import qualified Parun.Engine.Turn as Turn
import qualified Parun.Types.AbilityKind as AbilityKind
import qualified Parun.Types.Acquisition as Acquisition
import qualified Parun.Types.ActivatedAbility as ActivatedAbility
import qualified Parun.Types.ActivationRestriction as ActivationRestriction
import qualified Parun.Types.Bookkeeping as Bookkeeping
import qualified Parun.Types.Card as Card
import qualified Parun.Types.Chosen as Chosen
import qualified Parun.Types.Condition as Condition.Type
import qualified Parun.Types.DuringPhase as DuringPhase
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.GrantedAbility as GrantedAbility
import qualified Parun.Types.ManaNarrowing as ManaNarrowing
import qualified Parun.Types.ManaSpecification as ManaSpecification
import qualified Parun.Types.ManaType as ManaType
import qualified Parun.Types.Object as Object
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.PastActivation as PastActivation
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.Recipient as Recipient
import qualified Parun.Types.RiderClause as RiderClause
import qualified Parun.Types.Scratch as Scratch
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.TurnRegisters as TurnRegisters

-- CR 602.5: does every clause of this ability's printed "activate only ..."
-- rider permit activating it right now?
--
-- ALL of them, which is what CR 602.5's "prohibited from being activated" means:
-- one clause failing is a prohibition in force, and a card printing two joins
-- them with "and". The empty list leaves the ability whatever window the rules
-- already give it -- CR 117.1b's priority, CR 605.3a's two for a mana
-- ability -- and passes vacuously.
--
-- Priority is not re-checked here. Parun.Engine.Activate's caller is
-- Action.legalActions, which the priority loop asks only of the player who has
-- priority; Cost.manaActivations' two windows are CR 605.3a's, which is a
-- PERMISSION to activate outside priority rather than a fourth conjunct.
--
-- CASTING PROHIBITIONS ARE NOT CONSULTED, by any clause. CR 307.5 says so for the
-- sorcery-speed rider, and no rule extends Parun.Engine.Cast's CR 601.3 list to
-- an activation either, since CR 601.3 is about beginning to CAST a spell. That
-- is why this reads the game state directly rather than reaching for
-- Parun.Types.CastingRestriction, whose arms are spelled the same way and answer
-- a different question.
--
-- This gate makes the ability un-OFFERED, and Engine.priorityLoop is what makes
-- that binding: it rejects an action the interpreter was not offered (#219). On
-- the mana path it also makes the source unpayable, Cost.manaActivations being
-- asked at both of CR 605.3a's windows.
--
-- THE ABILITY rides along beside its restrictions because CR 602.5b's counted
-- rider is about the ability and not only about the object: TimesEver asks which
-- ability of this source has been spent, and the source may hold two. Both
-- callers have one -- Parun.Engine.Activate off the ability it is activating, and
-- CR 605.3a's mana window off Parun.Types.ManaOption, which carries it for this.
-- Nothing is CR 305.6's intrinsic route, which is printed on no card and prints
-- no rider, so no arm here can be asked of it.
restrictionsOk :: PlayerId.PlayerId -> ObjectId.ObjectId -> Maybe (ActivatedAbility.ActivatedAbility Card.Card (GrantedAbility.GrantedAbility Card.Card)) -> [ActivationRestriction.ActivationRestriction] -> GameState.GameState -> Bool
restrictionsOk pid srcId ability restrictions gs = Foldable.all (restrictionMet pid srcId ability gs) restrictions

-- Does the game state satisfy this one printed clause?
--
-- The SOURCE's id rides along for the OnlyIf arm and both counted ones: CR
-- 602.5's board condition is a Parun.Types.Condition, and
-- Parun.Engine.Condition.holds evaluates every Quantity in one against an object,
-- while CR 602.5b's two counted riders are keyed to it. Every other arm reads a
-- phase, a turn or the combat record and ignores it.
restrictionMet :: PlayerId.PlayerId -> ObjectId.ObjectId -> Maybe (ActivatedAbility.ActivatedAbility Card.Card (GrantedAbility.GrantedAbility Card.Card)) -> GameState.GameState -> ActivationRestriction.ActivationRestriction -> Bool
restrictionMet pid srcId ability gs restriction =
  let -- CR 102.1: the seats a TurnScope.PlayersTurn names, read from the source.
      named = Count.scopePlayers (Projection.viewWithLastKnownAnywhere gs) (Projection.sourceContext gs (Just pid) srcId) gs
   in case restriction of
        -- CR 307.5's three conjuncts, and Turn.sorcerySpeedWindow is that window shared
        -- with CR 307.1's casting gate: two rules, the same three facts, one copy.
        --
        -- CR 307.5's empty-stack conjunct is the one window that can change under a
        -- payer between the offer and the payment, since CR 601.2a and CR 602.2a both
        -- put an object on the stack in between. `needsEmptyStack` below is how the two
        -- gates one step ahead of that move ask about it, and Grinning Ignus is the
        -- printing that lands on it.
        ActivationRestriction.SorcerySpeed -> Turn.sorcerySpeedWindow pid gs
        -- CR 500.1's phases and steps: Turn.inWindow asks whether TurnRegisters.phase
        -- falls inside the window the rider names. CONTAINMENT rather than equality,
        -- because a rider may name a phase that has steps -- Jade Statue's "only
        -- during combat" is live in all five of CR 506.1's combat steps, while
        -- Desert's names one of them. Parun.Engine.Cast reads the same
        -- Parun.Types.DuringPhase bundle off CastingRestriction.DuringPhase;
        -- deliberately duplicated rather than shared, since the two gates differ in
        -- what else they may read.
        --
        -- CR 102.1 supplies the second conjunct, a genuinely separate fact: Desert's
        -- rider names no turn (@Relative AnyPlayer@, and the step alone decides), while Llanowar
        -- Augur's "only during your upkeep" names alice's upkeep and not bob's. CR
        -- 109.5 is why `pid` answers "your" -- for an activated ability that is the
        -- player who activated it, which Activatable.activatable has already pinned to
        -- activatorOf and which CR 109.4a and CR 113.8 make the activating player for
        -- a mana ability too -- so a stolen permanent's rider follows the thief, and
        -- Mana Cache's "their turn" follows whoever activates it.
        ActivationRestriction.DuringPhase (DuringPhase.MkDuringPhase window scope) ->
          Turn.duringRunningTurn named gs (Just window) scope pid
        -- CR 102.1 alone, with no window beside it: the rider names a turn and every
        -- phase and step of that turn is inside it. The same second conjunct
        -- DuringPhase reads above, standing on its own -- so this is not DuringPhase
        -- with a wildcard window but the absence of that axis.
        ActivationRestriction.DuringTurn scope ->
          Turn.duringRunningTurn named gs Nothing scope pid
        -- CR 508.3b's question, asked of the ACTIVATING player, and the same reader the
        -- casting side's clause of this name uses -- see Turn.attackedThisStep for
        -- why it is the declaration record and not Combat.attacked.
        ActivationRestriction.AttackedThisStep -> Turn.attackedThisStep pid gs
        -- CR 506.8b through CR 506.8g, which says an "activate only" rider naming one
        -- of CR 506.8's points is governed exactly as the same words on a cast are --
        -- so this is Turn.afterBlockersDeclared verbatim, the reader Parun.Engine.Cast's arm
        -- of this name uses. Trap Runner is the card.
        ActivationRestriction.AfterBlockersDeclared -> Turn.afterBlockersDeclared gs
        -- CR 506.8c through CR 506.8g, the same extension to abilities that governs
        -- AfterBlockersDeclared above. Turn.duringCombatBefore says why it reads the
        -- phase rather than the combat record. Save Point.
        ActivationRestriction.DuringCombatBefore target -> Turn.duringCombatBefore target (TurnRegisters.phase (GameState.turn gs))
        -- CR 506.8a, 506.8d and 506.8e through CR 506.8g; Turn.beforeStep says why it
        -- reads the turn's log. Capricious Sorcerer and Mana Cache.
        ActivationRestriction.BeforeStep target -> Turn.beforeStep target gs
        -- CR 602.5's prohibition over a fact about the board rather than a window:
        -- Barbarian Ring's "Activate only if there are seven or more cards in your
        -- graveyard". Projection.fullView because nothing here is inside a layer fold
        -- and no object is missing -- Parun.Engine.Activatable.zoneAbilitiesOf takes the
        -- same view for ActivatedAbility.condition, for the same reason.
        --
        -- CR 109.5's "your" is `pid`, the same player every arm above answers "your"
        -- with, and CR 109.4a makes it the activating player on the mana path.
        --
        -- Nimbus Maze is the producer on that path -- "{T}: Add {W}. Activate only if
        -- you control an Island" -- and Parun.ManaSpec's Nimbus Maze group is what proves
        -- this arm gates both of CR 605.3a's windows.
        --
        -- Read against the board AFTER CR 601.2a's move (Game.withoutBeingCast): a
        -- cast gate asks this one step ahead of it, and the payment asks it after, so
        -- a condition over the zone the card leaves answers the same at both.
        -- data/scenarios/mana's Lys Alana Dignitary cases prove the refused offer and
        -- its Synthetic Hollow Spring cases the admitted one.
        ActivationRestriction.OnlyIf condition -> onlyIfHolds Map.empty pid srcId (Game.withoutBeingCast gs) condition
        -- CR 602.5b's counted rider, one of the two arms that read neither a window nor
        -- the board: has THIS ability of THIS object been activated fewer than `limit`
        -- times, EVER? CR 400.7 ends the memory with the incarnation
        -- (Object.newIncarnation), so a permanent that leaves and returns answers True
        -- again -- data/scenarios/activate's "CR 400.7 / 602.5b the permanent that returns
        -- may activate it again" is what proves it.
        --
        -- An object that is GONE answers True: CR 602.5b's restriction is a fact about
        -- an object, and Activatable.activatable has already required this one to be
        -- somewhere it offers abilities from.
        --
        -- CR 605.3a's mana window asks this too, off the ability
        -- Parun.Engine.Production.manaRoutesOfGiven carries onto the route -- Loot, the
        -- Pathfinder's "{G}, {T}: Add three mana of any one color", which
        -- data/scenarios/mana's Loot boards prove. Nothing is CR 305.6's intrinsic
        -- route alone, which prints no rider, so the answer below is unreachable rather
        -- than a claim about one.
        ActivationRestriction.TimesEver limit -> case ability of
          Nothing -> False
          Just this -> case Game.lookupObject srcId gs of
            Nothing -> True
            Just object -> unspent limit srcId this (Object.activatedOnce object) gs
        -- CR 602.5b's own example, the same question asked of THIS TURN: has this
        -- ability of this object been activated fewer than `limit` times since the
        -- turn began? The record is TurnRegisters.activatedThisTurn, which
        -- Engine.beginTurnOf clears -- so the reset is the turn handoff itself and
        -- nothing on the object survives it.
        --
        -- Nothing is CR 305.6's intrinsic route, which prints no rider, exactly as
        -- TimesEver above. No object is looked up: the record is keyed by the id, so a
        -- source that has left keeps whatever it spent until the turn ends, and
        -- Activatable.activatable has already required the source of an OFFER to be
        -- somewhere it offers abilities from.
        ActivationRestriction.TimesEachTurn limit -> case ability of
          Nothing -> False
          Just this -> unspent limit srcId this (spentThisTurn srcId gs) gs
        -- Goblin Bookie's "any time it makes sense": while a die is being
        -- rolled or a coin has just been flipped, or while a permanent is a die
        -- to reroll -- Pippa, Duchess of Dice's rulings let a Die creature be
        -- rerolled at any time -- and not with nothing to reroll
        -- (docs/decisions/whether-goblin-bookie-can-be-activated-with-nothing-to-reroll.md).
        ActivationRestriction.DuringThrow -> Maybe.isJust (Scratch.throwing (GameState.scratch gs)) || not (Foldable.null (Game.diceOnBattlefield gs))
        -- A payment rule, not a gate: Parun.Engine.Mana.admitsUnder spends only the
        -- mana it names (PaymentSubject.Activating's narrowing).
        ActivationRestriction.SpendOnly _ -> True
        -- Parun.Engine.Cost.confineX's, likewise no gate.
        ActivationRestriction.SpendOnlyOnX _ -> True
        -- CR 602.5e: the timing of an instant, which CR 304.5 reduces to holding
        -- priority. Every road that asks this board-reading gate is one where the
        -- activator holds it -- Engine.priorityLoop's offer, Activate.activateAbility
        -- -- and the payment windows CR 605.3a adds for a mana ability refuse the
        -- route before asking (`refusedMidPayment`), since no board fact tells a
        -- payment in progress apart.
        ActivationRestriction.InstantSpeed -> True

-- CR 601.3 / 602.5's "only if [a fact about the game]", asked of `srcId` with
-- `pid` as CR 109.5's "you", against the board each caller hands in: the
-- activation arm above the board after CR 601.2a's move, Parun.Engine.Cast's
-- CastingRestriction.OnlyIf the board before it. One evaluation, the board its
-- parameter.
--
-- CR 506.2: during combat a source that is not attacking still has a defending
-- player, and CR 508.5a has its controller choose one when several defend, so
-- the condition holds if it holds for any one of them they may choose
-- (Kjeldoran Guard, Arcum's Sleigh). An attacking source keeps its own (CR 508.5).
-- The scenarios data/scenarios/kjeldoran-guard-* and arcums-sleigh-* prove it.
--
-- Implementation-defined: with no defending player to choose, the role names
-- nobody.
onlyIfHolds :: Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> PlayerId.PlayerId -> ObjectId.ObjectId -> GameState.GameState -> Condition.Type.Condition -> Bool
onlyIfHolds aiming pid srcId board condition =
  let unaimed = Projection.sourceContext board (Just pid) srcId
      framed = if Map.null aiming then unaimed else Projection.framedBySlots board aiming unaimed
      holdsIn context = Condition.holds (Projection.fullView board) context board srcId condition
   in case Players.defendersToChoose pid board of
        designated@(_ : _) | Foldable.null (Filter.defendingPlayers framed) -> Foldable.any (\one -> holdsIn framed {Filter.defendingPlayers = [one]}) designated
        _ -> holdsIn framed

-- CR 602.5 under a grant relaxing one clause of a keyword's rider, every other
-- clause standing -- "You're still subject to any other restrictions", per
-- Leonin Shikari's ruling. Its "any time you could cast an instant" reads CR
-- 602.5d's sorcery-speed rider as CR 602.5e's; Birgi's "twice rather than once"
-- sets CR 602.5b's per-turn count, so a second grant adds nothing and none
-- lowers a count, as Oath of Teferi's ruling reads the same words. Wonder Man's
-- "an additional time" adds one to the once-only count, each grant its own
-- (docs/decisions/whether-two-an-additional-time-grants-stack.md), and
-- Elvish Refueler's "as though they haven't been activated" lifts it: Nothing.
-- Exhaustive, so a new clause is named here by -Werror.
relaxedBy :: RiderClause.RiderClause -> ActivationRestriction.ActivationRestriction -> Maybe ActivationRestriction.ActivationRestriction
relaxedBy clause restriction = case restriction of
  ActivationRestriction.SorcerySpeed -> case clause of
    RiderClause.InstantSpeed -> Just ActivationRestriction.InstantSpeed
    RiderClause.TimesEachTurn _ -> Just restriction
    RiderClause.AdditionalTime -> Just restriction
    RiderClause.AsThoughNotActivated -> Just restriction
  ActivationRestriction.DuringPhase _ -> Just restriction
  ActivationRestriction.DuringTurn _ -> Just restriction
  ActivationRestriction.AttackedThisStep -> Just restriction
  ActivationRestriction.AfterBlockersDeclared -> Just restriction
  ActivationRestriction.DuringCombatBefore _ -> Just restriction
  ActivationRestriction.BeforeStep _ -> Just restriction
  ActivationRestriction.OnlyIf _ -> Just restriction
  ActivationRestriction.TimesEver limit -> case clause of
    RiderClause.AdditionalTime -> Just (ActivationRestriction.TimesEver (limit + 1))
    RiderClause.AsThoughNotActivated -> Nothing
    RiderClause.InstantSpeed -> Just restriction
    RiderClause.TimesEachTurn _ -> Just restriction
  ActivationRestriction.TimesEachTurn limit -> case clause of
    RiderClause.InstantSpeed -> Just restriction
    RiderClause.TimesEachTurn raised -> Just (ActivationRestriction.TimesEachTurn (max limit raised))
    RiderClause.AdditionalTime -> Just restriction
    RiderClause.AsThoughNotActivated -> Just restriction
  ActivationRestriction.DuringThrow -> Just restriction
  ActivationRestriction.SpendOnly _ -> Just restriction
  ActivationRestriction.SpendOnlyOnX _ -> Just restriction
  ActivationRestriction.InstantSpeed -> Just restriction

-- CR 602.5: the ability's printed rider holds, or holds once every grant
-- reaching it has relaxed its clause. Each relaxation only widens, so applying
-- all of them at once admits whatever any subset would. `grants` is forced only
-- when the rider as printed refuses, so a board without one pays nothing for
-- them. Asked at both of CR 605.3a's windows: Parun.Engine.Activatable for an
-- ability the stack takes, Parun.Engine.Cost.manaActivations for a mana ability.
--
-- A grant's own "as long as" clause is its PlayerStaticAbility.condition, asked
-- by Parun.Engine.PlayerEffect.applying on this board. CR 702.177b's "haven't
-- begun to activate" therefore reads CR 602.2's log, which
-- Parun.Engine.Activate writes before the payment, so Loot, the Pathfinder's
-- exhaust mana ability is no longer granted once Elvish Refueler's has begun --
-- data/scenarios' elvish-refueler case proves it at the next priority.
riderOk :: PlayerId.PlayerId -> ObjectId.ObjectId -> Maybe (ActivatedAbility.ActivatedAbility Card.Card (GrantedAbility.GrantedAbility Card.Card)) -> [ActivationRestriction.ActivationRestriction] -> [RiderClause.RiderClause] -> GameState.GameState -> Bool
riderOk pid srcId ability printed grants gs =
  restrictionsOk pid srcId ability printed gs
    || ( not (Foldable.null grants)
           && restrictionsOk pid srcId ability (Maybe.mapMaybe (\r -> Foldable.foldlM (flip relaxedBy) r grants) printed) gs
       )

-- CR 602.5b / 602.5c: does `srcId` bear a copy of `this` activated fewer than
-- `limit` times? Each identically worded copy (CR 113.2c) is its own ability to
-- a restriction on its use, so the counted spends are compared with `limit`
-- times the copies the source now bears. At least one copy, so an ability no
-- projection lists (a rule-702 minted one, off the battlefield) keeps the plain
-- "fewer than `limit`" reading. The projection is asked only once `limit` is
-- spent.
--
-- Keyed by the ability as printed and the acquisition it came with
-- (Projection.activatedAbilityKey), since a text change rewrites an ability's
-- words, not which ability it is (CR 612.1), and an ability copied again is a new
-- one (Lazav, the Multifarious' ruling of 2018-10-05).
--
-- A grant of a rider ability is named for its granter (Binding.acquiredFrom),
-- so a twin from another granter or card is unequal and counted apart;
-- data/scenarios/touch-of-vitae-a-second-casting-grants-an-unspent-untap.json
-- proves it. Parun.ActivateSpec's "CR 602.5c two Gliding Licids give the Locus
-- two once-each-turn animate abilities" proves the per-turn record. The count
-- is a REGRESSION FENCE: it is reached only by equal instances one granter or
-- one printing repeats, and no card in data/cards/ grants a rider ability twice
-- from one source.
unspent :: Natural.Natural -> ObjectId.ObjectId -> ActivatedAbility.ActivatedAbility Card.Card (GrantedAbility.GrantedAbility Card.Card) -> Map.Map (Acquisition.Acquisition, ActivatedAbility.ActivatedAbility Card.Card (GrantedAbility.GrantedAbility Card.Card)) Natural.Natural -> GameState.GameState -> Bool
unspent limit srcId this spent gs = case Map.findWithDefault 0 (Projection.activatedAbilityKey srcId gs this) spent of
  n
    | n < limit -> True
    | otherwise -> n < limit * max 1 (List.genericLength (filter (== this) (Projection.abilitiesOf srcId gs)))

-- CR 602.5b: how many more times the counted riders let `ability` of `srcId`
-- be activated, each grant reaching it relaxing them as `riderOk` does, or
-- Nothing where no counted rider stands. Exact where `unspent` answers only
-- whether one is left: Parun.Engine.Cost.manaActivationsOn caps a mana
-- ability's repeats with it, which data/scenarios/
-- ronin-shadow-stalker-makes-mana-once-so-offers-no-three-mana-equipment.json
-- proves. No relaxation adds a counted rider, so `grants` is forced only where
-- one is printed.
activationsLeft :: ObjectId.ObjectId -> Maybe (ActivatedAbility.ActivatedAbility Card.Card (GrantedAbility.GrantedAbility Card.Card)) -> [ActivationRestriction.ActivationRestriction] -> [RiderClause.RiderClause] -> GameState.GameState -> Maybe Natural.Natural
activationsLeft srcId ability printed grants gs =
  let counted restriction = case restriction of
        ActivationRestriction.TimesEver _ -> True
        ActivationRestriction.TimesEachTurn _ -> True
        _ -> False
   in case ability of
        Just this
          | Foldable.any counted printed ->
              let standing = if Foldable.null grants then printed else Maybe.mapMaybe (\r -> Foldable.foldlM (flip relaxedBy) r grants) printed
                  leftUnder restriction = case restriction of
                    ActivationRestriction.TimesEver limit -> fmap (\object -> timesLeft limit srcId this (Object.activatedOnce object) gs) (Game.lookupObject srcId gs)
                    ActivationRestriction.TimesEachTurn limit -> Just (timesLeft limit srcId this (spentThisTurn srcId gs) gs)
                    _ -> Nothing
               in case Maybe.mapMaybe leftUnder standing of
                    [] -> Nothing
                    lefts -> Just (Foldable.minimum lefts)
        _ -> Nothing

-- `unspent`'s count rather than its answer: `limit` times the copies the source
-- bears, less those spent.
timesLeft :: Natural.Natural -> ObjectId.ObjectId -> ActivatedAbility.ActivatedAbility Card.Card (GrantedAbility.GrantedAbility Card.Card) -> Map.Map (Acquisition.Acquisition, ActivatedAbility.ActivatedAbility Card.Card (GrantedAbility.GrantedAbility Card.Card)) Natural.Natural -> GameState.GameState -> Natural.Natural
timesLeft limit srcId this spent gs =
  let used = Map.findWithDefault 0 (Projection.activatedAbilityKey srcId gs this) spent
      allowed = limit * max 1 (List.genericLength (filter (== this) (Projection.abilitiesOf srcId gs)))
   in if used >= allowed then 0 else allowed - used

-- CR 602.5b: this turn's activations of each of `srcId`'s counted abilities.
spentThisTurn :: ObjectId.ObjectId -> GameState.GameState -> Map.Map (Acquisition.Acquisition, ActivatedAbility.ActivatedAbility Card.Card (GrantedAbility.GrantedAbility Card.Card)) Natural.Natural
spentThisTurn srcId gs = Map.findWithDefault Map.empty srcId (Turn.keyedThisTurn (Map.unionWith (+)) TurnRegisters.activatedThisTurn gs)

-- CR 602.5b: record that THIS ability of this source has now been activated,
-- for whichever counted rider it prints. The writer both readers above are
-- served from, so the two roads to an activation cannot disagree:
-- Parun.Engine.Activate.activateAbility for an ability CR 602.2a puts on the
-- stack, and Parun.Engine.Cost.tapForManaWith for one CR 605.3b keeps off it.
--
-- Only for an ability that PRINTS the rider, so nothing else grows either store,
-- and only after the payment was made -- every rejecting path restores the state
-- it started from, so no refused activation leaves a record behind.
--
-- The per-GAME store is on the source object, which CR 602.5b names ("continues
-- to apply to that object") and CR 400.7 then forgets for free; Map.adjust is a
-- no-op when the cost sacrificed it, and that is right. The per-TURN store is
-- TurnRegisters.activatedThisTurn, cleared at the handoff (Engine.beginTurnOf), and
-- an entry for a source the cost sacrificed is kept rather than dropped: object
-- ids are not reused, so it can name nothing else before the turn ends.
recordActivation :: ObjectId.ObjectId -> ActivatedAbility.ActivatedAbility Card.Card (GrantedAbility.GrantedAbility Card.Card) -> GameState.GameState -> GameState.GameState
recordActivation srcId ability gs =
  let key = Projection.activatedAbilityKey srcId gs ability
      perGameLimited r = case r of
        ActivationRestriction.TimesEver _ -> True
        _ -> False
      perTurnLimited r = case r of
        ActivationRestriction.TimesEachTurn _ -> True
        _ -> False
      perGame g =
        g {GameState.objects = Map.adjust (\o -> o {Object.activatedOnce = Map.insertWith (+) key 1 (Object.activatedOnce o)}) srcId (GameState.objects g)}
      perTurn g =
        g
          { GameState.turn =
              (GameState.turn g)
                { TurnRegisters.activatedThisTurn = Map.insertWith (Map.unionWith (+)) srcId (Map.singleton key 1) (TurnRegisters.activatedThisTurn (GameState.turn g))
                }
          }
   in (if Foldable.any perTurnLimited (Keyword.restrictionsOf ability) then perTurn else id)
        ((if Foldable.any perGameLimited (Keyword.restrictionsOf ability) then perGame else id) gs)

-- CR 602.2: log that `pid` began activating an ability of `srcId` aimed at
-- `targets`, for Parun.Types.CostModifier.onlyNth,
-- Parun.Types.Quantity.TimesHappened and Parun.Types.Quantity.ActivationsThisTurn
-- to count. The source and targets are
-- snapshotted off `asOf`, the board the activation began on, so
-- a cost that sacrificed the source still leaves it recorded as it was.
--
-- Every activation, of every kind, from all three roads: Parun.Engine.Activate's
-- stack ability, Parun.Engine.Cost's mana ability and Parun.Engine.Resolve.Effect's
-- mid-roll one. Initiates of the Ebon Hand observes the mana road. The mid-roll
-- one is a regression fence: Professor Hojo, the one first-limited reducer in
-- data/cards/, names a target, which that road's abilities don't have.
logActivation :: GameState.GameState -> PlayerId.PlayerId -> ObjectId.ObjectId -> Maybe (ActivatedAbility.ActivatedAbility Card.Card (GrantedAbility.GrantedAbility Card.Card)) -> AbilityKind.AbilityKind -> Set.Set ObjectId.ObjectId -> GameState.GameState -> GameState.GameState
logActivation asOf pid srcId ability kind targets gs =
  let logged source =
        PastActivation.MkPastActivation
          { PastActivation.activator = pid,
            PastActivation.source = source,
            PastActivation.ability = ability,
            PastActivation.kind = kind,
            PastActivation.targets = Maybe.mapMaybe (\oid -> Projection.objectSnapshot oid asOf) (Set.toList targets),
            PastActivation.loggedAt = Bookkeeping.nextEventGroup (GameState.bookkeeping gs)
          }
   in case Projection.objectSnapshot srcId asOf of
        Nothing -> gs
        Just source ->
          gs
            { GameState.turn =
                (GameState.turn gs)
                  { TurnRegisters.activationsThisTurn = TurnRegisters.activationsThisTurn (GameState.turn gs) |> logged source
                  }
            }

-- CR 307.5's empty-stack conjunct asked ABOUT THE RIDER rather than about the
-- board: does this clause need an empty stack to be met?
--
-- What wants it is a gate asked one step AHEAD of a payment. CR 601.2a puts the
-- spell on the stack and CR 602.2a the ability, both BEFORE CR 601.2f-h totals
-- and pays the cost, so no such payment ever has an empty stack -- and a gate
-- reading TurnRegisters.stack would read the stack of the wrong moment and count a
-- source the payment cannot use (#2005). Parun.Engine.Cost.stackedManaActivations
-- is the one caller; `restrictionMet` above is what asks the board at the payment
-- itself, and the two agree because the move between them is exactly the fact
-- this reports.
--
-- SorcerySpeed alone, and the window arms are not a default: each of them reads
-- a phase, a turn, the steps begun this turn or a combat record, and CR 500.12
-- puts no game event between the gate and the payment while CR 601.2a's move
-- changes no phase and begins no step -- so their two windows agree already
-- (riderWindowSpec's pair in Parun.ManaSpec is that argument for the phase axis).
-- The arms below that read no window say for themselves why each answers False
-- without that argument.
needsEmptyStack :: ActivationRestriction.ActivationRestriction -> Bool
needsEmptyStack restriction = case restriction of
  ActivationRestriction.SorcerySpeed -> True
  ActivationRestriction.DuringPhase _ -> False
  ActivationRestriction.DuringTurn _ -> False
  ActivationRestriction.AttackedThisStep -> False
  ActivationRestriction.AfterBlockersDeclared -> False
  ActivationRestriction.DuringCombatBefore _ -> False
  ActivationRestriction.BeforeStep _ -> False
  -- A board condition reads no stack, so the empty-stack question is not its
  -- question. What CR 601.2a's move does to the zone the card leaves,
  -- `restrictionMet` reads for itself (Game.withoutBeingCast).
  ActivationRestriction.OnlyIf _ -> False
  -- A record of past activations reads no stack either, and CR 601.2a's and CR
  -- 602.2a's move cannot write one: nothing is spent until the payment
  -- `restrictionsOk` gates.
  ActivationRestriction.TimesEver _ -> False
  -- The same record, timed per turn, and the same argument: CR 601.2a's and CR
  -- 602.2a's move ends no turn and spends no activation.
  ActivationRestriction.TimesEachTurn _ -> False
  -- A die roll's modification step opens inside a resolution, never at a
  -- payment's gate, and CR 601.2a's move takes no die off the battlefield, so
  -- no move between the two can close it.
  ActivationRestriction.DuringThrow -> False
  ActivationRestriction.SpendOnly _ -> False
  ActivationRestriction.SpendOnlyOnX _ -> False
  -- Not a stack question: `refusedMidPayment` is how the payment windows ask.
  ActivationRestriction.InstantSpeed -> False

-- CR 601.2a: does this rider read the board after the move that puts a cast on
-- the stack (Game.withoutBeingCast), where a cast's gate asks it one step
-- ahead of the move? `restrictionMet` is the reader; Cost.castMoveQuiet asks
-- it of every route a cast's supply sweep could reach.
readsCastMove :: ActivationRestriction.ActivationRestriction -> Bool
readsCastMove restriction = case restriction of
  ActivationRestriction.OnlyIf _ -> True
  ActivationRestriction.SorcerySpeed -> False
  ActivationRestriction.InstantSpeed -> False
  ActivationRestriction.DuringPhase _ -> False
  ActivationRestriction.DuringTurn _ -> False
  ActivationRestriction.AttackedThisStep -> False
  ActivationRestriction.AfterBlockersDeclared -> False
  ActivationRestriction.DuringCombatBefore _ -> False
  ActivationRestriction.BeforeStep _ -> False
  ActivationRestriction.TimesEver _ -> False
  ActivationRestriction.TimesEachTurn _ -> False
  ActivationRestriction.DuringThrow -> False
  ActivationRestriction.SpendOnly _ -> False
  ActivationRestriction.SpendOnlyOnX _ -> False

-- CR 602.5e / 605.3a: may a mana ability with this rider NOT be activated inside
-- a payment? "Activate only as an instant" keeps it to the priority window, so a
-- source whose route prints it is no source while a spell is being cast, an
-- ability activated, or a resolution cost paid (Rhystic Cave's ruling).
--
-- A classification, needsEmptyStack's posture: Parun.Engine.Cost asks it of the
-- rider at both of a payment's gates -- the supply the offer counts
-- (Cost.stackedManaActivations) and the window itself (Cost.midPayment) --
-- because nothing on the board says a payment is in progress.
refusedMidPayment :: ActivationRestriction.ActivationRestriction -> Bool
refusedMidPayment restriction = case restriction of
  ActivationRestriction.InstantSpeed -> True
  ActivationRestriction.SorcerySpeed -> False
  ActivationRestriction.DuringPhase _ -> False
  ActivationRestriction.DuringTurn _ -> False
  ActivationRestriction.AttackedThisStep -> False
  ActivationRestriction.AfterBlockersDeclared -> False
  ActivationRestriction.DuringCombatBefore _ -> False
  ActivationRestriction.BeforeStep _ -> False
  ActivationRestriction.OnlyIf _ -> False
  ActivationRestriction.TimesEver _ -> False
  ActivationRestriction.TimesEachTurn _ -> False
  ActivationRestriction.DuringThrow -> False
  ActivationRestriction.SpendOnly _ -> False
  ActivationRestriction.SpendOnlyOnX _ -> False

-- The mana an activation under these restrictions may spend
-- (PaymentSubject.Activating): every SpendOnly's narrowing, intersected, and
-- SpendOnlyOnX's confinement of the X beside it.
spendable :: ObjectId.ObjectId -> [ActivationRestriction.ActivationRestriction] -> GameState.GameState -> ManaNarrowing.ManaNarrowing
spendable srcId restrictions gs =
  let specifications = do
        ActivationRestriction.SpendOnly specified <- restrictions
        pure specified
      confinements = do
        ActivationRestriction.SpendOnlyOnX confinement <- restrictions
        pure confinement
   in (narrowingOfAll srcId specifications gs) {ManaNarrowing.onX = Maybe.listToMaybe confinements}

-- CR 601.2h / 602.2b: the mana every one of `srcId`'s spend rules admits, their
-- narrowings intersected.
narrowingOfAll :: ObjectId.ObjectId -> [ManaSpecification.ManaSpecification] -> GameState.GameState -> ManaNarrowing.ManaNarrowing
narrowingOfAll srcId specifications gs =
  let narrowings = fmap (\specified -> narrowingFor srcId specified gs) specifications
      types = case Maybe.mapMaybe ManaNarrowing.types narrowings of
        [] -> Nothing
        first : rest -> Just (Foldable.foldl' Set.intersection first rest)
   in ManaNarrowing.none {ManaNarrowing.types = types, ManaNarrowing.tags = Set.unions (fmap ManaNarrowing.tags narrowings)}

-- CR 601.2h / 602.2b: the mana one spend rule of `srcId`'s admits. A chosen
-- colour is the source's (CR 607.2d), read through CR 608.2h's last known
-- information.
narrowingFor :: ObjectId.ObjectId -> ManaSpecification.ManaSpecification -> GameState.GameState -> ManaNarrowing.ManaNarrowing
narrowingFor srcId specified gs =
  let ofTypes types = ManaNarrowing.none {ManaNarrowing.types = Just types}
   in case specified of
        ManaSpecification.AnyMana -> ManaNarrowing.none
        ManaSpecification.ChosenColor -> ofTypes (Set.map ManaType.Colored (Maybe.fromMaybe Set.empty (Game.choiceWithLastKnown Chosen.Colors (Game.acquisitionOf srcId gs) srcId gs)))
        ManaSpecification.OfType manaType -> ofTypes (Set.singleton manaType)
        ManaSpecification.ProducedBy tags -> ManaNarrowing.none {ManaNarrowing.tags = tags}
        ManaSpecification.NoMana -> ofTypes Set.empty
