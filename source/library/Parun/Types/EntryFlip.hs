{-# LANGUAGE Safe #-}

module Parun.Types.EntryFlip where

import qualified Parun.Types.EntryOption as EntryOption

-- | CR 705.2 inside CR 614.1c: the two shapes a coin picks between as a permanent enters.
--
-- Both fields have the same type, so construct with brace syntax: a positional
-- swap is silent.
data EntryFlip ability = MkEntryFlip
  { heads :: EntryOption.EntryOption ability,
    tails :: EntryOption.EntryOption ability
  }
  deriving (Eq, Ord, Show)
