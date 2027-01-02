{-# LANGUAGE Safe #-}

module Parun.Codec.SpellWasCastSpec where

import qualified Data.Map.Strict as Map
import qualified Data.Set as Set
import qualified GHC.Stack as Stack
import qualified Parun.Codec.ProjectedCharacteristicsSpec as ProjectedCharacteristicsSpec
import qualified Parun.Codec.SpellWasCast as SpellWasCast
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.Acquisition as Acquisition
import qualified Parun.Types.Color as Color
import qualified Parun.Types.Compares as Compares
import qualified Parun.Types.Comparison as Comparison
import qualified Parun.Types.Condition as Condition
import qualified Parun.Types.Cost as Cost
import qualified Parun.Types.ExileLink as ExileLink
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.KeywordInstance as KeywordInstance
import qualified Parun.Types.Mana as Mana
import qualified Parun.Types.ManaCost as ManaCost
import qualified Parun.Types.ManaRetention as ManaRetention
import qualified Parun.Types.ManaSymbol as ManaSymbol
import qualified Parun.Types.ManaType as ManaType
import qualified Parun.Types.ManaUnit as ManaUnit
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.ObjectSnapshot as ObjectSnapshot
import qualified Parun.Types.PaidCopies as PaidCopies
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.SpellWasCast as SpellWasCast
import qualified Parun.Types.Zone as Zone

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
      ManaUnit.sourceWatermarks = Set.empty,
      ManaUnit.producer = Nothing,
      ManaUnit.undecided = False
    }

-- | `greenUnit`'s encoding.
greenUnitJson :: String
greenUnitJson = "{\"manaType\":{\"type\":\"Colored\",\"value\":\"Green\"},\"tags\":[],\"retention\":\"Ordinary\",\"restriction\":null,\"rider\":null,\"sourceChoices\":null}"

spec :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.SpellWasCast" $ do
  -- CR 601.2i, with the stack object's characteristics as of the cast.
  Spec.it s "MkSpellWasCast, every key" $
    CommonSpec.assertCodec
      s
      SpellWasCast.codec
      ( SpellWasCast.MkSpellWasCast
          { SpellWasCast.player = PlayerId.MkPlayerId 0,
            SpellWasCast.spell = ObjectId.MkObjectId 7,
            SpellWasCast.characteristics = ProjectedCharacteristicsSpec.testCharacteristics,
            SpellWasCast.announcedColors = Set.fromList [Color.Red, Color.Green],
            SpellWasCast.zone = Just Zone.Hand,
            SpellWasCast.pileOf = Just (PlayerId.MkPlayerId 1),
            SpellWasCast.castUsing = Just Keyword.JumpStart,
            SpellWasCast.paidCosts = Map.singleton (Keyword.Offspring (PaidCopies.MkPaidCopies (Cost.MkCost (Just (ManaCost.MkManaCost [ManaSymbol.Generic 2])) []) False)) (Map.singleton (KeywordInstance.Own 1) 1),
            SpellWasCast.lapsedGrants = Set.singleton (Condition.Compares (Compares.MkCompares (Quantity.Literal 3) Comparison.AtLeast (Quantity.Literal 5))),
            SpellWasCast.exiledWith = Just ExileLink.MkExileLink {ExileLink.source = ObjectId.MkObjectId 3, ExileLink.ability = Nothing, ExileLink.acquisition = Acquisition.Own, ExileLink.chosen = False, ExileLink.controller = Nothing, ExileLink.tokens = Set.empty, ExileLink.copies = Set.empty},
            SpellWasCast.targets =
              [ ObjectSnapshot.MkObjectSnapshot
                  { ObjectSnapshot.object = ObjectId.MkObjectId 4,
                    ObjectSnapshot.characteristics = ProjectedCharacteristicsSpec.testCharacteristics,
                    ObjectSnapshot.controller = Just (PlayerId.MkPlayerId 1),
                    ObjectSnapshot.owner = PlayerId.MkPlayerId 1,
                    ObjectSnapshot.zone = Zone.Battlefield,
                    ObjectSnapshot.home = Zone.Battlefield,
                    ObjectSnapshot.lapsedGrants = Set.empty
                  }
              ],
            SpellWasCast.permission = Just (ObjectId.MkObjectId 5),
            SpellWasCast.manaSpent = Mana.MkMana [greenUnit],
            SpellWasCast.faceDown = True,
            SpellWasCast.sacrificed = Set.fromList [ObjectId.MkObjectId 6, ObjectId.MkObjectId 8],
            SpellWasCast.additionalCost = True
          }
      )
      ( "{\"player\":0,\"spell\":7,\"characteristics\":"
          <> ProjectedCharacteristicsSpec.testCharacteristicsJson
          <> ",\"announcedColors\":[\"Red\",\"Green\"],\"zone\":\"Hand\",\"pileOf\":1,\"castUsing\":{\"type\":\"JumpStart\"},\"paidCosts\":[{\"key\":{\"type\":\"Offspring\",\"value\":{\"cost\":{\"mana\":[{\"type\":\"Generic\",\"value\":2}]}}},\"value\":[{\"key\":{\"type\":\"Own\",\"value\":1},\"value\":1}]}],\"lapsedGrants\":[{\"type\":\"Compares\",\"value\":{\"measured\":{\"type\":\"Literal\",\"value\":3},\"comparison\":\"AtLeast\",\"threshold\":{\"type\":\"Literal\",\"value\":5}}}],\"exiledWith\":{\"source\":3},\"targets\":[{\"object\":4,\"characteristics\":"
          <> ProjectedCharacteristicsSpec.testCharacteristicsJson
          <> ",\"controller\":1,\"owner\":1,\"zone\":\"Battlefield\"}],\"permission\":5,\"manaSpent\":["
          <> greenUnitJson
          <> "],\"faceDown\":true,\"sacrificed\":[6,8],\"additionalCost\":true}"
      )
