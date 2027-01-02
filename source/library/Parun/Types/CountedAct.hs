{-# LANGUAGE Safe #-}

module Parun.Types.CountedAct where

import qualified Data.Sequence as Seq
import qualified Numeric.Natural as Natural
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.PlayerAction as PlayerAction
import qualified Parun.Types.PlayerId as PlayerId

-- | A Parun.Types.PlayerAction performed for a number, which a trigger binds as
-- its event amount: discover's N (CR 701.57b), how many cards a scry put on the
-- bottom (CR 701.22a), 1 for a clash won (CR 701.30b, CR 701.30d), a numbered
-- roll's highest result (CR 706.1), how many cards were conjured or collected as
-- evidence (CR 701.59a).
data CountedAct = MkCountedAct
  { action :: PlayerAction.PlayerAction,
    player :: PlayerId.PlayerId,
    value :: Natural.Natural,
    -- | CR 706.2: every kept result of a roll added up; Nothing for any other act.
    total :: Maybe Natural.Natural,
    -- | The cards conjured or sought, as they arrived, or collected as evidence, as they left;
    -- empty for any other act.
    cards :: Seq.Seq ObjectId.ObjectId
  }
  deriving (Eq, Ord, Show)
