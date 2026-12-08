{-# LANGUAGE ApplicativeDo #-}
{-# LANGUAGE Safe #-}

module Parun.Codec.RevealAnyNumber where

import qualified Parun.Codec.CoEntering as CoEntering
import qualified Parun.Codec.Filter as Filter
import qualified Parun.Codec.Keyword as Keyword
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.RevealAnyNumber as RevealAnyNumber

-- | A bare object keyed by the record's field names, as
-- Parun.Codec.SacrificeAnyNumber's.
codec :: Codec.Codec RevealAnyNumber.RevealAnyNumber
codec = Fields.object $ do
  each <- Fields.required "each" Common.natural RevealAnyNumber.each
  filter_ <- Fields.required "filter" (Filter.codec Keyword.codec) RevealAnyNumber.filter
  coEntering <- Fields.required "coEntering" CoEntering.codec RevealAnyNumber.coEntering
  pure
    RevealAnyNumber.MkRevealAnyNumber
      { RevealAnyNumber.each = each,
        RevealAnyNumber.filter = filter_,
        RevealAnyNumber.coEntering = coEntering
      }
