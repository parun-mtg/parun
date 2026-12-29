{-# LANGUAGE Safe #-}

module Parun.Types.Amass where

import qualified Parun.Types.AmassKind as AmassKind
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.SlotName as SlotName

-- | The payload of Parun.Types.Effect's Amass arm: CR 701.47a's "amass
-- [subtype] N" or CR 701.71a's "empower Jace N", two keyword actions of one
-- shape.
--
-- An amass's subtype is a printed WORD, so CR 612.1 reaches it and
-- Parun.Engine.Projection.Rewrite.rewriteEffect swaps it; the Army type is the
-- rulebook's and appears nowhere here. CR 701.47d's amass without a subtype has
-- errata reading "amass Zombies N", so every printing writes one.
data Amass = MkAmass
  { -- | Who amasses: the resolving controller, or Azog, Moria's Ruin's "its
    -- controller amasses Goblins X" (CR 701.47a's "you" is the amasser).
    player :: PlayerRef.PlayerRef,
    quantity :: Quantity.Quantity,
    kind :: AmassKind.AmassKind,
    -- | CR 701.47c: the Army (or CR 701.71a's Jace) the player chose, bound for a later effect
    -- of the same resolution to name -- Surrounded by Orcs' "where X is the
    -- amassed Army's power". Absent for every amass nothing looks back at.
    --
    -- Bound whether or not the Army received counters, which is rule 701.47c's
    -- own sentence; every amassing player's choice is bound.
    slot :: Maybe SlotName.SlotName
  }
  deriving (Eq, Ord, Show)
