{-# LANGUAGE Safe #-}

module Parun.Types.PlayerCounterKind where

-- | CR 122.1: the kinds of counter a PLAYER can have. Its own type, so that "a
-- +1/+1 counter on a player" is unrepresentable. Constructors are ordered by
-- rule number.
--
-- A new constructor owes data/cards/aetheric-amplifier.json an entry: its "each
-- kind of counter you have" (CR 701.10e) is one PlayerCountersPart per kind. It
-- owes data/cards/suncleanser.json and data/cards/final-act.json one too: their
-- "loses all counters" is one RemovePlayerCounters per kind.
data PlayerCounterKind
  = Energy -- CR 107.14
  | Ticket -- CR 107.17
  | Poison -- CR 122.1f
  | -- | CR 122.1i. The one player counter the rules attach a whole ABILITY to:
    -- "one or more rad counters on a player cause a triggered ability to trigger
    -- at the beginning of that player's precombat main phase", whose text rule
    -- 729.1 writes out and Parun.Engine.Rad mints. So unlike Experience below,
    -- this constructor is not vocabulary alone -- the closed half reads it,
    -- exactly as it reads Poison for CR 704.5c.
    Rad
  | -- | CR 122.1: read by no rule, only by card text. Last, having no rule number
    -- to sort by.
    Experience
  | -- | CR 122.1's bare first sentence, Experience's posture: vocabulary only,
    -- read by nothing but card text -- Raiders' Allegiance's point counters.
    Point
  | -- | CR 122.1's bare first sentence, Experience's posture: Miss Highwater's
    -- contract counters.
    Contract
  | -- | The Merch Booth's \10070, which its text gets and spends: a counter as
    -- energy is one (CR 107.14).
    Merch
  deriving (Bounded, Enum, Eq, Ord, Show)
