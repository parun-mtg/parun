{-# LANGUAGE Safe #-}

module Parun.Codec.VanguardSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.Vanguard as Vanguard
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.Vanguard as Vanguard

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.Vanguard" $ do
  -- CR 313.6 / 313.7: Gerrard's pair, whose life modifier is a printed zero.
  Spec.it s "a negative hand modifier and a zero life modifier" $
    CommonSpec.assertCodec
      s
      Vanguard.codec
      Vanguard.MkVanguard {Vanguard.handModifier = -4, Vanguard.lifeModifier = 0}
      " {\"handModifier\":-4,\"lifeModifier\":0} "
  -- CR 313.6 / 313.7 the other way round, so neither sign is the wire's only
  -- case: Ashnod's pair.
  Spec.it s "a positive hand modifier and a negative life modifier" $
    CommonSpec.assertCodec
      s
      Vanguard.codec
      Vanguard.MkVanguard {Vanguard.handModifier = 1, Vanguard.lifeModifier = -8}
      " {\"handModifier\":1,\"lifeModifier\":-8} "
