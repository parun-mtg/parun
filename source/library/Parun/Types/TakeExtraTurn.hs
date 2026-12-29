{-# LANGUAGE Safe #-}

module Parun.Types.TakeExtraTurn where

import qualified Data.Set as Set
import qualified Parun.Types.ExtraTurnPlacement as ExtraTurnPlacement
import qualified Parun.Types.PhaseSelector as PhaseSelector
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.Quantity as Quantity

-- | CR 500.7: the players the PlayerRef names each take `count` extra turns,
-- every one skipping the phases named. The codec elides a `count` of one.
--
-- Construct with BRACE syntax everywhere: positional construction absorbs a new
-- field in argument order with nothing red (#2009, #2021).
data TakeExtraTurn = MkTakeExtraTurn
  { player :: PlayerRef.PlayerRef,
    skips :: Set.Set PhaseSelector.PhaseSelector,
    count :: Quantity.Quantity,
    -- | Which turn the extra ones follow; the codec elides ThisTurn.
    after :: ExtraTurnPlacement.ExtraTurnPlacement
  }
  deriving (Eq, Ord, Show)

-- | What "take an extra turn" writes, and the value the codec elides.
defaultCount :: Quantity.Quantity
defaultCount = Quantity.Literal 1
