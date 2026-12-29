{-# LANGUAGE Safe #-}

module Parun.Types.InstructionR where

import qualified Parun.Types.ControllerRelation as ControllerRelation
import qualified Parun.Types.InstructionRewrite as InstructionRewrite
import qualified Parun.Types.PlayerInstruction as PlayerInstruction

-- | The payload of Parun.Types.ReplacementEffect's InstructionR arm: which
-- instruction it intercepts, whose (CR 109.5), and what happens instead (CR
-- 614.1a). A row that needs to narrow by more is its own arm: DrawCountR's
-- threshold, PerformerR's permanent.
data InstructionR = MkInstructionR
  { instruction :: PlayerInstruction.PlayerInstruction,
    whose :: ControllerRelation.ControllerRelation,
    rewrite :: InstructionRewrite.InstructionRewrite
  }
  deriving (Eq, Ord, Show)
