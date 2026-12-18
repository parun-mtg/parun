{-# LANGUAGE ApplicativeDo #-}
{-# LANGUAGE Safe #-}

module Parun.Codec.TopOfGraveyard where

import qualified Parun.Codec.Filter as Filter
import qualified Parun.Codec.Keyword as Keyword
import qualified Parun.Codec.PlayerRef as PlayerRef
import qualified Parun.Codec.Quantity as Quantity
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.TopOfGraveyard as TopOfGraveyard

-- | A bare object keyed by the record's field names, 'Parun.Codec.TopOfLibrary's
-- shape with neither of its library-only fields. @filter@ is defaulted, so the
-- unnarrowed top writes no key.
codec :: Codec.Codec TopOfGraveyard.TopOfGraveyard
codec = Fields.object $ do
  player <- Fields.required "player" PlayerRef.codec TopOfGraveyard.player
  count <- Fields.required "count" Quantity.codec TopOfGraveyard.count
  filter_ <- Fields.defaulted "filter" (Filter.And []) (Filter.codec Keyword.codec) TopOfGraveyard.filter
  pure TopOfGraveyard.MkTopOfGraveyard {TopOfGraveyard.player = player, TopOfGraveyard.count = count, TopOfGraveyard.filter = filter_}
