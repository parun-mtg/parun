{-# LANGUAGE Safe #-}

module Parun.Codec.SearchPortionSpec where

import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.SearchPortion as SearchPortion
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.SearchPortion as SearchPortion
import qualified Parun.Types.SlotName as SlotName

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.SearchPortion" $ do
  Spec.it s "Top" $
    CommonSpec.assertCodec
      s
      SearchPortion.codec
      (SearchPortion.Top (Quantity.Literal 3))
      " {\"type\":\"Top\",\"value\":{\"type\":\"Literal\",\"value\":3}} "
  Spec.it s "Among" $
    CommonSpec.assertCodec
      s
      SearchPortion.codec
      (SearchPortion.Among (SlotName.MkSlotName (Text.pack "pile")))
      " {\"type\":\"Among\",\"value\":\"pile\"} "
