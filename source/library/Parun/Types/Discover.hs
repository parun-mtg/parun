{-# LANGUAGE Safe #-}

module Parun.Types.Discover where

import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.SlotName as SlotName

-- | The payload of Parun.Types.Effect's Discover arm: who discovers
-- (CR 701.57a), the N, and where the discovered card is bound.
--
-- `slot` binds CR 701.57c's "discovered card" by its id in exile, which it has
-- left by the time a later clause reads it (CR 608.2h). Nothing is bound when
-- the walk ran out of library.
data Discover = MkDiscover
  { player :: PlayerRef.PlayerRef,
    quantity :: Quantity.Quantity,
    slot :: Maybe SlotName.SlotName
  }
  deriving (Eq, Ord, Show)
