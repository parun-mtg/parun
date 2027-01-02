{-# LANGUAGE Safe #-}

module Parun.Codec.ProductionTagSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.ProductionTag as ProductionTag
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.ListedSubtype as ListedSubtype
import qualified Parun.Types.ListedSupertype as ListedSupertype
import qualified Parun.Types.ProductionTag as ProductionTag
import qualified Parun.Types.Subtype as Subtype
import qualified Parun.Types.Supertype as Supertype

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.ProductionTag" $ do
  Spec.it s "Supertype" $
    CommonSpec.assertCodec
      s
      ProductionTag.codec
      (ProductionTag.Supertype (Supertype.Listed ListedSupertype.Snow))
      " {\"Supertype\":\"Snow\"} "
  Spec.it s "Subtype" $
    CommonSpec.assertCodec
      s
      ProductionTag.codec
      (ProductionTag.Subtype (Subtype.Listed ListedSubtype.Cave))
      " {\"Subtype\":\"Cave\"} "
  Spec.it s "CardType" $
    CommonSpec.assertCodec
      s
      ProductionTag.codec
      (ProductionTag.CardType CardType.Creature)
      " {\"CardType\":\"Creature\"} "
  Spec.it s "Rainbow" $
    CommonSpec.assertCodec
      s
      ProductionTag.codec
      ProductionTag.Rainbow
      " \"Rainbow\" "
  Spec.it s "CostLife" $
    CommonSpec.assertCodec
      s
      ProductionTag.codec
      ProductionTag.CostLife
      " \"CostLife\" "
