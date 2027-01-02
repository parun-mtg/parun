{-# LANGUAGE Safe #-}

module Parun.Codec.ObjectChoices where

import qualified Data.Map.Strict as Map
import qualified Parun.Codec.Acquisition as Acquisition
import qualified Parun.Codec.CardName as CardName
import qualified Parun.Codec.CardType as CardType
import qualified Parun.Codec.ChosenSubtype as ChosenSubtype
import qualified Parun.Codec.Color as Color
import qualified Parun.Codec.Keyword as Keyword
import qualified Parun.Codec.ObjectId as ObjectId
import qualified Parun.Codec.PlayerChoice as PlayerChoice
import qualified Parun.Codec.PlayerId as PlayerId
import qualified Parun.Codec.PrintedQuality as PrintedQuality
import qualified Parun.Codec.PrintingId as PrintingId
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.ObjectChoices as ObjectChoices

-- | The keys alone, which Parun.Codec.ObjectView writes into its own object,
-- each omitted when empty.
fields :: Fields.Fields ObjectChoices.ObjectChoices ObjectChoices.ObjectChoices
fields =
  ObjectChoices.MkObjectChoices
    <$> Fields.defaulted "chosenColors" Map.empty (Common.keyedList (Common.keyValue Acquisition.codec (Common.set Color.codec))) ObjectChoices.colors
    <*> Fields.defaulted "chosenColorless" Map.empty (Common.keySet Acquisition.codec) ObjectChoices.colorless
    <*> Fields.defaulted "chosenSubtype" Map.empty (Common.keyedList (Common.keyValue Acquisition.codec (Common.nonEmpty ChosenSubtype.codec))) ObjectChoices.subtype
    <*> Fields.defaulted "chosenCardType" Map.empty (Common.keyedList (Common.keyValue Acquisition.codec (Common.nonEmpty CardType.codec))) ObjectChoices.cardType
    <*> Fields.defaulted "chosenNames" Map.empty (Common.keyedList (Common.keyValue Acquisition.codec (Common.naturalMap PlayerId.codec (Common.set CardName.codec)))) ObjectChoices.names
    <*> Fields.defaulted "chosenPlayers" Map.empty (Common.keyedList (Common.keyValue Acquisition.codec (Common.keyedList (Common.keyValue PlayerChoice.codec PlayerId.codec)))) ObjectChoices.players
    <*> Fields.defaulted "chosenNumber" Map.empty (Common.keyedList (Common.keyValue Acquisition.codec (Common.nonEmpty Common.natural))) ObjectChoices.number
    <*> Fields.defaulted "chosenNumberBy" Map.empty (Common.keyedList (Common.keyValue Acquisition.codec (Common.naturalMap PlayerId.codec Common.natural))) ObjectChoices.numberBy
    <*> Fields.defaulted "chosenObjects" Map.empty (Common.keyedList (Common.keyValue Acquisition.codec (Common.set ObjectId.codec))) ObjectChoices.objects
    <*> Fields.defaulted "chosenKeyword" Map.empty (Common.keyedList (Common.keyValue Acquisition.codec Keyword.codec)) ObjectChoices.keyword
    <*> Fields.defaulted "chosenPrinted" Map.empty (Common.keyedList (Common.keyValue Acquisition.codec (Common.keyedList (Common.keyValue PrintedQuality.codec Common.text)))) ObjectChoices.printed
    <*> Fields.defaulted "chosenCard" Map.empty (Common.keyedList (Common.keyValue Acquisition.codec PrintingId.codec)) ObjectChoices.card
