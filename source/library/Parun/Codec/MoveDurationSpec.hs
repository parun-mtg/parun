{-# LANGUAGE Safe #-}

module Parun.Codec.MoveDurationSpec where

import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.MoveDuration as MoveDuration
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.Spec as Spec
import qualified Parun.Types.MoveDuration as MoveDuration
import qualified Parun.Types.SlotName as SlotName

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.MoveDuration" $ do
  Spec.it s "UntilLeavesTheBattlefield of the source" $
    Common.assertCodec
      s
      MoveDuration.codec
      (MoveDuration.UntilLeavesTheBattlefield Nothing)
      " {\"type\":\"UntilLeavesTheBattlefield\"} "
  Spec.it s "UntilLeavesTheBattlefield of a slot" $
    Common.assertCodec
      s
      MoveDuration.codec
      (MoveDuration.UntilLeavesTheBattlefield (Just (SlotName.MkSlotName (Text.pack "anchor"))))
      " {\"type\":\"UntilLeavesTheBattlefield\",\"value\":\"anchor\"} "
  Spec.it s "UntilAnOpponentBecomesTheMonarch" $
    Common.assertCodec
      s
      MoveDuration.codec
      MoveDuration.UntilAnOpponentBecomesTheMonarch
      " {\"type\":\"UntilAnOpponentBecomesTheMonarch\"} "
  Spec.it s "UntilAPlayerPlaneswalks" $
    Common.assertCodec
      s
      MoveDuration.codec
      MoveDuration.UntilAPlayerPlaneswalks
      " {\"type\":\"UntilAPlayerPlaneswalks\"} "
  Spec.it s "has a schema" $
    Common.assertHasSchema s MoveDuration.codec
