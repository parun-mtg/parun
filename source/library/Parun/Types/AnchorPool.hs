{-# LANGUAGE Safe #-}

module Parun.Types.AnchorPool where

import qualified Parun.Types.SlotName as SlotName

-- | Which objects a Parun.Types.Anchor.AnyObject group ranges over.
data AnchorPool
  = -- | CR 109.2: the permanents on the battlefield.
    Permanents
  | -- | CR 406.1: the cards in exile.
    ExiledCards
  | -- | CR 404.1: the cards in every graveyard.
    GraveyardCards
  | -- | CR 401.2: the top card of every library.
    LibraryTops
  | -- | CR 401.1: the cards in every library.
    LibraryCards
  | -- | CR 601.2i: the spells cast this turn by any player, each as it became cast.
    SpellsCastThisTurn
  | -- | CR 608.2c: the objects an earlier clause bound at this slot.
    BoundAt SlotName.SlotName
  deriving (Eq, Ord, Show)
