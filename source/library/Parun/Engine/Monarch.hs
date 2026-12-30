{-# LANGUAGE Safe #-}

module Parun.Engine.Monarch where

import qualified Control.Monad as Monad
import qualified Control.Monad.Trans.State.Strict as State
import qualified Data.Foldable as Foldable
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Sequence as Seq
import qualified Parun.Engine.Event.Record as Event
import qualified Parun.Engine.Game as Game
import qualified Parun.Engine.Keyword as Keyword
import qualified Parun.Engine.Mint as Mint
import qualified Parun.Engine.PlayerEffect as PlayerEffect
import qualified Parun.Types.Bookkeeping as Bookkeeping
import qualified Parun.Types.Card as Card
import qualified Parun.Types.Crown as Crown
import qualified Parun.Types.Crowned as Crowned
import qualified Parun.Types.Draw as Draw
import qualified Parun.Types.Effect as Effect
import qualified Parun.Types.EndingStep as EndingStep
import qualified Parun.Types.Game as Game.Type
import qualified Parun.Types.GameEvent as GameEvent
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.GrantedAbility as GrantedAbility
import qualified Parun.Types.Links as Links
import qualified Parun.Types.MonarchTarget as MonarchTarget
import qualified Parun.Types.MonarchWatch as MonarchWatch
import qualified Parun.Types.Phase as Phase
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.ReturnEnding as ReturnEnding
import qualified Parun.Types.ReturnWatch as ReturnWatch
import qualified Parun.Types.StepBegins as StepBegins
import qualified Parun.Types.TapState as TapState
import qualified Parun.Types.TriggerCondition as TriggerCondition
import qualified Parun.Types.TriggeredAbility as TriggeredAbility
import qualified Parun.Types.TurnScope as TurnScope

-- CR 726.2's end step draw, and the head chef's Food in its place.
-- Controller-scoped to the holder, so @Relative You@ plus the holder as "you"
-- is exactly the holder's own end step.
endStepReward :: Crown.Crown -> TriggeredAbility.TriggeredAbility Card.Card (GrantedAbility.GrantedAbility Card.Card)
endStepReward crown_ =
  Mint.trigger
    (TriggerCondition.StepBegins (StepBegins.MkStepBegins (Phase.Ending EndingStep.EndStep) Nothing (TurnScope.PlayersTurn (PlayerRef.Relative PlayerRelation.You))))
    ( Seq.singleton $ case crown_ of
        Crown.Monarch -> Effect.Draw (Draw.MkDraw (PlayerRef.Relative PlayerRelation.You) (Quantity.Literal 1) Nothing Nothing Nothing Nothing False)
        Crown.HeadChef -> Keyword.giftToken (PlayerRef.Relative PlayerRelation.You) TapState.Untapped Keyword.foodToken
    )

-- CR 726.2's crown steal. Controlled by the current holder; makes a DIFFERENT
-- player (the damager's controller) the holder.
crownSteal :: Crown.Crown -> TriggeredAbility.TriggeredAbility Card.Card (GrantedAbility.GrantedAbility Card.Card)
crownSteal crown_ =
  Mint.trigger
    (TriggerCondition.CreatureDealtCombatDamageToMonarch crown_)
    (Seq.singleton (Effect.BecomeMonarch (Crowned.MkCrowned crown_ MonarchTarget.ControllerOfSource)))

-- CR 726.2: each crown's inherent abilities, each paired with its controller,
-- for Event.Trigger.inherentTriggers, which asks the game filed after the
-- event. A steal off lethal damage is the departed monarch's, whom CR 800.4d
-- keeps off the stack, so CR 726.4's hand-off stands. Proved by
-- Parun.CardTriggerSpec's "CR 726.4/800.4d lethal combat damage to the monarch
-- crowns the active player, not the damager's controller".
abilities :: GameState.GameState -> [(PlayerId.PlayerId, TriggeredAbility.TriggeredAbility Card.Card (GrantedAbility.GrantedAbility Card.Card))]
abilities gs = do
  (crown_, holder) <- Map.toList (GameState.crowns gs)
  [(holder, endStepReward crown_), (holder, crownSteal crown_)]

-- CR 726.1 / CR 726.3: crown a player. The ONE place a player is crowned once a
-- game is under way, so everything that must happen AS a player becomes the
-- monarch happens here: the crown moves, CR 603.2 gets its event, and every
-- exile watch an opponent's crowning discharges is marked.
--
-- A player who is ALREADY the monarch does not become the monarch (Custodi
-- Lich's ruling, 2016-08-23), so nothing is recorded and no watch is marked.
--
-- The watch's return is Parun.Engine.MoveDuration.returnDue's (CR 610.3). It is
-- marked here because Palace Jailer's rulings test for an EVENT, a new monarch
-- being CROWNED: no later comparison of monarchs can see a reign that began and
-- ended between two settles. data/scenarios/library-order/'s "a crown that goes
-- to an opponent and back inside one resolution still frees the prisoner" is
-- the proof.
--
-- The watches are the monarch's alone: Palace Jailer names that crown.
crown :: Crown.Crown -> PlayerId.PlayerId -> GameState.GameState -> GameState.GameState
crown crown_ pid gs =
  if Map.lookup crown_ (GameState.crowns gs) == Just pid
    then gs
    else
      let -- "An opponent" is CR 102.3's: every player not on the entry
          -- controller's team, so a teammate crowned does not discharge the
          -- watch.
          --
          -- When the controller has LEFT the game, CR 800.4i freezes their
          -- opponent set at departure, and the same predicate computes it: a
          -- departed controller is never crowned (CR 726.4), and teams are
          -- settled before the game begins (CR 808.3).
          mark watch = case ReturnWatch.ending watch of
            ReturnEnding.OpponentCrowned crowned
              | crown_ == Crown.Monarch && Game.areOpponents gs (MonarchWatch.controller crowned) pid && Maybe.isNothing (MonarchWatch.due crowned) ->
                  watch {ReturnWatch.ending = ReturnEnding.OpponentCrowned crowned {MonarchWatch.due = Just (Bookkeeping.nextEventGroup (GameState.bookkeeping gs))}}
            _ -> watch
       in Event.recordEvent
            (GameEvent.BecameMonarch (Crowned.MkCrowned crown_ pid))
            gs
              { GameState.crowns = Map.insert crown_ pid (GameState.crowns gs),
                GameState.links = (GameState.links gs) {Links.movedUntil = fmap mark (Links.movedUntil (GameState.links gs))}
              }

-- CR 726.4: reassign the crown when the monarch leaves the game. Who takes it
-- is Game.heirOnDeparture's question, shared with CR 727.4. Called with
-- `leaving` ALREADY marked departed.
--
-- "Who can become the monarch" is Parun.Engine.PlayerEffect's question (Jared
-- Carthalion, True Heir), applied to the ACTIVE player too, though the rule's
-- first sentence states no gate:
-- docs/decisions/whether-an-ineligible-active-player-takes-the-crown.md.
--
-- Crowns through `crown`, so the write, the CR 726.1 event record and the exile
-- watches are ONE step.
--
-- CR 726.4's third sentence is the ONE arm that writes GameState.crowns
-- directly: it crowns nobody, so it records no event and marks no watch.
--
-- Each crown the leaver holds passes on alone, in Crown's order; only the
-- monarch's is gated by "can't become the monarch".
reassignOnDeparture :: PlayerId.PlayerId -> Game.Type.Game ()
reassignOnDeparture leaving = Foldable.for_ [minBound .. maxBound] $ \crown_ -> do
  held <- State.gets (Map.lookup crown_ . GameState.crowns)
  Monad.when (held == Just leaving) $ do
    gs <- State.get
    let barred pid = crown_ == Crown.Monarch && PlayerEffect.prohibitsBecomingMonarch pid gs
        eligible pid = Foldable.elem pid (Game.stillPlaying gs) && not (barred pid)
    crowned <- Game.heirOnDeparture eligible
    State.modify' $ \g -> case crowned of
      Nothing -> g {GameState.crowns = Map.delete crown_ (GameState.crowns g)}
      Just pid -> crown crown_ pid g
