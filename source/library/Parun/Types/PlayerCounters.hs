{-# LANGUAGE Safe #-}

module Parun.Types.PlayerCounters where

import qualified Data.List.NonEmpty as NonEmpty
import qualified Parun.Types.PlayerCounterKind as PlayerCounterKind
import qualified Parun.Types.PlayerCountersPart as PlayerCountersPart
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.Quantity as Quantity

-- | CR 122: "these players, this kind, this many" -- the payload of
-- Parun.Types.Effect's GainPlayerCounters arm.
data PlayerCounters = MkPlayerCounters
  { player :: PlayerRef.PlayerRef,
    kind :: PlayerCounterKind.PlayerCounterKind,
    quantity :: Quantity.Quantity,
    -- | CR 608.2f: the further kinds this one instruction gives in the same action.
    also :: [PlayerCountersPart.PlayerCountersPart]
  }
  deriving (Eq, Ord, Show)

-- | Every kind the instruction gives, its own first.
parts :: PlayerCounters -> NonEmpty.NonEmpty PlayerCountersPart.PlayerCountersPart
parts gain = PlayerCountersPart.MkPlayerCountersPart (kind gain) (quantity gain) NonEmpty.:| also gain
