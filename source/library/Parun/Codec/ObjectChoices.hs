{-# LANGUAGE Safe #-}

module Parun.Codec.ObjectChoices where

import qualified Data.Map.Strict as Map
import qualified Data.Set as Set
import qualified Parun.Codec.Acquisition as Acquisition
import qualified Parun.Codec.CardName as CardName
import qualified Parun.Codec.CardType as CardType
import qualified Parun.Codec.ChosenSubtype as ChosenSubtype
import qualified Parun.Codec.Color as Color
import qualified Parun.Codec.ObjectId as ObjectId
import qualified Parun.Codec.PlayerChoice as PlayerChoice
import qualified Parun.Codec.PlayerId as PlayerId
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.Acquisition as Acquisition
import qualified Parun.Types.CardName as CardName
import qualified Parun.Types.ObjectChoices as ObjectChoices
import qualified Parun.Types.PlayerId as PlayerId

-- | The keys alone, which Parun.Codec.Object, Parun.Codec.LastKnown and
-- Parun.Codec.ObjectView write into their own objects, each omitted when empty.
fields :: Fields.Fields ObjectChoices.ObjectChoices ObjectChoices.ObjectChoices
fields = fieldsWith (Fields.defaulted "chosenNames" Map.empty)

-- | `fields`, with `chosenNames` written as `names` says: Parun.Codec.LastKnown
-- requires that key.
fieldsWith ::
  ( Codec.Codec (Map.Map Acquisition.Acquisition (Map.Map PlayerId.PlayerId (Set.Set CardName.CardName))) ->
    (ObjectChoices.ObjectChoices -> Map.Map Acquisition.Acquisition (Map.Map PlayerId.PlayerId (Set.Set CardName.CardName))) ->
    Fields.Fields ObjectChoices.ObjectChoices (Map.Map Acquisition.Acquisition (Map.Map PlayerId.PlayerId (Set.Set CardName.CardName)))
  ) ->
  Fields.Fields ObjectChoices.ObjectChoices ObjectChoices.ObjectChoices
fieldsWith names =
  ObjectChoices.MkObjectChoices
    <$> Fields.defaulted "chosenColors" Map.empty (Common.keyedList (Common.keyValue Acquisition.codec (Common.set Color.codec))) ObjectChoices.colors
    <*> Fields.defaulted "chosenColorless" Map.empty (Common.keySet Acquisition.codec) ObjectChoices.colorless
    <*> Fields.defaulted "chosenSubtype" Map.empty (Common.keyedList (Common.keyValue Acquisition.codec (Common.nonEmpty ChosenSubtype.codec))) ObjectChoices.subtype
    <*> Fields.defaulted "chosenCardType" Map.empty (Common.keyedList (Common.keyValue Acquisition.codec (Common.nonEmpty CardType.codec))) ObjectChoices.cardType
    <*> names (Common.keyedList (Common.keyValue Acquisition.codec (Common.naturalMap PlayerId.codec (Common.set CardName.codec)))) ObjectChoices.names
    <*> Fields.defaulted "chosenPlayers" Map.empty (Common.keyedList (Common.keyValue Acquisition.codec (Common.keyedList (Common.keyValue PlayerChoice.codec PlayerId.codec)))) ObjectChoices.players
    <*> Fields.defaulted "chosenNumber" Map.empty (Common.keyedList (Common.keyValue Acquisition.codec (Common.nonEmpty Common.natural))) ObjectChoices.number
    <*> Fields.defaulted "chosenNumberBy" Map.empty (Common.keyedList (Common.keyValue Acquisition.codec (Common.naturalMap PlayerId.codec Common.natural))) ObjectChoices.numberBy
    <*> Fields.defaulted "chosenObjects" Map.empty (Common.keyedList (Common.keyValue Acquisition.codec (Common.set ObjectId.codec))) ObjectChoices.objects
