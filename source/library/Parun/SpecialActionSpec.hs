{-# LANGUAGE GADTs #-}
{-# LANGUAGE RankNTypes #-}
{-# LANGUAGE Safe #-}
{-# OPTIONS_GHC -O0 #-}

-- Covers CR 116.2e and CR 116.2d end to end, on BOTH axes an ability can be
-- aimed on -- a player (Leonin Arbiter, Damping Engine) and an object (Volrath's
-- Curse): Parun.Types.SpecialAction and the
-- Parun.Types.Face.specialActions field that carries both, Parun.Engine.Action's
-- discardableCards and Parun.Engine.Ignore's ignorable with the actions they
-- offer, and Parun.Engine.Engine's arms for them. CR 116.3 -- "if a player takes
-- a special action, that player receives priority afterward" -- is asserted here
-- ONCE for the whole family, see #875; the CR 116.2b, CR 116.2d and CR 116.2m arms
-- retain priority the same way and are not separately re-asserted.
--
-- CR 116.2k's plot (Djinn of Fool's Fall, and from a library under CR 702.170f
-- with Fblthp, Lost on the Range) and CR 116.2h's foretell (Augury Raven) are
-- covered here too, each with its own board: the three windows rule
-- 116.2 states -- any priority, the owner's own turn, and sorcery speed -- are
-- what the groups' offer cases tell apart.
--
-- CR 116.2f's suspend (Rift Bolt) is here too, on its own board: its window is a
-- FOURTH shape -- the card's own castability, which is what CR 116.2f states
-- instead of a phase -- and CR 702.62's other two abilities ride the same board,
-- since the countdown and the free play are what the exile was for. Rule
-- 702.62a's last sentence -- the haste -- is a second suspend board (Durkwood
-- Baloth), because what it needs is a creature and a combat rather than a
-- countdown.
--
-- CR 702.170c's OTHER route to a plotted card -- an effect rather than the
-- special action (Kellan Joins Up, Parun.Types.Effect's MakePlotted) -- is here
-- for the same reason: it lands on Parun.Engine.Plot.becomePlotted beside CR
-- 116.2k's, and the two are asserted against the same rule 702.170d readings.
--
-- Circling Vultures (WTH 64) is the fixture and the only producer there can be:
-- CR 116.2e names it, so the row is closed at one card. Its upkeep ability is
-- not here -- that clause is CR 406.2's cost component, whose gate-card cases
-- live beside the other components in Parun.CostSpec.
--
-- THE BOARD SHAPE that makes the offer case discriminating: alice holds three
-- cards -- the Vultures, a Doomed Traveler and a Mountain -- on BOB's turn with
-- a spell on the stack. The Traveler is the negative control (a hand card with
-- no special action of its own, so an implementation that offered the discard
-- for every hand card fails), and the Mountain is the timing control (CR
-- 116.2a's land play is refused in this window, so an implementation that
-- copied CR 116.2a's or CR 116.2m's sorcery-speed gate onto CR 116.2e fails
-- while the Traveler case still passes).
--
-- WHAT MAKES CR 116.3 discriminating: CR 117.3a gives the ACTIVE player
-- priority at the loop's entry, so bob is asked first and passes before alice
-- acts. That standing pass is why the arm's `passes = 0` is
-- observable at all -- without it the reset would be a no-op and the assertion
-- would hold whether or not the arm restarted the count.
module Parun.SpecialActionSpec where

import qualified Control.Monad.Trans.State.Strict as State
import qualified Data.Foldable as Foldable
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Numeric.Natural as Natural
import qualified Parun.Engine.Action as Action
import qualified Parun.Engine.Engine as Engine
import qualified Parun.Engine.Game as Game
import qualified Parun.Engine.Ignore as Ignore
import qualified Parun.Engine.Setup as Setup
import qualified Parun.Engine.Stack as Stack
import qualified Parun.Registry as Registry
import qualified Parun.Spec as Spec
import qualified Parun.Support as S
import qualified Parun.Types.AbilityName as AbilityName
import qualified Parun.Types.Action as Action.Type
import qualified Parun.Types.BeginningStep as BeginningStep
import qualified Parun.Types.Color as Color
import qualified Parun.Types.Cost as Cost
import qualified Parun.Types.CounterKind as CounterKind
import qualified Parun.Types.Facing as Facing
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.ManaCost as ManaCost
import qualified Parun.Types.ManaSymbol as ManaSymbol
import qualified Parun.Types.ManaType as ManaType
import qualified Parun.Types.Object as Object
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.OptionalDecision as OptionalDecision
import qualified Parun.Types.Phase as Phase
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.Printing as Printing
import qualified Parun.Types.Prompt as Prompt
import qualified Parun.Types.Recipient as Recipient
import qualified Parun.Types.TurnRegisters as TurnRegisters
import qualified Parun.Types.Zone as Zone

-- bob's turn with a spell on the stack, alice holding the Vultures, a Doomed
-- Traveler and a Mountain. `priority` is set for the cases that ask
-- Parun.Engine.Action.legalActions directly; the ones that run the priority loop
-- have it overwritten at entry, where CR 117.3a hands priority to the active
-- player.
board ::
  Printing.Printing ->
  Printing.Printing ->
  Printing.Printing ->
  Printing.Printing ->
  (ObjectId.ObjectId, ObjectId.ObjectId, GameState.GameState)
board vultures traveler mountain bolt =
  let (vulturesId, gs1) = S.addHandCard vultures S.alice (Setup.emptyGame S.bothPlayers)
      (travelerId, gs2) = S.addHandCard traveler S.alice gs1
      (_, gs3) = S.addHandCard mountain S.alice gs2
      (_, gs4) = S.spellOnStack bolt S.bob gs3
   in ( vulturesId,
        travelerId,
        gs4
          { GameState.turn =
              (GameState.turn gs4)
                { TurnRegisters.activePlayer = S.bob,
                  TurnRegisters.phase = Phase.PrecombatMain,
                  TurnRegisters.priority = Just S.alice
                }
          }
      )

-- Synthetic Warden of Divided Edicts names ONE of its two player abilities. Its
-- "players can't play lands" names none, which is what makes the two readings of
-- CR 116.2d disagree observably.
creatureBan :: AbilityName.AbilityName
creatureBan = AbilityName.MkAbilityName (Text.pack "creature ban")

isPlay :: Action.Type.Action -> Bool
isPlay action = case action of
  Action.Type.Play {} -> True
  Action.Type.Pass -> False
  Action.Type.Cast {} -> False
  Action.Type.Activate _ _ -> False
  Action.Type.TurnFaceUp {} -> False
  Action.Type.Unlock _ _ -> False
  Action.Type.DiscardFromHand _ -> False
  Action.Type.PerformAsASorcery _ -> False
  Action.Type.TurnConspiracyFaceUp _ -> False
  Action.Type.Plot {} -> False
  Action.Type.Foretell _ -> False
  Action.Type.Suspend _ -> False
  Action.Type.PutCompanionIntoHand -> False
  Action.Type.RollPlanarDie -> False
  Action.Type.RepeatPass -> False
  Action.Type.PassUntilEmpty -> False
  Action.Type.RerollShownDie _ _ -> False
  Action.Type.Ignore _ _ -> False
  Action.Type.EndEffect {} -> False
  Action.Type.MakeLaterPayment {} -> False
  Action.Type.PayLifeForMana _ _ -> False
  Action.Type.ActivateManaAbility _ -> False

-- Take the named action the first time it is offered and pass ever after,
-- recording which player each ChooseAction prompt went to. That record is what
-- CR 116.3 is asserted on, since who is asked next is the only thing a game
-- observes about who holds priority.
type Log = State.State [PlayerId.PlayerId]

takeThenPass :: Action.Type.Action -> (forall r. Prompt.Prompt r -> Log r)
takeThenPass wanted prompt = case prompt of
  Prompt.ChooseAction _ pid actions -> do
    State.modify' (<> [pid])
    pure (if Foldable.elem wanted actions then wanted else Action.Type.Pass)
  _ -> pure (S.identityAnswer prompt)

-- Is this the offer to play THAT card as a land? Written out rather than reusing
-- isPlay above, which asks only about the operation.
playing :: ObjectId.ObjectId -> Action.Type.Action -> Bool
playing wanted action = case action of
  Action.Type.Play oid _ -> oid == wanted
  Action.Type.Pass -> False
  Action.Type.Cast {} -> False
  Action.Type.Activate _ _ -> False
  Action.Type.TurnFaceUp {} -> False
  Action.Type.Unlock _ _ -> False
  Action.Type.DiscardFromHand _ -> False
  Action.Type.PerformAsASorcery _ -> False
  Action.Type.TurnConspiracyFaceUp _ -> False
  Action.Type.Plot {} -> False
  Action.Type.Foretell _ -> False
  Action.Type.Suspend _ -> False
  Action.Type.PutCompanionIntoHand -> False
  Action.Type.RollPlanarDie -> False
  Action.Type.RepeatPass -> False
  Action.Type.PassUntilEmpty -> False
  Action.Type.RerollShownDie _ _ -> False
  Action.Type.Ignore _ _ -> False
  Action.Type.EndEffect {} -> False
  Action.Type.MakeLaterPayment {} -> False
  Action.Type.PayLifeForMana _ _ -> False
  Action.Type.ActivateManaAbility _ -> False

-- Is this the offer to cast THAT card face up?
casting :: ObjectId.ObjectId -> Action.Type.Action -> Bool
casting wanted action = case action of
  Action.Type.Cast oid _ facing -> oid == wanted && facing == Facing.FaceUp
  Action.Type.Play _ _ -> False
  Action.Type.Pass -> False
  Action.Type.Activate _ _ -> False
  Action.Type.TurnFaceUp {} -> False
  Action.Type.Unlock _ _ -> False
  Action.Type.DiscardFromHand _ -> False
  Action.Type.PerformAsASorcery _ -> False
  Action.Type.TurnConspiracyFaceUp _ -> False
  Action.Type.Plot {} -> False
  Action.Type.Foretell _ -> False
  Action.Type.Suspend _ -> False
  Action.Type.PutCompanionIntoHand -> False
  Action.Type.RollPlanarDie -> False
  Action.Type.RepeatPass -> False
  Action.Type.PassUntilEmpty -> False
  Action.Type.RerollShownDie _ _ -> False
  Action.Type.Ignore _ _ -> False
  Action.Type.EndEffect {} -> False
  Action.Type.MakeLaterPayment {} -> False
  Action.Type.PayLifeForMana _ _ -> False
  Action.Type.ActivateManaAbility _ -> False

-- Pays CR 116.2d's cost by sacrificing the NAMED permanent, and answers every
-- other prompt as the identity does.
--
-- The victim is PINNED, and that is load-bearing rather than tidy. All four of
-- alice's permanents are legal sacrifices, the Engine among them, so an answerer
-- that took the first candidate could pay by sacrificing the Engine itself --
-- which lifts the prohibition through CR 604.2 instead of through CR 116.2d and
-- leaves every assertion below passing for the wrong reason.
--
-- S.identityAnswer DECLINES a sacrifice, so this arm is also what makes the
-- payment happen at all: without it Cost.pay reports Unpaid and Ignore.ignore
-- restores the board.
sacrificing :: ObjectId.ObjectId -> (forall r. Prompt.Prompt r -> r)
sacrificing victim prompt = case prompt of
  Prompt.ChooseSacrifices {} -> Set.singleton victim
  _ -> S.identityAnswer prompt

-- Synthetic Warden of Divided Edicts on bob's precombat main. alice controls the
-- Warden and three Forests; bob controls four and holds a Forest, a Woodland
-- Changeling and a Rampant Growth.
--
-- WHAT MAKES THE TWO READINGS DISAGREE: the Warden prints two unrelated player
-- abilities and grants the ignore on ONE of them by name -- "your opponents
-- can't cast creature spells" carries the name, "players can't play lands" does
-- not. So alice is reached by the permanent but not by the named ability, and a
-- payment that lifted the permanent would lift a land ban the deal never
-- mentioned.
--
-- THE SEATS ARE ASYMMETRIC on purpose: the named ability's scope is Opponents, so
-- alice (its controller) is outside it while bob is inside, and every seat
-- controls a permanent so the sacrifice is payable at both -- which leaves CR
-- 116.2d's own WHO as the only conjunct that can separate them.
--
-- The Growth is the cost control and shares the Changeling's exact {1}{G} off the
-- same Forests: the Warden stops creature spells only, so a sorcery must stay
-- castable on every board here.
--
-- Taking the permanent to place as an argument is what gives the land-play
-- assertions their pair: passing a vanilla creature builds the same board with
-- nothing prohibiting anything.
wardenBoard ::
  Printing.Printing ->
  Printing.Printing ->
  Printing.Printing ->
  Printing.Printing ->
  (ObjectId.ObjectId, ObjectId.ObjectId, ObjectId.ObjectId, ObjectId.ObjectId, ObjectId.ObjectId, ObjectId.ObjectId, GameState.GameState)
wardenBoard warden forest changeling growth =
  let (wardenId, gs1) = S.addPermanent warden S.alice (S.landsInPlay forest 3)
      (victimId, gs2) = S.addPermanent forest S.bob gs1
      (_, gs3) = S.addPermanent forest S.bob gs2
      (_, gs4) = S.addPermanent forest S.bob gs3
      (_, gs5) = S.addPermanent forest S.bob gs4
      (aliceForestId, gs6) = S.addHandCard forest S.alice gs5
      (bobForestId, gs7) = S.addHandCard forest S.bob gs6
      (changelingId, gs8) = S.addHandCard changeling S.bob gs7
      (growthId, gs9) = S.addHandCard growth S.bob gs8
   in ( wardenId,
        victimId,
        aliceForestId,
        bobForestId,
        changelingId,
        growthId,
        gs9
          { GameState.turn =
              (GameState.turn gs9)
                { TurnRegisters.activePlayer = S.bob,
                  TurnRegisters.phase = Phase.PrecombatMain,
                  TurnRegisters.priority = Just S.bob
                }
          }
      )

-- The one exiled card on the board, and the assertion that there is exactly one:
-- CR 400.7 mints a new object as the card leaves the hand, so no test can name
-- the exiled incarnation by the id it plotted.
soleExile :: GameState.GameState -> Maybe ObjectId.ObjectId
soleExile gs = case Set.toList (GameState.exile gs) of
  [oid] -> Just oid
  _ -> Nothing

-- The plot actions on offer for one card.
plotsOf :: ObjectId.ObjectId -> [Action.Type.Action] -> [Action.Type.Action]
plotsOf oid = filter (\action -> case action of Action.Type.Plot target _ -> target == oid; _ -> False)

-- THE PROVING TEST for a card's every plot cost. Synthetic Twice-Wanted Outlaw
-- {2}{R} prints Plot {R} and Plot {U}. One land per board, a Mountain or an
-- Island, so each pays exactly one of the two and neither cost dominates; the
-- plotted exile is read first, since it is the behaviour.
twiceWanted :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> n ()
twiceWanted s registry = Spec.describe s "CR 702.170a Synthetic Twice-Wanted Outlaw" $ do
  Spec.it s "either printed plot cost buys the action" $ do
    mountain <- S.printingOf s registry "Mountain"
    island <- S.printingOf s registry "Island"
    outlaw <- S.printingOf s registry "Synthetic Twice-Wanted Outlaw"
    let costOf color = Cost.MkCost (Just (ManaCost.MkManaCost [ManaSymbol.OfType (ManaType.Colored color)])) []
        boardOf lands = case S.addHandCard outlaw S.alice (Foldable.foldl' (\g land -> snd (S.addPermanent land S.alice g)) (S.landsInPlay mountain 0) lands) of
          (oid, g) ->
            ( oid,
              g
                { GameState.turn =
                    (GameState.turn g)
                      { TurnRegisters.activePlayer = S.alice,
                        TurnRegisters.phase = Phase.PrecombatMain,
                        TurnRegisters.priority = Just S.alice
                      }
                }
            )
        plottedFor land color =
          let (oid, gs) = boardOf [land]
           in snd (State.evalState (Engine.runGame (takeThenPass (Action.Type.Plot oid (costOf color))) gs Engine.priorityLoop) [])
        isPlotted gs = Maybe.isJust (Object.plotted =<< (\oid -> Game.lookupObject oid gs) =<< soleExile gs)
        onMountain = plottedFor mountain Color.Red
        onIsland = plottedFor island Color.Blue
        (bothId, both) = boardOf [mountain, island]
    Spec.assertBool s (isPlotted onMountain) "CR 702.170a a Mountain plots it for {R}"
    Spec.assertBool s (isPlotted onIsland) "CR 702.170a an Island plots it for {U}"
    Spec.assertEqWith s "the Mountain paid" (S.tappedCount S.alice onMountain) 1
    Spec.assertEqWith s "the Island paid" (S.tappedCount S.alice onIsland) 1
    Spec.assertBool
      s
      (Foldable.all (\x -> Foldable.elem x (plotsOf bothId (Action.legalActions S.alice both))) [Action.Type.Plot bothId (costOf Color.Red), Action.Type.Plot bothId (costOf Color.Blue)])
      "with both lands, both actions are offered"

-- THE PROVING TEST for a card's every foretell cost, CR 702.143a's "any foretell
-- cost it has". Synthetic Twice-Foretold Omen {3}{U} prints Foretell {1}{U} and
-- Foretell {R} and draws two. Two Islands pay CR 116.2h's {2}; on the later turn
-- a Mountain alone, or two Islands alone, pay exactly one foretell cost. The
-- draw is read first, since it is the behaviour.
twiceForetold :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> n ()
twiceForetold s registry = Spec.describe s "CR 702.143a Synthetic Twice-Foretold Omen" $ do
  Spec.it s "a foretold card is cast for either printed foretell cost" $ do
    island <- S.printingOf s registry "Island"
    mountain <- S.printingOf s registry "Mountain"
    traveler <- S.printingOf s registry "Doomed Traveler"
    omen <- S.printingOf s registry "Synthetic Twice-Foretold Omen"
    let (omenId, gs0) = S.addHandCard omen S.alice (S.landsInPlay island 2)
        gs =
          (stockLibraries traveler gs0)
            { GameState.turn =
                (GameState.turn (stockLibraries traveler gs0))
                  { TurnRegisters.activePlayer = S.alice,
                    TurnRegisters.phase = Phase.PrecombatMain,
                    TurnRegisters.priority = Just S.alice
                  }
            }
        after = snd (State.evalState (Engine.runGame (takeThenPass (Action.Type.Foretell omenId)) gs Engine.priorityLoop) [])
        later =
          after
            { GameState.turn =
                (GameState.turn after)
                  { TurnRegisters.turnNumber = TurnRegisters.turnNumber (GameState.turn after) + 1
                  }
            }
        withLands = Foldable.foldl' (\g land -> snd (S.addPermanent land S.alice g)) later
    case soleExile after of
      Nothing -> Spec.assertFailure s "the Omen was not foretold"
      Just exiledId -> do
        let castOn lands =
              let landed = withLands lands
               in (landed, S.runPure S.castAnswer landed (S.cast S.alice exiledId >> Stack.resolveTop))
            drew (landed, resolved) = S.handSize S.alice resolved - S.handSize S.alice landed
            red = castOn [mountain]
            blue = castOn [island, island]
        Spec.assertEqWith s "CR 702.143a a Mountain casts it for {R}, and it draws two" (drew red) 2
        Spec.assertEqWith s "CR 702.143a two Islands cast it for {1}{U}, and it draws two" (drew blue) 2
        Spec.assertEqWith s "{2} for the action, {R} for the cast" (S.tappedCount S.alice (snd red)) 3
        Spec.assertEqWith s "{2} for the action, {1}{U} for the cast" (S.tappedCount S.alice (snd blue)) 4

-- Run whole steps until the board reaches `stop`, or the game ends. Bounded so a
-- bug cannot loop forever; Parun.TurnSpec's runTurn is the same shape one turn
-- wide.
runUntil :: (forall r. Prompt.Prompt r -> r) -> (GameState.GameState -> Bool) -> GameState.GameState -> GameState.GameState
runUntil answer stop gs0 =
  let go n g =
        if n <= (0 :: Int) || stop g || Maybe.isJust (GameState.result g)
          then g
          else go (n - 1) (snd (Engine.runGamePure answer g Engine.runStep))
   in go 64 gs0

-- The one exiled card on the board, soleExile's reading above.
soleExileOf :: GameState.GameState -> Maybe ObjectId.ObjectId
soleExileOf gs = case Set.toList (GameState.exile gs) of
  [oid] -> Just oid
  _ -> Nothing

-- Eight cards in each library, so nobody decks while the countdown runs (CR
-- 104.3c).
stockLibraries :: Printing.Printing -> GameState.GameState -> GameState.GameState
stockLibraries card gs0 = Foldable.foldl' (\g pid -> Foldable.foldl' (\h _ -> snd (S.addLibraryCard card pid h)) g [1 :: Int .. 8]) gs0 [S.alice, S.bob]

-- Passes every priority and takes CR 608.2g's offered cast.
delayAnswer :: Prompt.Prompt r -> r
delayAnswer p = case p of
  Prompt.ChooseAction {} -> Action.Type.Pass
  Prompt.OfferedCast {} -> OptionalDecision.Exercises
  _ -> S.identityAnswer p

-- The time counters on the one exiled card.
exiledTimeCounters :: GameState.GameState -> Maybe Natural.Natural
exiledTimeCounters gs = do
  oid <- soleExileOf gs
  obj <- Game.lookupObject oid gs
  pure (Map.findWithDefault 0 CounterKind.Time (Object.counters obj))

-- The end of this player's next draw step: their upkeep has run.
pastUpkeepOf :: Natural.Natural -> GameState.GameState -> Bool
pastUpkeepOf turn g = TurnRegisters.turnNumber (GameState.turn g) >= turn && TurnRegisters.phase (GameState.turn g) == Phase.Beginning BeginningStep.DrawStep

delaying :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> n ()
delaying s registry = Spec.describe s "CR 702.62a Delay" $ do
  -- The pair: the same Piker exiled with the same three time counters, but no
  -- suspend. CR 702.62b makes it no suspended card, so nothing counts down.
  Spec.it s "a card exiled with time counters and no suspend keeps them" $ do
    piker <- S.printingOf s registry "Goblin Piker"
    traveler <- S.printingOf s registry "Doomed Traveler"
    let (pikerId, gs) = S.addExiledCard piker S.bob (Setup.emptyGame S.bothPlayers)
        undelayed =
          Game.overTurn
            ( \registers ->
                registers
                  { TurnRegisters.activePlayer = S.alice,
                    TurnRegisters.phase = Phase.PrecombatMain,
                    TurnRegisters.priority = Just S.alice
                  }
            )
            (stockLibraries traveler (S.addCounter CounterKind.Time 3 pikerId gs))

    Spec.assertEqWith s "bob's upkeep takes nothing off" (exiledTimeCounters (runUntil delayAnswer (pastUpkeepOf 2) undelayed)) (Just 3)

-- Patriar's Humiliation (HBG, Arena) {W} Instant, "Target creature perpetually
-- loses all abilities, then Patriar's Humiliation deals damage to it equal to
-- the number of creatures you control", then Unsummon bouncing alice's `victim`
-- to her hand, where its suspend or plot functions (CR 702.62a, 702.170a). The
-- perpetual effect follows the card there (Duration.Perpetual).
--
-- The pair differs in what the Humiliation targets and in nothing else: the
-- victim, or bob's Goblin Piker. Both boards spend the same Plains and Island,
-- so the lands `base` holds are untapped on each.
--
-- Answers the bounced card, when it is the only card in alice's hand, and the
-- board after the bounce.
humiliatedBoard ::
  (Stack.HasCallStack) =>
  GameState.GameState ->
  Printing.Printing ->
  Printing.Printing ->
  Printing.Printing ->
  Printing.Printing ->
  Printing.Printing ->
  Printing.Printing ->
  Bool ->
  (Maybe ObjectId.ObjectId, GameState.GameState)
humiliatedBoard base victim plains island piker humiliation unsummon onVictim =
  let lands = S.landsFor island S.alice 1 (S.landsFor plains S.alice 1 base)
      (victimId, g1) = S.addPermanent victim S.alice lands
      (pikerId, g2) = S.addPermanent piker S.bob g1
      (humiliationId, g3) = S.addHandCard humiliation S.alice g2
      (unsummonId, g4) = S.addHandCard unsummon S.alice g3
      atMain =
        g4
          { GameState.turn =
              (GameState.turn g4)
                { TurnRegisters.activePlayer = S.alice,
                  TurnRegisters.phase = Phase.PrecombatMain,
                  TurnRegisters.priority = Just S.alice
                }
          }
      castAt :: (Stack.HasCallStack) => ObjectId.ObjectId -> ObjectId.ObjectId -> GameState.GameState -> GameState.GameState
      castAt spell target g = S.runPure (aimAtObject target) g (S.cast S.alice spell >> Stack.resolveTop)
      humiliated :: GameState.GameState
      humiliated = castAt humiliationId (if onVictim then victimId else pikerId) atMain
      bounced = castAt unsummonId victimId humiliated
      inHand = case Game.zoneMembers Zone.Hand S.alice bounced of
        [oid] -> Just oid
        _ -> Nothing
   in (inHand, bounced)

-- Aims a spell at `oid`, PICKED OUT OF THE OFFERED SET rather than built,
-- so a target the engine did not offer cannot pass (CR 608.2b).
aimAtObject :: ObjectId.ObjectId -> Prompt.Prompt r -> r
aimAtObject oid p = case p of
  Prompt.ChooseTargets _ _ _ slots ->
    Map.map (\(_, recipients) -> maybe Set.empty Set.singleton (Foldable.find (\r -> Recipient.objectOf r == Just oid) (Set.toList recipients))) slots
  _ -> S.identityAnswer p

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
spec s registry = do
  dividedEdicts s registry
  twiceWanted s registry
  twiceForetold s registry
  delaying s registry

-- CR 116.2d's GRAIN: "the effect from that ability", singular. No printing can
-- observe it -- Scryfall o:"ignore this effect" returns four producers (checked
-- 2026-09-05) and each states its restriction in one sentence, so "this effect"
-- covers the whole of what the permanent does and an ignore keyed to the
-- permanent agrees with one keyed to the ability. Synthetic Warden of Divided
-- Edicts is the permanent that separates them, and both halves of the rule are
-- asserted: which players are OFFERED the deal, and what taking it SUPPRESSES.
dividedEdicts :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
dividedEdicts s registry = Spec.describe s "CR 116.2d Synthetic Warden of Divided Edicts" $ do
  -- The OFFER half. alice is reached by the Warden -- its land ban stops her own
  -- land play on her own turn -- and is still offered nothing, because the
  -- ability the deal NAMES is her opponents' only. An offer derived from the
  -- permanent rather than from the named ability offers it to her.
  Spec.it s "CR 116.2d the deal is offered to the players the NAMED ability reaches, and to no other" $ do
    warden <- S.printingOf s registry "Synthetic Warden of Divided Edicts"
    forest <- S.printingOf s registry "Forest"
    changeling <- S.printingOf s registry "Woodland Changeling"
    growth <- S.printingOf s registry "Rampant Growth"
    let (wardenId, _, aliceForestId, _, _, _, gs) = wardenBoard warden forest changeling growth
        aliceTurn =
          gs
            { GameState.turn =
                (GameState.turn gs)
                  { TurnRegisters.activePlayer = S.alice
                  }
            }
        asked pid board_ =
          Action.legalActions
            pid
            ( board_
                { GameState.turn =
                    (GameState.turn board_)
                      { TurnRegisters.priority = Just pid
                      }
                }
            )
    Spec.assertBool s (Foldable.elem (Action.Type.Ignore wardenId creatureBan) (asked S.bob gs)) "bob's creature spells are banned, so the deal is offered to him"
    Spec.assertBool s (Foldable.notElem (Action.Type.Ignore wardenId creatureBan) (asked S.alice aliceTurn)) "and not to alice, whom the ability the deal names does not reach"
    Spec.assertBool s (not (Foldable.any (playing aliceForestId) (asked S.alice aliceTurn))) "though the Warden's other, unnamed ability IS reaching her: her own land play is stopped"
    Spec.assertBool s (Foldable.elem (Action.Type.Ignore wardenId creatureBan) (asked S.bob aliceTurn)) "and bob keeps the offer on alice's turn, so her absence is not about the window"
  -- The SUPPRESSION half, and the assertion this unit exists to prove is the last
  -- one: a payment lifts the ability it named and leaves the permanent's other
  -- one in force. The pair for that last one is the same board built around a
  -- vanilla creature, which differs in exactly the Warden.
  Spec.it s "CR 116.2d paying lifts the ability the payment named and nothing else" $ do
    warden <- S.printingOf s registry "Synthetic Warden of Divided Edicts"
    forest <- S.printingOf s registry "Forest"
    changeling <- S.printingOf s registry "Woodland Changeling"
    growth <- S.printingOf s registry "Rampant Growth"
    let (wardenId, victimId, _, bobForestId, changelingId, growthId, gs) = wardenBoard warden forest changeling growth
        (_, _, _, controlForestId, _, _, vanilla) = wardenBoard changeling forest changeling growth
        before = Action.legalActions S.bob gs
        afterIgnore = S.runPure (sacrificing victimId) gs (Ignore.ignore S.manaPerformer S.bob wardenId creatureBan)
        actions = Action.legalActions S.bob afterIgnore
    Spec.assertBool s (not (Foldable.any (casting changelingId) before)) "before paying, bob's creature spell is stopped"
    Spec.assertBool s (Foldable.any (casting growthId) before) "while the sorcery of the same cost is not -- the cost control"
    Spec.assertBool s (Foldable.any (playing controlForestId) (Action.legalActions S.bob vanilla)) "and the pair: with a vanilla creature in the Warden's place, that same land play IS offered"
    Spec.assertEqWith s "the sacrifice was paid: one of bob's four Forests is gone" (S.countOnBattlefieldByName (S.printingName forest) S.bob afterIgnore) 3
    Spec.assertBool s (Foldable.any (casting changelingId) actions) "the ability the payment named is lifted"
    Spec.assertBool s (not (Foldable.any (playing bobForestId) actions)) "and the Warden's OTHER ability still bites, so the payment lifted one ability rather than the permanent"
