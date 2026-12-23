{-# LANGUAGE Safe #-}

module Parun.Types.EntryController where

import qualified Parun.Types.EntryDivision as EntryDivision
import qualified Parun.Types.PlayerRef as PlayerRef

-- | Who puts a permanent an effect puts onto the battlefield there, and whose
-- control it enters under (CR 110.2a). Into exile, who the effect instructs to
-- exile the card (Object.exiledBy).
data EntryController
  = -- | CR 110.2a: the player the effect instructs puts it there, under their
    -- control -- the resolving controller by default (Relative You), Endless
    -- Whispers' "that player puts" and Thieves' Auction's "each player ... puts".
    Instructed PlayerRef.PlayerRef
  | -- | CR 110.2a: each object's owner puts it there, under their control --
    -- Living Death's and Show and Tell's "each player ... puts".
    EachOwner
  | -- | CR 110.2a's "unless the effect states otherwise": the resolving
    -- controller puts it there, under the named player's control, or with
    -- Nothing its owner's -- Verdant Mastery's "under an opponent's control",
    -- undying's "under its owner's control".
    Stated (Maybe PlayerRef.PlayerRef)
  | -- | CR 110.2a: one player puts every object there, some under a stated
    -- player's control and the rest under their own -- Rootweaver Druid's "one
    -- of those cards ... under your control and the rest ... under their control".
    Divided EntryDivision.EntryDivision
  deriving (Eq, Ord, Show)
