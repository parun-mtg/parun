{-# LANGUAGE Safe #-}

module Parun.Types.OptionalCost where

import qualified Numeric.Natural as Natural
import qualified Parun.Types.Cost as Cost
import qualified Parun.Types.Keyword as Keyword

-- | CR 118.8b / 601.2b: an optional additional cost, announced as how many
-- times it is paid -- a keyword's (Parun.Engine.Keyword.optionalCost: kicker,
-- squad) or one a face prints (Parun.Types.CastingCosts.optionalCosts: Taste of
-- Paradise's "you may pay {1}{G} any number of times").
--
-- MONOMORPHIC in the keyword, Parun.Types.CostChoice's reason.
data OptionalCost = MkOptionalCost
  { cost :: Cost.Cost Keyword.Keyword,
    -- | The most times it may be paid: Just 1 for "you may pay", Nothing for
    -- "any number of times".
    limit :: Maybe Natural.Natural
  }
  deriving (Eq, Ord, Show)
