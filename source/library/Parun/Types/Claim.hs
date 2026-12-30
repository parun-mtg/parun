{-# LANGUAGE Safe #-}

module Parun.Types.Claim where

import qualified Data.Set as Set
import qualified Numeric.Natural as Natural
import qualified Parun.Types.ClaimAxis as ClaimAxis
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.Selection as Selection

-- | What one payment spends out of a pool of objects. Two payments cannot both
-- have the one object (CR 118.3, 118.10), whether they are components of one
-- cost or the costs of two mana abilities the same payment activates.
--
-- A pool and a count, because which object a payment takes is not decided until
-- it is paid. Two claims contend only on one axis: a sacrifice and a tapping
-- may both name one creature and both be paid.
data Claim = MkClaim
  { axis :: ClaimAxis.ClaimAxis,
    pool :: Set.Set ObjectId.ObjectId,
    -- | How many objects the claim takes, or with a selection how many disjoint selections of them.
    count :: Natural.Natural,
    -- | What each selection's objects must be together; Nothing where any of them serve.
    selection :: Maybe Selection.Selection
  }
  deriving (Eq, Ord, Show)
