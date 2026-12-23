{-# LANGUAGE Safe #-}

module Parun.Codec.LastKnown where

import qualified Data.Map.Strict as Map
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Parun.Codec.Acquisition as Acquisition
import qualified Parun.Codec.AloneAmong as AloneAmong
import qualified Parun.Codec.AttackTarget as AttackTarget
import qualified Parun.Codec.Binding as Binding
import qualified Parun.Codec.CardName as CardName
import qualified Parun.Codec.CardType as CardType
import qualified Parun.Codec.Color as Color
import qualified Parun.Codec.Condition as Condition
import qualified Parun.Codec.ControlClock as ControlClock
import qualified Parun.Codec.CounterKind as CounterKind
import qualified Parun.Codec.Designation as Designation
import qualified Parun.Codec.Keyword as Keyword
import qualified Parun.Codec.KeywordInstance as KeywordInstance
import qualified Parun.Codec.Mana as Mana
import qualified Parun.Codec.ManaType as ManaType
import qualified Parun.Codec.ModeIndex as ModeIndex
import qualified Parun.Codec.Object as Object
import qualified Parun.Codec.ObjectId as ObjectId
import qualified Parun.Codec.ObjectSnapshot as ObjectSnapshot
import qualified Parun.Codec.PlayerChoice as PlayerChoice
import qualified Parun.Codec.PlayerId as PlayerId
import qualified Parun.Codec.PrintingId as PrintingId
import qualified Parun.Codec.ProjectedCharacteristics as ProjectedCharacteristics
import qualified Parun.Codec.Recipient as Recipient
import qualified Parun.Codec.Source as Source
import qualified Parun.Codec.StackedAbility as StackedAbility
import qualified Parun.Codec.StickerPlacement as StickerPlacement
import qualified Parun.Codec.Subtype as Subtype
import qualified Parun.Codec.Zone as Zone
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.Acquisition as Acquisition
import qualified Parun.Types.LastKnown as LastKnown
import qualified Parun.Types.Mana as Mana
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.Zone as Zone

-- | Every axis, none derivable from another: the type's own haddock says why
-- CR 608.2h needs each of them beside the projection.
codec :: Codec.Codec LastKnown.LastKnown
codec =
  Fields.object $
    LastKnown.MkLastKnown
      <$> Fields.required "characteristics" ProjectedCharacteristics.codec LastKnown.characteristics
      <*> Fields.required "controller" PlayerId.codec LastKnown.controller
      <*> Fields.required "owner" PlayerId.codec LastKnown.owner
      <*> Fields.required "source" Source.codec LastKnown.source
      <*> Fields.required "counters" (Common.multiset (CounterKind.codec Keyword.codec)) LastKnown.counters
      <*> Fields.defaulted "stickers" Seq.empty (Common.seq StickerPlacement.codec) LastKnown.stickers
      <*> Fields.required "copiable" ProjectedCharacteristics.codec LastKnown.copiable
      <*> Fields.defaulted "turned" Nothing (Common.maybe ProjectedCharacteristics.codec) LastKnown.turned
      <*> Fields.defaulted "face" Nothing (Common.maybe CardName.codec) LastKnown.face
      <*> Fields.required "attached" (Common.naturalMap ObjectId.codec ObjectSnapshot.codec) LastKnown.attached
      <*> Fields.defaulted "host" Nothing (Common.maybe Recipient.codec) LastKnown.host
      <*> Fields.required "chosenNames" (Common.keyedList (Common.keyValue Acquisition.codec (Common.naturalMap PlayerId.codec (Common.set CardName.codec)))) LastKnown.chosenNames
      <*> Fields.defaulted "chosenPlayers" Map.empty (Common.keyedList (Common.keyValue Acquisition.codec (Common.keyedList (Common.keyValue PlayerChoice.codec PlayerId.codec)))) LastKnown.chosenPlayers
      <*> Fields.defaulted "chosenColors" Map.empty (Common.keyedList (Common.keyValue Acquisition.codec (Common.set Color.codec))) LastKnown.chosenColors
      <*> Fields.defaulted "chosenColorless" Map.empty (Common.keySet Acquisition.codec) LastKnown.chosenColorless
      <*> Fields.defaulted "chosenSubtype" Map.empty (Common.keyedList (Common.keyValue Acquisition.codec (Common.nonEmpty Subtype.codec))) LastKnown.chosenSubtype
      <*> Fields.defaulted "chosenCardType" Map.empty (Common.keyedList (Common.keyValue Acquisition.codec (Common.nonEmpty CardType.codec))) LastKnown.chosenCardType
      <*> Fields.defaulted "chosenNumber" Map.empty (Common.keyedList (Common.keyValue Acquisition.codec (Common.nonEmpty Common.natural))) LastKnown.chosenNumber
      <*> Fields.defaulted "chosenNumberBy" Map.empty (Common.keyedList (Common.keyValue Acquisition.codec (Common.naturalMap PlayerId.codec Common.natural))) LastKnown.chosenNumberBy
      <*> Fields.defaulted "chosenObjects" Map.empty (Common.keyedList (Common.keyValue Acquisition.codec (Common.set ObjectId.codec))) LastKnown.chosenObjects
      <*> Fields.defaulted "acquisition" Acquisition.Own Acquisition.codec LastKnown.acquisition
      <*> Fields.required "attacking" Common.boolean LastKnown.attacking
      <*> Fields.defaulted "attackingAlone" Set.empty (Common.set AloneAmong.codec) LastKnown.attackingAlone
      <*> Fields.required "attackTarget" (Common.maybe AttackTarget.codec) LastKnown.attackTarget
      <*> Fields.required "blocking" (Common.maybe (Common.set ObjectId.codec)) LastKnown.blocking
      <*> Fields.defaulted "blockingAlone" False Common.boolean LastKnown.blockingAlone
      <*> Fields.defaulted "bandmates" Set.empty (Common.set ObjectId.codec) LastKnown.bandmates
      <*> Fields.required "protector" (Common.maybe PlayerId.codec) LastKnown.protector
      <*> Fields.defaulted "paidCosts" Map.empty (Common.keyedList (Common.keyValue Keyword.codec (Common.keyedList (Common.keyValue KeywordInstance.codec Common.natural)))) LastKnown.paidCosts
      <*> Fields.defaulted "castUsing" Nothing (Common.maybe Keyword.codec) LastKnown.castUsing
      <*> Fields.defaulted "spliced" Seq.empty (Common.seq PrintingId.codec) LastKnown.spliced
      <*> Fields.defaulted "targets" Map.empty (Common.textMap SlotName.unwrap (Right . SlotName.MkSlotName) (Common.set Recipient.codec)) LastKnown.targets
      <*> Fields.defaulted "enteredUsing" Nothing (Common.maybe Keyword.codec) LastKnown.enteredUsing
      <*> Fields.defaulted "prototyped" False Common.boolean LastKnown.prototyped
      <*> Fields.defaulted "announcedX" Nothing (Common.maybe Common.natural) LastKnown.announcedX
      <*> Fields.defaulted "manaSpent" (Mana.MkMana []) Mana.codec LastKnown.manaSpent
      <*> Fields.defaulted "manaSpentOnX" Nothing (Common.maybe Mana.codec) LastKnown.manaSpentOnX
      <*> Fields.defaulted "chosenModes" Map.empty (Common.keyedList (Common.keyValue StackedAbility.codec (Common.naturalMap ModeIndex.codec Common.natural))) LastKnown.chosenModes
      <*> Fields.defaulted "controlClock" Map.empty (Common.keyedList ControlClock.entry) LastKnown.controlClock
      <*> Fields.required "zone" Zone.codec LastKnown.zone
      <*> Fields.defaulted "home" Zone.Battlefield Zone.codec LastKnown.home
      <*> Fields.defaulted "pile" Nothing (Common.maybe PlayerId.codec) LastKnown.pile
      <*> Fields.defaulted "lapsedGrants" Set.empty (Common.set Condition.codec) LastKnown.lapsedGrants
      <*> Fields.defaulted "tapped" False Common.boolean LastKnown.tapped
      <*> Fields.defaulted "faceDown" False Common.boolean LastKnown.faceDown
      <*> Fields.defaulted "designations" Set.empty (Common.set Designation.codec) LastKnown.designations
      <*> Fields.defaulted "designationValues" Map.empty (Common.keyedList Object.designationValue) LastKnown.designationValues
      <*> Fields.defaulted "goadedBy" Set.empty (Common.set PlayerId.codec) LastKnown.goadedBy
      <*> Fields.defaulted "commander" False Common.boolean LastKnown.commander
      <*> Fields.defaulted "record" Map.empty Binding.codecMap LastKnown.record
      <*> Fields.defaulted "couldProduce" Set.empty (Common.set ManaType.codec) LastKnown.couldProduce
