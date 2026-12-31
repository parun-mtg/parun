{-# LANGUAGE Safe #-}

module Parun.Types.DieRollRewrite where

import qualified Parun.Types.IgnoredRoll as IgnoredRoll

-- | CR 706.1 / 614.1a: how a replacement rewrites one instruction's die rolls.
data DieRollRewrite
  = -- | CR 614.1a / 706.6: roll that many dice plus one, ignoring the roll the IgnoredRoll names.
    ExtraIgnoring IgnoredRoll.IgnoredRoll
  | -- | CR 614.1a / 706.6: roll two of each die, ignoring one roll of each pair, the roller's choice.
    EachTwice
  | -- | CR 614.1a / 614.6: may flip a coin for each d20 instead, tails reading 1 and heads 20.
    FlipCoinInstead
  deriving (Eq, Ord, Show)
