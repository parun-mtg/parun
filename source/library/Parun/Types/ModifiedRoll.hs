{-# LANGUAGE Safe #-}

module Parun.Types.ModifiedRoll where

import qualified Numeric.Natural as Natural
import qualified Parun.Types.Cost as Cost
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.PermissionLimit as PermissionLimit
import qualified Parun.Types.RollModifier as RollModifier

-- | CR 706.2: a modifier this player's die rolls take from a source other than
-- the instruction that ordered them. Not a Parun.Types.ReplacementEffect:
-- CR 614.1a's loop runs before a die has come up.
--
-- `sides` is the die it states (CR 706.1a) and `natural` the natural number
-- (CR 706.2b), which a Reroll alone reads; Nothing is any. `cost` (CR 706.2a)
-- is paid by the modifier's "you" (CR 109.5), not always the roller. `limit` is
-- spent only when the modifier is taken.
--
-- Unprinted: a REROLL that is mandatory, as a shift may be (RollShift.mandatory).
-- CR 706.2a allows one and no printing states one (Scryfall o:reroll,
-- 2026-09-22). It would need a STOP first: the offer is re-read against each new
-- natural result, so the decline is what ends Parun.Engine.Resolve.Arms.Damage's
-- `rerolling`, and a mandatory one stating neither `sides` nor `natural` would
-- match its own output forever.
--
-- Construct with brace syntax: transposing `sides` and `natural` would compile.
data ModifiedRoll = MkModifiedRoll
  { sides :: Maybe Natural.Natural,
    natural :: Maybe Natural.Natural,
    modifier :: RollModifier.RollModifier,
    cost :: Maybe (Cost.Cost Keyword.Keyword),
    limit :: PermissionLimit.PermissionLimit
  }
  deriving (Eq, Ord, Show)
