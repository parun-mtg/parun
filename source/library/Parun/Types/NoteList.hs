{-# LANGUAGE Safe #-}

module Parun.Types.NoteList where

import qualified Parun.Types.CardName as CardName
import qualified Parun.Types.NotePeriod as NotePeriod

-- | One list of a player's notes: those made for cards of this name (CR
-- 905.2b) in this period.
data NoteList = MkNoteList
  { card :: CardName.CardName,
    during :: NotePeriod.NotePeriod
  }
  deriving (Eq, Ord, Show)
