{-# LANGUAGE ApplicativeDo #-}
{-# LANGUAGE Safe #-}

module Parun.Codec.EachCardInHiddenZone where

import qualified Parun.Codec.Filter as Filter
import qualified Parun.Codec.HiddenZone as HiddenZone
import qualified Parun.Codec.Keyword as Keyword
import qualified Parun.Codec.ZoneScope as ZoneScope
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.EachCardInHiddenZone as EachCardInHiddenZone

-- | A bare object keyed by the record's field names. The tag that picks it is
-- written by Parun.Codec.ObjectRef's EachCardInHiddenZone arm.
--
-- @filter@ is omitted when absent, where Parun.Codec.EachCardInGraveyard's is
-- required: the whole zone is the commoner reading -- Amnesia's reveal takes
-- it -- so the shorter spelling is the unfiltered one.
codec :: Codec.Codec EachCardInHiddenZone.EachCardInHiddenZone
codec = Fields.object $ do
  zone <- Fields.required "zone" HiddenZone.codec EachCardInHiddenZone.zone
  scope <- Fields.required "scope" ZoneScope.codec EachCardInHiddenZone.scope
  filter_ <- Fields.defaulted "filter" Nothing (Common.maybe (Filter.codec Keyword.codec)) EachCardInHiddenZone.filter
  pure
    EachCardInHiddenZone.MkEachCardInHiddenZone
      { EachCardInHiddenZone.zone = zone,
        EachCardInHiddenZone.scope = scope,
        EachCardInHiddenZone.filter = filter_
      }
