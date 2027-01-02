{-# LANGUAGE Safe #-}

module Parun.Types.PlayerCounterKind where

-- | CR 122.1: the kinds of counter a PLAYER can have. Its own type, so that "a
-- +1/+1 counter on a player" is unrepresentable. Ordered by rule number.
--
-- A new constructor owes data/cards/aetheric-amplifier.json,
-- data/cards/suncleanser.json and data/cards/final-act.json an entry each:
-- their "each kind of counter" (CR 701.10e) and "loses all counters" are
-- written out one per kind.
data PlayerCounterKind
  = Energy -- CR 107.14
  | Ticket -- CR 107.17
  | Poison -- CR 122.1f
  | -- | CR 122.1i: read by the closed half, for CR 729.1's triggered ability (Parun.Engine.Rad).
    Rad
  | -- | CR 122.1: read by no rule, only by card text.
    Experience
  | -- | CR 122.1: read by no rule, only by card text.
    Point
  | -- | CR 122.1: read by no rule, only by card text.
    Contract
  | -- | CR 122.1: The Merch Booth's symbol, got and spent as energy is (CR 107.14).
    Merch
  | -- | CR 122.1: got and spent by Keyword.Spark's abilities.
    Spark
  | -- | CR 122.1: read by no rule, only by card text.
    Token
  deriving (Bounded, Enum, Eq, Ord, Show)
