{-# LANGUAGE Safe #-}

module Parun.Codec.CopyException where

import qualified Data.Typeable as Typeable
import qualified Parun.Codec.CardName as CardName
import qualified Parun.Codec.CardType as CardType
import qualified Parun.Codec.ChangeMode as ChangeMode
import qualified Parun.Codec.Color as Color
import qualified Parun.Codec.CopyPowerToughness as CopyPowerToughness
import qualified Parun.Codec.CostKeyword as CostKeyword
import qualified Parun.Codec.Keyword as Keyword
import qualified Parun.Codec.Loyalty as Loyalty
import qualified Parun.Codec.RetainedCharacteristic as RetainedCharacteristic
import qualified Parun.Codec.Subtype as Subtype
import qualified Parun.Codec.Supertype as Supertype
import qualified Parun.JsonCodec.Arm as Arm
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.CopyException as CopyException

-- | The number's codec is Parun.Codec.CopyPowerToughness's parameter. The
-- ability codec is a PARAMETER rather than an import, for the reason
-- Parun.Types.CopyException is parametric: the ability codec reaches this one.
codec :: (Typeable.Typeable count, Typeable.Typeable ability, Eq count, Eq ability) => Codec.Codec count -> Codec.Codec ability -> Codec.Codec (CopyException.CopyException count ability)
codec countCodec abilityCodec =
  let cardTypes =
        Fields.object $
          (,)
            <$> Fields.required "mode" ChangeMode.codec fst
            <*> Fields.required "cardTypes" (Common.set CardType.codec) snd
      colors =
        Fields.object $
          (,)
            <$> Fields.required "mode" ChangeMode.codec fst
            <*> Fields.required "colors" (Common.set Color.codec) snd
   in Arm.tagged
        tagOf
        [ Arm.payload "SetPowerToughness" (CopyPowerToughness.codec countCodec) CopyException.SetPowerToughness $ \x -> case x of
            CopyException.SetPowerToughness y -> Just y
            _ -> Nothing,
          Arm.payload "GainKeywords" (Common.set Keyword.codec) CopyException.GainKeywords $ \x -> case x of
            CopyException.GainKeywords y -> Just y
            _ -> Nothing,
          Arm.payload "LoseKeywords" (Common.set Keyword.codec) CopyException.LoseKeywords $ \x -> case x of
            CopyException.LoseKeywords y -> Just y
            _ -> Nothing,
          Arm.payload "GainKeywordAtManaCost" CostKeyword.codec CopyException.GainKeywordAtManaCost $ \x -> case x of
            CopyException.GainKeywordAtManaCost y -> Just y
            _ -> Nothing,
          Arm.nullary "GainThisAbility" CopyException.GainThisAbility,
          Arm.nullary "LoseThisAbility" CopyException.LoseThisAbility,
          Arm.payload "CardTypes" cardTypes (uncurry CopyException.CardTypes) $ \x -> case x of
            CopyException.CardTypes mode y -> Just (mode, y)
            _ -> Nothing,
          Arm.payload "AddSubtypes" (Common.set Subtype.codec) CopyException.AddSubtypes $ \x -> case x of
            CopyException.AddSubtypes y -> Just y
            _ -> Nothing,
          Arm.payload "AddSupertypes" (Common.set Supertype.codec) CopyException.AddSupertypes $ \x -> case x of
            CopyException.AddSupertypes y -> Just y
            _ -> Nothing,
          Arm.payload "SetSubtypes" (Common.set Subtype.codec) CopyException.SetSubtypes $ \x -> case x of
            CopyException.SetSubtypes y -> Just y
            _ -> Nothing,
          Arm.payload "RemoveSupertypes" (Common.set Supertype.codec) CopyException.RemoveSupertypes $ \x -> case x of
            CopyException.RemoveSupertypes y -> Just y
            _ -> Nothing,
          Arm.payload "SetName" CardName.codec CopyException.SetName $ \x -> case x of
            CopyException.SetName y -> Just y
            _ -> Nothing,
          Arm.payload "SetInitial" Common.text CopyException.SetInitial $ \x -> case x of
            CopyException.SetInitial y -> Just y
            _ -> Nothing,
          Arm.payload "SetLoyalty" Loyalty.codec CopyException.SetLoyalty $ \x -> case x of
            CopyException.SetLoyalty y -> Just y
            _ -> Nothing,
          Arm.payload "SetColors" colors (uncurry CopyException.SetColors) $ \x -> case x of
            CopyException.SetColors mode y -> Just (mode, y)
            _ -> Nothing,
          Arm.payload "ChooseColors" ChangeMode.codec CopyException.ChooseColors $ \x -> case x of
            CopyException.ChooseColors y -> Just y
            _ -> Nothing,
          Arm.nullary "NoManaCost" CopyException.NoManaCost,
          Arm.payload "DontCopy" RetainedCharacteristic.codec CopyException.DontCopy $ \x -> case x of
            CopyException.DontCopy y -> Just y
            _ -> Nothing,
          Arm.payload "GainAbility" abilityCodec CopyException.GainAbility $ \x -> case x of
            CopyException.GainAbility y -> Just y
            _ -> Nothing
        ]

tagOf :: CopyException.CopyException count ability -> String
tagOf x = case x of
  CopyException.SetPowerToughness {} -> "SetPowerToughness"
  CopyException.GainKeywords {} -> "GainKeywords"
  CopyException.LoseKeywords {} -> "LoseKeywords"
  CopyException.GainKeywordAtManaCost {} -> "GainKeywordAtManaCost"
  CopyException.GainThisAbility {} -> "GainThisAbility"
  CopyException.LoseThisAbility {} -> "LoseThisAbility"
  CopyException.CardTypes {} -> "CardTypes"
  CopyException.AddSubtypes {} -> "AddSubtypes"
  CopyException.AddSupertypes {} -> "AddSupertypes"
  CopyException.SetSubtypes {} -> "SetSubtypes"
  CopyException.RemoveSupertypes {} -> "RemoveSupertypes"
  CopyException.SetName {} -> "SetName"
  CopyException.SetInitial {} -> "SetInitial"
  CopyException.SetLoyalty {} -> "SetLoyalty"
  CopyException.SetColors {} -> "SetColors"
  CopyException.ChooseColors {} -> "ChooseColors"
  CopyException.NoManaCost {} -> "NoManaCost"
  CopyException.DontCopy {} -> "DontCopy"
  CopyException.GainAbility {} -> "GainAbility"
