{-# LANGUAGE Safe #-}

module Parun.Types.ActedCards where

-- | Which of a GameEvent.CountedAct's cards a trigger watching the act asks for.
data ActedCards
  = -- | Whatever cards it was done to.
    Any
  | -- | One or more other than the ability's source.
    Others
  | -- | The ability's source, the card in a graveyard collected as evidence (CR 701.59a).
    --
    -- Unprinted: of any act but PlayerAction.CollectEvidence;
    -- Parun.FilterPositionLintSpec's "CR 701.59a no card watches for itself in
    -- another act" keeps it out of card data.
    Itself
  deriving (Bounded, Enum, Eq, Ord, Show)
