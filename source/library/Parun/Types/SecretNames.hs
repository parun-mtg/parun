{-# LANGUAGE Safe #-}

module Parun.Types.SecretNames where

import qualified Numeric.Natural as Natural
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.Keyword as Keyword

-- | Which names a player writes on a list in secret: that many different ones,
-- of the cards in their starting deck the Filter matches.
data SecretNames = MkSecretNames
  { count :: Natural.Natural,
    filter :: Filter.Filter Keyword.Keyword
  }
  deriving (Eq, Ord, Show)
