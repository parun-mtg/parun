{-# LANGUAGE Safe #-}

module Parun.Types.DiceReading where

import qualified Parun.Types.NumberClass as NumberClass

-- | CR 706.4: how an instruction that rolls several dice reads their results
-- into Parun.Types.RollDie's `slot`.
data DiceReading
  = -- | CR 706.4: the roller chooses one result (Valiant Endeavor).
    ChooseOne
  | -- | CR 706.4: the total of every result (Neverwinter Hydra).
    Total
  | -- | CR 706.4: each of two results on its own, the first into `slot` and
    -- the second into `other`, for CR 706.5's doubles (Celebr-8000).
    Both
  | -- | CR 706.4: how many results are of the first class, into `slot`, and how
    -- many are of the second, into `other` (Luck Bobblehead).
    Matching NumberClass.NumberClass (Maybe NumberClass.NumberClass)
  deriving (Eq, Ord, Show)
