{-# LANGUAGE Safe #-}

module Parun.Types.ObjectCount where

import qualified Parun.Types.CostAmount as CostAmount

-- | How many matching objects, cards or counters a cost takes.
data ObjectCount
  = -- | This many.
    Exactly CostAmount.CostAmount
  | -- | Every matching object, so nothing is chosen and none is needed (Slate of Ancestry).
    Every
  deriving (Eq, Ord, Show)
