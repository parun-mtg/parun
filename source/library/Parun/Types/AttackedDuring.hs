{-# LANGUAGE Safe #-}

module Parun.Types.AttackedDuring where

-- | CR 508.1a / 509.1a: whose window of combat declarations
-- PlayerScope.AttackedYou, PlayerRef.AttackedByBound and Quantity.DeclaredDuring
-- read, relative to the player each names.
-- Bounded and Enum for Parun.Codec.AttackedDuring's Arm.enum.
data AttackedDuring
  = -- | CR 500.1: the attacking player's own most recent turn (Weathered Sentinels).
    TheirLastTurn
  | -- | CR 500.1: the turn in progress (Sandswirl Wanderglyph).
    ThisTurn
  | -- | CR 503.1: since the beginning of the player's most recent upkeep that
    -- has ended (Shape of the Wiitigo).
    SinceTheirLastUpkeep
  | -- | CR 506.1 / 500.8: the player's most recent combat phase that has ended,
    -- this turn's among them (Territorial Hellkite).
    TheirLastCombat
  deriving (Bounded, Enum, Eq, Ord, Show)
