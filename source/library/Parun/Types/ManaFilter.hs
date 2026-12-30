{-# LANGUAGE Safe #-}

module Parun.Types.ManaFilter where

import qualified Parun.Types.ManaType as ManaType
import qualified Parun.Types.ProductionTag as ProductionTag

-- | Which mana in a pool, or which types CR 106.7's "could produce" admits, a card's text is about.
data ManaFilter
  = -- | Every unit, whatever its type.
    Any
  | -- | CR 106.1a / 106.1b: the units of exactly this type.
    OfType ManaType.ManaType
  | -- | Every unit that is not of this type; "colored mana" is NotOfType Colorless.
    NotOfType ManaType.ManaType
  | -- | CR 106.3: the units produced with this tag; refused at decode where bare types are asked.
    Produced ProductionTag.ProductionTag
  deriving (Eq, Ord, Show)
