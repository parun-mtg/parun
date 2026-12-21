{-# LANGUAGE Safe #-}

module Parun.Codec.Casting where

import qualified Parun.Codec.CardName as CardName
import qualified Parun.Codec.Choices as Choices
import qualified Parun.Codec.Reference as Reference
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.Casting as Casting

codec :: Codec.Codec Casting.Casting
codec =
  Fields.object $
    Casting.MkCasting
      <$> Fields.required "object" Reference.codec Casting.object
      <*> Fields.contramap Casting.choices Choices.fields
      <*> Fields.defaulted "faceDown" Nothing (Common.maybe Common.boolean) Casting.faceDown
      <*> Fields.defaulted "face" Nothing (Common.maybe CardName.codec) Casting.face
