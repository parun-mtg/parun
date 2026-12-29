{-# LANGUAGE Safe #-}

module Parun.Codec.EachCardInGraveyard where

import qualified Parun.Codec.Filter as Filter
import qualified Parun.Codec.Keyword as Keyword
import qualified Parun.Codec.ZoneScope as ZoneScope
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.EachCardInGraveyard as EachCardInGraveyard

codec :: Codec.Codec EachCardInGraveyard.EachCardInGraveyard
codec =
  Fields.object $
    EachCardInGraveyard.MkEachCardInGraveyard
      <$> Fields.required "graveyards" ZoneScope.codec EachCardInGraveyard.graveyards
      <*> Fields.required "filter" (Filter.codec Keyword.codec) EachCardInGraveyard.filter
