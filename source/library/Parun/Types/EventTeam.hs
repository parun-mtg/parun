{-# LANGUAGE Safe #-}

module Parun.Types.EventTeam where

-- | A team a player joins for an event outside the game, which a playtest
-- card's paragraph heading names ("Team Cloudspire —"). Not CR 808.1's team
-- (Parun.Types.TeamId): the CR never mentions these. Player.eventTeam holds a
-- player's (docs/decisions/where-a-players-event-team-comes-from.md).
data EventTeam
  = -- | Team Cloudspire, as Now THIS Is Aether Racing prints it.
    Cloudspire
  | -- | Team Speed Demons, as Now THIS Is Aether Racing prints it.
    SpeedDemons
  | -- | The Mirran team, as Furnace Oriflamme prints it.
    Mirran
  | -- | The Phyrexian team, as Furnace Oriflamme prints it.
    Phyrexian
  deriving (Bounded, Enum, Eq, Ord, Show)
