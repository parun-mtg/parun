{-# LANGUAGE Safe #-}

module Parun.Codec.CounteringTriggerSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.CounteringTrigger as CounteringTrigger
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.CounteredKind as CounteredKind
import qualified Parun.Types.CounteringTrigger as CounteringTrigger
import qualified Parun.Types.PlayerRelation as PlayerRelation

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.CounteringTrigger" $ do
  Spec.it s "writes no key for the defaults" $
    CommonSpec.assertCodec s CounteringTrigger.codec CounteringTrigger.defaultValue " {} "
  -- No field at its default, so a dropped key fails to round-trip.
  Spec.it s "round-trips every field" $
    CommonSpec.assertCodec
      s
      CounteringTrigger.codec
      (CounteringTrigger.MkCounteringTrigger CounteredKind.Ability PlayerRelation.You PlayerRelation.Opponent)
      " {\"countered\":\"Ability\",\"counterer\":\"You\",\"caster\":\"Opponent\"} "
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s CounteringTrigger.codec
