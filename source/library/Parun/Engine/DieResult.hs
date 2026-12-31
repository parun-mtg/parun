{-# LANGUAGE Safe #-}

-- | What a die that came up is asked by the abilities and durations watching it
-- (CR 706.2).
module Parun.Engine.DieResult where

import qualified Data.Foldable as Foldable
import qualified Data.Maybe as Maybe
import qualified Parun.Engine.Filter as Filter
import qualified Parun.Types.DieResult as DieResult
import qualified Parun.Types.PlanarDieRolled as PlanarDieRolled
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.RollReading as RollReading
import qualified Parun.Types.RollTrigger as RollTrigger
import qualified Parun.Types.RolledNumber as RolledNumber
import qualified Parun.Types.Teams as Teams

-- | CR 706.2: whether this result, by this roller, is one `watched` names, read
-- against CR 109.5's "you". Which kind of roll it was is the caller's to tell.
answers :: Teams.Teams -> PlayerId.PlayerId -> RollTrigger.RollTrigger -> DieResult.DieResult PlayerId.PlayerId -> Bool
answers teams you watched settled =
  let meets n = Filter.compares (RollTrigger.comparison watched) (toInteger (DieResult.result settled)) (toInteger n)
      wanted = case RollTrigger.result watched of
        RolledNumber.Stated n -> meets n
        -- CR 706.1a: a dN's outcomes run from 1 to N.
        RolledNumber.Highest -> meets (DieResult.sides settled)
        RolledNumber.Unread -> True
   in DieResult.reading settled == RollTrigger.reading watched
        && Foldable.all (== DieResult.sides settled) (RollTrigger.sides watched)
        && wanted
        && Foldable.all (\n -> DieResult.nth settled == Just n) (RollTrigger.nth watched)
        && PlayerRelation.holds teams (RollTrigger.roller watched) you (DieResult.roller settled)

-- | CR 706.7: whether this roll of the planar die, no reroll of one, is one
-- `watched` names, as `answers`.
answersPlanar :: Teams.Teams -> PlayerId.PlayerId -> RollTrigger.RollTrigger -> PlanarDieRolled.PlanarDieRolled -> Bool
answersPlanar teams you watched rolled =
  RollTrigger.result watched == RolledNumber.Unread
    && RollTrigger.reading watched == RollReading.FinalResult
    && Maybe.isJust (PlanarDieRolled.face rolled)
    && Maybe.isNothing (RollTrigger.sides watched)
    && Foldable.all (\n -> PlanarDieRolled.nth rolled == Just n) (RollTrigger.nth watched)
    && PlayerRelation.holds teams (RollTrigger.roller watched) you (PlanarDieRolled.roller rolled)
