{-# LANGUAGE Safe #-}

module Parun.Types.MakeForetold where

import qualified Parun.Types.ManaCost as ManaCost
import qualified Parun.Types.ObjectRef as ObjectRef

-- | CR 702.143d: the cards become foretold, and the effect may give them a foretell cost.
data MakeForetold = MkMakeForetold
  { -- | The cards that become foretold.
    cards :: ObjectRef.ObjectRef,
    -- | CR 702.143d: what the foretell cost given takes off the card's mana cost; Nothing for none.
    manaCostReducedBy :: Maybe ManaCost.ManaCost
  }
  deriving (Eq, Ord, Show)
