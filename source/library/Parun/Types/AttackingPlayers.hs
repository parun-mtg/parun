{-# LANGUAGE Safe #-}

module Parun.Types.AttackingPlayers where

import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.SlotName as SlotName

-- | CR 508.6: the players controlling a creature that is attacking the player
-- the slot names, narrowed to those standing in the given relation to CR
-- 109.5's "you" (Curse of Vitality's "each opponent attacking that player").
--
-- PRESENT tense, unlike Parun.Engine.Turn.attackedThisStep: read off
-- Parun.Types.Combat's live record as the effect applies, so a creature removed
-- from combat (CR 506.4) stops counting.
data AttackingPlayers = MkAttackingPlayers
  { relation :: PlayerRelation.PlayerRelation,
    attacked :: SlotName.SlotName
  }
  deriving (Eq, Ord, Show)
