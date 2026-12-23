{-# LANGUAGE Safe #-}

module Parun.Codec.ManaSpecification where

import qualified Parun.Codec.ManaType as ManaType
import qualified Parun.Codec.ProductionTag as ProductionTag
import qualified Parun.JsonCodec.Arm as Arm
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.Types.ManaSpecification as ManaSpecification

codec :: Codec.Codec ManaSpecification.ManaSpecification
codec =
  Arm.tagged
    tagOf
    [ Arm.nullary "AnyMana" ManaSpecification.AnyMana,
      Arm.nullary "ChosenColor" ManaSpecification.ChosenColor,
      Arm.payload "OfType" ManaType.codec ManaSpecification.OfType (\x -> case x of ManaSpecification.OfType y -> Just y; _ -> Nothing),
      Arm.payload "ProducedBy" (Common.set ProductionTag.codec) ManaSpecification.ProducedBy (\x -> case x of ManaSpecification.ProducedBy y -> Just y; _ -> Nothing),
      Arm.nullary "NoMana" ManaSpecification.NoMana
    ]

tagOf :: ManaSpecification.ManaSpecification -> String
tagOf x = case x of
  ManaSpecification.AnyMana {} -> "AnyMana"
  ManaSpecification.ChosenColor {} -> "ChosenColor"
  ManaSpecification.OfType {} -> "OfType"
  ManaSpecification.ProducedBy {} -> "ProducedBy"
  ManaSpecification.NoMana {} -> "NoMana"
