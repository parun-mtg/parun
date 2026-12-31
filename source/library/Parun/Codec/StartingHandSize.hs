{-# LANGUAGE Safe #-}

module Parun.Codec.StartingHandSize where

import qualified Parun.Codec.Condition as Condition
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.StartingHandSize as StartingHandSize

-- | A bare object keyed by the record's field names.
codec :: Codec.Codec StartingHandSize.StartingHandSize
codec =
  Fields.object $
    StartingHandSize.MkStartingHandSize
      <$> Fields.required "size" Common.natural StartingHandSize.size
      <*> Fields.defaulted "condition" Nothing (Common.maybe Condition.codec) StartingHandSize.condition
