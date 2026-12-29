{-# LANGUAGE Safe #-}

module Parun.Types.DieRollRewrite where

import qualified Parun.Types.IgnoredRoll as IgnoredRoll

-- | CR 706.1 / 614.1a: how a replacement rewrites one instruction's die rolls.
--
-- A type rather than a payload-free Parun.Types.ReplacementEffect arm, for
-- Parun.Types.InstructionRewrite's reason: a replacement effect is classified by the
-- event class it intercepts AND the rewrite shape it applies.
data DieRollRewrite
  = -- | CR 614.1a / 706.6: Pixie Guide's "instead roll that many dice plus one
    -- and ignore the lowest roll", the IgnoredRoll saying which. A second such
    -- row adds a second die and a second ignore (CR 614.5).
    ExtraIgnoring IgnoredRoll.IgnoredRoll
  | -- | Pokey, the Scallywagg's "if you would roll a d20, you may instead flip a
    -- coin. Tails is 1 and heads is 20" (CR 614.1a / 614.6): the roll does not
    -- happen, and a coin is flipped for each of its d20s, read back as that
    -- die's result. Counts as flipping a coin.
    FlipCoinInstead
  deriving (Eq, Ord, Show)
