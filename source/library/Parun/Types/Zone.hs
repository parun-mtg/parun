{-# LANGUAGE Safe #-}

module Parun.Types.Zone where

data Zone
  = Library
  | Hand
  | Graveyard
  | Battlefield
  | Stack
  | Exile
  | -- | CR 400.1 / 408.1: the command zone, shared across players.
    Command
  | -- | CR 400.1 / 400.2 / 407: the ante zone, shared and public, like exile.
    Ante
  deriving (Bounded, Enum, Eq, Ord, Show)

-- | CR 400.1: whether all players share the zone, rather than each having their own.
shared :: Zone -> Bool
shared zone = case zone of
  Library -> False
  Hand -> False
  Graveyard -> False
  Battlefield -> True
  Stack -> True
  Exile -> True
  Command -> True
  Ante -> True
