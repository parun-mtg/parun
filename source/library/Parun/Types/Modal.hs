{-# LANGUAGE Safe #-}

module Parun.Types.Modal where

import qualified Data.Sequence as Seq
import qualified Parun.Types.Clause as Clause
import qualified Parun.Types.Mode as Mode
import qualified Parun.Types.ModeMemory as ModeMemory
import qualified Parun.Types.ModeSelection as ModeSelection

-- | CR 700.2: a spell's or ability's modal payload. `modes` is in printed
-- order, indexed by ModeIndex, and NON-EMPTY by invariant: the codec rejects an
-- empty array, there being no NonEmpty Seq in base. A non-modal payload is one
-- Mode with ChooseExactly 1.
data Modal card ability = MkModal
  { modes :: Seq.Seq (Mode.Mode card ability),
    selection :: ModeSelection.ModeSelection,
    -- | Which earlier choices bar a mode (Demonic Pact's rulings). Read where a
    -- triggered ability is put on the stack and an activated one announced
    -- (Parun.Engine.Target.rememberedModes); a spell's is read by nothing.
    memory :: ModeMemory.ModeMemory,
    -- | CR 608.2c: the instruction the chosen modes share, run once after them
    -- and reading every chosen mode's targets (Call Damage Control's "Return
    -- those cards"). Empty on every other payload.
    shared :: Seq.Seq (Clause.Clause card ability)
  }
  deriving (Eq, Ord, Show)
