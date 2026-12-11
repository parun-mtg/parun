{-# LANGUAGE ApplicativeDo #-}
{-# LANGUAGE Safe #-}

module Parun.Codec.EachCardInLibrary where

import qualified Parun.Codec.Filter as Filter
import qualified Parun.Codec.Keyword as Keyword
import qualified Parun.Codec.ZoneScope as ZoneScope
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.EachCardInLibrary as EachCardInLibrary

-- | A bare object keyed by the record's field names. The tag that picks it is
-- written by Parun.Codec.ObjectRef's EachCardInLibrary arm; @filter@ is omitted
-- when absent, Parun.Codec.EachCardInHand's reason.
codec :: Codec.Codec EachCardInLibrary.EachCardInLibrary
codec = Fields.object $ do
  libraries <- Fields.required "libraries" ZoneScope.codec EachCardInLibrary.libraries
  filter_ <- Fields.defaulted "filter" Nothing (Common.maybe (Filter.codec Keyword.codec)) EachCardInLibrary.filter
  pure
    EachCardInLibrary.MkEachCardInLibrary
      { EachCardInLibrary.libraries = libraries,
        EachCardInLibrary.filter = filter_
      }
