{-# LANGUAGE Safe #-}

module Parun.Types.AffectedPlayers where

import qualified Parun.Types.PlayerScope as PlayerScope

-- | WHICH players a Parun.Types.PlayerEffect installed by a resolution applies
-- to (CR 611.1 / 613.11): a CLASS relative to the effect's controller ("your
-- opponents"), the seat a player reference answers ("target player"), or every
-- seat but that one and the controller's (AllBut). The printed carrier
-- (Parun.Types.PlayerStaticAbility) keeps the bare PlayerScope, a static
-- ability having no slots.
--
-- PARAMETRIC: a CARD writes @AffectedPlayers PlayerRef@, and the store holds
-- @AffectedPlayers PlayerId@, with Parun.Engine.Resolve baking the one into the
-- other as the effect begins. Parun.FilterPositionLintSpec's "no card writes a
-- Specific PlayerRef" keeps a seat out of the card's reference.
--
-- BAKED rather than dynamic, by CR 601.2c, which chose the seat as the spell
-- was cast, and not by CR 611.2c, whose freeze is about OBJECTS. An illegal or
-- unfilled slot stores nothing at all (CR 608.2b).
data AffectedPlayers player
  = -- | CR 109.5, resolved against the effect's controller on every read --
    -- Silence's "your opponents".
    Scoped PlayerScope.PlayerScope
  | -- | The players named from outside the effect: a player reference on the
    -- card (Cease-Fire's "target player", Reflector Mage's "that creature's
    -- owner"), and the seat it answered once Resolve has baked it.
    Named player
  | -- | CR 101.2: every player but the effect's controller and the one named, as
    -- Named names it -- Choose Your Champion's "only you and the chosen player".
    AllBut player
  deriving (Eq, Ord, Show)
