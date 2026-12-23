{-# LANGUAGE Safe #-}

module Parun.Codec.ControlTriggerSpec where

import qualified Data.Either as Either
import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.ControlTrigger as ControlTrigger
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.ControlDirection as ControlDirection
import qualified Parun.Types.ControlSubject as ControlSubject
import qualified Parun.Types.ControlTrigger as ControlTrigger
import qualified Parun.Types.SlotName as SlotName

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.ControlTrigger" $ do
  -- Ray of Command.
  Spec.it s "Loses" $
    CommonSpec.assertCodec
      s
      ControlTrigger.codec
      (ControlTrigger.MkControlTrigger ControlDirection.Loses (ControlSubject.Bound (SlotName.MkSlotName (Text.pack "target"))))
      " {\"direction\":\"Loses\",\"subject\":{\"type\":\"Bound\",\"value\":\"target\"}} "
  -- Risky Move.
  Spec.it s "Gains" $
    CommonSpec.assertCodec
      s
      ControlTrigger.codec
      (ControlTrigger.MkControlTrigger ControlDirection.Gains ControlSubject.Self)
      " {\"direction\":\"Gains\",\"subject\":{\"type\":\"Self\"}} "
  Spec.it s "rejects a gain over a subject other than Self" $
    Spec.assertBool
      s
      (Either.isLeft (Codec.decode ControlTrigger.codec =<< Common.parse (Text.pack "{\"direction\":\"Gains\",\"subject\":{\"type\":\"Bound\",\"value\":\"target\"}}")))
      "expected a decode failure"
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s ControlTrigger.codec
