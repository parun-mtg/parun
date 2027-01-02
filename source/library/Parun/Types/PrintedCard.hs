{-# LANGUAGE Safe #-}

module Parun.Types.PrintedCard where

import qualified Parun.Types.CardName as CardName
import qualified Parun.Types.PrintingIdentity as PrintingIdentity

-- | A physical card behind an object, as a seat that may see it knows it.
data PrintedCard = MkPrintedCard
  { -- | Its Parun.Engine.Card.lookupName, or Printing.filedAs, whatever the object is now.
    name :: CardName.CardName,
    identity :: PrintingIdentity.PrintingIdentity
  }
  deriving (Eq, Ord, Show)
