{-# LANGUAGE Safe #-}

module Parun.Types.ChosenCardInGraveyard where

import qualified Data.Set as Set
import qualified Parun.Types.Chooser as Chooser
import qualified Parun.Types.DifferentIn as DifferentIn
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.HowMany as HowMany
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.TotalCap as TotalCap
import qualified Parun.Types.ZoneScope as ZoneScope

-- | CR 404.1 with a choice: who picks, whose graveyards are looked at, what
-- may be picked, and HOW MANY.

-- The Chooser and the ZoneScope can name different seats. The count is per
-- chooser, except under Chooser.TheControllerInEach, where it is per graveyard.
-- An exact count names distinct cards (CR 608.2c), and CR 609.3 covers a
-- shortfall.
data ChosenCardInGraveyard = MkChosenCardInGraveyard
  { chooser :: Chooser.Chooser,
    players :: ZoneScope.ZoneScope,
    filter :: Filter.Filter Keyword.Keyword,
    count :: HowMany.HowMany,
    -- | CR 608.2d: the most a chooser's picks may sum to; UpTo counts only (Parun.EffectLintSpec).
    total :: Maybe TotalCap.TotalCap,
    -- | CR 608.2d: characteristics no two of a chooser's picks share; empty is no such bound.
    --
    -- Read where `total` is (data/scenarios/eerie-ultimatum-*.json).
    differentIn :: Set.Set DifferentIn.DifferentIn
  }
  deriving (Eq, Ord, Show)
