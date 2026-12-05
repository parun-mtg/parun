{-# LANGUAGE ApplicativeDo #-}
{-# LANGUAGE Safe #-}

module Parun.Codec.ExiledToGraveyard where

import qualified Parun.Codec.Filter as Filter
import qualified Parun.Codec.Keyword as Keyword
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.ExiledToGraveyard as ExiledToGraveyard

codec :: Codec.Codec ExiledToGraveyard.ExiledToGraveyard
codec = Fields.object $ do
  count <- Fields.required "count" Common.natural ExiledToGraveyard.count
  filter_ <- Fields.required "filter" (Filter.codec Keyword.codec) ExiledToGraveyard.filter
  pure
    ExiledToGraveyard.MkExiledToGraveyard
      { ExiledToGraveyard.count = count,
        ExiledToGraveyard.filter = filter_
      }
