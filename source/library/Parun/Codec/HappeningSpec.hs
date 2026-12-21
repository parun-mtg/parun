{-# LANGUAGE Safe #-}

module Parun.Codec.HappeningSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.Happening as Happening
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.Spec as Spec
import qualified Parun.Types.AbilityAct as AbilityAct
import qualified Parun.Types.Happening as Happening

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.Happening" $ do
  Spec.it s "ToAbility" $
    Common.assertCodec s Happening.codec (Happening.ToAbility AbilityAct.Resolved) " {\"type\":\"ToAbility\",\"value\":\"Resolved\"} "
  Spec.it s "BecameTapped" $
    Common.assertCodec s Happening.codec Happening.BecameTapped " {\"type\":\"BecameTapped\"} "
  Spec.it s "Attacked" $
    Common.assertCodec s Happening.codec Happening.Attacked " {\"type\":\"Attacked\"} "
  Spec.it s "Mutated" $
    Common.assertCodec s Happening.codec Happening.Mutated " {\"type\":\"Mutated\"} "
  Spec.it s "Regenerated" $
    Common.assertCodec s Happening.codec Happening.Regenerated " {\"type\":\"Regenerated\"} "
  Spec.it s "CastFromCommandZone" $
    Common.assertCodec s Happening.codec Happening.CastFromCommandZone " {\"type\":\"CastFromCommandZone\"} "
  Spec.it s "has a schema" $
    Common.assertHasSchema s Happening.codec
