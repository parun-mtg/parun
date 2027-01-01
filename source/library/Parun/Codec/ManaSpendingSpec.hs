{-# LANGUAGE Safe #-}

module Parun.Codec.ManaSpendingSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.ManaSpending as ManaSpending
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.ListedSupertype as ListedSupertype
import qualified Parun.Types.ManaFilter as ManaFilter
import qualified Parun.Types.ManaSpending as ManaSpending
import qualified Parun.Types.ProductionTag as ProductionTag
import qualified Parun.Types.Supertype as Supertype

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.ManaSpending" $ do
  Spec.it s "AsProduced" $
    CommonSpec.assertCodec
      s
      ManaSpending.codec
      ManaSpending.AsProduced
      " \"AsProduced\" "
  Spec.it s "AnyType" $
    CommonSpec.assertCodec
      s
      ManaSpending.codec
      ManaSpending.AnyType
      " \"AnyType\" "
  Spec.it s "AnyColor" $
    CommonSpec.assertCodec
      s
      ManaSpending.codec
      (ManaSpending.AnyColor ManaFilter.Any)
      " \"AnyColor\" "
  -- Draugr Necromancer's "mana from snow sources".
  Spec.it s "AnyColor, a filter" $
    CommonSpec.assertCodec
      s
      ManaSpending.codec
      (ManaSpending.AnyColor (ManaFilter.Produced (ProductionTag.Supertype (Supertype.Listed ListedSupertype.Snow))))
      " {\"AnyColor\":{\"type\":\"Produced\",\"value\":{\"Supertype\":\"Snow\"}}} "
