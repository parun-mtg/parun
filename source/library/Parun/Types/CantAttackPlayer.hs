{-# LANGUAGE Safe #-}

module Parun.Types.CantAttackPlayer where

import qualified Data.Set as Set
import qualified Parun.Types.AbilityName as AbilityName
import qualified Parun.Types.Affected as Affected
import qualified Parun.Types.AttackTargetKind as AttackTargetKind
import qualified Parun.Types.Condition as Condition
import qualified Parun.Types.PlayerScope as PlayerScope

-- | CR 508.1c's PAIRWISE restriction: which creatures are restricted, whose
-- side of the board they may not attack, which of CR 506.3's attackable things
-- on that side are barred, and CR 508.1c's "unless" gate.
data CantAttackPlayer = MkCantAttackPlayer
  { affected :: Affected.Affected,
    defenders :: PlayerScope.PlayerScope,
    -- | CR 506.3: which announcements aimed at a player in 'defenders' are barred; empty is none.
    --
    -- No card writes OfBattle (Scryfall @o:/can't attack .*battles/@,
    -- 2026-09-01, no hit), so that arm is a regression fence.
    kinds :: Set.Set AttackTargetKind.AttackTargetKind,
    -- | Nothing is the unconditional restriction.
    unless :: Maybe Condition.Condition,
    -- | CR 116.2d: the stating ability's name, by which a payment ignores it.
    name :: Maybe AbilityName.AbilityName
  }
  deriving (Eq, Ord, Show)
