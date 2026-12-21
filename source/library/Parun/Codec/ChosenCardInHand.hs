{-# LANGUAGE Safe #-}

module Parun.Codec.ChosenCardInHand where

import qualified Parun.Codec.Filter as Filter
import qualified Parun.Codec.HowMany as HowMany
import qualified Parun.Codec.Keyword as Keyword
import qualified Parun.Codec.OnePer as OnePer
import qualified Parun.Codec.PlayerRef as PlayerRef
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.ChosenCardInHand as ChosenCardInHand
import qualified Parun.Types.HowMany as HowMany

-- | A bare object keyed by the record's field names, the shape every other
-- 'Parun.Types.ObjectRef' payload record takes. @count@ is defaulted, so the
-- singular "a card from your hand" writes no key, and @onePer@ too.
codec :: Codec.Codec ChosenCardInHand.ChosenCardInHand
codec =
  Fields.object $
    ChosenCardInHand.MkChosenCardInHand
      <$> Fields.required "player" PlayerRef.codec ChosenCardInHand.player
      <*> Fields.required "filter" (Filter.codec Keyword.codec) ChosenCardInHand.filter
      <*> Fields.defaulted "count" HowMany.one HowMany.codec ChosenCardInHand.count
      <*> Fields.defaulted "onePer" Nothing (Common.maybe OnePer.codec) ChosenCardInHand.onePer
