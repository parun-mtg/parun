{-# LANGUAGE Safe #-}

module Parun.Codec.PickedActSpec where

import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.CausedAct as CausedAct
import qualified Parun.Codec.PickedAct as PickedAct
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.CausedAct as CausedAct.Type
import qualified Parun.Types.CounterKind as CounterKind
import qualified Parun.Types.PickedAct as PickedAct.Type
import qualified Parun.Types.SlotName as SlotName

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.PickedAct" $ do
  Spec.it s "Caused" $
    CommonSpec.assertCodec s PickedAct.codec (PickedAct.Type.Caused CausedAct.Type.Exile) " \"Exile\" "
  Spec.it s "AttachTo" $
    CommonSpec.assertCodec s PickedAct.codec (PickedAct.Type.AttachTo (SlotName.MkSlotName (Text.pack "token"))) " {\"AttachTo\":\"token\"} "
  Spec.it s "AttachSource" $
    CommonSpec.assertCodec s PickedAct.codec PickedAct.Type.AttachSource " \"AttachSource\" "
  Spec.it s "round trips every caused act" $
    CommonSpec.assertValuesCodec s PickedAct.codec (fmap PickedAct.Type.Caused CausedAct.values)
  Spec.it s "PutCounter" $
    CommonSpec.assertCodec s PickedAct.codec (PickedAct.Type.PutCounter CounterKind.PlusOnePlusOne) " {\"PutCounter\":{\"type\":\"PlusOnePlusOne\"}} "
  Spec.it s "PutOntoBattlefield" $
    CommonSpec.assertCodec s PickedAct.codec PickedAct.Type.PutOntoBattlefield " \"PutOntoBattlefield\" "
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s PickedAct.codec
