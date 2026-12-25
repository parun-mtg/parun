{-# LANGUAGE Safe #-}

module Parun.Types.PermanentAction where

-- | Something a permanent does that a "whenever [a permanent] <acts>" trigger
-- (CR 603.2) watches, with no payload of its own (an explore's reveal rides on
-- Parun.Types.PermanentActed). Recorded by
-- Parun.Types.GameEvent's PermanentActed, matched by
-- Parun.Types.TriggerCondition's PermanentActs and looked back on by
-- Parun.Types.Filter's ActedThisTurn. Each constructor's comment names
-- the rule that places the moment.
data PermanentAction
  = -- | CR 702.100b: only when the evolve ability put one or more counters.
    Evolve
  | -- | CR 702.140d: a mutating creature spell merged with it.
    Mutate
  | -- | CR 702.149c: only when the training ability put one or more counters.
    Train
  | -- | CR 701.43a, only where the exert was paid, so CR 701.43d's "when you
    -- do" links by construction; a second exert is a second act (CR 701.43b).
    Exert
  | -- | CR 701.44b, even where some or all of the explore was impossible.
    Explore
  | -- | CR 701.50f; CR 701.50e's connive 0 is none.
    Connive
  | -- | CR 701.27b: a face-up permanent was turned face down (CR 708.2).
    TurnFaceDown
  | -- | CR 708.7: a face-down permanent was turned face up, recorded as
    -- Parun.Types.GameEvent's TurnedFaceUp.
    TurnFaceUp
  | -- | The Unstable FAQ: its controller cranked this Contraption, as the CRANK!
    -- counter reached its sprocket (Parun.Engine.Contraption.crank).
    Crank
  | -- | CR 702.26b: it phased out, directly or indirectly (CR 702.26g).
    PhaseOut
  | -- | CR 702.26c: it phased in.
    PhaseIn
  | -- | CR 702.30a: its echo cost was paid, however it was paid (Shah of Naar
    -- Isle's ruling).
    PayEcho
  | -- | CR 702.24a: its cumulative upkeep was paid.
    PayCumulativeUpkeep
  | -- | CR 702.24a: its cumulative upkeep was offered and not paid, recorded
    -- before the sacrifice that follows.
    DeclineCumulativeUpkeep
  | -- | CR 701.14a, only where CR 701.14b let the fight happen; a self-fight
    -- (CR 701.14c) is one act.
    Fight
  | -- | CR 701.54a: its controller chose it as their Ring-bearer, even one that
    -- already was (Call of the Ring's ruling).
    ChosenAsRingBearer
  deriving (Bounded, Enum, Eq, Ord, Show)
