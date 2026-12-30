{-# LANGUAGE Safe #-}

module Parun.Types.NewWord where

import qualified Data.Set as Set
import qualified Parun.Types.TextWord as TextWord

-- | CR 612.2: the word a text-changing effect puts in place of the one its
-- controller chooses to replace.
data NewWord
  = -- | Any other word of the family but these, its controller choosing (Artificial Evolution).
    Another (Set.Set TextWord.TextWord)
  | -- | The word the card names, whichever is replaced (New Blood).
    Exactly TextWord.TextWord
  deriving (Eq, Ord, Show)
