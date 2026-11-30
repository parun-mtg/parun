{-# LANGUAGE DeriveDataTypeable #-}

module Parun.Types.ChosenCardInGraveyard where

import qualified Data.Data as Data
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

-- The Chooser and the ZoneScope are different questions and are easy to
-- confuse -- "target opponent chooses a card in YOUR graveyard" names two
-- different seats -- so they are named rather than positional.
--
-- The COUNT is per CHOOSER: Fall of the Thran's "each player returns two land
-- cards from their graveyard" is two each, and Liliana, the Necromancer's "up
-- to two creature cards from graveyards" any number up to two
-- (Chooser.TheControllerInEach's is per graveyard instead). An exact count
-- names DISTINCT cards, so each card picked is dropped from the candidates
-- before the next ask (CR 608.2c's rules of English), and CR 609.3 covers the
-- shortfall -- a graveyard holding fewer matches than the count gives what it has.
data ChosenCardInGraveyard = MkChosenCardInGraveyard
  { chooser :: Chooser.Chooser,
    players :: ZoneScope.ZoneScope,
    filter :: Filter.Filter Keyword.Keyword,
    count :: HowMany.HowMany,
    -- | CR 608.2d: the most each chooser's picks may sum to -- Lively Dirge's
    -- "with total mana value 4 or less". Read only beside a count of UpTo.
    total :: Maybe TotalCap.TotalCap,
    -- | CR 608.2d: characteristics no two of a chooser's picks share, Eerie
    -- Ultimatum's "with different names" (CR 201.2b); empty is no such bound.
    -- Read where the total is. Proved by the Eerie Ultimatum scenarios.
    differentIn :: Set.Set DifferentIn.DifferentIn
  }
  deriving (Data.Data, Eq, Ord, Show)
