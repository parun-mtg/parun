{-# LANGUAGE Safe #-}

module Parun.Types.AffectedPlayers where

import qualified Parun.Types.PlayerScope as PlayerScope

-- | WHICH players a Parun.Types.PlayerEffect installed by a resolution applies
-- to (CR 611.1 / 613.11).
--
-- PARAMETRIC: a CARD writes @AffectedPlayers PlayerRef@
-- (Parun.FilterPositionLintSpec's "no card writes a Specific PlayerRef"), and
-- the store holds @AffectedPlayers PlayerId@, baked as the effect begins:
-- CR 601.2c chose the seat as the spell was cast. An illegal or unfilled slot
-- stores nothing at all (CR 608.2b).
data AffectedPlayers player
  = -- | CR 109.5: a class resolved against the effect's controller on every read.
    Scoped PlayerScope.PlayerScope
  | -- | The players named from outside the effect: the card's reference, or the seat baked from it.
    Named player
  | -- | CR 101.2: every player but the effect's controller and the one named.
    AllBut player
  deriving (Eq, Ord, Show)
