{-# LANGUAGE Safe #-}

module Parun.Codec.ProhibitionSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.Prohibition as Prohibition
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.PhaseDirection as PhaseDirection
import qualified Parun.Types.Prohibition as Prohibition
import qualified Parun.Types.UntapScope as UntapScope
import qualified Parun.Types.Zone as Zone

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.Prohibition" $ do
  Spec.it s "Activate" $
    CommonSpec.assertCodec
      s
      Prohibition.codec
      Prohibition.Activate
      " {\"type\":\"Activate\"} "
  Spec.it s "Block" $
    CommonSpec.assertCodec
      s
      Prohibition.codec
      Prohibition.Block
      " {\"type\":\"Block\"} "
  Spec.it s "Counters" $
    CommonSpec.assertCodec
      s
      Prohibition.codec
      Prohibition.Counters
      " {\"type\":\"Counters\"} "
  Spec.it s "EnterFrom" $
    CommonSpec.assertCodec
      s
      Prohibition.codec
      (Prohibition.EnterFrom Zone.Exile)
      " {\"type\":\"EnterFrom\",\"value\":\"Exile\"} "
  Spec.it s "Phase" $
    CommonSpec.assertCodec
      s
      Prohibition.codec
      (Prohibition.Phase PhaseDirection.Out)
      " {\"type\":\"Phase\",\"value\":\"Out\"} "
  Spec.it s "Regenerate" $
    CommonSpec.assertCodec
      s
      Prohibition.codec
      Prohibition.Regenerate
      " {\"type\":\"Regenerate\"} "
  Spec.it s "Sacrifice" $
    CommonSpec.assertCodec
      s
      Prohibition.codec
      Prohibition.Sacrifice
      " {\"type\":\"Sacrifice\"} "
  Spec.it s "TapExceptAttacking" $
    CommonSpec.assertCodec
      s
      Prohibition.codec
      Prohibition.TapExceptAttacking
      " {\"type\":\"TapExceptAttacking\"} "
  Spec.it s "TurnFaceUp" $
    CommonSpec.assertCodec
      s
      Prohibition.codec
      Prohibition.TurnFaceUp
      " {\"type\":\"TurnFaceUp\"} "
  Spec.it s "Untap" $
    CommonSpec.assertCodec
      s
      Prohibition.codec
      (Prohibition.Untap UntapScope.AnyUntap)
      " {\"type\":\"Untap\",\"value\":\"AnyUntap\"} "
