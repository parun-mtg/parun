{-# LANGUAGE Safe #-}

module Parun.Codec.SourceChoices where

import qualified Data.Map.Strict as Map
import qualified Data.Set as Set
import qualified Parun.Codec.Acquisition as Acquisition
import qualified Parun.Codec.CardName as CardName
import qualified Parun.Codec.CardType as CardType
import qualified Parun.Codec.ChosenSubtype as ChosenSubtype
import qualified Parun.Codec.Color as Color
import qualified Parun.Codec.ObjectId as ObjectId
import qualified Parun.Codec.PlayerId as PlayerId
import qualified Parun.Codec.PrintedQuality as PrintedQuality
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.Acquisition as Acquisition
import qualified Parun.Types.SourceChoices as SourceChoices

codec :: Codec.Codec SourceChoices.SourceChoices
codec =
  Fields.object $
    SourceChoices.MkSourceChoices
      <$> Fields.defaulted "names" Map.empty (Common.naturalMap PlayerId.codec (Common.set CardName.codec)) SourceChoices.names
      <*> Fields.defaulted "colors" Set.empty (Common.set Color.codec) SourceChoices.colors
      <*> Fields.defaulted "subtype" Nothing (Common.maybe (Common.nonEmpty ChosenSubtype.codec)) SourceChoices.subtype
      <*> Fields.defaulted "cardType" Nothing (Common.maybe (Common.nonEmpty CardType.codec)) SourceChoices.cardType
      <*> Fields.defaulted "number" Nothing (Common.maybe (Common.nonEmpty Common.natural)) SourceChoices.number
      <*> Fields.defaulted "printed" Map.empty (Common.keyedList (Common.keyValue PrintedQuality.codec Common.text)) SourceChoices.printed
      <*> Fields.defaulted "acquisition" Acquisition.Own Acquisition.codec SourceChoices.acquisition
      <*> Fields.defaulted "resolution" Nothing (Common.maybe ObjectId.codec) SourceChoices.resolution
