{-# LANGUAGE Safe #-}

module Parun.Types.ConjureEntry where

import qualified Data.Map.Strict as Map
import qualified Parun.Types.CounterKind as CounterKind
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.TapState as TapState

-- | What a conjure onto the battlefield says about the card as it enters: the
-- riders of 'Parun.Types.EntryRiders.EntryRiders' a printed conjure states, and
-- no others.
data ConjureEntry = MkConjureEntry
  { -- | CR 110.5b's status; untapped unless the sentence says otherwise.
    tapped :: TapState.TapState,
    -- | CR 508.4: it enters attacking, and its controller chooses what it attacks.
    attacking :: Bool,
    -- | CR 303.4i / 301.5e: it enters attached to the object or player the slot names.
    attachedTo :: Maybe SlotName.SlotName,
    -- | CR 122.6a: it enters with this many counters of each kind.
    counters :: Map.Map (CounterKind.CounterKind Keyword.Keyword) Quantity.Quantity
  }
  deriving (Eq, Ord, Show)

-- | A bare "onto the battlefield", which the codec writes as the bare tag.
defaultValue :: ConjureEntry
defaultValue = MkConjureEntry {tapped = TapState.Untapped, attacking = False, attachedTo = Nothing, counters = Map.empty}
