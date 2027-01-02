{-# LANGUAGE Safe #-}

module Parun.Codec.ObjectViewSpec where

import qualified Data.List.NonEmpty as NonEmpty
import qualified Data.Map.Strict as Map
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.ObjectView as ObjectView
import qualified Parun.Codec.ProjectedCharacteristicsSpec as ProjectedCharacteristicsSpec
import qualified Parun.Codec.TriggeredAbilitySourceSpec as TriggeredAbilitySourceSpec
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.AbilityView as AbilityView
import qualified Parun.Types.Acquisition as Acquisition
import qualified Parun.Types.AffectedBy as AffectedBy
import qualified Parun.Types.AwaitedEvent as AwaitedEvent
import qualified Parun.Types.CardName as CardName
import qualified Parun.Types.ChosenSubtype as ChosenSubtype
import qualified Parun.Types.ClassLevel as ClassLevel
import qualified Parun.Types.Cost as Cost
import qualified Parun.Types.Designation as Designation
import qualified Parun.Types.Layer as Layer
import qualified Parun.Types.ListedSubtype as ListedSubtype
import qualified Parun.Types.ManaCost as ManaCost
import qualified Parun.Types.ManaSymbol as ManaSymbol
import qualified Parun.Types.ModeIndex as ModeIndex
import qualified Parun.Types.ObjectChoices as ObjectChoices
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.ObjectLink as ObjectLink
import qualified Parun.Types.ObjectView as ObjectView
import qualified Parun.Types.PlayerChoice as PlayerChoice
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.PrintedCard as PrintedCard
import qualified Parun.Types.PrintingIdentity as PrintingIdentity
import qualified Parun.Types.Recipient as Recipient
import qualified Parun.Types.RoomHalf as RoomHalf
import qualified Parun.Types.RoomIndex as RoomIndex
import qualified Parun.Types.StackedAbility as StackedAbility
import qualified Parun.Types.Subtype as Subtype
import qualified Parun.Types.TapState as TapState
import qualified Parun.Types.TrackerPlace as TrackerPlace

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.ObjectView" $ do
  Spec.it s "a seen object" $
    CommonSpec.assertCodec
      s
      ObjectView.codec
      (hidden {ObjectView.characteristics = Just ProjectedCharacteristicsSpec.testCharacteristics})
      ( "{\"object\":7,\"owner\":0,\"controller\":1,\"tapped\":true,\"damage\":2,\"counters\":[],\"attachedTo\":null,\"characteristics\":"
          <> ProjectedCharacteristicsSpec.testCharacteristicsJson
          <> ",\"face\":null,\"foretellCostReduction\":null,\"ability\":null,\"targets\":[]}"
      )
  Spec.it s "an ability on the stack" $
    CommonSpec.assertCodec
      s
      ObjectView.codec
      (hidden {ObjectView.ability = Just (AbilityView.MkAbilityView (Just (ObjectId.MkObjectId 5)) Nothing (Just (StackedAbility.Triggered TriggeredAbilitySourceSpec.ability)))})
      "{\"object\":7,\"owner\":0,\"controller\":1,\"tapped\":true,\"damage\":2,\"counters\":[],\"attachedTo\":null,\"characteristics\":null,\"face\":null,\"foretellCostReduction\":null,\"ability\":{\"source\":5,\"ability\":{\"type\":\"Triggered\",\"value\":{\"condition\":{\"type\":\"Enters\",\"value\":{}},\"modal\":{\"modes\":[{}]}}}},\"targets\":[]}"
  Spec.it s "a spell on the stack with a target" $
    CommonSpec.assertCodec
      s
      ObjectView.codec
      (hidden {ObjectView.targets = [Recipient.ToCreature (ObjectId.MkObjectId 3)]})
      "{\"object\":7,\"owner\":0,\"controller\":1,\"tapped\":true,\"damage\":2,\"counters\":[],\"attachedTo\":null,\"characteristics\":null,\"face\":null,\"foretellCostReduction\":null,\"ability\":null,\"targets\":[{\"type\":\"ToCreature\",\"value\":3}]}"
  Spec.it s "CR 700.2d a modal spell on the stack with a mode chosen twice" $
    CommonSpec.assertCodec s ObjectView.codec hidden {ObjectView.modes = Seq.fromList (fmap ModeIndex.MkModeIndex [0, 2, 2])} (CommonSpec.withMembers hiddenJson "\"modes\":[0,2,2]")
  Spec.it s "CR 601.2b an announced X" $
    CommonSpec.assertCodec s ObjectView.codec hidden {ObjectView.announcedX = Just 3} (CommonSpec.withMembers hiddenJson "\"announcedX\":3")
  Spec.it s "CR 601.2d a division among two targets" $
    CommonSpec.assertCodec s ObjectView.codec hidden {ObjectView.divisions = Seq.singleton (Map.fromList [(Recipient.ToCreature (ObjectId.MkObjectId 3), 1), (Recipient.ToCreature (ObjectId.MkObjectId 4), 2)])} (CommonSpec.withMembers hiddenJson "\"divisions\":[[{\"key\":{\"type\":\"ToCreature\",\"value\":3},\"value\":1},{\"key\":{\"type\":\"ToCreature\",\"value\":4},\"value\":2}]]")
  -- CR 302.6: a creature that came under its controller's control this turn.
  Spec.it s "a summoning-sick creature" $
    CommonSpec.assertCodec s ObjectView.codec hidden {ObjectView.summoningSick = True} (CommonSpec.withMembers hiddenJson "\"summoningSick\":true")
  Spec.it s "a hidden object" $
    CommonSpec.assertCodec
      s
      ObjectView.codec
      hidden
      hiddenJson
  Spec.it s "a face-down object its seat may look at" $
    CommonSpec.assertCodec
      s
      ObjectView.codec
      (hidden {ObjectView.face = Just ProjectedCharacteristicsSpec.testCharacteristics})
      ( "{\"object\":7,\"owner\":0,\"controller\":1,\"tapped\":true,\"damage\":2,\"counters\":[],\"attachedTo\":null,\"characteristics\":null,\"face\":"
          <> ProjectedCharacteristicsSpec.testCharacteristicsJson
          <> ",\"foretellCostReduction\":null,\"ability\":null,\"targets\":[]}"
      )
  Spec.it s "a foretold card given a foretell cost" $
    CommonSpec.assertCodec
      s
      ObjectView.codec
      (hidden {ObjectView.foretellCostReduction = Just (ManaCost.MkManaCost [ManaSymbol.Generic 2])})
      "{\"object\":7,\"owner\":0,\"controller\":1,\"tapped\":true,\"damage\":2,\"counters\":[],\"attachedTo\":null,\"characteristics\":null,\"face\":null,\"foretellCostReduction\":[{\"type\":\"Generic\",\"value\":2}],\"ability\":null,\"targets\":[]}"
  Spec.it s "an object with a secret choice" $
    CommonSpec.assertCodec
      s
      ObjectView.codec
      ( hidden
          { ObjectView.chosen =
              ObjectChoices.empty
                { ObjectChoices.subtype = Map.singleton Acquisition.Own (NonEmpty.singleton (ChosenSubtype.MkChosenSubtype (PlayerId.MkPlayerId 3) (Subtype.Listed ListedSubtype.Merfolk))),
                  ObjectChoices.players = Map.singleton Acquisition.Own (Map.singleton PlayerChoice.SecretChooser (PlayerId.MkPlayerId 0))
                }
          }
      )
      (CommonSpec.withMembers hiddenJson "\"chosenSubtype\":[{\"key\":{\"type\":\"Own\"},\"value\":[{\"chooser\":3,\"subtype\":\"Merfolk\"}]}],\"chosenPlayers\":[{\"key\":{\"type\":\"Own\"},\"value\":[{\"key\":{\"type\":\"SecretChooser\"},\"value\":0}]}]")
  Spec.it s "CR 607.2d the name of a chosen card" $
    CommonSpec.assertCodec s ObjectView.codec hidden {ObjectView.chosenCardNames = Map.singleton Acquisition.Own (CardName.MkCardName (Text.pack "Krosa"))} (CommonSpec.withMembers hiddenJson "\"chosenCardNames\":[{\"key\":{\"type\":\"Own\"},\"value\":\"Krosa\"}]")
  -- CR 701.54b / 310.9 / 717.2b / 709.5c / 720.3b / 309.4.
  Spec.it s "a permanent's designations" $
    CommonSpec.assertCodec
      s
      ObjectView.codec
      hidden {ObjectView.ringBearerFor = Just (PlayerId.MkPlayerId 1), ObjectView.protector = Just (PlayerId.MkPlayerId 0), ObjectView.classLevel = Just (ClassLevel.MkClassLevel 2), ObjectView.unlockedHalves = Set.singleton RoomHalf.LeftHalf, ObjectView.designations = Set.singleton Designation.Solved, ObjectView.designationValues = Map.singleton Designation.Stage 2, ObjectView.ventureRoom = Just (RoomIndex.MkRoomIndex 3)}
      (CommonSpec.withMembers hiddenJson "\"ringBearerFor\":1,\"protector\":0,\"classLevel\":2,\"unlockedHalves\":[\"LeftHalf\"],\"designations\":[\"Solved\"],\"designationValues\":[{\"key\":\"Stage\",\"value\":2}],\"ventureRoom\":3")
  Spec.it s "a permanent's marked tracker" $
    CommonSpec.assertCodec s ObjectView.codec hidden {ObjectView.tracker = Map.fromList [(TrackerPlace.Numbered 4, 2), (TrackerPlace.Worded (Text.pack "instant"), 1)]} (CommonSpec.withMembers hiddenJson "\"tracker\":[{\"key\":{\"type\":\"Numbered\",\"value\":4},\"value\":2},{\"key\":{\"type\":\"Worded\",\"value\":\"instant\"},\"value\":1}]")
  -- CR 716.3d: a card exiled as its Adventure resolved.
  Spec.it s "a card on an adventure" $
    CommonSpec.assertCodec s ObjectView.codec hidden {ObjectView.onAdventure = True} (CommonSpec.withMembers hiddenJson "\"onAdventure\":true")
  Spec.it s "an object its own static abilities affect" $
    CommonSpec.assertCodec s ObjectView.codec hidden {ObjectView.ownEffects = Just ProjectedCharacteristicsSpec.testCharacteristics} (CommonSpec.withMembers hiddenJson ("\"ownEffects\":" <> ProjectedCharacteristicsSpec.testCharacteristicsJson))
  Spec.it s "CR 208.3 an uncrewed Vehicle's printed power and toughness" $
    CommonSpec.assertCodec s ObjectView.codec hidden {ObjectView.printedPowerToughness = Just (7, 11)} (CommonSpec.withMembers hiddenJson "\"printedPowerToughness\":[7,11]")
  -- CR 731.2 / 708.5: a card merged under it and a face-down one the seat may not look at.
  Spec.it s "a merged permanent" $
    CommonSpec.assertCodec s ObjectView.codec hidden {ObjectView.merged = Seq.fromList [Just (CardName.MkCardName (Text.pack "Silent Arbiter")), Nothing]} (CommonSpec.withMembers hiddenJson "\"merged\":[\"Silent Arbiter\",null]")
  Spec.it s "CR 707.2 a permanent a copy effect changed" $
    CommonSpec.assertCodec s ObjectView.codec hidden {ObjectView.beneathCopy = Just (CardName.MkCardName (Text.pack "Shore Leave Planet"))} (CommonSpec.withMembers hiddenJson "\"beneathCopy\":\"Shore Leave Planet\"")
  Spec.it s "CR 607.2a a card exiled with a permanent" $
    CommonSpec.assertCodec s ObjectView.codec hidden {ObjectView.links = Seq.singleton (ObjectLink.ExiledWith (ObjectId.MkObjectId 3))} (CommonSpec.withMembers hiddenJson "\"links\":[{\"type\":\"ExiledWith\",\"value\":3}]")
  Spec.it s "CR 611.3 a creature under an anthem" $
    CommonSpec.assertCodec s ObjectView.codec hidden {ObjectView.affectedBy = Seq.singleton (AffectedBy.MkAffectedBy (Just (ObjectId.MkObjectId 3)) (Just (CardName.MkCardName (Text.pack "Glorious Anthem"))) (Set.singleton Layer.ModifyPT) Set.empty Set.empty Nothing)} (CommonSpec.withMembers hiddenJson "\"affectedBy\":[{\"source\":3,\"name\":\"Glorious Anthem\",\"layers\":[\"ModifyPT\"]}]")
  Spec.it s "CR 610.4 a permanent phased out until a player planeswalks" $
    CommonSpec.assertCodec s ObjectView.codec hidden {ObjectView.awaiting = Just AwaitedEvent.Planeswalked} (CommonSpec.withMembers hiddenJson "\"awaiting\":{\"type\":\"Planeswalked\"}")
  Spec.it s "CR 607.2n a card exiled before the game" $
    CommonSpec.assertCodec s ObjectView.codec hidden {ObjectView.exiledBeforeGame = Just (CardName.MkCardName (Text.pack "Arcane Savant"))} (CommonSpec.withMembers hiddenJson "\"exiledBeforeGame\":\"Arcane Savant\"")
  Spec.it s "CR 903.8 a commander's tax" $
    CommonSpec.assertCodec s ObjectView.codec hidden {ObjectView.commanderTax = Just (Cost.MkCost (Just (ManaCost.MkManaCost [ManaSymbol.Generic 4])) [])} (CommonSpec.withMembers hiddenJson "\"commanderTax\":{\"mana\":[{\"type\":\"Generic\",\"value\":4}]}")
  Spec.it s "CR 406.4 a face-down exiled card's pile" $
    CommonSpec.assertCodec s ObjectView.codec hidden {ObjectView.faceDownPile = Just 2} (CommonSpec.withMembers hiddenJson "\"faceDownPile\":2")
  Spec.it s "the physical cards, omitted when none" $
    CommonSpec.assertCodec s ObjectView.codec hidden {ObjectView.printed = Seq.singleton (PrintedCard.MkPrintedCard (CardName.MkCardName (Text.pack "Clone")) (PrintingIdentity.MkPrintingIdentity (Text.pack "10E") (Text.pack "73")))} (CommonSpec.withMembers hiddenJson "\"printed\":[{\"name\":\"Clone\",\"identity\":{\"set\":\"10E\",\"number\":\"73\"}}]")

-- Tapped and damaged, so neither status key encodes a default.
hidden :: ObjectView.ObjectView
hidden =
  ObjectView.MkObjectView
    { ObjectView.object = ObjectId.MkObjectId 7,
      ObjectView.owner = PlayerId.MkPlayerId 0,
      ObjectView.controller = Just (PlayerId.MkPlayerId 1),
      ObjectView.tapped = TapState.Tapped,
      ObjectView.damage = 2,
      ObjectView.counters = Map.empty,
      ObjectView.attachedTo = Nothing,
      ObjectView.characteristics = Nothing,
      ObjectView.face = Nothing,
      ObjectView.foretellCostReduction = Nothing,
      ObjectView.ownEffects = Nothing,
      ObjectView.printedPowerToughness = Nothing,
      ObjectView.merged = Seq.empty,
      ObjectView.beneathCopy = Nothing,
      ObjectView.printed = Seq.empty,
      ObjectView.links = Seq.empty,
      ObjectView.affectedBy = Seq.empty,
      ObjectView.awaiting = Nothing,
      ObjectView.exiledBeforeGame = Nothing,
      ObjectView.ability = Nothing,
      ObjectView.targets = [],
      ObjectView.modes = Seq.empty,
      ObjectView.announcedX = Nothing,
      ObjectView.divisions = Seq.empty,
      ObjectView.summoningSick = False,
      ObjectView.ringBearerFor = Nothing,
      ObjectView.protector = Nothing,
      ObjectView.classLevel = Nothing,
      ObjectView.unlockedHalves = Set.empty,
      ObjectView.designations = Set.empty,
      ObjectView.designationValues = Map.empty,
      ObjectView.tracker = Map.empty,
      ObjectView.onAdventure = False,
      ObjectView.ventureRoom = Nothing,
      ObjectView.chosen = ObjectChoices.empty,
      ObjectView.chosenCardNames = Map.empty,
      ObjectView.commanderTax = Nothing,
      ObjectView.faceDownPile = Nothing
    }

hiddenJson :: String
hiddenJson = "{\"object\":7,\"owner\":0,\"controller\":1,\"tapped\":true,\"damage\":2,\"counters\":[],\"attachedTo\":null,\"characteristics\":null,\"face\":null,\"foretellCostReduction\":null,\"ability\":null,\"targets\":[]}"
