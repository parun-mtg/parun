{-# LANGUAGE Safe #-}

module Parun.Types.PermissionVerb where

-- | CR 601.3 / 305.1: what a CR 601.3 permission lets a player do with a card it covers.
--
-- Play is ONE permission, not a cast one beside PlayerEffect.PlayLandsFrom: its
-- once-each-turn budget is spent by a land play or a cast, whichever comes
-- first.
data PermissionVerb
  = -- | CR 601.3: the covered card may be cast, and never played as a land.
    Cast
  | -- | CR 601.3 / 305.1: the covered card may be cast, or played if it is a land.
    Play
  | -- | CR 601.3 / 716.3: the covered card may be cast as an Adventure only.
    CastAsAdventure
  | -- | CR 305.1 / 712.9: the covered card may be played as a land, by any land face, never cast.
    PlayLand
  deriving (Bounded, Enum, Eq, Ord, Show)
