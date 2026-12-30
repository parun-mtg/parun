{-# LANGUAGE Safe #-}

module Parun.Types.CharacteristicPT where

import qualified Parun.Types.Quantity as Quantity

-- | CR 208.2's characteristic-defining power and toughness, evaluated fresh at
-- every projection. On Parun.Types.ActOnPermanents, a pair evaluated once
-- instead (CR 613.2a).
data CharacteristicPT = MkCharacteristicPT
  { power :: Quantity.Quantity,
    toughness :: Quantity.Quantity
  }
  deriving (Eq, Ord, Show)
