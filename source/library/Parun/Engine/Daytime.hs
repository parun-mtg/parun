{-# LANGUAGE Safe #-}

-- | CR 732, "Day and Night": the game's day/night designation, and the daybound
-- and nightbound keyword abilities (CR 702.145) that both read it and change
-- it.
--
-- The designation is the game's (CR 732.1), so it is a GameState field. Three
-- moments can change it:
--
-- - an effect saying so (CR 732.1), through `becomes`
-- - the untap step's turn-based action (CR 502.2 / 732.2), through `untapCheck`
-- - a player controlling a daybound or nightbound permanent while it is neither
--   day nor night (CR 702.145d / 702.145g), through `settle`
--
-- CR 702.145b's and CR 702.145e's last static ability instead forbids a
-- transform elsewhere, so it is `restrictsTransform`, a predicate
-- Parun.Engine.Resolve reads.
module Parun.Engine.Daytime where

import qualified Control.Monad as Monad
import qualified Control.Monad.Trans.State.Strict as State
import qualified Data.Foldable as Foldable
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Set as Set
import qualified Parun.Engine.Event.Core as Event
import qualified Parun.Engine.Event.Record as Event
import qualified Parun.Engine.Game as Game
import qualified Parun.Engine.ObjectRestriction as ObjectRestriction
import qualified Parun.Engine.Projection as Projection
import qualified Parun.Engine.Restamp as Restamp
import qualified Parun.Types.Daytime as Daytime
import qualified Parun.Types.Game as Game.Type
import qualified Parun.Types.GameEvent as GameEvent
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.ProjectedCharacteristics as PC
import qualified Parun.Types.RestrictedAction as RestrictedAction

-- | CR 702.145: does this permanent have daybound, or nightbound, as the layer
-- fold leaves it? The projected keywords, never the printed ones: a daybound
-- creature under Humility (CR 613.1f) has no daybound ability left to turn it
-- over. Membership, not a count: a second instance turns nothing over twice.
hasKeyword :: Keyword.Keyword -> Map.Map ObjectId.ObjectId PC.ProjectedCharacteristics -> ObjectId.ObjectId -> Bool
hasKeyword kw pcs oid = case Map.lookup oid pcs of
  Nothing -> False
  Just pc -> Map.member kw (PC.keywords pc)

-- | CR 702.145c and CR 702.145f: the permanents that must turn over right now:
-- a front-face-up daybound permanent while it is night, and a back-face-up
-- nightbound permanent while it is day.
--
-- Which face is up stops this sweeping the same permanent back and forth: after
-- the turn the other keyword is the one it has, and that one is satisfied.
--
-- Neither day nor night turns nothing over; CR 702.145d/g handle that state
-- (`settle` below).
--
-- Ascending, so the answer is deterministic; `turnDue` below re-orders it into
-- CR 613.7m's before anything is written. `pcs` is `gs`'s whole-board
-- projection.
dueToTurn :: Map.Map ObjectId.ObjectId PC.ProjectedCharacteristics -> GameState.GameState -> [ObjectId.ObjectId]
dueToTurn pcs gs = case GameState.daytime gs of
  Nothing -> []
  Just designation ->
    let due oid = case designation of
          Daytime.Night -> hasKeyword Keyword.Daybound pcs oid && Game.isFrontFaceUp oid gs
          Daytime.Day -> hasKeyword Keyword.Nightbound pcs oid && not (Game.isFrontFaceUp oid gs)
        -- CR 101.2: a printed "can't transform" (Bound by Moonsilver) has no
        -- daybound exception, so it holds this sweep too.
        held oid = ObjectRestriction.prohibited RestrictedAction.Transform oid gs
        -- CR 701.27d: a permanent Game.turnsTo declines (a one-faced Clone of
        -- a daybound creature) does nothing.
        turns oid = Maybe.isJust (Game.turnsTo oid gs)
     in -- Both asked here rather than in `turnDue`, so a permanent that will
        -- not turn is not reported as turning and `settle` does not loop on it.
        filter (\oid -> due oid && not (held oid) && turns oid) (Set.toAscList (GameState.battlefield gs))

-- | CR 702.145c/f, performed: turn every permanent `dueToTurn` names over, and
-- report whether any turned.
--
-- The rule leaves its actor nothing to decide, so the one question asked below
-- is CR 613.7m's, which orders the stamps a batch receives. Both rules add
-- "this happens immediately and isn't a state-based action", which is why
-- `becomes` calls this itself rather than leaving it to the settle.
--
-- ONE Object.turnedOverAt stamp for the whole sweep: a single nightfall turns
-- every daybound permanent over at the same moment, so a later CR 701.27g
-- comparison must not be able to tell them apart. CR 613.7g's per-permanent
-- stamp is a second thing, minted inside Game.turnFaceOver, exactly as
-- Resolve.turnPermanentsOver's fold says. CR 701.27g is not otherwise consulted
-- -- it gates an instruction from an ability on the STACK, and this turn comes
-- from a static ability.
--
-- Runs to a fixed point by construction rather than by looping: `dueToTurn`
-- names only permanents that do turn, and turning one over swaps which of the
-- pair of keywords it has, so none is still due afterwards.
-- data/scenarios/a-clone-of-tavern-ruffian-cannot-transform-when-it-becomes-night.json
-- proves a one-faced copy does not keep it due.
--
-- CR 702.145b's FIRST static ability, "enters transformed", is NOT this sweep:
-- it is a replacement effect ranked by CR 616.1d
-- (EntryRewrite.EntersTransformed, minted by
-- Parun.Engine.Keyword.mintedReplacementsFor), and this reaches only permanents
-- already on the battlefield. data/scenarios/daytime's cr-701-27j-702-145b
-- scenario proves the pair apart, by the back face's trigger the permanent
-- entered with.
--
-- This is the ONE turn CR 702.145b's and CR 702.145e's transform restriction
-- permits, so it reaches Game.turnFaceOver DIRECTLY, past the instruction-level
-- Resolve.Common.turnsOver that `restrictsTransform` gates.
-- data/scenarios/daytime proves the pair: a spell's transform is refused, the
-- sweep's is not.
--
-- CR 701.27a's event is recorded through Event.transformed.
-- data/scenarios/transform/cr-702-145c-701-27f-nightfall-turns-the-piper-over-and-the-back-face-s-trigger-fires.json
-- proves the record; Parun.DaytimeSpec stays green without it.
--
-- `pcs` is the current state's whole-board projection.
turnDue :: Map.Map ObjectId.ObjectId PC.ProjectedCharacteristics -> Game.Type.Game Bool
turnDue pcs = do
  gs <- State.get
  case dueToTurn pcs gs of
    [] -> pure False
    due -> do
      -- CR 613.7m, asked before the sweep writes anything: the permanents that
      -- will take a stamp, ordered by their controllers. The sweep names each
      -- of them ITSELF -- a controller with two daybound permanents holds them
      -- both at nightfall -- so this road asks the same question
      -- Parun.Engine.Resolve.Common.turnPermanentsOver does.
      ordered <- Restamp.orderTurning due
      -- LEFT fold, where this was a right one before CR 613.7g's stamp: the fold
      -- hands out timestamps, so it must run `ordered` forwards for the earlier
      -- stamp to go to the permanent CR 613.7m put first.
      gs1 <- State.get
      let (now, g1) = Game.freshTimestamp gs1
          g2 = Foldable.foldl' (flip (Game.turnFaceOver now)) g1 ordered
      State.put g2
      Event.transformed (Game.facesTurned (GameState.objects g1) (GameState.objects g2) ordered)
      pure True

-- | CR 732.1: "it becomes day" / "it becomes night": the game gains that
-- designation and, by CR 732.1a, loses the other.
--
-- Gaining a designation the game already has is not a change, so this is
-- idempotent, which lets CR 702.145d's "any time" check below call it on every
-- settle without the CR 702.145c sweep firing on every settle too.
--
-- The transform is part of this act, not of a later check: CR 702.145c and CR
-- 702.145f both say it "happens immediately and isn't a state-based action", so
-- an effect that goes on to do something else (Tovolar, Dire Overlord's upkeep
-- trigger) sees the turned permanent.
--
-- CR 732.1a's event is recorded here, and only when the game had the other
-- designation (Firmament Sage's ruling of 2021-09-24), proved by
-- data/scenarios/firmament-sage-draws-when-day-becomes-night-not-when-it-first-becomes-day.json.
becomes :: Daytime.Daytime -> Game.Type.Game Bool
becomes designation = do
  gs <- State.get
  case GameState.daytime gs of
    Just held | held == designation -> pure False
    held -> do
      State.put gs {GameState.daytime = Just designation}
      Monad.when (Maybe.isJust held) (State.modify' (Event.recordEvent (GameEvent.DaytimeChanged designation)))
      _ <- turnDue . Projection.projectAll =<< State.get
      pure True

-- | CR 702.145d and CR 702.145g, the two rules that get a game to a designation
-- in the first place, plus the CR 702.145c/f sweep they and any other change
-- leave owing. Reports whether it changed anything, so the CR 117.5 settle
-- loop knows to run again.
--
-- Daybound wins outright where both are on the battlefield (CR 702.145g's own
-- clause), checked over the whole battlefield, not over one player's
-- permanents. The pair fires at most once per game, since CR 732.1 makes
-- "neither day nor night" unreachable afterwards.
--
-- CR 702.145g's own arm has no test yet. A nightbound permanent has usually
-- made it day already on its way up, but not always: a daybound Human under
-- Humility has no daybound for CR 702.145d to read, Moonmist turns it, and when
-- Humility leaves it has nightbound alone.
--
-- Run after every action of a resolution and after the untap step's phasing
-- (Resolve.Common.observeAction), and in Engine.performSettle for everything
-- else: "any time" reaches a permanent gone before the next priority. The
-- data/scenarios/daytime scenarios cr-702-145d-flash-* and cr-702-145c-* prove
-- the two.
--
-- `pcs` is the current state's whole-board projection, read on every pass of
-- every game: scanning printed keywords first would miss a granted daybound.
-- The designation is asked first, and the two branches are exclusive.
settle :: Map.Map ObjectId.ObjectId PC.ProjectedCharacteristics -> Game.Type.Game Bool
settle pcs = do
  gs <- State.get
  case GameState.daytime gs of
    Just _ -> turnDue pcs
    Nothing ->
      let onBattlefield = Set.toList (GameState.battlefield gs)
       in if Foldable.any (hasKeyword Keyword.Daybound pcs) onBattlefield
            then becomes Daytime.Day
            else
              if Foldable.any (hasKeyword Keyword.Nightbound pcs) onBattlefield
                then becomes Daytime.Night
                else pure False

-- | CR 502.2 / 732.2: as the second part of the untap step, the game checks the
-- turn just ended. Day becomes night where the previous turn's active player
-- cast no spells during it, night becomes day where that player cast two or
-- more, and neither is not checked at all.
--
-- The count is Game.spellsCastLastTurn, off the finished turn the handoff filed
-- (History.pastTurns) and the players stamped on it.
--
-- CR 502.2a's reading for the shared team turns option needs no arm here: the
-- count is the most any one player on the previous active team cast.
untapCheck :: Game.Type.Game Bool
untapCheck = do
  gs <- State.get
  case GameState.daytime gs of
    Nothing -> pure False
    Just Daytime.Day -> if Game.spellsCastLastTurn gs == 0 then becomes Daytime.Night else pure False
    Just Daytime.Night -> if Game.spellsCastLastTurn gs >= 2 then becomes Daytime.Day else pure False
