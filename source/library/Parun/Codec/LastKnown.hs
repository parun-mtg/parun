{-# LANGUAGE ApplicativeDo #-}
{-# LANGUAGE Safe #-}

module Parun.Codec.LastKnown where

import qualified Data.Map.Strict as Map
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Parun.Codec.Acquisition as Acquisition
import qualified Parun.Codec.AttackTarget as AttackTarget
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
import qualified Parun.Codec.ModeIndex as ModeIndex
import qualified Parun.Codec.Object as Object
import qualified Parun.Codec.ObjectId as ObjectId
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
codec = Fields.object $ do
  characteristics <- Fields.required "characteristics" ProjectedCharacteristics.codec LastKnown.characteristics
  controller <- Fields.required "controller" PlayerId.codec LastKnown.controller
  owner <- Fields.required "owner" PlayerId.codec LastKnown.owner
  source <- Fields.required "source" Source.codec LastKnown.source
  counters <- Fields.required "counters" (Common.multiset (CounterKind.codec Keyword.codec)) LastKnown.counters
  stickers <- Fields.defaulted "stickers" Seq.empty (Common.seq StickerPlacement.codec) LastKnown.stickers
  copiable <- Fields.required "copiable" ProjectedCharacteristics.codec LastKnown.copiable
  turned <- Fields.defaulted "turned" Nothing (Common.maybe ProjectedCharacteristics.codec) LastKnown.turned
  face <- Fields.defaulted "face" Nothing (Common.maybe CardName.codec) LastKnown.face
  attached <- Fields.required "attached" (Common.set ObjectId.codec) LastKnown.attached
  host <- Fields.defaulted "host" Nothing (Common.maybe Recipient.codec) LastKnown.host
  chosenNames <- Fields.required "chosenNames" (Common.keyedList (Common.keyValue Acquisition.codec (Common.naturalMap PlayerId.codec (Common.set CardName.codec)))) LastKnown.chosenNames
  chosenPlayers <- Fields.defaulted "chosenPlayers" Map.empty (Common.keyedList (Common.keyValue Acquisition.codec (Common.keyedList (Common.keyValue PlayerChoice.codec PlayerId.codec)))) LastKnown.chosenPlayers
  chosenColors <- Fields.defaulted "chosenColors" Map.empty (Common.keyedList (Common.keyValue Acquisition.codec (Common.set Color.codec))) LastKnown.chosenColors
  chosenColorless <- Fields.defaulted "chosenColorless" Map.empty (Common.keySet Acquisition.codec) LastKnown.chosenColorless
  chosenSubtype <- Fields.defaulted "chosenSubtype" Map.empty (Common.keyedList (Common.keyValue Acquisition.codec (Common.nonEmpty Subtype.codec))) LastKnown.chosenSubtype
  chosenCardType <- Fields.defaulted "chosenCardType" Map.empty (Common.keyedList (Common.keyValue Acquisition.codec (Common.nonEmpty CardType.codec))) LastKnown.chosenCardType
  chosenNumber <- Fields.defaulted "chosenNumber" Map.empty (Common.keyedList (Common.keyValue Acquisition.codec Common.natural)) LastKnown.chosenNumber
  chosenNumberBy <- Fields.defaulted "chosenNumberBy" Map.empty (Common.keyedList (Common.keyValue Acquisition.codec (Common.naturalMap PlayerId.codec Common.natural))) LastKnown.chosenNumberBy
  chosenObjects <- Fields.defaulted "chosenObjects" Map.empty (Common.keyedList (Common.keyValue Acquisition.codec (Common.set ObjectId.codec))) LastKnown.chosenObjects
  acquisition <- Fields.defaulted "acquisition" Acquisition.Own Acquisition.codec LastKnown.acquisition
  attacking <- Fields.required "attacking" Common.boolean LastKnown.attacking
  attackTarget <- Fields.required "attackTarget" (Common.maybe AttackTarget.codec) LastKnown.attackTarget
  blocking <- Fields.required "blocking" (Common.maybe (Common.set ObjectId.codec)) LastKnown.blocking
  bandmates <- Fields.defaulted "bandmates" Set.empty (Common.set ObjectId.codec) LastKnown.bandmates
  protector <- Fields.required "protector" (Common.maybe PlayerId.codec) LastKnown.protector
  paidCosts <- Fields.defaulted "paidCosts" Map.empty (Common.keyedList (Common.keyValue Keyword.codec (Common.keyedList (Common.keyValue KeywordInstance.codec Common.natural)))) LastKnown.paidCosts
  castUsing <- Fields.defaulted "castUsing" Nothing (Common.maybe Keyword.codec) LastKnown.castUsing
  spliced <- Fields.defaulted "spliced" Seq.empty (Common.seq PrintingId.codec) LastKnown.spliced
  targets <- Fields.defaulted "targets" Map.empty (Common.textMap SlotName.unwrap (Right . SlotName.MkSlotName) (Common.set Recipient.codec)) LastKnown.targets
  enteredUsing <- Fields.defaulted "enteredUsing" Nothing (Common.maybe Keyword.codec) LastKnown.enteredUsing
  prototyped <- Fields.defaulted "prototyped" False Common.boolean LastKnown.prototyped
  announcedX <- Fields.defaulted "announcedX" Nothing (Common.maybe Common.natural) LastKnown.announcedX
  manaSpent <- Fields.defaulted "manaSpent" (Mana.MkMana []) Mana.codec LastKnown.manaSpent
  manaSpentOnX <- Fields.defaulted "manaSpentOnX" Nothing (Common.maybe Mana.codec) LastKnown.manaSpentOnX
  chosenModes <- Fields.defaulted "chosenModes" Map.empty (Common.keyedList (Common.keyValue StackedAbility.codec (Common.naturalMap ModeIndex.codec Common.natural))) LastKnown.chosenModes
  controlClock <- Fields.defaulted "controlClock" Map.empty (Common.keyedList ControlClock.entry) LastKnown.controlClock
  zone <- Fields.required "zone" Zone.codec LastKnown.zone
  home <- Fields.defaulted "home" Zone.Battlefield Zone.codec LastKnown.home
  pile <- Fields.defaulted "pile" Nothing (Common.maybe PlayerId.codec) LastKnown.pile
  lapsedGrants <- Fields.defaulted "lapsedGrants" Set.empty (Common.set Condition.codec) LastKnown.lapsedGrants
  tapped <- Fields.defaulted "tapped" False Common.boolean LastKnown.tapped
  faceDown <- Fields.defaulted "faceDown" False Common.boolean LastKnown.faceDown
  designations <- Fields.defaulted "designations" Set.empty (Common.set Designation.codec) LastKnown.designations
  designationValues <- Fields.defaulted "designationValues" Map.empty (Common.keyedList Object.designationValue) LastKnown.designationValues
  goadedBy <- Fields.defaulted "goadedBy" Set.empty (Common.set PlayerId.codec) LastKnown.goadedBy
  commander <- Fields.defaulted "commander" False Common.boolean LastKnown.commander
  devoured <- Fields.defaulted "devoured" Set.empty (Common.set ObjectId.codec) LastKnown.devoured
  pure
    LastKnown.MkLastKnown
      { LastKnown.characteristics = characteristics,
        LastKnown.controller = controller,
        LastKnown.owner = owner,
        LastKnown.source = source,
        LastKnown.counters = counters,
        LastKnown.stickers = stickers,
        LastKnown.copiable = copiable,
        LastKnown.turned = turned,
        LastKnown.face = face,
        LastKnown.attached = attached,
        LastKnown.host = host,
        LastKnown.chosenNames = chosenNames,
        LastKnown.chosenPlayers = chosenPlayers,
        LastKnown.chosenColors = chosenColors,
        LastKnown.chosenColorless = chosenColorless,
        LastKnown.chosenSubtype = chosenSubtype,
        LastKnown.chosenCardType = chosenCardType,
        LastKnown.chosenNumber = chosenNumber,
        LastKnown.chosenNumberBy = chosenNumberBy,
        LastKnown.chosenObjects = chosenObjects,
        LastKnown.acquisition = acquisition,
        LastKnown.attacking = attacking,
        LastKnown.attackTarget = attackTarget,
        LastKnown.blocking = blocking,
        LastKnown.bandmates = bandmates,
        LastKnown.protector = protector,
        LastKnown.paidCosts = paidCosts,
        LastKnown.castUsing = castUsing,
        LastKnown.spliced = spliced,
        LastKnown.targets = targets,
        LastKnown.enteredUsing = enteredUsing,
        LastKnown.prototyped = prototyped,
        LastKnown.announcedX = announcedX,
        LastKnown.manaSpent = manaSpent,
        LastKnown.manaSpentOnX = manaSpentOnX,
        LastKnown.chosenModes = chosenModes,
        LastKnown.controlClock = controlClock,
        LastKnown.zone = zone,
        LastKnown.home = home,
        LastKnown.pile = pile,
        LastKnown.lapsedGrants = lapsedGrants,
        LastKnown.tapped = tapped,
        LastKnown.faceDown = faceDown,
        LastKnown.designations = designations,
        LastKnown.designationValues = designationValues,
        LastKnown.goadedBy = goadedBy,
        LastKnown.commander = commander,
        LastKnown.devoured = devoured
      }
