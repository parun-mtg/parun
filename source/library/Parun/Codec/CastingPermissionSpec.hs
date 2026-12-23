{-# LANGUAGE Safe #-}

module Parun.Codec.CastingPermissionSpec where

import qualified Data.Either as Either
import qualified Data.Map.Strict as Map
import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.CastingPermission as CastingPermission
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.AbilityName as AbilityName
import qualified Parun.Types.CastingPermission as CastingPermission
import qualified Parun.Types.Condition as Condition
import qualified Parun.Types.CostAmount as CostAmount
import qualified Parun.Types.CostComponent as CostComponent
import qualified Parun.Types.CounterKind as CounterKind
import qualified Parun.Types.FlashPermission as FlashPermission
import qualified Parun.Types.KeywordFamily as KeywordFamily
import qualified Parun.Types.ManaCost as ManaCost
import qualified Parun.Types.ManaSymbol as ManaSymbol
import qualified Parun.Types.PermissionCost as PermissionCost
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.WithCounters as WithCounters
import qualified Parun.Types.Zone as Zone
import qualified Parun.Types.ZonePermission as ZonePermission

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.CastingPermission" $ do
  Spec.it s "CastFromLibraryWhileSearching" $
    CommonSpec.assertCodec
      s
      CastingPermission.codec
      CastingPermission.CastFromLibraryWhileSearching
      " {\"type\":\"CastFromLibraryWhileSearching\"} "
  Spec.it s "CastFrom a graveyard" $
    CommonSpec.assertCodec
      s
      CastingPermission.codec
      (CastingPermission.CastFrom (ZonePermission.plain Zone.Graveyard))
      " {\"type\":\"CastFrom\",\"value\":{\"from\":\"Graveyard\"}} "
  Spec.it s "CastFrom a graveyard using a keyword" $
    CommonSpec.assertCodec
      s
      CastingPermission.codec
      (CastingPermission.CastFrom (ZonePermission.plain Zone.Graveyard) {ZonePermission.using = Just KeywordFamily.Blitz})
      " {\"type\":\"CastFrom\",\"value\":{\"from\":\"Graveyard\",\"using\":\"Blitz\"}} "
  Spec.it s "CastFrom a graveyard paying an additional cost" $
    CommonSpec.assertCodec
      s
      CastingPermission.codec
      (CastingPermission.CastFrom (ZonePermission.plain Zone.Graveyard) {ZonePermission.additionalCosts = [CostComponent.PayLife (CostAmount.Fixed 2)]})
      " {\"type\":\"CastFrom\",\"value\":{\"from\":\"Graveyard\",\"additionalCosts\":[{\"type\":\"PayLife\",\"value\":{\"type\":\"Fixed\",\"value\":2}}]}} "
  Spec.it s "CastFrom a graveyard paying an alternative cost" $
    CommonSpec.assertCodec
      s
      CastingPermission.codec
      (CastingPermission.CastFrom (ZonePermission.plain Zone.Graveyard) {ZonePermission.additionalCosts = [CostComponent.PayLife (CostAmount.Fixed 2)], ZonePermission.alternativeCost = Just (PermissionCost.InsteadOfManaCost (ManaCost.MkManaCost [ManaSymbol.Generic 3]))})
      " {\"type\":\"CastFrom\",\"value\":{\"from\":\"Graveyard\",\"additionalCosts\":[{\"type\":\"PayLife\",\"value\":{\"type\":\"Fixed\",\"value\":2}}],\"alternativeCost\":{\"type\":\"InsteadOfManaCost\",\"value\":[{\"type\":\"Generic\",\"value\":3}]}}} "
  Spec.it s "rejects CastFrom exile paying an alternative cost" $
    Spec.assertBool
      s
      (Either.isLeft (Codec.decode CastingPermission.codec =<< Common.parse (Text.pack "{\"type\":\"CastFrom\",\"value\":{\"from\":\"Exile\",\"alternativeCost\":{\"type\":\"InsteadOfManaCost\",\"value\":[]}}}")))
      "expected a decode failure"
  Spec.it s "CastFrom a graveyard entering with counters" $
    CommonSpec.assertCodec
      s
      CastingPermission.codec
      (CastingPermission.CastFrom (ZonePermission.plain Zone.Graveyard) {ZonePermission.entersWith = Just (WithCounters.MkWithCounters (Map.singleton CounterKind.Finality (Quantity.Literal 1)))})
      " {\"type\":\"CastFrom\",\"value\":{\"from\":\"Graveyard\",\"entersWith\":[{\"count\":{\"type\":\"Literal\",\"value\":1},\"kind\":{\"type\":\"Finality\"}}]}} "
  Spec.it s "CastFrom a graveyard, exiled instead" $
    CommonSpec.assertCodec
      s
      CastingPermission.codec
      (CastingPermission.CastFrom (ZonePermission.plain Zone.Graveyard) {ZonePermission.exiledInstead = Just PlayerRelation.You})
      " {\"type\":\"CastFrom\",\"value\":{\"from\":\"Graveyard\",\"exiledInstead\":\"You\"}} "
  Spec.it s "rejects CastFrom a graveyard, exiled instead from an opponent's graveyard" $
    Spec.assertBool
      s
      (Either.isLeft (Codec.decode CastingPermission.codec =<< Common.parse (Text.pack "{\"type\":\"CastFrom\",\"value\":{\"from\":\"Graveyard\",\"exiledInstead\":\"Opponent\"}}")))
      "expected a decode failure"
  Spec.it s "rejects CastFrom exile, exiled instead" $
    Spec.assertBool
      s
      (Either.isLeft (Codec.decode CastingPermission.codec =<< Common.parse (Text.pack "{\"type\":\"CastFrom\",\"value\":{\"from\":\"Exile\",\"exiledInstead\":\"You\"}}")))
      "expected a decode failure"
  Spec.it s "CastFrom a graveyard under a condition" $
    CommonSpec.assertCodec
      s
      CastingPermission.codec
      (CastingPermission.CastFrom (ZonePermission.plain Zone.Graveyard) {ZonePermission.condition = Just (Condition.Any [])})
      " {\"type\":\"CastFrom\",\"value\":{\"from\":\"Graveyard\",\"condition\":{\"type\":\"Any\",\"value\":[]}}} "
  Spec.it s "CastFrom exile" $
    CommonSpec.assertCodec
      s
      CastingPermission.codec
      (CastingPermission.CastFrom (ZonePermission.plain Zone.Exile))
      " {\"type\":\"CastFrom\",\"value\":{\"from\":\"Exile\"}} "
  Spec.it s "rejects CastFrom a hand" $
    Spec.assertBool
      s
      (Either.isLeft (Codec.decode CastingPermission.codec =<< Common.parse (Text.pack "{\"type\":\"CastFrom\",\"value\":{\"from\":\"Hand\"}}")))
      "expected a decode failure"
  Spec.it s "rejects CastFrom exile using a keyword" $
    Spec.assertBool
      s
      (Either.isLeft (Codec.decode CastingPermission.codec =<< Common.parse (Text.pack "{\"type\":\"CastFrom\",\"value\":{\"from\":\"Exile\",\"using\":\"Blitz\"}}")))
      "expected a decode failure"
  Spec.it s "PlayFromGraveyard" $
    CommonSpec.assertCodec
      s
      CastingPermission.codec
      CastingPermission.PlayFromGraveyard
      " {\"type\":\"PlayFromGraveyard\"} "
  Spec.it s "CastAsThoughItHadFlash unconditioned and free" $
    CommonSpec.assertCodec
      s
      CastingPermission.codec
      (CastingPermission.CastAsThoughItHadFlash FlashPermission.plain)
      " {\"type\":\"CastAsThoughItHadFlash\",\"value\":{}} "
  Spec.it s "CastAsThoughItHadFlash under a condition for an additional cost" $
    CommonSpec.assertCodec
      s
      CastingPermission.codec
      (CastingPermission.CastAsThoughItHadFlash FlashPermission.plain {FlashPermission.condition = Just (Condition.Any []), FlashPermission.additionalMana = Just (ManaCost.MkManaCost [ManaSymbol.Generic 2])})
      " {\"type\":\"CastAsThoughItHadFlash\",\"value\":{\"condition\":{\"type\":\"Any\",\"value\":[]},\"additionalMana\":[{\"type\":\"Generic\",\"value\":2}]}} "
  Spec.it s "CastAsThoughItHadFlash creating a delayed ability outside sorcery timing" $
    CommonSpec.assertCodec
      s
      CastingPermission.codec
      (CastingPermission.CastAsThoughItHadFlash FlashPermission.plain {FlashPermission.outsideSorceryTiming = Just (AbilityName.MkAbilityName (Text.pack "sacrifice it"))})
      " {\"type\":\"CastAsThoughItHadFlash\",\"value\":{\"outsideSorceryTiming\":\"sacrifice it\"}} "
  Spec.it s "CastAsThoughItHadFlash for a non-mana additional cost" $
    CommonSpec.assertCodec
      s
      CastingPermission.codec
      (CastingPermission.CastAsThoughItHadFlash FlashPermission.plain {FlashPermission.additionalCosts = [CostComponent.PayLife (CostAmount.Fixed 2)]})
      " {\"type\":\"CastAsThoughItHadFlash\",\"value\":{\"additionalCosts\":[{\"type\":\"PayLife\",\"value\":{\"type\":\"Fixed\",\"value\":2}}]}} "
  Spec.it s "CastAsThoughItHadFlash without paying its mana cost" $
    CommonSpec.assertCodec
      s
      CastingPermission.codec
      (CastingPermission.CastAsThoughItHadFlash FlashPermission.plain {FlashPermission.alternativeCost = Just (PermissionCost.InsteadOfManaCost (ManaCost.MkManaCost []))})
      " {\"type\":\"CastAsThoughItHadFlash\",\"value\":{\"alternativeCost\":{\"type\":\"InsteadOfManaCost\",\"value\":[]}}} "
  Spec.it s "has a schema" $
    CommonSpec.assertHasSchema s CastingPermission.codec
