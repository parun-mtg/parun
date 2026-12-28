{-# LANGUAGE Safe #-}

module Parun.Types.PlayerCounterKind where

-- | CR 122.1: a marker on an object OR a player. Player counters are a DISJOINT
-- domain from object CounterKind -- object-only kinds are CR 122.1a-e,g-h,
-- player-only ones CR 122.1f,i, CR 107.14 and CR 107.17 -- so this is its own
-- type, keeping "a +1/+1 counter on a player" unrepresentable.
--
-- Like CounterKind and Keyword this is a CLASSIFICATION, not an effect identity:
-- the rules core reads counts by kind (CR 704.5c, CR 107.14) and never cases on
-- a card.
--
-- Ord is load-bearing: PlayerCounterKind is a Map key on Player.counters.
-- Constructors are ordered by rule number so the type stays diffable against the
-- rules.
--
-- A new constructor owes data/cards/aetheric-amplifier.json an entry: its "each
-- kind of counter you have" (CR 701.10e) is one PlayerCountersPart per kind.
-- It owes data/cards/suncleanser.json and data/cards/final-act.json one too:
-- their "loses all counters" is one RemovePlayerCounters per kind.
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
  deriving (Bounded, Enum, Eq, Ord, Show)
