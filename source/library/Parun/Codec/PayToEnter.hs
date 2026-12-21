{-# LANGUAGE Safe #-}

module Parun.Codec.PayToEnter where

import qualified Parun.Codec.Filter as Filter
import qualified Parun.Codec.Keyword as Keyword
import qualified Parun.Codec.PayToEnterBy as PayToEnterBy
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.PayToEnter as PayToEnter

codec :: Codec.Codec PayToEnter.PayToEnter
codec =
  Fields.object $
    PayToEnter.MkPayToEnter
      <$> Fields.required "count" Common.natural PayToEnter.count
      <*> Fields.required "filter" (Filter.codec Keyword.codec) PayToEnter.filter
      <*> Fields.required "by" PayToEnterBy.codec PayToEnter.by
