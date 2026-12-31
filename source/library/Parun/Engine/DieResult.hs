{-# LANGUAGE Safe #-}

-- | What a die that came up is asked by the abilities and durations watching it
-- (CR 706.2).
module Parun.Engine.DieResult where

import qualified Data.Foldable as Foldable
import qualified Parun.Engine.Filter as Filter
import qualified Parun.Types.DieResult as DieResult
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.RollTrigger as RollTrigger
import qualified Parun.Types.RolledNumber as RolledNumber
import qualified Parun.Types.Teams as Teams

-- | CR 706.2: whether this result, by this roller, is one `watched` names, read
-- against CR 109.5's "you". Which kind of roll it was is the caller's to tell.
answers :: Teams.Teams -> PlayerId.PlayerId -> RollTrigger.RollTrigger -> DieResult.DieResult PlayerId.PlayerId -> Bool
answers teams you watched settled =
  let stated = case RollTrigger.result watched of
        RolledNumber.Stated n -> n
        -- CR 706.1a: a dN's outcomes run from 1 to N.
        RolledNumber.Highest -> DieResult.sides settled
   in DieResult.reading settled == RollTrigger.reading watched
        && Foldable.all (== DieResult.sides settled) (RollTrigger.sides watched)
        && Filter.compares (RollTrigger.comparison watched) (toInteger (DieResult.result settled)) (toInteger stated)
        && PlayerRelation.holds teams (RollTrigger.roller watched) you (DieResult.roller settled)
