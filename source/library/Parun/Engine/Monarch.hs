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
        Crown.Monarch -> Effect.Draw (Draw.MkDraw (PlayerRef.Relative PlayerRelation.You) (Quantity.Literal 1) Nothing Nothing Nothing)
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
-- for Event.Trigger.inherentTriggers. Present only while the crown is held,
-- and controlled by "the player who was the monarch at the time the abilities
-- triggered", which is the monarch read here.
--
-- The monarch is read LIVE, where the crown steal's damager comes off CR
-- 603.10's sample, and that is sound: inside one settle only CR 726.4's
-- departure hand-off can move the crown between the damage and the gather, and
-- the steal it would then have gathered is controlled by the departed monarch,
-- whom CR 800.4d keeps off the stack -- so the active player holds the crown
-- either way. Proved by Parun.EventTriggerSpec's "CR 726.4/800.4d lethal combat
-- damage to the monarch crowns the active player, not the damager's
-- controller".
abilities :: GameState.GameState -> [(PlayerId.PlayerId, TriggeredAbility.TriggeredAbility Card.Card (GrantedAbility.GrantedAbility Card.Card))]
abilities gs = do
  (crown_, holder) <- Map.toList (GameState.crowns gs)
  [(holder, endStepReward crown_), (holder, crownSteal crown_)]

-- CR 726.1 / CR 726.3: crown a player. The ONE writer of GameState.crowns once
-- a game is under way (Parun.Engine.Setup only ever initialises it to Nothing, and
-- CR 726.4's third sentence below un-crowns rather than crowns), so everything
-- that must happen AS a player becomes the monarch happens here: the crown moves,
-- CR 603.2 gets its event, and every CR 726 exile watch an opponent's crowning
-- discharges is marked.
--
-- A player who is ALREADY the monarch does not become the monarch: Custodi Lich's
-- ruling (Gatherer, 2016-08-23) is explicit -- "abilities that trigger whenever
-- you become the monarch trigger only if you aren't already the monarch" -- and
-- CR 726.3's "as a player becomes the monarch, the current monarch ceases to be
-- the monarch" describes a handoff between two players. So the instruction is
-- carried out (the crown is where the effect says it is) while nothing is
-- recorded and no watch is marked. Both readers of "becomes the monarch" -- the
-- exile watch and TriggerCondition.PlayerBecomesMonarch -- therefore agree by
-- construction, which is the reason this is one function rather than a write at
-- each call site.
--
-- CR 726 (Palace Jailer): the return of an object whose watch this has
-- marked is Parun.Engine.MoveDuration.returnDue's, CR 610.3's second one-shot
-- effect. The test is for an EVENT, not a state: a new monarch being CROWNED who
-- is an opponent, not merely an opponent currently holding the crown. Palace
-- Jailer's rulings draw that line explicitly. Which is why the decision is
-- made here: a comparison against the monarch seen at the previous settle cannot
-- tell a crown that never moved from one that moved away and came back, and no
-- comparison against the CURRENT monarch can see a reign that began and ended
-- between two settles at all. data/scenarios/library-order/'s "a crown that goes
-- to an opponent and back inside one resolution still frees the prisoner" is the
-- proof (see #208).
--
-- The watches are the monarch's alone: Palace Jailer names that crown.
crown :: Crown.Crown -> PlayerId.PlayerId -> GameState.GameState -> GameState.GameState
crown crown_ pid gs =
  if Map.lookup crown_ (GameState.crowns gs) == Just pid
    then gs
    else
      let -- "An opponent" is CR 102.3's: every player not on the entry
          -- controller's team, which in a free-for-all (CR 806.1) is every other
          -- player. Game.areOpponents is the predicate, so a teammate crowned in
          -- a Team vs. Team game does not discharge the watch.
          --
          -- When the controller has LEFT the game, CR 800.4i freezes their
          -- opponent set at departure, and the same predicate computes it: CR
          -- 726.4 guarantees the crowned player is still in the game, so a
          -- departed controller is never crowned, and CR 808.1's teams are
          -- settled before the game begins (CR 808.3). Nothing needs to be
          -- stored.
          mark watch = case ReturnWatch.ending watch of
            ReturnEnding.OpponentCrowned crowned
              | crown_ == Crown.Monarch && Game.areOpponents gs (MonarchWatch.controller crowned) pid && Maybe.isNothing (MonarchWatch.due crowned) ->
                  watch {ReturnWatch.ending = ReturnEnding.OpponentCrowned crowned {MonarchWatch.due = Just (Bookkeeping.nextEventGroup (GameState.bookkeeping gs))}}
            _ -> watch
       in Event.recordEvent
            (GameEvent.BecameMonarch (Crowned.MkCrowned crown_ pid))
            gs
              { GameState.crowns = Map.insert crown_ pid (GameState.crowns gs),
                GameState.movedUntil = fmap mark (GameState.movedUntil gs)
              }

-- CR 726.4: reassign the crown when the monarch leaves the game. Who takes it is
-- Game.heirOnDeparture's question, shared with CR 727.4.
--
-- Called with `leaving` ALREADY marked departed, so "is leaving the game" and
-- "has left the game" are one test and the rule's first two sentences collapse
-- to "is an active player still in the game?".
--
-- "Who can become the monarch" is CR 726.4's own words, and the eligibility half
-- of it is Parun.Engine.PlayerEffect's question (Jared Carthalion, True Heir).
-- Applied to the ACTIVE player too, though the rule's first sentence states no
-- gate. The rejected reading is the literal one: CR 101.2 stops sentence 1, an
-- active player still in the game fails sentence 2's departure condition, an
-- eligible seat fails sentence 3's, and nobody is crowned.
-- docs/decisions/whether-an-ineligible-active-player-takes-the-crown.md.
--
-- The write, the CR 726.1 event record and the exile watches are ONE step,
-- because this crowns through `crown` -- for the reason
-- Departure.departTogether gives for keeping this call inside itself: a
-- crowning that records nothing is a crowning CR 603.2 cannot see, and
-- separating them lets a later caller move the crown silently. A rule rather than an effect moves it here, which changes
-- nothing -- CR 726.2's stolen crown is a rule too and goes the same way.
--
-- CR 726.4's third sentence is the ONE arm that writes GameState.crowns
-- directly, and rightly: it crowns nobody, so it records no event and marks no
-- watch. "An opponent becomes the monarch" is never satisfied by there being no
-- monarch.
--
-- Each crown the leaver holds passes on alone, in Crown's order; only the
-- monarch's is gated by "can't become the monarch" (Jared Carthalion).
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
