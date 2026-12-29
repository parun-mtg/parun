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

-- The Chooser and the ZoneScope can name different seats: "target opponent
-- chooses a card in YOUR graveyard".
--
-- The COUNT is per CHOOSER (Fall of the Thran's "each player returns two land
-- cards"), except under Chooser.TheControllerInEach, where it is per graveyard.
-- An exact count names DISTINCT cards, so each card picked is dropped from the
-- candidates before the next ask (CR 608.2c), and CR 609.3 covers a shortfall.
data ChosenCardInGraveyard = MkChosenCardInGraveyard
  { chooser :: Chooser.Chooser,
    players :: ZoneScope.ZoneScope,
    filter :: Filter.Filter Keyword.Keyword,
    count :: HowMany.HowMany,
    -- | CR 608.2d: the most each chooser's picks may sum to -- Lively Dirge's
    -- "with total mana value 4 or less". Beside a count of UpTo only
    -- (Parun.EffectLintSpec).
    total :: Maybe TotalCap.TotalCap,
    -- | CR 608.2d: characteristics no two of a chooser's picks share, Eerie
    -- Ultimatum's "with different names" (CR 201.2b); empty is no such bound.
    -- Read where the total is. Proved by the Eerie Ultimatum scenarios.
    differentIn :: Set.Set DifferentIn.DifferentIn
  }
  deriving (Eq, Ord, Show)
