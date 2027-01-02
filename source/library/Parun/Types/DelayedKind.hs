{-# LANGUAGE Safe #-}

module Parun.Types.DelayedKind where

import qualified Numeric.Natural as Natural

-- | What an armed delayed triggered ability is, which a "boon" condition reads.
data DelayedKind
  = -- | CR 603.7: an ordinary delayed triggered ability.
    Ordinary
  | -- | A boon, by how many times it has yet to trigger (Tenacious Pup's ruling, of a one-time one).
    Boon Natural.Natural
  | -- | CR 603.2: an object's own ability an effect said triggers: it fires once, with no event.
    Forced
  deriving (Eq, Ord, Show)
