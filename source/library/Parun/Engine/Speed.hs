{-# LANGUAGE Safe #-}

-- | CR 702.179, "start your engines!": speed as a per-player resource, the
-- state-based action that starts it (CR 704.5aa) and the inherent triggered
-- ability that raises it (CR 702.179d).
--
-- Rule 702.179 gives a player an ability that rides no card's text, so the
-- rules core mints it. Casing on Keyword.StartYourEngines is casing on the
-- rulebook, never on which effect anything came from.
--
-- Rule 702.178's max speed is not here: CR 702.178a is a static ability, so it
-- is card data, riding Parun.Types.ActivatedAbility.condition.
module Parun.Engine.Speed where

import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Numeric.Natural as Natural
import qualified Parun.Engine.Mint as Mint
import qualified Parun.Engine.Projection.View as Projection
import qualified Parun.Types.Batching as Batching
import qualified Parun.Types.Card as Card
import qualified Parun.Types.Compares as Compares
import qualified Parun.Types.Comparison as Comparison
import qualified Parun.Types.Condition as Condition
import qualified Parun.Types.ControllerGrant as ControllerGrant
import qualified Parun.Types.Effect as Effect
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.GrantedAbility as GrantedAbility
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.LifeDirection as LifeDirection
import qualified Parun.Types.LifeTrigger as LifeTrigger
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.Player as Player
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.PlayerQuantity as PlayerQuantity
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.ProjectedCharacteristics as PC
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.SpentOn as SpentOn
import qualified Parun.Types.TriggerCondition as TriggerCondition
import qualified Parun.Types.TriggerFrequency as TriggerFrequency
import qualified Parun.Types.TriggerLimit as TriggerLimit
import qualified Parun.Types.TriggeredAbility as TriggeredAbility
import qualified Parun.Types.TurnScope as TurnScope

-- | CR 702.179e: "a player has max speed if their speed is 4", the number CR
-- 702.178a compares against too.
--
-- A player at 4 or more has max speed, so every "Max speed --" card in
-- data/cards/ writes that gate as AtLeast 4, proven by the scenario
-- speed/cr-702-178a-past-4-the-raceway-keeps-its-max-speed-ability.json.
-- docs/decisions/whether-speed-can-pass-4.md.
maxSpeed :: Natural.Natural
maxSpeed = 4

-- | CR 702.179f: a player's speed as an EFFECT sees it -- 0 for a player who has
-- none. Parun.Engine.Quantity's Speed arm is the card-facing reader; this is the
-- same reading for the rules core.
--
-- Nothing only for a player the game does not hold, which is "which player?"
-- unanswered rather than a player with no speed.
speedOf :: PlayerId.PlayerId -> GameState.GameState -> Maybe Natural.Natural
speedOf pid gs = fmap (Maybe.fromMaybe 0 . Player.speed) (Map.lookup pid (GameState.players gs))

-- | CR 704.5aa: the players who control a permanent with start your engines!
-- and have no speed. Takes the pre-pass projection so Parun.Engine.Sba can
-- judge it against the same board as every other CR 704.5 clause (CR 704.3).
--
-- The projected keywords, never the printed ones: a Muraganda Raceway whose
-- rules text CR 305.7 stripped has none to read.
--
-- Ascending, so the pass's writes and any transcript are deterministic.
startingEngines :: Map.Map ObjectId.ObjectId PC.ProjectedCharacteristics -> GameState.GameState -> [PlayerId.PlayerId]
startingEngines pcs gs =
  let revs oid = case Map.lookup oid pcs of
        Nothing -> Nothing
        Just pc ->
          if Map.member Keyword.StartYourEngines (PC.keywords pc)
            then Projection.controllerOf oid gs
            else Nothing
      revvers = Set.fromList (Maybe.mapMaybe revs (Set.toList (GameState.battlefield gs)))
      unstarted pid = fmap Player.speed (Map.lookup pid (GameState.players gs)) == Just Nothing
   in filter unstarted (Set.toAscList revvers)

-- | CR 704.5aa's ACTION half: "that player's speed becomes 1".
--
-- A set and not an increase, so it cannot stack with CR 702.179d's rise -- and
-- startingEngines above has already established the player had none, which is
-- what makes the two agree.
startEngines :: PlayerId.PlayerId -> GameState.GameState -> GameState.GameState
startEngines pid gs =
  gs {GameState.players = Map.adjust (\p -> p {Player.speed = Just 1}) pid (GameState.players gs)}

-- | CR 702.179d's triggered ability, minted here because no card prints it.
--
-- The intervening "if" is checked when the trigger event occurs (CR 603.4,
-- Event.interveningHolds) and again on resolution (CR 608.2a,
-- Parun.Engine.Stack's OfInherentTrigger arm).
--
-- Single mode, no targets, forced, which lets Engine.placeSourceless put it on
-- the stack unprompted.
increaseAbility :: TriggeredAbility.TriggeredAbility Card.Card (GrantedAbility.GrantedAbility Card.Card)
increaseAbility =
  (Mint.triggerIf opponentsLoseLifeDuringYourTurn belowMaxSpeed (Seq.singleton (Effect.IncreaseSpeed (PlayerQuantity.MkPlayerQuantity (PlayerRef.Relative PlayerRelation.You) (Quantity.Literal 1)))))
    { -- CR 702.179d's own "this ability triggers only once each turn", stated in
      -- the data because the rule states it, and enforced from there like every
      -- other rider: Event.withinTriggerLimit reads the CR 603.3b log, which
      -- records a sourceless trigger under its controller.
      TriggeredAbility.limit = TriggerLimit.PerTurn (SpentOn.Triggering 1)
    }

-- | CR 702.179d's "whenever one or more opponents lose life during your turn".
opponentsLoseLifeDuringYourTurn :: TriggerCondition.TriggerCondition
opponentsLoseLifeDuringYourTurn =
  TriggerCondition.LifeChanges
    LifeTrigger.MkLifeTrigger
      { LifeTrigger.direction = LifeDirection.Lost,
        LifeTrigger.player = PlayerRelation.Opponent,
        LifeTrigger.scope = TurnScope.PlayersTurn (PlayerRef.Relative PlayerRelation.You),
        LifeTrigger.batching = Batching.OneOrMore,
        LifeTrigger.frequency = TriggerFrequency.EveryTime,
        LifeTrigger.exactly = Nothing,
        LifeTrigger.whichCause = Nothing,
        LifeTrigger.playerWho = Nothing
      }

-- | CR 702.179d's "if your speed is less than 4", as the Condition both checks
-- read. AtMost (maxSpeed - 1), because Parun.Types.Comparison has no strict
-- arm.
--
-- Or "your speed can increase beyond 4" (Gomif, Fast Racer). A disjunct of the
-- Condition rather than a second minted ability, so the once-each-turn rider,
-- keyed on the ability's value (InstructionLimit.limitKey), stays one
-- allowance; and read live at both checks, proven by
-- speed/cr-608-2a-gomif-gone-before-the-trigger-resolves-speed-stops-at-4.json.
belowMaxSpeed :: Condition.Condition
belowMaxSpeed =
  Condition.Any
    [ Condition.Compares
        ( Compares.MkCompares
            (Quantity.Speed (PlayerRef.Relative PlayerRelation.You))
            Comparison.AtMost
            (Quantity.Literal (toInteger maxSpeed - 1))
        ),
      Condition.Compares
        ( Compares.MkCompares
            (Quantity.ControllerGranted ControllerGrant.SpeedBeyondFour)
            Comparison.AtLeast
            (Quantity.Literal 1)
        )
    ]

-- | CR 702.179d: the speed increase, paired with each player who has it: those
-- with 1 or more speed, so a player CR 704.5aa has not yet reached has no such
-- ability. Parun.Engine.Event.Trigger.inherentTriggers asks the game filed
-- after the event.
abilities :: GameState.GameState -> [(PlayerId.PlayerId, TriggeredAbility.TriggeredAbility Card.Card (GrantedAbility.GrantedAbility Card.Card))]
abilities gs = fmap (\(pid, _) -> (pid, increaseAbility)) (filter (\(_, player) -> Maybe.maybe False (>= 1) (Player.speed player)) (Map.toList (GameState.players gs)))
