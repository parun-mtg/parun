{-# LANGUAGE Safe #-}

module Parun.Codec.ManaUnitSpec where

import qualified Data.List.NonEmpty as NonEmpty
import qualified Data.Map.Strict as Map
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.FaceSpec as FaceSpec
import qualified Parun.Codec.ManaUnit as ManaUnit
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.Acquisition as Acquisition
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.ChosenSubtype as ChosenSubtype
import qualified Parun.Types.Color as Color
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.ListedSubtype as ListedSubtype
import qualified Parun.Types.ListedSupertype as ListedSupertype
import qualified Parun.Types.ManaRestriction as ManaRestriction
import qualified Parun.Types.ManaRetention as ManaRetention
import qualified Parun.Types.ManaSymbolKind as ManaSymbolKind
import qualified Parun.Types.ManaType as ManaType
import qualified Parun.Types.ManaUnit as ManaUnit
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.ProductionTag as ProductionTag
import qualified Parun.Types.SourceChoices as SourceChoices
import qualified Parun.Types.SpendTrigger as SpendTrigger
import qualified Parun.Types.Subtype as Subtype
import qualified Parun.Types.Supertype as Supertype

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.ManaUnit" $ do
  -- The mana almost every source makes: no tag, CR 500.5's ordinary retention,
  -- and CR 106.6's restriction absent.
  Spec.it s "plain mana" $
    CommonSpec.assertCodec
      s
      ManaUnit.codec
      ManaUnit.MkManaUnit
        { ManaUnit.manaType = ManaType.Colorless,
          ManaUnit.tags = Set.empty,
          ManaUnit.retention = ManaRetention.Ordinary,
          ManaUnit.restrictions = Set.empty,
          ManaUnit.rider = Nothing,
          ManaUnit.spendTrigger = Nothing,
          ManaUnit.sourceChoices = Nothing,
          ManaUnit.sourceLastExiled = Nothing,
          ManaUnit.sourceWatermarks = Set.empty,
          ManaUnit.producer = Nothing,
          ManaUnit.undecided = False
        }
      " {\"manaType\":{\"type\":\"Colorless\"},\"tags\":[],\"retention\":\"Ordinary\",\"restriction\":null,\"rider\":null,\"sourceChoices\":null} "
  -- Every axis but the rider at once, each away from its default: CR 107.4h's
  -- snow tag, CR 514.2's retention, Geosurge's "spend this mana only to cast"
  -- restriction, CR 607.2d's subtype baked off the source (Pillar of Origins)
  -- and CR 607.2a's last exiled card (Ice Cauldron).
  Spec.it s "snow mana kept until end of turn, spendable only on creature spells" $
    CommonSpec.assertCodec
      s
      ManaUnit.codec
      ManaUnit.MkManaUnit
        { ManaUnit.manaType = ManaType.Colored Color.Red,
          ManaUnit.tags = Set.singleton (ProductionTag.Supertype (Supertype.Listed ListedSupertype.Snow)),
          ManaUnit.retention = ManaRetention.UntilEndOfTurn,
          ManaUnit.restrictions = Set.singleton (ManaRestriction.onlyCasts (Filter.HasCardType CardType.Creature)),
          ManaUnit.rider = Nothing,
          ManaUnit.spendTrigger = Nothing,
          ManaUnit.sourceChoices = Just SourceChoices.MkSourceChoices {SourceChoices.names = Map.empty, SourceChoices.colors = Set.singleton Color.Red, SourceChoices.subtype = Just (NonEmpty.singleton (ChosenSubtype.MkChosenSubtype (PlayerId.MkPlayerId 3) (Subtype.Listed ListedSubtype.Goblin))), SourceChoices.cardType = Nothing, SourceChoices.number = Nothing, SourceChoices.watermark = Nothing, SourceChoices.acquisition = Acquisition.Own, SourceChoices.resolution = Nothing},
          ManaUnit.sourceLastExiled = Just (ObjectId.MkObjectId 7),
          ManaUnit.sourceWatermarks = Set.singleton (Text.pack "boros"),
          ManaUnit.producer = Nothing,
          ManaUnit.undecided = False
        }
      " {\"manaType\":{\"type\":\"Colored\",\"value\":\"Red\"},\"tags\":[{\"Supertype\":\"Snow\"}],\"retention\":\"UntilEndOfTurn\",\"restriction\":{\"casts\":{\"type\":\"HasCardType\",\"value\":\"Creature\"}},\"rider\":null,\"sourceChoices\":{\"colors\":[\"Red\"],\"subtype\":[{\"chooser\":3,\"subtype\":\"Goblin\"}]},\"sourceLastExiled\":7,\"sourceWatermarks\":[\"boros\"]} "
  -- Cultivator Drone's {C} tapped under Piracy: the grant's restriction beside
  -- the producer's, the second written only when set.
  Spec.it s "mana taken under a grant carrying its restriction" $
    CommonSpec.assertCodec
      s
      ManaUnit.codec
      ManaUnit.MkManaUnit
        { ManaUnit.manaType = ManaType.Colorless,
          ManaUnit.tags = Set.empty,
          ManaUnit.retention = ManaRetention.Ordinary,
          ManaUnit.restrictions = Set.fromList [ManaRestriction.none {ManaRestriction.paysCostsContaining = Set.singleton (ManaSymbolKind.PlainSymbol ManaType.Colorless)}, ManaRestriction.onlyCasts (Filter.And [])],
          ManaUnit.rider = Nothing,
          ManaUnit.spendTrigger = Nothing,
          ManaUnit.sourceChoices = Nothing,
          ManaUnit.sourceLastExiled = Nothing,
          ManaUnit.sourceWatermarks = Set.empty,
          ManaUnit.producer = Nothing,
          ManaUnit.undecided = False
        }
      " {\"manaType\":{\"type\":\"Colorless\"},\"tags\":[],\"retention\":\"Ordinary\",\"restriction\":{\"paysCostsContaining\":[{\"type\":\"PlainSymbol\",\"value\":{\"type\":\"Colorless\"}}]},\"moreRestrictions\":[{\"casts\":{\"type\":\"And\",\"value\":[]}}],\"rider\":null,\"sourceChoices\":null} "
  -- Pyromancer's Goggles' red: CR 106.6's third shape, written only when set.
  Spec.it s "mana carrying a spend trigger" $
    CommonSpec.assertCodec
      s
      ManaUnit.codec
      ManaUnit.MkManaUnit
        { ManaUnit.manaType = ManaType.Colored Color.Red,
          ManaUnit.tags = Set.empty,
          ManaUnit.retention = ManaRetention.Ordinary,
          ManaUnit.restrictions = Set.empty,
          ManaUnit.rider = Nothing,
          ManaUnit.spendTrigger =
            Just
              SpendTrigger.MkSpendTrigger
                { SpendTrigger.casts = Filter.HasCardType CardType.Instant,
                  SpendTrigger.activations = False,
                  SpendTrigger.spender = PlayerRelation.AnyPlayer,
                  SpendTrigger.ability = FaceSpec.minimalTriggeredAbility,
                  SpendTrigger.source = ObjectId.MkObjectId 4,
                  SpendTrigger.controller = PlayerId.MkPlayerId 0,
                  SpendTrigger.expiry = Nothing
                },
          ManaUnit.sourceChoices = Nothing,
          ManaUnit.sourceLastExiled = Nothing,
          ManaUnit.sourceWatermarks = Set.empty,
          ManaUnit.producer = Nothing,
          ManaUnit.undecided = False
        }
      ( " {\"manaType\":{\"type\":\"Colored\",\"value\":\"Red\"},\"tags\":[],\"retention\":\"Ordinary\",\"restriction\":null,\"rider\":null,"
          <> "\"spendTrigger\":{\"casts\":{\"type\":\"HasCardType\",\"value\":\"Instant\"},\"ability\":{\"condition\":{\"type\":\"Enters\",\"value\":{}},\"modal\":{\"modes\":[{}]}},\"source\":4,\"controller\":0},"
          <> "\"sourceChoices\":null} "
      )
  -- Tecutlan, the Searing Rift's red: CR 106.3's producer, written only when set.
  Spec.it s "mana naming its producer" $
    CommonSpec.assertCodec
      s
      ManaUnit.codec
      ManaUnit.MkManaUnit
        { ManaUnit.manaType = ManaType.Colored Color.Red,
          ManaUnit.tags = Set.empty,
          ManaUnit.retention = ManaRetention.Ordinary,
          ManaUnit.restrictions = Set.empty,
          ManaUnit.rider = Nothing,
          ManaUnit.spendTrigger = Nothing,
          ManaUnit.sourceChoices = Nothing,
          ManaUnit.sourceLastExiled = Nothing,
          ManaUnit.sourceWatermarks = Set.empty,
          ManaUnit.producer = Just (ObjectId.MkObjectId 3),
          ManaUnit.undecided = False
        }
      " {\"manaType\":{\"type\":\"Colored\",\"value\":\"Red\"},\"tags\":[],\"retention\":\"Ordinary\",\"restriction\":null,\"rider\":null,\"sourceChoices\":null,\"producer\":3} "
  -- An offered unit whose color another player is still to choose (CR 105.4).
  Spec.it s "mana of a color somebody else is to choose" $
    CommonSpec.assertCodec
      s
      ManaUnit.codec
      (ManaUnit.plain ManaType.Colorless) {ManaUnit.undecided = True}
      " {\"manaType\":{\"type\":\"Colorless\"},\"tags\":[],\"retention\":\"Ordinary\",\"restriction\":null,\"rider\":null,\"sourceChoices\":null,\"undecided\":true} "
