{-# LANGUAGE Safe #-}

module Parun.Codec.OrElseLoopSpec where

import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.OrElseLoop as OrElseLoop
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.OrElseLoop as OrElseLoop
import qualified Parun.Types.SlotName as SlotName

spec :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> n ()
spec s =
  Spec.describe s "Parun.Codec.OrElseLoop"
    . Spec.it s "writes the members' slot and each member's own"
    $ CommonSpec.assertJsonCodec
      s
      (Codec.encode OrElseLoop.codec)
      (Codec.decode OrElseLoop.codec)
      (OrElseLoop.MkOrElseLoop (SlotName.MkSlotName (Text.pack "creatures")) (SlotName.MkSlotName (Text.pack "creature")))
      " {\"members\":\"creatures\",\"slot\":\"creature\"} "
