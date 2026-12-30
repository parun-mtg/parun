{-# LANGUAGE Safe #-}

module Parun.Types.PregameExile where

import qualified Numeric.Natural as Natural
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.Keyword as Keyword

-- | CR 607.2n: a static ability letting its card's owner, before shuffling
-- their deck to start the game, reveal the card from that deck and exile cards
-- they brought that are not in it.
data PregameExile = MkPregameExile
  { -- | What each card exiled must be.
    filter :: Filter.Filter Keyword.Keyword,
    -- | How many cards each card revealed exiles at least.
    atLeast :: Natural.Natural,
    -- | How many at most; Nothing for "or more".
    atMost :: Maybe Natural.Natural
  }
  deriving (Eq, Ord, Show)
