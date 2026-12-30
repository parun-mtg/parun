{-# LANGUAGE Safe #-}

module Parun.Types.GraveyardPartner where

-- | The other half of a Parun.Types.Pool.CardsInGraveyardAnd slot: what one
-- target ranges over beside the cards in a graveyard (CR 115.2).
data GraveyardPartner
  = -- | CR 109.2: creatures on the battlefield (ToCreature).
    BattlefieldCreatures
  | -- | CR 406.1: the cards in exile (ToObject).
    ExiledCards
  | -- | CR 112.1 and 110.1: spells on the stack and battlefield permanents (ToObject).
    SpellsAndPermanents
  deriving (Bounded, Enum, Eq, Ord, Show)
