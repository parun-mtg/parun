{-# LANGUAGE Safe #-}

module Parun.Codec.MoveDurationSpec where

import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.MoveDuration as MoveDuration
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.MoveDuration as MoveDuration
import qualified Parun.Types.SlotName as SlotName

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.MoveDuration" $ do
  Spec.it s "UntilPlaneswalkedAwayFrom" $
    CommonSpec.assertCodec
      s
      MoveDuration.codec
      (MoveDuration.UntilAPlayerPlaneswalks True)
      " {\"type\":\"UntilPlaneswalkedAwayFrom\"} "
  Spec.it s "UntilLeavesTheBattlefield of the source" $
    CommonSpec.assertCodec
      s
      MoveDuration.codec
      (MoveDuration.UntilLeavesTheBattlefield Nothing)
      " {\"type\":\"UntilLeavesTheBattlefield\"} "
  Spec.it s "UntilLeavesTheBattlefield of a slot" $
    CommonSpec.assertCodec
      s
      MoveDuration.codec
      (MoveDuration.UntilLeavesTheBattlefield (Just (SlotName.MkSlotName (Text.pack "anchor"))))
      " {\"type\":\"UntilLeavesTheBattlefield\",\"value\":\"anchor\"} "
  Spec.it s "UntilAnOpponentBecomesTheMonarch" $
    CommonSpec.assertCodec
      s
      MoveDuration.codec
      MoveDuration.UntilAnOpponentBecomesTheMonarch
      " {\"type\":\"UntilAnOpponentBecomesTheMonarch\"} "
  Spec.it s "UntilAPlayerPlaneswalks" $
    CommonSpec.assertCodec
      s
      MoveDuration.codec
      (MoveDuration.UntilAPlayerPlaneswalks False)
      " {\"type\":\"UntilAPlayerPlaneswalks\"} "
