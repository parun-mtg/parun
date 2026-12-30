{-# LANGUAGE Safe #-}

module Parun.Types.TheseDiscard where

import qualified Parun.Types.ObjectRef as ObjectRef
import qualified Parun.Types.SlotName as SlotName

-- | CR 701.9b: the discard of a set the card names, so no discarding player chooses.
data TheseDiscard = MkTheseDiscard
  { cards :: ObjectRef.ObjectRef,
    -- | Where the cards this discard moved are written.
    discarded :: Maybe SlotName.SlotName
  }
  deriving (Eq, Ord, Show)
