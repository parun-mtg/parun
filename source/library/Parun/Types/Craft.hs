{-# LANGUAGE Safe #-}

module Parun.Types.Craft where

import qualified Parun.Types.Cost as Cost
import qualified Parun.Types.ExileMaterials as ExileMaterials

-- | CR 702.167a's "Craft with [materials] [cost]", the rest of the rule's
-- sentence living in Parun.Engine.Keyword.craft.
--
-- PARAMETRIC in the keyword, for Parun.Types.Equip's reason: both fields can
-- name a Keyword, and Keyword names THIS.
data Craft keyword = MkCraft
  { cost :: Cost.Cost keyword,
    materials :: ExileMaterials.ExileMaterials keyword
  }
  deriving (Eq, Ord, Show)
