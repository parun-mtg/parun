{-# LANGUAGE Safe #-}

module Parun.Types.RemovePlayerCounters where

import qualified Parun.Types.PlayerCounterKind as PlayerCounterKind
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.SlotName as SlotName

-- | The payload of Parun.Types.Effect's RemovePlayerCounters arm (CR 122).
data RemovePlayerCounters = MkRemovePlayerCounters
  { player :: PlayerRef.PlayerRef,
    kind :: PlayerCounterKind.PlayerCounterKind,
    quantity :: Quantity.Quantity,
    -- | Where to bind how many counters the player lost, for a later effect's "that much".
    tally :: Maybe SlotName.SlotName
  }
  deriving (Eq, Ord, Show)
