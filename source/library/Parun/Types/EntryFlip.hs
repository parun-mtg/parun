{-# LANGUAGE Safe #-}

module Parun.Types.EntryFlip where

import qualified Parun.Types.EntryOption as EntryOption

-- | CR 705.2 inside CR 614.1c: the two shapes a coin picks between as a
-- permanent enters (Molten Sentry). Parun.Types.EntryRewrite's ChoiceOf payload
-- with no chooser: no player wins or loses this kind of flip.
--
-- Both fields have the same type, which a positional construction absorbs
-- silently (#2009, #2021): construct with BRACE syntax everywhere.
data EntryFlip = MkEntryFlip
  { heads :: EntryOption.EntryOption,
    tails :: EntryOption.EntryOption
  }
  deriving (Eq, Ord, Show)
