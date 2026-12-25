{-# LANGUAGE Safe #-}

module Parun.Codec.ObjectSpec where

import Data.List.NonEmpty (NonEmpty ((:|)))
import qualified Data.Map as Map
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.ActivatedAbilitySourceSpec as ActivatedAbilitySourceSpec
import qualified Parun.Codec.Object as Object
import qualified Parun.Codec.ProjectedCharacteristicsSpec as ProjectedCharacteristicsSpec
import qualified Parun.Codec.TriggeredAbilitySourceSpec as TriggeredAbilitySourceSpec
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.Acquisition as Acquisition
import qualified Parun.Types.Binding as Binding
import qualified Parun.Types.CardIdentity as CardIdentity
import qualified Parun.Types.CardName as CardName
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.CastOrigin as CastOrigin
import qualified Parun.Types.ChoiceOrdinal as ChoiceOrdinal
import qualified Parun.Types.ChosenSubtype as ChosenSubtype
import qualified Parun.Types.ClassLevel as ClassLevel
import qualified Parun.Types.Color as Color
import qualified Parun.Types.ControlClock as ControlClock
import qualified Parun.Types.Cost as Cost
import qualified Parun.Types.CostDirection as CostDirection
import qualified Parun.Types.CostReduction as CostReduction
import qualified Parun.Types.CounterKind as CounterKind
import qualified Parun.Types.Designation as Designation
import qualified Parun.Types.ExileLooker as ExileLooker
import qualified Parun.Types.ExilePlayPermission as ExilePlayPermission
import qualified Parun.Types.Expiry as Expiry
import qualified Parun.Types.FaceDownCharacteristics as FaceDownCharacteristics
import qualified Parun.Types.FaceDownReason as FaceDownReason
import qualified Parun.Types.FaceDownState as FaceDownState
import qualified Parun.Types.Facing as Facing
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.Gift as Gift
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.KeywordInstance as KeywordInstance
import qualified Parun.Types.Mana as Mana
import qualified Parun.Types.ManaCost as ManaCost
import qualified Parun.Types.ManaRetention as ManaRetention
import qualified Parun.Types.ManaSpending as ManaSpending
import qualified Parun.Types.ManaSymbol as ManaSymbol
import qualified Parun.Types.ManaType as ManaType
import qualified Parun.Types.ManaUnit as ManaUnit
import qualified Parun.Types.ModeIndex as ModeIndex
import qualified Parun.Types.Object as Object
import qualified Parun.Types.ObjectChoices as ObjectChoices
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.PermissionCost as PermissionCost
import qualified Parun.Types.PermissionVerb as PermissionVerb
import qualified Parun.Types.PlayAllowance as PlayAllowance
import qualified Parun.Types.PlayBudget as PlayBudget
import qualified Parun.Types.PlayPermissionOrigin as PlayPermissionOrigin
import qualified Parun.Types.PlayerChoice as PlayerChoice
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.PrintingId as PrintingId
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.Recipient as Recipient
import qualified Parun.Types.RevealWindow as RevealWindow
import qualified Parun.Types.RoomHalf as RoomHalf
import qualified Parun.Types.RoomIndex as RoomIndex
import qualified Parun.Types.ShownDie as ShownDie
import qualified Parun.Types.Sickness as Sickness
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.Source as Source
import qualified Parun.Types.StackedAbility as StackedAbility
import qualified Parun.Types.StickerKind as StickerKind
import qualified Parun.Types.StickerPlacement as StickerPlacement
import qualified Parun.Types.StickerRef as StickerRef
import qualified Parun.Types.StoredResult as StoredResult
import qualified Parun.Types.Subtype as Subtype
import qualified Parun.Types.TapState as TapState
import qualified Parun.Types.Timestamp as Timestamp
import qualified Parun.Types.Zone as Zone

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.Object" $ do
  -- CR 402.1: a card in a hand, which is most of what a game state holds. Every
  -- optional axis is at Object.new's default, so the literal is the five required
  -- keys and nothing else -- this is the case that pins the OMISSION, and a field switched
  -- back to 'Fields.required' reappears here. `plotted` is absent against the
  -- Just 0 below, which CR 702.170a makes two different cards rather than one.
  Spec.it s "a card in a hand" $
    CommonSpec.assertCodec
      s
      Object.codec
      (Object.new (PlayerId.MkPlayerId 1) (Source.OfCard (PrintingId.MkPrintingId 2)) Zone.Hand (Timestamp.MkTimestamp 3))
      ( " {\"owner\":1,\"source\":{\"type\":\"OfCard\",\"value\":2}"
          <> ",\"zone\":\"Hand\",\"sickness\":{\"type\":\"Sick\"}"
          <> ",\"timestamp\":3} "
      )
  -- Every axis away from the case above, so no two same-typed fields hold the
  -- same value and a codec swapping a pair of them is caught: the seven PlayerId
  -- axes are seven seats, the four Timestamp axes four numbers, and the four
  -- Set PlayerId axes four different seats.
  --
  -- `counters` carries a kind at ZERO beside one at three. That is a state the
  -- engine really produces: Parun.Engine.Damage takes CR 120.3c's loyalty
  -- counters off with Map.insert and a saturating subtraction, so a planeswalker
  -- dealt lethal damage keeps a Loyalty entry at 0. An encoder that dropped a
  -- zero would lose it, which the field's own absent-means-zero convention
  -- (Parun.Types.Object) would make look harmless.
  Spec.it s "a permanent carrying every axis at once" $
    CommonSpec.assertCodec
      s
      Object.codec
      Object.MkObject
        { Object.owner = PlayerId.MkPlayerId 1,
          Object.identity = Just (CardIdentity.MkCardIdentity 9 (PlayerId.MkPlayerId 7)),
          Object.enteredUnder = Just (PlayerId.MkPlayerId 2),
          Object.source = Source.OfToken (PrintingId.MkPrintingId 3),
          Object.zone = Zone.Battlefield,
          Object.tapped = TapState.Tapped,
          Object.facing =
            Facing.FaceDown
              FaceDownState.MkFaceDownState
                { FaceDownState.reason = FaceDownReason.Morphed,
                  FaceDownState.listed = FaceDownCharacteristics.defaultValue,
                  FaceDownState.turnsUpBefore = Set.empty
                },
          Object.flipped = True,
          Object.exiledFaceDown = True,
          Object.damage = 4,
          Object.damageBySource = Map.singleton (ObjectId.MkObjectId 44) 3,
          Object.sickness = Sickness.Settled (PlayerId.MkPlayerId 5),
          Object.controlClock = Map.singleton (PlayerId.MkPlayerId 28) ControlClock.SinceLastUpkeep,
          Object.bindings =
            Map.singleton
              (SlotName.MkSlotName (Text.pack "target"))
              Binding.MkBinding
                { Binding.targets = Just (Set.singleton (Recipient.ToCreature (ObjectId.MkObjectId 6))),
                  Binding.amount = Nothing,
                  Binding.modes = Nothing,
                  Binding.copy = Nothing,
                  Binding.objects = Nothing,
                  Binding.sticker = Nothing,
                  Binding.votes = Nothing,
                  Binding.division = Nothing,
                  Binding.perMember = Nothing,
                  Binding.mana = Nothing,
                  Binding.kinds = Nothing
                },
          Object.counters =
            Map.fromList
              [ (CounterKind.PlusOnePlusOne, 3),
                (CounterKind.Loyalty, 0)
              ],
          Object.counterTimestamps = Map.singleton CounterKind.PlusOnePlusOne (Timestamp.MkTimestamp 7),
          Object.attachedTo = Just (Recipient.ToCreature (ObjectId.MkObjectId 8)),
          Object.chosen =
            ObjectChoices.MkObjectChoices
              { ObjectChoices.colors = Map.singleton Acquisition.Own (Set.singleton Color.Red),
                ObjectChoices.colorless = Map.empty,
                ObjectChoices.subtype = Map.singleton (Acquisition.Copied (Timestamp.MkTimestamp 43)) (ChosenSubtype.MkChosenSubtype (PlayerId.MkPlayerId 3) Subtype.Goblin :| [ChosenSubtype.MkChosenSubtype (PlayerId.MkPlayerId 4) Subtype.Elf]),
                ObjectChoices.cardType = Map.singleton Acquisition.Own (CardType.Creature :| [CardType.Land]),
                ObjectChoices.number = Map.singleton Acquisition.Own (5 :| [7]),
                ObjectChoices.numberBy = Map.singleton Acquisition.Own (Map.singleton (PlayerId.MkPlayerId 3) 2),
                ObjectChoices.objects = Map.singleton Acquisition.Own (Set.singleton (ObjectId.MkObjectId 11)),
                ObjectChoices.names = Map.singleton Acquisition.Own (Map.singleton (PlayerId.MkPlayerId 29) (Set.singleton (CardName.MkCardName (Text.pack "Mountain")))),
                ObjectChoices.players = Map.singleton Acquisition.Own (Map.fromList [(PlayerChoice.ChosenPlayer ChoiceOrdinal.First, PlayerId.MkPlayerId 9), (PlayerChoice.Promised Gift.Card (KeywordInstance.Granted (ObjectId.MkObjectId 4) (Timestamp.MkTimestamp 6) 2), PlayerId.MkPlayerId 10)])
              },
          Object.timestamp = Timestamp.MkTimestamp 10,
          Object.face = Just (CardName.MkCardName (Text.pack "Delver of Secrets")),
          Object.turnedOverAt = Just (Timestamp.MkTimestamp 11),
          Object.worldSince = Just (Timestamp.MkTimestamp 12),
          Object.playPermissions =
            [ ExilePlayPermission.MkExilePlayPermission
                { ExilePlayPermission.player = PlayerId.MkPlayerId 13,
                  ExilePlayPermission.source = ObjectId.MkObjectId 14,
                  ExilePlayPermission.expiry = Expiry.AtCleanup,
                  ExilePlayPermission.spending = ManaSpending.AnyType,
                  ExilePlayPermission.alternativeCost = Just (PermissionCost.InsteadOfManaCost (ManaCost.MkManaCost [])),
                  ExilePlayPermission.condition = Nothing,
                  ExilePlayPermission.origin = PlayPermissionOrigin.Granted,
                  ExilePlayPermission.verb = PermissionVerb.Cast,
                  ExilePlayPermission.increase = 1,
                  ExilePlayPermission.increaseUnless = Nothing,
                  ExilePlayPermission.landEnters = TapState.Tapped,
                  ExilePlayPermission.spellEnters = TapState.Tapped,
                  ExilePlayPermission.budget = Just (PlayBudget.MkPlayBudget (PlayAllowance.Plays 2) (Set.fromList [ObjectId.MkObjectId 30, ObjectId.MkObjectId 31]) (Timestamp.MkTimestamp 32)),
                  ExilePlayPermission.keywords = [Keyword.Undaunted],
                  ExilePlayPermission.resolution = Just (ObjectId.MkObjectId 33),
                  ExilePlayPermission.matching = Filter.And []
                }
            ],
          Object.plotted = Just 0,
          Object.foretold = Just 15,
          Object.foretellCostReduction = Just (ManaCost.MkManaCost [ManaSymbol.Generic 29]),
          Object.warped = Just 28,
          Object.preparedCopyOf = Just (ObjectId.MkObjectId 26),
          Object.creator = Just (ObjectId.MkObjectId 33),
          Object.ringBearerFor = Just (PlayerId.MkPlayerId 16),
          Object.planarMarker = Just 2,
          Object.duplicate = Just ProjectedCharacteristicsSpec.minimalCharacteristics,
          Object.stickers = Seq.singleton (StickerPlacement.MkStickerPlacement (StickerRef.MkStickerRef (PlayerId.MkPlayerId 1) 0 StickerKind.Art 2) (Timestamp.MkTimestamp 5) Nothing),
          Object.paired = Nothing,
          Object.protector = Just (PlayerId.MkPlayerId 17),
          Object.ventureRoom = Just (RoomIndex.MkRoomIndex 18),
          Object.classLevel = Just (ClassLevel.MkClassLevel 2),
          Object.unlockedHalves = Set.singleton RoomHalf.LeftHalf,
          Object.designations = Set.singleton Designation.Renowned,
          Object.designationValues = Map.singleton Designation.Monstrous 26,
          Object.storedResults = Map.singleton (Acquisition.Copied (Timestamp.MkTimestamp 41)) (Map.singleton StoredResult.MkStoredResult {StoredResult.sides = 6, StoredResult.value = 4} 2),
          Object.die = Just ShownDie.MkShownDie {ShownDie.sides = 6, ShownDie.result = 43},
          Object.acquisition = Acquisition.Copied (Timestamp.MkTimestamp 42),
          Object.paidCosts =
            Map.singleton
              (Keyword.Squad Cost.MkCost {Cost.mana = Just (ManaCost.MkManaCost [ManaSymbol.Generic 24]), Cost.components = []})
              (Map.fromList [(KeywordInstance.Own 1, 25), (KeywordInstance.Own 2, 0), (KeywordInstance.Granted (ObjectId.MkObjectId 4) (Timestamp.MkTimestamp 6) 1, 3)]),
          Object.tributePaid = True,
          Object.bestowed = True,
          Object.mutating = True,
          Object.prototyped = True,
          Object.castPrepared = True,
          Object.boughtBack = True,
          Object.unannounced = True,
          Object.spliced = Seq.fromList [PrintingId.MkPrintingId 31, PrintingId.MkPrintingId 30],
          Object.phyrexianLifePaid = 19,
          Object.manaSpent =
            Mana.MkMana
              [ ManaUnit.MkManaUnit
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
              ],
          Object.announcedX = Just 20,
          Object.manaSpentOnX = Nothing,
          Object.castFrom = Just (CastOrigin.FromZone Zone.Graveyard),
          Object.castFromPileOf = Just (PlayerId.MkPlayerId 1),
          Object.castBy = Just (PlayerId.MkPlayerId 2),
          Object.landPlayedBy = Just (PlayerId.MkPlayerId 3),
          Object.castUsing = Just Keyword.JumpStart,
          Object.castInstance = Just (KeywordInstance.Own 3),
          Object.enteredUsing = Just Keyword.Persist,
          Object.castGrants = [Keyword.Retrace, Keyword.Convoke],
          Object.castCostChanges = [CostReduction.MkCostReduction (ManaCost.MkManaCost [ManaSymbol.Generic 8]) [] (Quantity.Literal 1) Nothing Nothing True CostDirection.More],
          Object.exileLookers = Set.singleton (ExileLooker.ThePlayer (PlayerId.MkPlayerId 27)),
          Object.exiledBy = Just (PlayerId.MkPlayerId 30),
          Object.revealed = Set.fromList [RevealWindow.WhileOnStack (ObjectId.MkObjectId 32), RevealWindow.UntilFirstTurn],
          Object.exposed = True,
          Object.detainedUntil = Set.singleton (PlayerId.MkPlayerId 21),
          Object.goadedBy = Set.singleton (PlayerId.MkPlayerId 22),
          Object.doesNotUntapFor = 2,
          Object.exertedBy = Set.singleton (PlayerId.MkPlayerId 23),
          Object.returnsDuringUntap = Set.singleton (PlayerId.MkPlayerId 24),
          Object.activatedOnce = Map.singleton (Acquisition.Own, ActivatedAbilitySourceSpec.ability) 1,
          Object.chosenModes = Map.fromList [((Acquisition.Own, StackedAbility.Activated ActivatedAbilitySourceSpec.ability), Map.singleton (ModeIndex.MkModeIndex 0) 1), ((Acquisition.Copied (Timestamp.MkTimestamp 9), StackedAbility.Triggered TriggeredAbilitySourceSpec.ability), Map.singleton (ModeIndex.MkModeIndex 2) 3)]
        }
      ( " {\"owner\":1,\"identity\":{\"serial\":9,\"startingOwner\":7},\"enteredUnder\":2,\"source\":{\"type\":\"OfToken\",\"value\":3}"
          <> ",\"zone\":\"Battlefield\",\"tapped\":\"Tapped\""
          <> ",\"facing\":{\"type\":\"FaceDown\",\"value\":{\"reason\":\"Morphed\",\"listed\":{}}}"
          <> ",\"flipped\":true,\"exiledFaceDown\":true,\"damage\":4,\"damageBySource\":{\"44\":3}"
          <> ",\"sickness\":{\"type\":\"Settled\",\"value\":5}"
          <> ",\"controlClock\":[{\"player\":28,\"clock\":\"SinceLastUpkeep\"}]"
          <> ",\"bindings\":{\"target\":{\"targets\":[{\"type\":\"ToCreature\",\"value\":6}]}}"
          <> ",\"counters\":[{\"key\":{\"type\":\"PlusOnePlusOne\"},\"value\":3}"
          <> ",{\"key\":{\"type\":\"Loyalty\"},\"value\":0}]"
          <> ",\"counterTimestamps\":[{\"kind\":{\"type\":\"PlusOnePlusOne\"},\"timestamp\":7}]"
          <> ",\"attachedTo\":{\"type\":\"ToCreature\",\"value\":8}"
          <> ",\"chosenColors\":[{\"key\":{\"type\":\"Own\"},\"value\":[\"Red\"]}],\"chosenSubtype\":[{\"key\":{\"type\":\"Copied\",\"value\":43},\"value\":[{\"chooser\":3,\"subtype\":\"Goblin\"},{\"chooser\":4,\"subtype\":\"Elf\"}]}],\"chosenCardType\":[{\"key\":{\"type\":\"Own\"},\"value\":[\"Creature\",\"Land\"]}],\"chosenNumber\":[{\"key\":{\"type\":\"Own\"},\"value\":[5,7]}],\"chosenNumberBy\":[{\"key\":{\"type\":\"Own\"},\"value\":{\"3\":2}}],\"chosenObjects\":[{\"key\":{\"type\":\"Own\"},\"value\":[11]}]"
          <> ",\"chosenNames\":[{\"key\":{\"type\":\"Own\"},\"value\":{\"29\":[\"Mountain\"]}}],\"chosenPlayers\":[{\"key\":{\"type\":\"Own\"},\"value\":[{\"key\":{\"type\":\"ChosenPlayer\"},\"value\":9},{\"key\":{\"type\":\"Promised\",\"value\":[{\"type\":\"Card\"},{\"type\":\"Granted\",\"value\":[[4,6],2]}]},\"value\":10}]}]"
          <> ",\"timestamp\":10,\"face\":\"Delver of Secrets\",\"turnedOverAt\":11"
          <> ",\"worldSince\":12"
          <> ",\"playPermissions\":[{\"player\":13,\"source\":14,\"expiry\":{\"type\":\"AtCleanup\"}"
          <> ",\"spending\":\"AnyType\",\"alternativeCost\":{\"type\":\"InsteadOfManaCost\",\"value\":[]},\"condition\":null,\"origin\":\"Granted\",\"verb\":\"Cast\",\"increase\":1,\"increaseUnless\":null,\"landEnters\":\"Tapped\",\"spellEnters\":\"Tapped\",\"budget\":{\"remaining\":{\"type\":\"Plays\",\"value\":2},\"covers\":[30,31],\"granted\":32},\"keywords\":[{\"type\":\"Undaunted\"}],\"resolution\":33,\"matching\":{\"type\":\"And\",\"value\":[]}}]"
          <> ",\"plotted\":0,\"foretold\":15"
          <> ",\"foretellCostReduction\":[{\"type\":\"Generic\",\"value\":29}]"
          <> ",\"warped\":28,\"preparedCopyOf\":26,\"creator\":33"
          <> ",\"ringBearerFor\":16,\"planarMarker\":2"
          <> ",\"duplicate\":{\"names\":[\"Mountain\"],\"cardTypes\":[\"Land\"]}"
          <> ",\"stickers\":[{\"sticker\":{\"owner\":1,\"sheet\":0,\"kind\":\"Art\",\"index\":2},\"timestamp\":5}]"
          <> ",\"protector\":17"
          <> ",\"ventureRoom\":18,\"classLevel\":2,\"unlockedHalves\":[\"LeftHalf\"]"
          <> ",\"designations\":[\"Renowned\"]"
          <> ",\"designationValues\":[{\"designation\":\"Monstrous\",\"value\":26}]"
          <> ",\"storedResults\":[{\"key\":{\"type\":\"Copied\",\"value\":41},\"value\":[{\"key\":{\"sides\":6,\"value\":4},\"value\":2}]}]"
          <> ",\"die\":{\"sides\":6,\"result\":43}"
          <> ",\"acquisition\":{\"type\":\"Copied\",\"value\":42}"
          <> ",\"paidCosts\":[{\"key\":{\"type\":\"Squad\",\"value\":{\"mana\":[{\"type\":\"Generic\",\"value\":24}]}},\"value\":[{\"key\":{\"type\":\"Own\",\"value\":1},\"value\":25},{\"key\":{\"type\":\"Own\",\"value\":2},\"value\":0},{\"key\":{\"type\":\"Granted\",\"value\":[[4,6],1]},\"value\":3}]}]"
          <> ",\"tributePaid\":true"
          <> ",\"bestowed\":true"
          <> ",\"mutating\":true"
          <> ",\"prototyped\":true"
          <> ",\"castPrepared\":true"
          <> ",\"boughtBack\":true"
          <> ",\"unannounced\":true"
          <> ",\"spliced\":[31,30]"
          <> ",\"phyrexianLifePaid\":19"
          <> ",\"manaSpent\":[{\"manaType\":{\"type\":\"Colored\",\"value\":\"Green\"}"
          <> ",\"tags\":[],\"retention\":\"Ordinary\",\"restriction\":null,\"rider\":null,\"sourceChoices\":null}]"
          <> ",\"announcedX\":20,\"castFrom\":{\"type\":\"FromZone\",\"value\":\"Graveyard\"}"
          <> ",\"castFromPileOf\":1,\"castBy\":2,\"landPlayedBy\":3"
          <> ",\"castUsing\":{\"type\":\"JumpStart\"}"
          <> ",\"castInstance\":{\"type\":\"Own\",\"value\":3}"
          <> ",\"enteredUsing\":{\"type\":\"Persist\"}"
          <> ",\"castGrants\":[{\"type\":\"Retrace\"},{\"type\":\"Convoke\"}]"
          <> ",\"castCostChanges\":[{\"amount\":[{\"type\":\"Generic\",\"value\":8}],\"perEach\":{\"type\":\"Literal\",\"value\":1},\"noneTargeted\":true,\"direction\":\"More\"}]"
          <> ",\"exileLookers\":[{\"type\":\"ThePlayer\",\"value\":27}],\"exiledBy\":30"
          <> ",\"revealed\":[{\"type\":\"WhileOnStack\",\"value\":32},{\"type\":\"UntilFirstTurn\"}]"
          <> ",\"exposed\":true"
          <> ",\"detainedUntil\":[21],\"goadedBy\":[22]"
          <> ",\"doesNotUntapFor\":2,\"exertedBy\":[23],\"returnsDuringUntap\":[24]"
          <> ",\"activatedOnce\":[[{\"type\":\"Own\"},{\"cost\":{\"mana\":[{\"type\":\"Generic\",\"value\":1}]}"
          <> ",\"modal\":{\"modes\":[{}]}}]]"
          <> ",\"chosenModes\":[{\"key\":[{\"type\":\"Own\"},{\"type\":\"Activated\",\"value\":{\"cost\":{\"mana\":[{\"type\":\"Generic\",\"value\":1}]},\"modal\":{\"modes\":[{}]}}}],\"value\":{\"0\":1}}"
          <> ",{\"key\":[{\"type\":\"Copied\",\"value\":9},{\"type\":\"Triggered\",\"value\":{\"condition\":{\"type\":\"Enters\",\"value\":{}},\"modal\":{\"modes\":[{}]}}}],\"value\":{\"2\":3}}]} "
      )
  Spec.it s "has a schema" $
    CommonSpec.assertHasSchema s Object.codec
