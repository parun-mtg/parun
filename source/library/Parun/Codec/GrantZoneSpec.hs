{-# LANGUAGE Safe #-}

module Parun.Codec.GrantZoneSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.GrantZone as GrantZone
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.GrantZone as GrantZone

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.GrantZone" $ do
  Spec.it s "Exile" $
    CommonSpec.assertCodec
      s
      GrantZone.codec
      GrantZone.Exile
      " \"Exile\" "
  Spec.it s "Graveyard" $
    CommonSpec.assertCodec
      s
      GrantZone.codec
      GrantZone.Graveyard
      " \"Graveyard\" "
  Spec.it s "AnyPublic" $
    CommonSpec.assertCodec
      s
      GrantZone.codec
      GrantZone.AnyPublic
      " \"AnyPublic\" "
