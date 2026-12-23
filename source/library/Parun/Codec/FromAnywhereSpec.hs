{-# LANGUAGE Safe #-}

module Parun.Codec.FromAnywhereSpec where

import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.FromAnywhere as FromAnywhere
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.FromAnywhere as FromAnywhere
import qualified Parun.Types.Reach as Reach
import qualified Parun.Types.SlotName as SlotName

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.FromAnywhere" $ do
  Spec.it s "MkFromAnywhere, no among" $
    CommonSpec.assertCodec
      s
      FromAnywhere.codec
      (FromAnywhere.MkFromAnywhere {FromAnywhere.slot = SlotName.MkSlotName (Text.pack "self"), FromAnywhere.among = Nothing, FromAnywhere.reach = Reach.PublicZone})
      " {\"slot\":\"self\"} "
  Spec.it s "MkFromAnywhere, every key" $
    CommonSpec.assertCodec
      s
      FromAnywhere.codec
      (FromAnywhere.MkFromAnywhere {FromAnywhere.slot = SlotName.MkSlotName (Text.pack "self"), FromAnywhere.among = Just (SlotName.MkSlotName (Text.pack "exiled")), FromAnywhere.reach = Reach.AnyZone})
      " {\"slot\":\"self\",\"among\":\"exiled\",\"reach\":\"AnyZone\"} "
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s FromAnywhere.codec
