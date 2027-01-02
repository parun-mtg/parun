{-# LANGUAGE Safe #-}

module Parun.Types.NoteTally where

import qualified Parun.Types.NoteFold as NoteFold
import qualified Parun.Types.NoteList as NoteList
import qualified Parun.Types.PlayerRef as PlayerRef

-- | The payload of Parun.Types.Quantity's NoteTally arm: the numbers on one of
-- a player's lists of notes, folded into one.
data NoteTally = MkNoteTally
  { player :: PlayerRef.PlayerRef,
    list :: NoteList.NoteList,
    fold :: NoteFold.NoteFold
  }
  deriving (Eq, Ord, Show)
