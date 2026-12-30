{-# LANGUAGE Safe #-}

module Parun.Types.Cloak where

import qualified Parun.Types.ObjectRef as ObjectRef
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.TapState as TapState

-- | CR 701.58a: who cloaks which cards.
data Cloak = MkCloak
  { -- | The players instructed to cloak, under whose control the permanent enters (CR 110.2a).
    player :: PlayerRef.PlayerRef,
    -- | Cards named before any is cloaked; Nothing is the top card of each player's own library.
    cards :: Maybe ObjectRef.ObjectRef,
    -- | Whether those cards, cloaked one at a time (CR 701.58e), go in a random order.
    shuffled :: Bool,
    -- | CR 110.5b: the status the permanents enter with.
    tapped :: TapState.TapState,
    -- | Where the permanents the cloaks put onto the battlefield are bound, for a later effect.
    slot :: Maybe SlotName.SlotName
  }
  deriving (Eq, Ord, Show)
