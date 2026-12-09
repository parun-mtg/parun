{-# LANGUAGE Safe #-}

module Parun.Types.GraveyardArrangement where

import qualified Numeric.Natural as Natural

-- | CR 404.3 / 404.2: a player's answer to Prompt.ArrangeGraveyardCards.
data GraveyardArrangement
  = -- | Any order will do: the cards keep the order they hold.
    AnyOrder
  | -- | A permutation of the offered indices, reading from the top down.
    InOrder [Natural.Natural]
  deriving (Eq, Ord, Show)
