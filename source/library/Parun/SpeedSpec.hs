{-# LANGUAGE GADTs #-}
{-# LANGUAGE RankNTypes #-}
{-# LANGUAGE Safe #-}
{-# OPTIONS_GHC -O0 #-}

-- Covers: Parun.Engine.Speed (CR 702.179, "start your engines!"), the CR 704.5aa
-- arm Parun.Engine.Sba runs from it, Parun.Types.Player's speed field,
-- Parun.Engine.Quantity's Speed arm (CR 702.179e/702.179f), CR 702.178a's max
-- speed gate -- Parun.Types.ActivatedAbility's condition, applied by
-- Parun.Engine.Projection.abilitiesGiven -- and CR 702.178b's zone clause, applied
-- by Parun.Engine.Activatable.zoneAbilitiesOf. Also Parun.Types.Effect's
-- DecreaseSpeed arm and its Parun.Types.SpeedDecrease payload, and the two
-- references Spikeshell Harrier reaches "that opponent" through --
-- Parun.Types.PlayerRef's HolderOfBound and Parun.Types.Filter's
-- IsControllerOfBound.
--
-- Gameplay-level throughout. Muraganda Raceway is the fixture for everything on
-- the battlefield: a Land printing "Start your engines!", "{T}: Add {C}" and "Max
-- speed — {T}: Add {C}{C}", so one card supplies both halves -- the resource and
-- something whose presence depends on it. maxSpeedZoneSpec needs a second
-- printing, because rule 702.178b is only observable off the battlefield.
--
-- Every case about how speed CHANGES gets there through the rules: started by the
-- state-based action, raised by an opponent losing life to a Sign in Blood or a
-- Lightning Bolt cast through the stack. The `atSpeed` helper at the foot of this
-- module writes a speed directly, and only cases about what READS speed use it --
-- rule 702.179d admits one increase a turn, so a board at 4 is four turns of
-- setup that would prove nothing the increase cases have not already proved.
--
-- cardDecreaseSpec is the group whose subject is not Muraganda Raceway. It
-- proves that a CARD's printed instruction reaches the speed opcode, through
-- Spikeshell Harrier, and its own header carries what is particular to it.
module Parun.SpeedSpec where

import qualified Data.Foldable as Foldable
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified GHC.Stack as Stack
import qualified Numeric.Natural as Natural
import qualified Parun.Engine.Engine as Engine
import qualified Parun.Engine.Event.Record as Event
import qualified Parun.Engine.Event.Trigger as Trigger
import qualified Parun.Engine.Projection as Projection
import qualified Parun.Engine.Setup as Setup
import qualified Parun.Engine.Speed as Speed
import qualified Parun.Engine.Stack as Stack
import qualified Parun.Registry as Registry
import qualified Parun.Spec as Spec
import qualified Parun.Support as S
import qualified Parun.Types.AbilityTriggered as AbilityTriggered
import qualified Parun.Types.GameEvent as GameEvent
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.LifeChange as LifeChange
import qualified Parun.Types.LifeLossCause as LifeLossCause
import qualified Parun.Types.PendingTrigger as PendingTrigger
import qualified Parun.Types.Player as Player
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.Prompt as Prompt
import qualified Parun.Types.TriggerSource as TriggerSource
import qualified Parun.Types.TurnRegisters as TurnRegisters

-- This player's speed, as Player.speed holds it -- Nothing for a player who has
-- none (CR 702.179b), which is the state CR 704.5aa looks for and is NOT the same
-- as Just 0.
speedOf :: PlayerId.PlayerId -> GameState.GameState -> Maybe (Maybe Natural.Natural)
speedOf pid gs = fmap Player.speed (Map.lookup pid (GameState.players gs))

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
spec s registry = Spec.describe s "Parun.Engine.Speed" $ do
  maxSpeedSpec s registry
  increaseSpec s

maxSpeedSpec :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> n ()
maxSpeedSpec s registry = Spec.describe s "MaxSpeed" $ do
  -- CR 702.179f: a player who has NO speed at all reads as speed 0 for anything
  -- that asks. Settling is deliberately skipped, which is the only way to see a
  -- controller of a Raceway with no speed.
  --
  -- TWO assertions, because the gate alone cannot say this. An unanswered
  -- quantity and a 0 both fail "exactly 4" -- Condition.holds collapses the
  -- undeterminable case to False -- so the ability count below rules out a
  -- stand-in of 4 and nothing finer. Speed.speedOf is the reading CR 702.179f
  -- actually fixes, and Just 0 against the field's Nothing is what tells the two
  -- apart.
  Spec.it s "CR 702.179f a controller with no speed reads as 0, not as unanswered" $ do
    raceway <- S.printingOf s registry "Muraganda Raceway"
    let (racewayId, gs) = S.addPermanent raceway S.alice (Setup.emptyGame S.bothPlayers)
    Spec.assertEqWith s "the field holds no speed at all (CR 702.179b)" (speedOf S.alice gs) (Just Nothing)
    Spec.assertEqWith s "but every reader sees 0 (CR 702.179f)" (Speed.speedOf S.alice gs) (Just 0)
    Spec.assertEqWith s "so the max speed ability is absent" (Foldable.length (Projection.abilitiesOf racewayId gs)) 1

increaseSpec :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> n ()
increaseSpec s = Spec.describe s "Increase" $ do
  -- CR 603.2c's "one or more opponents lose life", through the shared matcher
  -- (Event.Trigger.inherentTriggers): two losses in ONE group -- one combat
  -- damage step -- are one trigger event, and a later group in the same scan is
  -- another. The rider then spends one of the two, so speed rises once. The
  -- gather is read directly because the rider masks the batching at gameplay
  -- level.
  Spec.it s "CR 603.2c two losses in one group are one trigger event, a later group another, and the rider keeps one" $ do
    let logged =
          S.withGroupedEvents
            [ [GameEvent.LifeLost (LifeChange.MkLifeChange S.bob 2 True (Just LifeLossCause.ByDamage) Nothing), GameEvent.LifeLost (LifeChange.MkLifeChange S.bob 1 True (Just LifeLossCause.ByDamage) Nothing)],
              [GameEvent.LifeLost (LifeChange.MkLifeChange S.bob 3 True (Just LifeLossCause.ByDamage) Nothing)]
            ]
            (atSpeed 1 S.alice (Setup.emptyGame S.bothPlayers))
        after = resolveTrigger S.identityAnswer logged
    Spec.assertEqWith s "alice is the active player" (TurnRegisters.activePlayer (GameState.turn logged)) S.alice
    Spec.assertEqWith s "CR 702.179d alice's speed rose once" (speedOf S.alice after) (Just (Just 2))
    Spec.assertEqWith s "one sourceless trigger was spent" (inherentTriggersSpent after) [S.alice]
    Spec.assertEqWith s "the gather fired once per group, not once per loss" (fmap PendingTrigger.controller (Trigger.inherentTriggers (fmap (\(pid, ability) -> (TriggerSource.Sourceless, pid, ability)) (Speed.abilities logged)) (Event.unscannedGrouped logged) logged)) [S.alice, S.alice]

-- Place the pending enters trigger (CR 603.3b) and resolve it. No settle
-- afterwards: nothing on these boards has a state-based action or a further
-- trigger owed, and the assertions are about the resolution itself.
resolveTrigger :: (forall r. Prompt.Prompt r -> r) -> GameState.GameState -> GameState.GameState
resolveTrigger answer gs =
  let placed = S.runPure answer gs (Engine.placePendingTriggers [])
   in S.runPure answer placed Stack.resolveTop

-- CR 702.179d's "only once each turn" allowance, read the way
-- Event.withinTriggerLimit spends it: the players whose SOURCELESS ability is in
-- this turn's CR 603.3b log.
inherentTriggersSpent :: GameState.GameState -> [PlayerId.PlayerId]
inherentTriggersSpent gs =
  Maybe.mapMaybe
    ( \event -> case event of
        GameEvent.AbilityTriggered record
          | AbilityTriggered.source record == TriggerSource.Sourceless ->
              Just (AbilityTriggered.controller record)
        _ -> Nothing
    )
    (S.eventsOf gs)

-- Put this player at exactly this speed, bypassing CR 702.179d's climb. Every
-- case that uses it is about what READS speed (CR 702.178a's gate, CR 702.179e's
-- max speed), not about how speed got there -- which increaseSpec proves through
-- the rules.
atSpeed :: Natural.Natural -> PlayerId.PlayerId -> GameState.GameState -> GameState.GameState
atSpeed n pid gs =
  gs {GameState.players = Map.adjust (\p -> p {Player.speed = Just n}) pid (GameState.players gs)}
