{-# LANGUAGE Safe #-}

module Parun.Codec.ManaSpecificationSpec where

import qualified Data.Set as Set
import qualified GHC.Stack as Stack
import qualified Parun.Codec.ManaSpecification as ManaSpecification
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.Color as Color
import qualified Parun.Types.ListedSubtype as ListedSubtype
import qualified Parun.Types.ListedSupertype as ListedSupertype
import qualified Parun.Types.ManaSpecification as ManaSpecification
import qualified Parun.Types.ManaType as ManaType
import qualified Parun.Types.ProductionTag as ProductionTag
import qualified Parun.Types.Subtype as Subtype
import qualified Parun.Types.Supertype as Supertype

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.ManaSpecification" $ do
  Spec.it s "AnyMana" $
    CommonSpec.assertCodec
      s
      ManaSpecification.codec
      ManaSpecification.AnyMana
      " {\"type\":\"AnyMana\"} "
  Spec.it s "ChosenColor" $
    CommonSpec.assertCodec
      s
      ManaSpecification.codec
      ManaSpecification.ChosenColor
      " {\"type\":\"ChosenColor\"} "
  Spec.it s "OfType Colored" $
    CommonSpec.assertCodec
      s
      ManaSpecification.codec
      (ManaSpecification.OfType (ManaType.Colored Color.Red))
      " {\"type\":\"OfType\",\"value\":{\"type\":\"Colored\",\"value\":\"Red\"}} "
  Spec.it s "OfType Colorless" $
    CommonSpec.assertCodec
      s
      ManaSpecification.codec
      (ManaSpecification.OfType ManaType.Colorless)
      " {\"type\":\"OfType\",\"value\":{\"type\":\"Colorless\"}} "
  Spec.it s "ProducedBy" $
    CommonSpec.assertCodec
      s
      ManaSpecification.codec
      (ManaSpecification.ProducedBy (Set.fromList [ProductionTag.Subtype (Subtype.Listed ListedSubtype.Treasure), ProductionTag.Supertype (Supertype.Listed ListedSupertype.Basic)]))
      " {\"type\":\"ProducedBy\",\"value\":[{\"Supertype\":\"Basic\"},{\"Subtype\":\"Treasure\"}]} "
  Spec.it s "NoMana" $
    CommonSpec.assertCodec
      s
      ManaSpecification.codec
      ManaSpecification.NoMana
      " {\"type\":\"NoMana\"} "
