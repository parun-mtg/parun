{-# LANGUAGE Safe #-}

module Parun.Codec.Pair where

import qualified Parun.Codec.CardType as CardType
import qualified Parun.Codec.ObjectRef as ObjectRef
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.Pair as Pair

-- | A bare object keyed by the record's field names.
codec :: Codec.Codec Pair.Pair
codec =
  Fields.object $
    Pair.MkPair
      <$> Fields.required "partner" ObjectRef.codec Pair.partner
      <*> Fields.required "partnerType" CardType.codec Pair.partnerType
