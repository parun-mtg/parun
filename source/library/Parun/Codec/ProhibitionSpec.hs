{-# LANGUAGE Safe #-}

module Parun.Codec.ProhibitionSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.Prohibition as Prohibition
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.Spec as Spec
import qualified Parun.Types.PhaseDirection as PhaseDirection
import qualified Parun.Types.Prohibition as Prohibition
import qualified Parun.Types.UntapScope as UntapScope
import qualified Parun.Types.Zone as Zone

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.Prohibition" $ do
  Spec.it s "Activate" $
    Common.assertCodec
      s
      Prohibition.codec
      Prohibition.Activate
      " {\"type\":\"Activate\"} "
  Spec.it s "Block" $
    Common.assertCodec
      s
      Prohibition.codec
      Prohibition.Block
      " {\"type\":\"Block\"} "
  Spec.it s "Counters" $
    Common.assertCodec
      s
      Prohibition.codec
      Prohibition.Counters
      " {\"type\":\"Counters\"} "
  Spec.it s "EnterFrom" $
    Common.assertCodec
      s
      Prohibition.codec
      (Prohibition.EnterFrom Zone.Exile)
      " {\"type\":\"EnterFrom\",\"value\":\"Exile\"} "
  Spec.it s "Phase" $
    Common.assertCodec
      s
      Prohibition.codec
      (Prohibition.Phase PhaseDirection.Out)
      " {\"type\":\"Phase\",\"value\":\"Out\"} "
  Spec.it s "Regenerate" $
    Common.assertCodec
      s
      Prohibition.codec
      Prohibition.Regenerate
      " {\"type\":\"Regenerate\"} "
  Spec.it s "TapExceptAttacking" $
    Common.assertCodec
      s
      Prohibition.codec
      Prohibition.TapExceptAttacking
      " {\"type\":\"TapExceptAttacking\"} "
  Spec.it s "Untap" $
    Common.assertCodec
      s
      Prohibition.codec
      (Prohibition.Untap UntapScope.AnyUntap)
      " {\"type\":\"Untap\",\"value\":\"AnyUntap\"} "
  Spec.it s "has a schema" $
    Common.assertHasSchema s Prohibition.codec
