{-# LANGUAGE Safe #-}

module Parun.Codec.PersonaSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.Persona as Persona
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.Persona as Persona.Type

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.Persona" $ do
  Spec.it s "MkAggro" $
    CommonSpec.assertCodec s Persona.codec Persona.Type.MkAggro " \"aggro\" "
  Spec.it s "round trips every constructor" $ CommonSpec.assertEnumCodec s Persona.codec
