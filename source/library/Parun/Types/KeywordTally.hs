{-# LANGUAGE Safe #-}

module Parun.Types.KeywordTally where

import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.Scope as Scope

-- | Parun.Types.Count's scope and filter, read by members: Count itself names
-- Keyword concretely and so cannot sit inside one.
data KeywordTally keyword = MkKeywordTally
  { scope :: Scope.Scope keyword,
    filter :: Filter.Filter keyword
  }
  deriving (Eq, Ord, Show)
