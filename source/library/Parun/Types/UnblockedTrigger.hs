{-# LANGUAGE Safe #-}

module Parun.Types.UnblockedTrigger where

import qualified Parun.Types.Batching as Batching
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.Keyword as Keyword

-- | CR 508.3f / 509.3g: "whenever [a creature] attacks and isn't blocked", the
-- Filter naming the creature (Filter.IsSource for the source's own).
-- OneOrMore is CR 603.2c's "one or more creatures", once per attacking player
-- (Coveted Jewel's "an opponent controls ... that player").
data UnblockedTrigger = MkUnblockedTrigger
  { creature :: Filter.Filter Keyword.Keyword,
    batching :: Batching.Batching
  }
  deriving (Eq, Ord, Show)

-- | "Whenever this creature attacks and isn't blocked". The codec's defaults.
defaultValue :: UnblockedTrigger
defaultValue =
  MkUnblockedTrigger
    { creature = Filter.IsSource,
      batching = Batching.EachOccurrence
    }
