{-# LANGUAGE Safe #-}

module Parun.Types.ChooseInstead where

import qualified Parun.Types.Condition as Condition

-- | CR 700.2's instruction replaced while a condition holds: `ordinary` is the
-- printed instruction, `instead` the one that replaces it.
data ChooseInstead selection = MkChooseInstead
  { condition :: Condition.Condition,
    ordinary :: selection,
    instead :: selection
  }
  deriving (Eq, Ord, Show)
