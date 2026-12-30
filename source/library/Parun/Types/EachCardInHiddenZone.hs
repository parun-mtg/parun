{-# LANGUAGE Safe #-}

module Parun.Types.EachCardInHiddenZone where

import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.HiddenZone as HiddenZone
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.ZoneScope as ZoneScope

-- | CR 400.1 / 109.2a: every card the optional Filter matches in the named
-- players' hands or libraries, swept when the effect executes (CR 608.2h) and
-- never a target (CR 115.10a).
--
-- Parun.Types.GameState hides nothing (CR 400.2), so a card sweeping another
-- player's hand or library must itself print the reveal (CR 701.20a) or the
-- look (CR 701.20e) that shows it first.
data EachCardInHiddenZone = MkEachCardInHiddenZone
  { zone :: HiddenZone.HiddenZone,
    scope :: ZoneScope.ZoneScope,
    filter :: Maybe (Filter.Filter Keyword.Keyword)
  }
  deriving (Eq, Ord, Show)
