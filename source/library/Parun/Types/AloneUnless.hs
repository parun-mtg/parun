{-# LANGUAGE Safe #-}

module Parun.Types.AloneUnless where

import qualified Parun.Types.AbilityName as AbilityName
import qualified Parun.Types.Affected as Affected
import qualified Parun.Types.CompanyCount as CompanyCount
import qualified Parun.Types.Condition as Condition
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.Keyword as Keyword

-- | CR 506.5 / 508.1c / 509.1b: which creatures can't attack (or block) without
-- the company `others` demands, what that company must be, and CR 508.1c's
-- "unless" gate.
data AloneUnless = MkAloneUnless
  { affected :: Affected.Affected,
    -- | What `others` counts, read in the RESTRICTED creature's context; Nothing is any other.
    alongside :: Maybe (Filter.Filter Keyword.Keyword),
    -- | How many of them the declaration must hold. One other when elided.
    others :: CompanyCount.CompanyCount,
    -- | Nothing is the unconditional restriction.
    unless :: Maybe Condition.Condition,
    -- | CR 116.2d: Parun.Types.AffectedUnless.name's field on these arms.
    name :: Maybe AbilityName.AbilityName
  }
  deriving (Eq, Ord, Show)
