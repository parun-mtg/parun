{-# LANGUAGE Safe #-}

module Parun.Types.CardsFromHand where

import qualified Parun.Types.CostAmount as CostAmount
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.Trait as Trait

-- | The payload of Parun.Types.CostComponent's RevealCardsFromHand arm: exactly
-- this many cards the payer chooses from their own hand among the ones the
-- Filter admits. Living Destiny's "reveal a creature card" is a printed count,
-- and Martyr of Sands' "Reveal X white cards" an announced one (CR 601.2b).
data CardsFromHand keyword = MkCardsFromHand
  { count :: CostAmount.CostAmount,
    whichCards :: Filter.Filter keyword,
    -- | What the cards must hold in common, if anything -- Illuminated Folio's
    -- "two cards from your hand that share a color" (CR 105.2).
    -- Parun.Types.TapPermanents' field, for its reason.
    sharing :: Maybe Trait.Trait
  }
  deriving (Eq, Ord, Show)
