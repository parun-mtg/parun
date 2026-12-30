{-# LANGUAGE Safe #-}

module Parun.Types.OnePer where

import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.KeywordTally as KeywordTally

-- | CR 608.2d: a quality each pick from a group answers for one value of, which
-- no other pick answers for.
data OnePer
  = -- | Each color (CR 105.1) among the permanents this matches.
    ColorAmong (Filter.Filter Keyword.Keyword)
  | -- | Each card type (CR 205.2a), or each among what the tally matches.
    CardType (Maybe (KeywordTally.KeywordTally Keyword.Keyword))
  | -- | Each player (CR 108.3).
    Owner
  deriving (Eq, Ord, Show)
