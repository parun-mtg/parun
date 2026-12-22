{-# LANGUAGE Safe #-}

module Parun.Codec.FilterPerspectiveSpec where

import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.FilterPerspective as FilterPerspective
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.Spec as Spec
import qualified Parun.Types.FilterPerspective as FilterPerspective
import qualified Parun.Types.Holder as Holder
import qualified Parun.Types.SlotName as SlotName

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.FilterPerspective" $ do
  Spec.it s "OfBound" $
    Common.assertCodec
      s
      FilterPerspective.codec
      (FilterPerspective.OfBound (SlotName.MkSlotName (Text.pack "thatPlayer")))
      " {\"type\":\"OfBound\",\"value\":\"thatPlayer\"} "
  Spec.it s "OfHolder" $
    Common.assertCodec
      s
      FilterPerspective.codec
      (FilterPerspective.OfHolder Holder.Owner)
      " {\"type\":\"OfHolder\",\"value\":\"Owner\"} "
  Spec.it s "has a schema" $ Common.assertHasSchema s FilterPerspective.codec
