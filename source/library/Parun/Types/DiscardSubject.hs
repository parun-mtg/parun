{-# LANGUAGE Safe #-}

module Parun.Types.DiscardSubject where

import qualified Parun.Types.PlayerActsOn as PlayerActsOn

-- | CR 603.2: whose discard a discard trigger watches.
data DiscardSubject
  = -- | The bearer is the discarded card, compared by id, its discarder its owner (CR 701.9a).
    Self
  | -- | A player the relation admits discarded a card the Filter admits, as last known.
    Discarder PlayerActsOn.PlayerActsOn
  deriving (Eq, Ord, Show)
