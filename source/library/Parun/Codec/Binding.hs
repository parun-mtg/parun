{-# LANGUAGE Safe #-}

module Parun.Codec.Binding where

import qualified Data.Map.Strict as Map
import qualified Parun.Codec.CounterKind as CounterKind
import qualified Parun.Codec.Keyword as Keyword
import qualified Parun.Codec.Mana as Mana
import qualified Parun.Codec.ModeIndex as ModeIndex
import qualified Parun.Codec.ObjectId as ObjectId
import qualified Parun.Codec.PlayerId as PlayerId
import qualified Parun.Codec.ProjectedCharacteristics as ProjectedCharacteristics
import qualified Parun.Codec.Recipient as Recipient
import qualified Parun.Codec.StickerRef as StickerRef
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.Binding as Binding
import qualified Parun.Types.SlotName as SlotName

-- | Runtime-only, never in card JSON: the codec must stay total over the
-- transitive closure of what the game state carries.
--
-- The wire format is unchanged by the conversion to a bundle; what it adds is
-- the schema.
codec :: Codec.Codec Binding.Binding
codec =
  Fields.object $
    Binding.MkBinding
      <$> Fields.defaulted "targets" Nothing (Common.maybe (Common.set Recipient.codec)) Binding.targets
      <*> Fields.defaulted "amount" Nothing (Common.maybe Common.integer) Binding.amount
      <*> Fields.defaulted "modes" Nothing (Common.maybe (Common.seq ModeIndex.codec)) Binding.modes
      <*> Fields.defaulted "copy" Nothing (Common.maybe ProjectedCharacteristics.codec) Binding.copy
      <*> Fields.defaulted "objects" Nothing (Common.maybe (Common.seq ObjectId.codec)) Binding.objects
      <*> Fields.defaulted "sticker" Nothing (Common.maybe StickerRef.codec) Binding.sticker
      <*> Fields.defaulted "votes" Nothing (Common.maybe (Common.naturalMap PlayerId.codec Common.natural)) Binding.votes
      <*> Fields.defaulted "division" Nothing (Common.maybe (Common.multiset Recipient.codec)) Binding.division
      <*> Fields.defaulted "perMember" Nothing (Common.maybe (Common.keyedList (Common.keyValue Recipient.codec Common.integer))) Binding.perMember
      <*> Fields.defaulted "mana" Nothing (Common.maybe Mana.codec) Binding.mana
      <*> Fields.defaulted "kinds" Nothing (Common.maybe (Common.multiset (CounterKind.codec Keyword.codec))) Binding.kinds

-- | A name-keyed map as a JSON OBJECT keyed by the slot name.
codecMap :: Codec.Codec (Map.Map SlotName.SlotName Binding.Binding)
codecMap = Common.textMap SlotName.unwrap (Right . SlotName.MkSlotName) codec
