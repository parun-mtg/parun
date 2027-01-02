{-# LANGUAGE Safe #-}

module Parun.Types.InstructionR where

import qualified Parun.Types.ControllerRelation as ControllerRelation
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.InstructionRewrite as InstructionRewrite
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.PlayerInstruction as PlayerInstruction

-- | The payload of Parun.Types.ReplacementEffect's InstructionR arm: which
-- instruction it intercepts, whose (CR 109.5), and what happens instead
-- (CR 614.1a).
data InstructionR = MkInstructionR
  { instruction :: PlayerInstruction.PlayerInstruction,
    whose :: ControllerRelation.ControllerRelation,
    -- | CR 609.1: what the spell whose effect gives the instruction must match; Nothing admits any.
    spellFilter :: Maybe (Filter.Filter Keyword.Keyword),
    rewrite :: InstructionRewrite.InstructionRewrite
  }
  deriving (Eq, Ord, Show)
