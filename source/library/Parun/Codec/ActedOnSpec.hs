{-# LANGUAGE Safe #-}

module Parun.Codec.ActedOnSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.ActedOn as ActedOn
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.ActedOn as ActedOn
import qualified Parun.Types.Actor as Actor
import qualified Parun.Types.PairedAction as PairedAction

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.ActedOn" $ do
  Spec.it s "MkActedOn, both keys" $
    CommonSpec.assertCodec
      s
      ActedOn.codec
      (ActedOn.MkActedOn {ActedOn.action = PairedAction.Exploit, ActedOn.actor = Actor.Source})
      " {\"action\":\"Exploit\",\"actor\":{\"type\":\"Source\"}} "
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s ActedOn.codec
