{-# LANGUAGE Safe #-}

module Parun.Codec.ObjectView where

import qualified Data.Map.Strict as Map
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Parun.Codec.AbilityView as AbilityView
import qualified Parun.Codec.Acquisition as Acquisition
import qualified Parun.Codec.CardName as CardName
import qualified Parun.Codec.CardType as CardType
import qualified Parun.Codec.ClassLevel as ClassLevel
import qualified Parun.Codec.Color as Color
import qualified Parun.Codec.Cost as Cost
import qualified Parun.Codec.CounterKind as CounterKind
import qualified Parun.Codec.Designation as Designation
import qualified Parun.Codec.Keyword as Keyword
import qualified Parun.Codec.ManaCost as ManaCost
import qualified Parun.Codec.ModeIndex as ModeIndex
import qualified Parun.Codec.ObjectId as ObjectId
import qualified Parun.Codec.ObjectLink as ObjectLink
import qualified Parun.Codec.PlayerChoice as PlayerChoice
import qualified Parun.Codec.PlayerId as PlayerId
import qualified Parun.Codec.ProjectedCharacteristics as ProjectedCharacteristics
import qualified Parun.Codec.Recipient as Recipient
import qualified Parun.Codec.RoomHalf as RoomHalf
import qualified Parun.Codec.RoomIndex as RoomIndex
import qualified Parun.Codec.Subtype as Subtype
import qualified Parun.Codec.TapState as TapState
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.ObjectView as ObjectView

-- | A bare object keyed by the record's field names; `characteristics` is
-- null for an object the seat may not see, and `face` for any but a face-down
-- one the seat may look at; `foretellCostReduction` is null for anything but a
-- card given a foretell cost the seat may look at; `ability` is null for
-- anything but an ability on the stack; `targets` is empty for anything but a
-- spell or ability on the stack with a target; `merged` lists a hidden
-- component as null; `beneathCopy` is omitted for anything but a permanent a
-- copy effect changed; `printedPowerToughness` for anything but a noncreature
-- permanent printing both; it, `modes`, `links` and each chosen field are omitted when empty,
-- Parun.Codec.Object's keys and shapes otherwise.
codec :: Codec.Codec ObjectView.ObjectView
codec =
  Fields.object $
    ObjectView.MkObjectView
      <$> Fields.required "object" ObjectId.codec ObjectView.object
      <*> Fields.required "owner" PlayerId.codec ObjectView.owner
      <*> Fields.required "controller" (Common.maybe PlayerId.codec) ObjectView.controller
      <*> Fields.required "tapped" TapState.flag ObjectView.tapped
      <*> Fields.required "damage" Common.natural ObjectView.damage
      <*> Fields.required "counters" (Common.multiset (CounterKind.codec Keyword.codec)) ObjectView.counters
      <*> Fields.required "attachedTo" (Common.maybe Recipient.codec) ObjectView.attachedTo
      <*> Fields.required "characteristics" (Common.maybe ProjectedCharacteristics.codec) ObjectView.characteristics
      <*> Fields.required "face" (Common.maybe ProjectedCharacteristics.codec) ObjectView.face
      <*> Fields.defaulted "ownEffects" Nothing (Common.maybe ProjectedCharacteristics.codec) ObjectView.ownEffects
      <*> Fields.defaulted "printedPowerToughness" Nothing (Common.maybe (Common.tuple Common.integer Common.integer)) ObjectView.printedPowerToughness
      <*> Fields.defaulted "merged" Seq.empty (Common.seq (Common.maybe CardName.codec)) ObjectView.merged
      <*> Fields.defaulted "beneathCopy" Nothing (Common.maybe CardName.codec) ObjectView.beneathCopy
      <*> Fields.required "foretellCostReduction" (Common.maybe ManaCost.codec) ObjectView.foretellCostReduction
      <*> Fields.required "ability" (Common.maybe AbilityView.codec) ObjectView.ability
      <*> Fields.required "targets" (Common.list Recipient.codec) ObjectView.targets
      <*> Fields.defaulted "modes" Seq.empty (Common.seq ModeIndex.codec) ObjectView.modes
      <*> Fields.defaulted "summoningSick" False Common.boolean ObjectView.summoningSick
      <*> Fields.defaulted "ringBearerFor" Nothing (Common.maybe PlayerId.codec) ObjectView.ringBearerFor
      <*> Fields.defaulted "protector" Nothing (Common.maybe PlayerId.codec) ObjectView.protector
      <*> Fields.defaulted "classLevel" Nothing (Common.maybe ClassLevel.codec) ObjectView.classLevel
      <*> Fields.defaulted "unlockedHalves" Set.empty (Common.set RoomHalf.codec) ObjectView.unlockedHalves
      <*> Fields.defaulted "designations" Set.empty (Common.set Designation.codec) ObjectView.designations
      <*> Fields.defaulted "onAdventure" False Common.boolean ObjectView.onAdventure
      <*> Fields.defaulted "ventureRoom" Nothing (Common.maybe RoomIndex.codec) ObjectView.ventureRoom
      <*> Fields.defaulted "chosenColors" Map.empty (Common.keyedList (Common.keyValue Acquisition.codec (Common.set Color.codec))) ObjectView.chosenColors
      <*> Fields.defaulted "chosenColorless" Map.empty (Common.keySet Acquisition.codec) ObjectView.chosenColorless
      <*> Fields.defaulted "chosenSubtype" Map.empty (Common.keyedList (Common.keyValue Acquisition.codec (Common.nonEmpty Subtype.codec))) ObjectView.chosenSubtype
      <*> Fields.defaulted "chosenCardType" Map.empty (Common.keyedList (Common.keyValue Acquisition.codec (Common.nonEmpty CardType.codec))) ObjectView.chosenCardType
      <*> Fields.defaulted "chosenNames" Map.empty (Common.keyedList (Common.keyValue Acquisition.codec (Common.naturalMap PlayerId.codec (Common.set CardName.codec)))) ObjectView.chosenNames
      <*> Fields.defaulted "chosenPlayers" Map.empty (Common.keyedList (Common.keyValue Acquisition.codec (Common.keyedList (Common.keyValue PlayerChoice.codec PlayerId.codec)))) ObjectView.chosenPlayers
      <*> Fields.defaulted "chosenNumber" Map.empty (Common.keyedList (Common.keyValue Acquisition.codec (Common.nonEmpty Common.natural))) ObjectView.chosenNumber
      <*> Fields.defaulted "chosenNumberBy" Map.empty (Common.keyedList (Common.keyValue Acquisition.codec (Common.naturalMap PlayerId.codec Common.natural))) ObjectView.chosenNumberBy
      <*> Fields.defaulted "chosenObjects" Map.empty (Common.keyedList (Common.keyValue Acquisition.codec (Common.set ObjectId.codec))) ObjectView.chosenObjects
      <*> Fields.defaulted "links" Seq.empty (Common.seq ObjectLink.codec) ObjectView.links
      <*> Fields.defaulted "commanderTax" Nothing (Common.maybe (Cost.codec Keyword.codec)) ObjectView.commanderTax
