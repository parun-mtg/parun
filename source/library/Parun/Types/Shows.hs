{-# LANGUAGE Safe #-}

module Parun.Types.Shows where

import qualified Parun.Types.Audience as Audience
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.ShownCards as ShownCards

-- | CR 401.5 / 400.2: which hidden cards an effect shows, and to whom.
data Shows = MkShows
  { cards :: ShownCards.ShownCards,
    to :: Audience.Audience,
    -- | Only the shown cards the Filter matches; Nothing for every one.
    matching :: Maybe (Filter.Filter Keyword.Keyword)
  }
  deriving (Eq, Ord, Show)
