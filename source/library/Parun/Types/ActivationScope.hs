{-# LANGUAGE Safe #-}

module Parun.Types.ActivationScope where

import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.Keyword as Keyword

-- | The payload of Parun.Types.SpendScope's Activating arm: which activations
-- one CR 609.4b clause speaks about (CR 602.2b).
data ActivationScope = MkActivationScope
  { -- | Matched against the source of the ability being activated.
    source :: Filter.Filter Keyword.Keyword,
    -- | CR 613.1f: what lent the ability, a card or a lend's own ability; Nothing for any.
    lentBy :: Maybe (Filter.Filter Keyword.Keyword)
  }
  deriving (Eq, Ord, Show)
