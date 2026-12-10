{-# LANGUAGE Safe #-}

module Parun.Types.AnchorPool where

import qualified Parun.Types.SlotName as SlotName

-- | Which objects a Parun.Types.Anchor.AnyObject group ranges over.
data AnchorPool
  = -- | CR 109.2: the permanents on the battlefield (Pattern Matcher).
    Permanents
  | -- | CR 406.1: the cards in exile (Cemetery Illuminator).
    ExiledCards
  | -- | CR 404.1: the cards in every graveyard (Volo, Guide to Monsters).
    GraveyardCards
  | -- | CR 401.2: the top card of every library (Skybreen).
    LibraryTops
  | -- | CR 601.2i: the spells cast this turn by any player, each as it became cast (Twinning Glass).
    SpellsCastThisTurn
  | -- | CR 608.2c: the objects an earlier clause bound at this slot (Creeping Dread).
    BoundAt SlotName.SlotName
  deriving (Eq, Ord, Show)
