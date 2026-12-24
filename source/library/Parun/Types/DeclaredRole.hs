{-# LANGUAGE Safe #-}

module Parun.Types.DeclaredRole where

import qualified Parun.Types.AttackTargetKind as AttackTargetKind
import qualified Parun.Types.BlockRoads as BlockRoads

-- | CR 508.1a / 509.1a: what a creature was declared as earlier this turn, as
-- Parun.Types.Filter's DeclaredThisTurn asks it; `partner` is that type's Filter,
-- asked of a block partner as it was when the block was made (CR 509.3f).
-- `player` is how an attack's defending and attacking players are named: a
-- Parun.Types.PlayerRelation in a Filter, the player itself in a View.
data DeclaredRole player partner
  = -- | CR 508.1a: declared as an attacker; with a kind, one whose CR 508.1b
    -- announcement named this kind of thing (War Historian's "attacked a
    -- battle this turn"); with a defender, one attacking a thing whose CR
    -- 506.2 defending player that is (Jabari's Influence's "attacked you",
    -- CR 508.6, with the kind OfPlayer); with an attacking player, one that
    -- player attacked with (CR 805.10a; Creepy Puppeteer's "you attacked with").
    Attacked (Maybe AttackTargetKind.AttackTargetKind) (Maybe player) (Maybe player)
  | -- | CR 509.1a: declared as a blocker; with Just, one that blocked (CR
    -- 509.3b) an attacking creature the filter matched.
    Blocked (Maybe partner)
  | -- | CR 509.1h: an attacking creature that became blocked, by a creature or
    -- by an effect alone; with Just, one blocked by a creature the filter
    -- matched (CR 509.3d), by one of these roads.
    BlockedBy (Maybe (BlockRoads.BlockRoads, partner))
  | -- | CR 702.154c: declared as an attacker whose enlist cost was paid (CR
    -- 508.1g) by tapping a creature, "it enlisted a creature" (Aradesh, the
    -- Founder).
    Enlisted
  deriving (Eq, Ord, Show)
