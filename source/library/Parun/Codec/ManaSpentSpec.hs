{-# LANGUAGE Safe #-}

module Parun.Codec.ManaSpentSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.ManaSpent as ManaSpent
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.Color as Color
import qualified Parun.Types.ColorWording as ColorWording
import qualified Parun.Types.CostPortion as CostPortion
import qualified Parun.Types.ListedSubtype as ListedSubtype
import qualified Parun.Types.ManaSpent as ManaSpent
import qualified Parun.Types.ManaType as ManaType
import qualified Parun.Types.ProductionTag as ProductionTag
import qualified Parun.Types.Subtype as Subtype

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.ManaSpent" $ do
  Spec.it s "Total" $
    CommonSpec.assertCodec s ManaSpent.codec ManaSpent.Total " {\"type\":\"Total\"} "
  Spec.it s "OfType" $
    CommonSpec.assertCodec
      s
      ManaSpent.codec
      (ManaSpent.OfType (ManaType.Colored Color.Black) CostPortion.OnX ColorWording.Unwritten)
      " {\"type\":\"OfType\",\"value\":{\"manaType\":{\"type\":\"Colored\",\"value\":\"Black\"},\"portion\":\"OnX\"}} "
  Spec.it s "OfType, a color word" $
    CommonSpec.assertCodec
      s
      ManaSpent.codec
      (ManaSpent.OfType (ManaType.Colored Color.White) CostPortion.TotalCost ColorWording.Written)
      " {\"type\":\"OfType\",\"value\":{\"manaType\":{\"type\":\"Colored\",\"value\":\"White\"},\"portion\":\"TotalCost\",\"wording\":\"Written\"}} "
  Spec.it s "Colors" $
    CommonSpec.assertCodec s ManaSpent.codec ManaSpent.Colors " {\"type\":\"Colors\"} "
  Spec.it s "Tagged" $
    CommonSpec.assertCodec s ManaSpent.codec (ManaSpent.Tagged (ProductionTag.Subtype (Subtype.Listed ListedSubtype.Cave))) " {\"type\":\"Tagged\",\"value\":{\"Subtype\":\"Cave\"}} "
