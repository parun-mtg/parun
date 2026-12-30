{-# LANGUAGE Safe #-}

module Parun.Types.GraveyardOrder where

-- | A player's standing declaration whether the order of cards put into their
-- graveyard at the same time matters to them (CR 404.3). While it is
-- Indifferent, the default, their batches land in the order they moved,
-- unasked: the player's own choice made in advance, so the engine never sets
-- it.
data GraveyardOrder
  = -- | Any order will do: the batch keeps the order it moved in.
    Indifferent
  | -- | The owner arranges each batch (Prompt.ArrangeGraveyardCards).
    Matters
  deriving (Bounded, Enum, Eq, Ord, Show)
