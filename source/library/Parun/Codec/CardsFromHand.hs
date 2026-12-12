{-# LANGUAGE ApplicativeDo #-}
{-# LANGUAGE Safe #-}

module Parun.Codec.CardsFromHand where

import qualified Data.Typeable as Typeable
import qualified Parun.Codec.Filter as Filter
import qualified Parun.Codec.ObjectCount as ObjectCount
import qualified Parun.Codec.Trait as Trait
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.CardsFromHand as CardsFromHand

-- | A bare object keyed by the record's field names. The keyword codec is a
-- PARAMETER; see Parun.Codec.Filter's header.
codec :: (Typeable.Typeable keyword, Eq keyword) => Codec.Codec keyword -> Codec.Codec (CardsFromHand.CardsFromHand keyword)
codec keywordCodec = Fields.object (fields keywordCodec)

fields :: (Typeable.Typeable keyword, Eq keyword) => Codec.Codec keyword -> Fields.Fields (CardsFromHand.CardsFromHand keyword) (CardsFromHand.CardsFromHand keyword)
fields keywordCodec = do
  count <- Fields.required "count" ObjectCount.codec CardsFromHand.count
  whichCards <- Fields.required "whichCards" (Filter.codec keywordCodec) CardsFromHand.whichCards
  sharing <- Fields.optional "sharing" Trait.codec CardsFromHand.sharing
  pure CardsFromHand.MkCardsFromHand {CardsFromHand.count = count, CardsFromHand.whichCards = whichCards, CardsFromHand.sharing = sharing}
