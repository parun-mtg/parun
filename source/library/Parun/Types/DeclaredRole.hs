{-# LANGUAGE Safe #-}

module Parun.Types.DeclaredRole where

import qualified Parun.Types.AttackTargetKind as AttackTargetKind

-- | CR 508.1a / 509.1a: what a creature was declared as earlier this turn, as
-- Parun.Types.Filter's DeclaredThisTurn asks it; `partner` is that type's Filter,
-- asked of a block partner as it was when the block was made (CR 509.3f).
data DeclaredRole partner
  = -- | CR 508.1a: declared as an attacker; with Just, one whose CR 508.1b
    -- announcement named this kind of thing (War Historian's "attacked a
    -- battle this turn").
    Attacked (Maybe AttackTargetKind.AttackTargetKind)
  | -- | CR 509.1a: declared as a blocker; with Just, one that blocked (CR
    -- 509.3b) an attacking creature the filter matched.
    Blocked (Maybe partner)
  | -- | CR 509.1h / 509.3d: an attacking creature blocked by a creature the
    -- filter matched, one put onto the battlefield blocking it included.
    BlockedBy partner
  deriving (Eq, Ord, Show)
