{-# LANGUAGE Safe #-}

module Parun.Types.EachCardInGraveyard where

import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.ZoneScope as ZoneScope

-- | CR 404.1: every card in the named players' graveyards that matches.
data EachCardInGraveyard = MkEachCardInGraveyard
  { graveyards :: ZoneScope.ZoneScope,
    filter :: Filter.Filter Keyword.Keyword
  }
  deriving (Eq, Ord, Show)
