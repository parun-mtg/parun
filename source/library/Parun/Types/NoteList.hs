{-# LANGUAGE Safe #-}

module Parun.Types.NoteList where

import qualified Parun.Types.CardName as CardName
import qualified Parun.Types.NotePeriod as NotePeriod

-- | One list of a player's notes: those made in this period for cards of this
-- name (CR 905.2b), or under a name several cards share (Guildmark's "guild").
data NoteList = MkNoteList
  { card :: CardName.CardName,
    during :: NotePeriod.NotePeriod
  }
  deriving (Eq, Ord, Show)
