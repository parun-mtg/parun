{-# LANGUAGE Safe #-}

module Parun.Types.HexproofExemption where

import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.Untargetable as Untargetable

-- | CR 702.11e / 702.18a: what the player this applies to may target as though
-- it didn't have hexproof, "hexproof from [quality]" included, or shroud.
-- Protection, and whichever of the two is not waived, stay.
data HexproofExemption = MkHexproofExemption
  { -- | The permanents exempted; CR 109.5's "you" is the effect's controller.
    permanents :: Filter.Filter Keyword.Keyword,
    -- | Whether players are exempted too (CR 702.11c).
    players :: Bool,
    -- | Which of the two it waives.
    waives :: Untargetable.Untargetable
  }
  deriving (Eq, Ord, Show)
