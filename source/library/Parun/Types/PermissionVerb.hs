{-# LANGUAGE Safe #-}

module Parun.Types.PermissionVerb where

-- | CR 601.3 / 305.1: what a CR 601.3 permission lets a player do with a card
-- it covers.
--
-- A field of the permission rather than an arm beside
-- Parun.Types.PlayerEffect's PlayLandsFrom, because a Play permission is ONE
-- permission: its once-each-turn budget (Parun.Types.PermissionLimit) is spent
-- by a land play or a cast, whichever comes first.
data PermissionVerb
  = -- | CR 601.3: the covered card may be cast, and never played as a land.
    Cast
  | -- | CR 601.3 / 305.1: the covered card may be cast, or played if it is a land.
    Play
  | -- | CR 601.3 / 716.3: the covered card may be cast as an Adventure only.
    CastAsAdventure
  | -- | CR 305.1 / 712.9: the covered card may be played as a land, by any land face, and never cast.
    PlayLand
  deriving (Bounded, Enum, Eq, Ord, Show)
