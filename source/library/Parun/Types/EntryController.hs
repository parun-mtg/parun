{-# LANGUAGE Safe #-}

module Parun.Types.EntryController where

import qualified Parun.Types.EntryDivision as EntryDivision
import qualified Parun.Types.PlayerRef as PlayerRef

-- | Who puts a permanent an effect puts onto the battlefield there, and whose
-- control it enters under (CR 110.2a). Into exile, who the effect instructs to
-- exile the card (Object.exiledBy).
data EntryController
  = -- | CR 110.2a: the player instructed, by default the resolving controller, under their control.
    Instructed PlayerRef.PlayerRef
  | -- | CR 110.2a: each object's owner puts it there, under their control.
    EachOwner
  | -- | CR 110.2a: put there by the resolving controller, under this player or, Nothing, its owner.
    Stated (Maybe PlayerRef.PlayerRef)
  | -- | CR 110.2a: one player puts every object there, some of them under another's control.
    Divided EntryDivision.EntryDivision
  deriving (Eq, Ord, Show)
