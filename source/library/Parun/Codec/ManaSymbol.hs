{-# LANGUAGE Safe #-}

module Parun.Codec.ManaSymbol where

import qualified Parun.Codec.Color as Color
import qualified Parun.Codec.Hybrid as Hybrid
import qualified Parun.Codec.HybridPhyrexian as HybridPhyrexian
import qualified Parun.Codec.ManaType as ManaType.Codec
import qualified Parun.JsonCodec.Arm as Arm
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.Types.ManaSymbol as ManaSymbol
import qualified Parun.Types.ManaType as ManaType
import qualified Parun.Types.SourceQuality as SourceQuality

codec :: Codec.Codec ManaSymbol.ManaSymbol
codec =
  Arm.tagged
    tagOf
    [ Arm.payload "Generic" Common.natural ManaSymbol.Generic (\x -> case x of ManaSymbol.Generic y -> Just y; _ -> Nothing),
      Arm.payload "OfType" ManaType.Codec.codec ManaSymbol.OfType (\x -> case x of ManaSymbol.OfType y -> Just y; _ -> Nothing),
      Arm.payload "Hybrid" Hybrid.codec ManaSymbol.Hybrid (\x -> case x of ManaSymbol.Hybrid y -> Just y; _ -> Nothing),
      Arm.payload "MonocoloredHybrid" ManaType.Codec.codec ManaSymbol.MonocoloredHybrid (\x -> case x of ManaSymbol.MonocoloredHybrid y -> Just y; _ -> Nothing),
      -- CR 107.4f: the five MONOCOLOURED Phyrexian symbols by their colour, and
      -- {C/P} under a tag of its own.
      Arm.payload "Phyrexian" Color.codec (ManaSymbol.Phyrexian . ManaType.Colored) (\x -> case x of ManaSymbol.Phyrexian (ManaType.Colored y) -> Just y; _ -> Nothing),
      Arm.nullary "ColorlessPhyrexian" (ManaSymbol.Phyrexian ManaType.Colorless),
      -- CR 107.4f's ten HYBRID Phyrexian symbols ({G/U/P}), "both of its
      -- component colors" -- a PAIR of colours, which is what the payload
      -- above cannot carry.
      Arm.payload "HybridPhyrexian" HybridPhyrexian.codec ManaSymbol.HybridPhyrexian (\x -> case x of ManaSymbol.HybridPhyrexian y -> Just y; _ -> Nothing),
      -- CR 107.4h's {S} and its kin, each spelled by its quality alone.
      Arm.nullary "Snow" (ManaSymbol.FromSource SourceQuality.Snow),
      Arm.nullary "Legendary" (ManaSymbol.FromSource SourceQuality.Legendary),
      Arm.nullary "Rainbow" (ManaSymbol.FromSource SourceQuality.Rainbow),
      Arm.nullary "Variable" ManaSymbol.Variable,
      Arm.payload "ConfinedX" (Common.set ManaType.Codec.codec) ManaSymbol.ConfinedX (\x -> case x of ManaSymbol.ConfinedX y -> Just y; _ -> Nothing),
      Arm.payload "Endless" codec ManaSymbol.Endless (\x -> case x of ManaSymbol.Endless y -> Just y; _ -> Nothing)
    ]

tagOf :: ManaSymbol.ManaSymbol -> String
tagOf x = case x of
  ManaSymbol.Generic {} -> "Generic"
  ManaSymbol.OfType {} -> "OfType"
  ManaSymbol.Hybrid {} -> "Hybrid"
  ManaSymbol.MonocoloredHybrid {} -> "MonocoloredHybrid"
  ManaSymbol.Phyrexian manaType -> case manaType of
    ManaType.Colored _ -> "Phyrexian"
    ManaType.Colorless -> "ColorlessPhyrexian"
  ManaSymbol.HybridPhyrexian {} -> "HybridPhyrexian"
  ManaSymbol.FromSource quality -> case quality of
    SourceQuality.Snow -> "Snow"
    SourceQuality.Legendary -> "Legendary"
    SourceQuality.Rainbow -> "Rainbow"
  ManaSymbol.Variable {} -> "Variable"
  ManaSymbol.ConfinedX {} -> "ConfinedX"
  ManaSymbol.Endless {} -> "Endless"
