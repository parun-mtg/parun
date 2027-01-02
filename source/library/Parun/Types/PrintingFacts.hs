{-# LANGUAGE Safe #-}

module Parun.Types.PrintingFacts where

import qualified Data.Set as Set
import qualified Parun.Types.PrintingMark as PrintingMark
import qualified Parun.Types.Rarity as Rarity

-- | What a card in a game can ask of a printing beside its set and number
-- (Parun.Types.PrintingIdentity). No characteristic (CR 109.3) and not
-- copiable (CR 707.2).
data PrintingFacts = MkPrintingFacts
  { rarity :: Rarity.Rarity,
    marks :: Set.Set PrintingMark.PrintingMark
  }
  deriving (Eq, Ord, Show)
