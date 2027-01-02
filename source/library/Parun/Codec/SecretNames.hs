{-# LANGUAGE Safe #-}

module Parun.Codec.SecretNames where

import qualified Parun.Codec.Filter as Filter
import qualified Parun.Codec.Keyword as Keyword
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.SecretNames as SecretNames

codec :: Codec.Codec SecretNames.SecretNames
codec =
  Fields.object $
    SecretNames.MkSecretNames
      <$> Fields.required "count" Common.natural SecretNames.count
      <*> Fields.required "filter" (Filter.codec Keyword.codec) SecretNames.filter
