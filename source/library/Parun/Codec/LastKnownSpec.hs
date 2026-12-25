{-# LANGUAGE Safe #-}

module Parun.Codec.LastKnownSpec where

import Data.List.NonEmpty (NonEmpty ((:|)))
import qualified Data.List.NonEmpty as NonEmpty
import qualified Data.Map.Strict as Map
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.LastKnown as LastKnown
import qualified Parun.Codec.ProjectedCharacteristicsSpec as ProjectedCharacteristicsSpec
import qualified Parun.Codec.TriggeredAbilitySourceSpec as TriggeredAbilitySourceSpec
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.Acquisition as Acquisition
import qualified Parun.Types.Affected as Affected
import qualified Parun.Types.AloneAmong as AloneAmong
import qualified Parun.Types.AttackTarget as AttackTarget
import qualified Parun.Types.Binding as Binding
import qualified Parun.Types.CardName as CardName
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.CastOrigin as CastOrigin
import qualified Parun.Types.ChosenSubtype as ChosenSubtype
import qualified Parun.Types.Color as Color
import qualified Parun.Types.Compares as Compares
import qualified Parun.Types.Comparison as Comparison
import qualified Parun.Types.Condition as Condition
import qualified Parun.Types.ContinuousEffect as ContinuousEffect
import qualified Parun.Types.ControlClock as ControlClock
import qualified Parun.Types.Cost as Cost
import qualified Parun.Types.CounterKind as CounterKind
import qualified Parun.Types.Designation as Designation
import qualified Parun.Types.EventGroup as EventGroup
import qualified Parun.Types.Expiry as Expiry
import qualified Parun.Types.Gift as Gift
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.KeywordInstance as KeywordInstance
import qualified Parun.Types.LastKnown as LastKnown
import qualified Parun.Types.Mana as Mana
import qualified Parun.Types.ManaCost as ManaCost
import qualified Parun.Types.ManaRetention as ManaRetention
import qualified Parun.Types.ManaSymbol as ManaSymbol
import qualified Parun.Types.ManaType as ManaType
import qualified Parun.Types.ManaUnit as ManaUnit
import qualified Parun.Types.ModeIndex as ModeIndex
import qualified Parun.Types.Modification as Modification
import qualified Parun.Types.ObjectChoices as ObjectChoices
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.ObjectSnapshot as ObjectSnapshot
import qualified Parun.Types.PlayerChoice as PlayerChoice
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.PrintingId as PrintingId
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.Recipient as Recipient
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.Source as Source
import qualified Parun.Types.StackedAbility as StackedAbility
import qualified Parun.Types.StickerKind as StickerKind
import qualified Parun.Types.StickerPlacement as StickerPlacement
import qualified Parun.Types.StickerRef as StickerRef
import qualified Parun.Types.Subtype as Subtype
import qualified Parun.Types.Timestamp as Timestamp
import qualified Parun.Types.Zone as Zone

-- | The bare projection an all-default value writes, reused as the `copiable`
-- half below.
minimalJson :: String
minimalJson = "{\"names\":[\"Mountain\"],\"cardTypes\":[\"Land\"]}"

-- | One untagged unit of green mana, for the mana-spent fields.
greenUnit :: ManaUnit.ManaUnit
greenUnit =
  ManaUnit.MkManaUnit
    { ManaUnit.manaType = ManaType.Colored Color.Green,
      ManaUnit.tags = Set.empty,
      ManaUnit.retention = ManaRetention.Ordinary,
      ManaUnit.restrictions = Set.empty,
      ManaUnit.rider = Nothing,
      ManaUnit.spendTrigger = Nothing,
      ManaUnit.sourceChoices = Nothing,
      ManaUnit.sourceLastExiled = Nothing,
      ManaUnit.producer = Nothing,
      ManaUnit.undecided = False
    }

-- | `greenUnit`'s encoding.
greenUnitJson :: String
greenUnitJson = "{\"manaType\":{\"type\":\"Colored\",\"value\":\"Green\"},\"tags\":[],\"retention\":\"Ordinary\",\"restriction\":null,\"rider\":null,\"sourceChoices\":null}"

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.LastKnown" $ do
  -- CR 608.2h, every axis. `characteristics` and `copiable` are the same type
  -- and hold DIFFERENT values here, because CR 707.2's layer-1-only reading is
  -- exactly what the whole fold loses -- an encoder writing one where the other
  -- belongs would round trip against equal values.
  Spec.it s "what an object was, with an attachment" $
    CommonSpec.assertCodec
      s
      LastKnown.codec
      LastKnown.MkLastKnown
        { LastKnown.characteristics = ProjectedCharacteristicsSpec.testCharacteristics,
          LastKnown.controller = PlayerId.MkPlayerId 1,
          LastKnown.owner = PlayerId.MkPlayerId 6,
          LastKnown.source = Source.OfCard (PrintingId.MkPrintingId 2),
          LastKnown.counters = Map.singleton CounterKind.PlusOnePlusOne 3,
          LastKnown.stickers = Seq.singleton (StickerPlacement.MkStickerPlacement (StickerRef.MkStickerRef (PlayerId.MkPlayerId 1) 2 StickerKind.Name 1) (Timestamp.MkTimestamp 4) (Just 0)),
          LastKnown.copiable = ProjectedCharacteristicsSpec.minimalCharacteristics,
          LastKnown.turned = Just ProjectedCharacteristicsSpec.minimalCharacteristics,
          LastKnown.face = Just (CardName.MkCardName (Text.pack "Angelic Enforcer")),
          LastKnown.attached =
            Map.singleton
              (ObjectId.MkObjectId 9)
              ObjectSnapshot.MkObjectSnapshot
                { ObjectSnapshot.object = ObjectId.MkObjectId 9,
                  ObjectSnapshot.characteristics = ProjectedCharacteristicsSpec.minimalCharacteristics,
                  ObjectSnapshot.controller = Just (PlayerId.MkPlayerId 1),
                  ObjectSnapshot.owner = PlayerId.MkPlayerId 2,
                  ObjectSnapshot.zone = Zone.Battlefield,
                  ObjectSnapshot.home = Zone.Battlefield,
                  ObjectSnapshot.lapsedGrants = Set.empty
                },
          LastKnown.host = Just (Recipient.ToPlayer (PlayerId.MkPlayerId 11)),
          LastKnown.chosen =
            ObjectChoices.MkObjectChoices
              { ObjectChoices.names = Map.singleton Acquisition.Own (Map.singleton (PlayerId.MkPlayerId 8) (Set.singleton (CardName.MkCardName (Text.pack "Goblin Piker")))),
                ObjectChoices.players = Map.singleton (Acquisition.Copied (Timestamp.MkTimestamp 5)) (Map.singleton (PlayerChoice.Promised Gift.Food (KeywordInstance.Own 1)) (PlayerId.MkPlayerId 3)),
                ObjectChoices.colors = Map.singleton Acquisition.Own (Set.singleton Color.Green),
                ObjectChoices.colorless = Map.empty,
                ObjectChoices.subtype = Map.singleton (Acquisition.Copied (Timestamp.MkTimestamp 6)) (NonEmpty.singleton (ChosenSubtype.MkChosenSubtype (PlayerId.MkPlayerId 3) Subtype.Goblin)),
                ObjectChoices.cardType = Map.singleton Acquisition.Own (CardType.Creature :| [CardType.Land]),
                ObjectChoices.number = Map.singleton Acquisition.Own (5 :| [7]),
                ObjectChoices.numberBy = Map.singleton Acquisition.Own (Map.singleton (PlayerId.MkPlayerId 3) 2),
                ObjectChoices.objects = Map.singleton Acquisition.Own (Set.singleton (ObjectId.MkObjectId 11))
              },
          LastKnown.acquisition = Acquisition.Copied (Timestamp.MkTimestamp 5),
          LastKnown.attacking = False,
          LastKnown.attackingAlone = Set.empty,
          LastKnown.attackTarget = Nothing,
          LastKnown.blocking = Just (Set.fromList [ObjectId.MkObjectId 12, ObjectId.MkObjectId 13]),
          LastKnown.blockingAlone = True,
          LastKnown.bandmates = Set.singleton (ObjectId.MkObjectId 14),
          LastKnown.protector = Just (PlayerId.MkPlayerId 7),
          LastKnown.paidCosts = Map.singleton (Keyword.Offspring (Cost.MkCost (Just (ManaCost.MkManaCost [ManaSymbol.Generic 2])) [])) (Map.singleton (KeywordInstance.Own 1) 1),
          LastKnown.castUsing = Just Keyword.Flash,
          LastKnown.castFrom = Just (CastOrigin.FromZone Zone.Graveyard),
          LastKnown.spliced = Seq.fromList [PrintingId.MkPrintingId 16, PrintingId.MkPrintingId 17],
          LastKnown.targets = Map.singleton (SlotName.MkSlotName (Text.pack "target")) (Set.singleton (Recipient.ToCreature (ObjectId.MkObjectId 18))),
          LastKnown.enteredUsing = Just Keyword.Persist,
          LastKnown.prototyped = True,
          LastKnown.announcedX = Just 4,
          LastKnown.manaSpent = Mana.MkMana [greenUnit],
          LastKnown.manaSpentOnX = Just (Mana.MkMana [greenUnit]),
          LastKnown.chosenModes = Map.singleton (Acquisition.Own, StackedAbility.Triggered TriggeredAbilitySourceSpec.ability) (Map.singleton (ModeIndex.MkModeIndex 2) 3),
          LastKnown.controlClock = Map.singleton (PlayerId.MkPlayerId 1) ControlClock.SinceLastUpkeep,
          LastKnown.zone = Zone.Battlefield,
          LastKnown.home = Zone.Command,
          LastKnown.pile = Just (PlayerId.MkPlayerId 6),
          LastKnown.lapsedGrants = Set.singleton (Condition.Compares (Compares.MkCompares (Quantity.Literal 3) Comparison.AtLeast (Quantity.Literal 5))),
          LastKnown.tapped = True,
          LastKnown.faceDown = True,
          LastKnown.designations = Set.fromList [Designation.Monstrous, Designation.Suspected],
          LastKnown.designationValues = Map.singleton Designation.Monstrous 3,
          LastKnown.goadedBy = Set.singleton (PlayerId.MkPlayerId 2),
          LastKnown.commander = True,
          LastKnown.record = Map.singleton (SlotName.MkSlotName (Text.pack "thatDevoured")) Binding.empty {Binding.objects = Just (Seq.fromList [ObjectId.MkObjectId 14, ObjectId.MkObjectId 15])},
          LastKnown.couldProduce = Set.singleton ManaType.Colorless,
          LastKnown.perpetual =
            [ ContinuousEffect.MkContinuousEffect
                { ContinuousEffect.source = ObjectId.MkObjectId 19,
                  ContinuousEffect.timestamp = Timestamp.MkTimestamp 20,
                  ContinuousEffect.expiry = Expiry.Perpetual (EventGroup.MkEventGroup 21),
                  ContinuousEffect.modification = Modification.GainKeyword Keyword.Lifelink,
                  ContinuousEffect.textBoxes = Nothing,
                  ContinuousEffect.affected = Affected.TheseObjects (Set.singleton (ObjectId.MkObjectId 22))
                }
            ],
          LastKnown.remintedAs = Just (ObjectId.MkObjectId 23)
        }
      ( " {\"characteristics\":"
          <> ProjectedCharacteristicsSpec.testCharacteristicsJson
          <> ",\"controller\":1,\"owner\":6,\"source\":{\"type\":\"OfCard\",\"value\":2}"
          <> ",\"counters\":[{\"key\":{\"type\":\"PlusOnePlusOne\"},\"value\":3}]"
          <> ",\"stickers\":[{\"sticker\":{\"owner\":1,\"sheet\":2,\"kind\":\"Name\",\"index\":1},\"timestamp\":4,\"position\":0}]"
          <> ",\"copiable\":"
          <> minimalJson
          <> ",\"turned\":"
          <> minimalJson
          <> ",\"face\":\"Angelic Enforcer\""
          <> ",\"attached\":{\"9\":{\"object\":9,\"characteristics\":"
          <> minimalJson
          <> ",\"controller\":1,\"owner\":2,\"zone\":\"Battlefield\"}},\"host\":{\"type\":\"ToPlayer\",\"value\":11}"
          <> ",\"chosenNames\":[{\"key\":{\"type\":\"Own\"},\"value\":{\"8\":[\"Goblin Piker\"]}}],\"chosenPlayers\":[{\"key\":{\"type\":\"Copied\",\"value\":5},\"value\":[{\"key\":{\"type\":\"Promised\",\"value\":[{\"type\":\"Food\"},{\"type\":\"Own\",\"value\":1}]},\"value\":3}]}],\"chosenColors\":[{\"key\":{\"type\":\"Own\"},\"value\":[\"Green\"]}],\"chosenSubtype\":[{\"key\":{\"type\":\"Copied\",\"value\":6},\"value\":[{\"chooser\":3,\"subtype\":\"Goblin\"}]}],\"chosenCardType\":[{\"key\":{\"type\":\"Own\"},\"value\":[\"Creature\",\"Land\"]}],\"chosenNumber\":[{\"key\":{\"type\":\"Own\"},\"value\":[5,7]}],\"chosenNumberBy\":[{\"key\":{\"type\":\"Own\"},\"value\":{\"3\":2}}],\"chosenObjects\":[{\"key\":{\"type\":\"Own\"},\"value\":[11]}],\"acquisition\":{\"type\":\"Copied\",\"value\":5},\"attacking\":false,\"attackTarget\":null,\"blocking\":[12,13],\"blockingAlone\":true,\"bandmates\":[14],\"protector\":7"
          <> ",\"paidCosts\":[{\"key\":{\"type\":\"Offspring\",\"value\":{\"mana\":[{\"type\":\"Generic\",\"value\":2}]}},\"value\":[{\"key\":{\"type\":\"Own\",\"value\":1},\"value\":1}]}]"
          <> ",\"castUsing\":{\"type\":\"Flash\"}"
          <> ",\"castFrom\":{\"type\":\"FromZone\",\"value\":\"Graveyard\"}"
          <> ",\"spliced\":[16,17],\"targets\":{\"target\":[{\"type\":\"ToCreature\",\"value\":18}]}"
          <> ",\"enteredUsing\":{\"type\":\"Persist\"}"
          <> ",\"prototyped\":true"
          <> ",\"announcedX\":4"
          <> ",\"manaSpent\":["
          <> greenUnitJson
          <> "],\"manaSpentOnX\":["
          <> greenUnitJson
          <> "]"
          <> ",\"chosenModes\":[{\"key\":[{\"type\":\"Own\"},{\"type\":\"Triggered\",\"value\":{\"condition\":{\"type\":\"Enters\",\"value\":{}},\"modal\":{\"modes\":[{}]}}}],\"value\":{\"2\":3}}]"
          <> ",\"controlClock\":[{\"player\":1,\"clock\":\"SinceLastUpkeep\"}]"
          <> ",\"zone\":\"Battlefield\",\"home\":\"Command\",\"pile\":6"
          <> ",\"lapsedGrants\":[{\"type\":\"Compares\",\"value\":{\"measured\":{\"type\":\"Literal\",\"value\":3},\"comparison\":\"AtLeast\",\"threshold\":{\"type\":\"Literal\",\"value\":5}}}],\"tapped\":true,\"faceDown\":true,\"designations\":[\"Monstrous\",\"Suspected\"],\"designationValues\":[{\"designation\":\"Monstrous\",\"value\":3}],\"goadedBy\":[2],\"commander\":true,\"record\":{\"thatDevoured\":{\"objects\":[14,15]}},\"couldProduce\":[{\"type\":\"Colorless\"}]"
          <> ",\"perpetual\":[{\"source\":19,\"timestamp\":20,\"expiry\":{\"type\":\"Perpetual\",\"value\":21},\"modification\":{\"type\":\"GainKeyword\",\"value\":{\"type\":\"Lifelink\"}},\"affected\":{\"type\":\"TheseObjects\",\"value\":[22]}}],\"remintedAs\":23} "
      )
  -- CR 109.3: neither an attachment nor a chosen name is a characteristic, and
  -- most objects have neither, so the absent case is written out rather than left
  -- to the case above.
  Spec.it s "an object that was attached to nothing, carried no counters and chose no name" $
    CommonSpec.assertCodec
      s
      LastKnown.codec
      LastKnown.MkLastKnown
        { LastKnown.characteristics = ProjectedCharacteristicsSpec.minimalCharacteristics,
          LastKnown.controller = PlayerId.MkPlayerId 4,
          LastKnown.owner = PlayerId.MkPlayerId 4,
          LastKnown.source = Source.OfToken (PrintingId.MkPrintingId 5),
          LastKnown.counters = Map.empty,
          LastKnown.stickers = Seq.empty,
          LastKnown.copiable = ProjectedCharacteristicsSpec.minimalCharacteristics,
          LastKnown.turned = Nothing,
          LastKnown.face = Nothing,
          LastKnown.attached = Map.empty,
          LastKnown.host = Nothing,
          LastKnown.chosen = ObjectChoices.empty,
          LastKnown.acquisition = Acquisition.Own,
          LastKnown.attacking = True,
          LastKnown.attackingAlone = Set.singleton AloneAmong.EveryAttacker,
          LastKnown.attackTarget = Just (AttackTarget.OfPlaneswalker (ObjectId.MkObjectId 8)),
          LastKnown.blocking = Nothing,
          LastKnown.blockingAlone = False,
          LastKnown.bandmates = Set.empty,
          LastKnown.protector = Nothing,
          LastKnown.paidCosts = Map.empty,
          LastKnown.castUsing = Nothing,
          LastKnown.castFrom = Nothing,
          LastKnown.spliced = Seq.empty,
          LastKnown.targets = Map.empty,
          LastKnown.enteredUsing = Nothing,
          LastKnown.prototyped = False,
          LastKnown.announcedX = Nothing,
          LastKnown.manaSpent = Mana.MkMana [],
          LastKnown.manaSpentOnX = Nothing,
          LastKnown.chosenModes = Map.empty,
          LastKnown.controlClock = Map.empty,
          LastKnown.zone = Zone.Stack,
          LastKnown.home = Zone.Battlefield,
          LastKnown.pile = Nothing,
          LastKnown.lapsedGrants = Set.empty,
          LastKnown.tapped = False,
          LastKnown.faceDown = False,
          LastKnown.designations = Set.empty,
          LastKnown.designationValues = Map.empty,
          LastKnown.goadedBy = Set.empty,
          LastKnown.commander = False,
          LastKnown.record = Map.empty,
          LastKnown.couldProduce = Set.empty,
          LastKnown.perpetual = [],
          LastKnown.remintedAs = Nothing
        }
      ( " {\"characteristics\":"
          <> minimalJson
          <> ",\"controller\":4,\"owner\":4,\"source\":{\"type\":\"OfToken\",\"value\":5}"
          <> ",\"counters\":[]"
          <> ",\"copiable\":"
          <> minimalJson
          <> ",\"attached\":{}"
          <> ",\"chosenNames\":[],\"attacking\":true,\"attackingAlone\":[\"EveryAttacker\"],\"attackTarget\":{\"type\":\"OfPlaneswalker\",\"value\":8},\"blocking\":null,\"protector\":null"
          <> ",\"zone\":\"Stack\"} "
      )
  Spec.it s "has a schema" $
    CommonSpec.assertHasSchema s LastKnown.codec
