{-# LANGUAGE Safe #-}

module Parun.Types.CardsFromHand where

import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.ObjectCount as ObjectCount
import qualified Parun.Types.Trait as Trait

-- | The payload of Parun.Types.CostComponent's RevealCardsFromHand arm: this
-- many cards the payer chooses from their own hand among the ones the Filter
-- admits, or every one of them.
data CardsFromHand keyword = MkCardsFromHand
  { count :: ObjectCount.ObjectCount,
    whichCards :: Filter.Filter keyword,
    -- | What the cards must hold in common, if anything (CR 105.2).
    sharing :: Maybe Trait.Trait
  }
  deriving (Eq, Ord, Show)
