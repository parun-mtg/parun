{-# LANGUAGE Safe #-}

module Parun.Types.Modal where

import qualified Data.Sequence as Seq
import qualified Parun.Types.Clause as Clause
import qualified Parun.Types.Mode as Mode
import qualified Parun.Types.ModeListing as ModeListing
import qualified Parun.Types.ModeMemory as ModeMemory
import qualified Parun.Types.ModeSelection as ModeSelection

-- | CR 700.2: a spell's or ability's modal payload: `modes` in printed order,
-- indexed by ModeIndex and never empty, as the codec enforces. A non-modal
-- payload is one Mode with ChooseExactly 1.
data Modal card ability = MkModal
  { modes :: Seq.Seq (Mode.Mode card ability),
    selection :: ModeSelection.ModeSelection,
    -- | Which earlier choices bar a mode of a triggered or activated ability; unread for a spell.
    memory :: ModeMemory.ModeMemory,
    -- | CR 700.2: whether the modes are a bulleted list's.
    listing :: ModeListing.ModeListing,
    -- | CR 608.2c: what the chosen modes share, run once after them with all their targets.
    shared :: Seq.Seq (Clause.Clause card ability)
  }
  deriving (Eq, Ord, Show)
