{-# LANGUAGE Safe #-}

module Parun.Types.NoteFold where

import qualified Data.Set as Set
import qualified Parun.Types.Color as Color

-- | How one of a player's lists of notes (CR 905.2b) becomes a number.
data NoteFold
  = -- | The sum of its numbers (Cogwork Grinder).
    Total
  | -- | The greatest of its numbers (Lurking Automaton).
    Highest
  | -- | CR 105.1: how many of these colours are on it, or of the colours of the object measured.
    Colors (Maybe (Set.Set Color.Color))
  deriving (Eq, Ord, Show)
