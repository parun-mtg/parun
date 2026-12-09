{-# LANGUAGE Safe #-}

module Parun.Types.CardsFromHand where

import qualified Parun.Types.CostAmount as CostAmount
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.Trait as Trait

-- | The payload of Parun.Types.CostComponent's ExileCardsFromHand and
-- RevealCardsFromHand arms: exactly this many cards the payer chooses from their
-- own hand among the ones the Filter admits. Cadaverous Bloom's "Exile a card
-- from your hand" is a printed count, and March of Wretched Sorrow's "exile any
-- number of black cards" and Martyr of Sands' "Reveal X white cards" announced
-- ones (CR 601.2b).
data CardsFromHand keyword = MkCardsFromHand
  { count :: CostAmount.CostAmount,
    whichCards :: Filter.Filter keyword,
    -- | What the cards must hold in common, if anything -- Illuminated Folio's
    -- "two cards from your hand that share a color" (CR 105.2).
    -- Parun.Types.TapPermanents' field, for its reason. Unprinted on
    -- ExileCardsFromHand, which Parun.Codec.CardsFromHand's exileCodec rejects.
    sharing :: Maybe Trait.Trait
  }
  deriving (Eq, Ord, Show)
