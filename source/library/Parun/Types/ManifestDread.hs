{-# LANGUAGE Safe #-}

module Parun.Types.ManifestDread where

import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.SlotName as SlotName

-- | CR 701.62a, performed by these players this many times each.
data ManifestDread = MkManifestDread
  { player :: PlayerRef.PlayerRef,
    -- | How many times each player manifests dread, one CR 701.62a action apiece (CR 701.62b).
    quantity :: Quantity.Quantity,
    -- | The slot for every permanent the manifests put onto the battlefield, Nothing if unread.
    slot :: Maybe SlotName.SlotName
  }
  deriving (Eq, Ord, Show)
