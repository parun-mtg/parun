{-# LANGUAGE Safe #-}

module Parun.Codec.CountIs where

import qualified Parun.Codec.CardName as CardName
import qualified Parun.Codec.Label as Label
import qualified Parun.JsonCodec.Arm as Arm
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.CountIs as CountIs

codec :: Codec.Codec CountIs.CountIs
codec =
  Fields.object $
    CountIs.MkCountIs
      <$> Fields.required "player" Label.codec CountIs.player
      <*> Fields.required "zone" Arm.enum CountIs.zone
      <*> Fields.required "card" CardName.codec CountIs.card
      <*> Fields.required "count" Common.natural CountIs.count
