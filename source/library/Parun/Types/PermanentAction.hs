{-# LANGUAGE Safe #-}

module Parun.Types.PermanentAction where

-- | Something a permanent does that a "whenever [a permanent] <acts>" trigger
-- (CR 603.2) watches. Each constructor cites the rule that places the moment.
data PermanentAction
  = -- | CR 702.100b: only when the evolve ability put one or more counters.
    Evolve
  | -- | CR 702.140d: a mutating creature spell merged with it.
    Mutate
  | -- | In no CR rule: a card with augment was combined with it.
    Augment
  | -- | CR 702.149c: only when the training ability put one or more counters.
    Train
  | -- | CR 701.43a: its exert was paid (CR 701.43d); a second exert is a second act (CR 701.43b).
    Exert
  | -- | CR 701.44b, even where some or all of the explore was impossible.
    Explore
  | -- | CR 701.50f; CR 701.50e's connive 0 is none.
    Connive
  | -- | CR 701.27b: a face-up permanent was turned face down (CR 708.2).
    TurnFaceDown
  | -- | CR 708.7: a face-down permanent was turned face up, recorded as GameEvent.TurnedFaceUp.
    TurnFaceUp
  | -- | The Unstable FAQ: its controller cranked this Contraption.
    Crank
  | -- | CR 701.52a: its controller visited this Attraction, their roll lighting up on it.
    Visit
  | -- | CR 702.26b: it phased out, directly or indirectly (CR 702.26g).
    PhaseOut
  | -- | CR 702.26c: it phased in.
    PhaseIn
  | -- | CR 702.30a: its echo cost was paid, however it was paid.
    --
    -- (Shah of Naar Isle's ruling, 2007-05-01)
    PayEcho
  | -- | CR 702.24a: its cumulative upkeep was paid.
    PayCumulativeUpkeep
  | -- | CR 702.24a: its cumulative upkeep was not paid, recorded before the sacrifice that follows.
    DeclineCumulativeUpkeep
  | -- | CR 701.14a, only where CR 701.14b let it happen; a self-fight (CR 701.14c) is one act.
    Fight
  | -- | CR 701.54a: its controller chose it as their Ring-bearer, even if it already was.
    ChosenAsRingBearer
  | -- | Alchemy's specialize, digital-only: it became another card, which is what then triggers.
    Specialize
  | -- | Pirk, Heroic Captain: station unlocked its highest station number (Parun.Engine.Station).
    FullyStation
  deriving (Bounded, Enum, Eq, Ord, Show)
