{-# LANGUAGE Safe #-}

module Parun.Types.ModifiedRoll where

import qualified Numeric.Natural as Natural
import qualified Parun.Types.Cost as Cost
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.PermissionLimit as PermissionLimit
import qualified Parun.Types.RollModifier as RollModifier

-- | The payload of Parun.Types.PlayerEffect's ModifyDieRoll arm: a modifier
-- this player's die rolls take from a source OTHER than the instruction that
-- ordered them (CR 706.2). NOT a Parun.Types.ReplacementEffect: CR 614.1a's
-- loop runs before a die has come up, where every modifier here arrives after
-- one has.
--
-- `sides` is the die the modifier states (CR 706.1a), and Nothing any die.
--
-- `natural` is the NATURAL number the modifier states the die came up (CR
-- 706.2b considers rerolls before any increase or decrease), and Nothing any.
-- Read by a Reroll alone.
--
-- `cost` is CR 706.2a's "associated cost", paid by the player the MODIFIER's
-- carrier names as "you" (CR 109.5), who is not always the roller: Wall of
-- Fortune's scope is every player and its "you" is the Wall's controller.
--
-- `limit` is the printed budget on taking the modifier at all, "Do this only
-- once each turn", spent only when it is taken.
--
-- Unprinted: a modifier that is MANDATORY. CR 706.2a allows one and no printing
-- states one (Scryfall o:reroll, 2026-09-22). It would need a STOP first: the
-- offer is re-read against each new natural result, so the decline is what ends
-- Parun.Engine.Resolve.Arms.Damage's `rerolling`, and a mandatory modifier
-- stating neither `sides` nor `natural` would match its own output forever.
--
-- Construct with BRACE syntax: `sides` and `natural` are two Naturals in a row,
-- and positional construction that transposed them would compile.
data ModifiedRoll = MkModifiedRoll
  { sides :: Maybe Natural.Natural,
    natural :: Maybe Natural.Natural,
    modifier :: RollModifier.RollModifier,
    cost :: Maybe (Cost.Cost Keyword.Keyword),
    limit :: PermissionLimit.PermissionLimit
  }
  deriving (Eq, Ord, Show)
