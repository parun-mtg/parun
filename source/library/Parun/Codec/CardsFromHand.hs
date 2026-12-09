{-# LANGUAGE ApplicativeDo #-}
{-# LANGUAGE Safe #-}

module Parun.Codec.CardsFromHand where

import qualified Data.Maybe as Maybe
import qualified Data.Text as Text
import qualified Data.Typeable as Typeable
import qualified Parun.Codec.CostAmount as CostAmount
import qualified Parun.Codec.Filter as Filter
import qualified Parun.Codec.Trait as Trait
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.CardsFromHand as CardsFromHand

-- | A bare object keyed by the record's field names. The keyword codec is a
-- PARAMETER; see Parun.Codec.Filter's header.
codec :: (Typeable.Typeable keyword, Eq keyword) => Codec.Codec keyword -> Codec.Codec (CardsFromHand.CardsFromHand keyword)
codec keywordCodec = Fields.object (fields keywordCodec)

-- | ExileCardsFromHand's: 'codec', rejecting a sharing no exile cost prints.
--
-- Unprinted: an exile from hand of cards sharing a trait (MTGJSON AtomicCards,
-- 2026-12-09, "reveal" or "exile" ... "cards from your hand that share": Illuminated
-- Folio's reveal alone). This codec is the fence; an exile printing it refutes it.
exileCodec :: (Typeable.Typeable keyword, Eq keyword) => Codec.Codec keyword -> Codec.Codec (CardsFromHand.CardsFromHand keyword)
exileCodec keywordCodec = Fields.objectWith sharingIsUnprinted (fields keywordCodec)

sharingIsUnprinted :: CardsFromHand.CardsFromHand keyword -> Either Text.Text (CardsFromHand.CardsFromHand keyword)
sharingIsUnprinted cards =
  if Maybe.isJust (CardsFromHand.sharing cards)
    then Left (Text.pack "ExileCardsFromHand: sharing is unprinted and not supported")
    else Right cards

fields :: (Typeable.Typeable keyword, Eq keyword) => Codec.Codec keyword -> Fields.Fields (CardsFromHand.CardsFromHand keyword) (CardsFromHand.CardsFromHand keyword)
fields keywordCodec = do
  count <- Fields.required "count" CostAmount.codec CardsFromHand.count
  whichCards <- Fields.required "whichCards" (Filter.codec keywordCodec) CardsFromHand.whichCards
  sharing <- Fields.optional "sharing" Trait.codec CardsFromHand.sharing
  pure CardsFromHand.MkCardsFromHand {CardsFromHand.count = count, CardsFromHand.whichCards = whichCards, CardsFromHand.sharing = sharing}
