{-# LANGUAGE Safe #-}

module Parun.Types.PlayerCountersPart where

import qualified Parun.Types.PlayerCounterKind as PlayerCounterKind
import qualified Parun.Types.Quantity as Quantity

-- | One kind a Parun.Types.PlayerCounters instruction gives, all of whose kinds
-- are a single action (CR 608.2f).
data PlayerCountersPart = MkPlayerCountersPart
  { kind :: PlayerCounterKind.PlayerCounterKind,
    quantity :: Quantity.Quantity
  }
  deriving (Eq, Ord, Show)
