{-# LANGUAGE Safe #-}

-- CR 302.6 (the "summoning sickness" rule) and the haste exemptions that relax
-- it. One predicate, three readers: Parun.Engine.Combat asks it before attacking
-- (CR 702.10b), Parun.Engine.Activate before a {T} activated ability and
-- Parun.Engine.Mana before a {T} mana ability (both CR 702.10c).
--
-- Shared rather than repeated because the three had drifted: combat read haste
-- and the two ability paths did not, so a creature with haste could attack but
-- not tap (#205). A single predicate makes that disagreement unrepresentable.
module Parun.Engine.Summoning where

import qualified Control.Monad as Monad
import qualified Control.Monad.Trans.State.Strict as State
import qualified Data.Foldable as Foldable
import qualified Data.Map.Strict as Map
import qualified Data.Set as Set
import qualified Parun.Engine.Game as Game
import qualified Parun.Engine.Projection as Projection
import qualified Parun.Engine.Projection.View as Projection
import qualified Parun.Types.Game as Game.Type
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.Object as Object
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.ProjectedCharacteristics as PC
import qualified Parun.Types.Sickness as Sickness

-- CR 302.6: has `pid` controlled `oid` continuously since their most recent
-- turn began -- or, failing that, does it have haste?
--
-- Keyed to a player because CR 302.6's subject is one -- its CONTROLLER, since
-- THEIR most recent turn began. A settle recorded for anyone else answers a
-- different question (#198).
--
-- CR 702.10b and CR 702.10c say the same thing for different actions, so one
-- predicate serves both. Haste is read through the projection, so a GRANTED
-- haste (Act of Treason's rider) counts exactly as a printed one does.
settledOrHasty :: PlayerId.PlayerId -> ObjectId.ObjectId -> GameState.GameState -> Bool
settledOrHasty = settledOrHastyGiven Map.empty

-- The same predicate against a pre-projected board, so a caller sweeping the
-- battlefield reads haste out of the one projection it already took rather than
-- projecting per creature (#200). See Projection.projectGiven for what the
-- board is and why Map.empty above is the same answer.
settledOrHastyGiven :: Map.Map ObjectId.ObjectId PC.ProjectedCharacteristics -> PlayerId.PlayerId -> ObjectId.ObjectId -> GameState.GameState -> Bool
settledOrHastyGiven pcs pid oid gs = case Game.lookupObject oid gs of
  Nothing -> False
  Just obj ->
    Object.sickness obj == Sickness.Settled pid
      || Projection.hasKeywordGiven pcs Keyword.Haste oid gs

-- CR 302.6 asks for control held CONTINUOUSLY, so a settle must not outlive the
-- control it was made about. This drops any `Settled p` on the battlefield whose
-- object `p` no longer controls, and samples rather than hooks because control is
-- DERIVED, no resolution announcing a change for a re-sickening to hang on. It
-- only ever CLEARS, which is what makes the sampling sound: a discrepancy proves
-- control changed, while granting from a sample would invent continuity across
-- the gap between two samples. Derives the check the same way Engine.settleAll writes
-- it, so the two cannot disagree about who controls what. Reports whether it
-- dropped any.
--
-- Run at every settle, after every action of a resolution
-- (Resolve.Common.observeControl) and as a cost moves control: the one writer
-- of a lost settle.
checkControlContinuity :: Game.Type.Game Bool
checkControlContinuity = do
  gs <- State.get
  let grants = Projection.controlGrants gs
      interrupted oid = case Object.sickness <$> Game.lookupObject oid gs of
        Just (Sickness.Settled p) -> Projection.controllerOfGiven grants oid gs /= Just p
        _ -> False
      resickened = filter interrupted (Set.toList (GameState.battlefield gs))
  Monad.unless (Foldable.null resickened) $
    State.put gs {GameState.objects = Foldable.foldr (Map.adjust (\obj -> obj {Object.sickness = Sickness.Sick})) (GameState.objects gs) resickened}
  pure (not (Foldable.null resickened))
