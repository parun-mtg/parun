{-# LANGUAGE Safe #-}

module Parun.Codec.RiderClauseSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.RiderClause as RiderClause
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.RiderClause as RiderClause

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.RiderClause" $ do
  Spec.it s "InstantSpeed" $
    CommonSpec.assertCodec
      s
      RiderClause.codec
      RiderClause.InstantSpeed
      " {\"type\":\"InstantSpeed\"} "
  Spec.it s "TimesEachTurn" $
    CommonSpec.assertCodec
      s
      RiderClause.codec
      (RiderClause.TimesEachTurn 2)
      " {\"type\":\"TimesEachTurn\",\"value\":2} "
  Spec.it s "AdditionalTime" $
    CommonSpec.assertCodec
      s
      RiderClause.codec
      RiderClause.AdditionalTime
      " {\"type\":\"AdditionalTime\"} "
  Spec.it s "AsThoughNotActivated" $
    CommonSpec.assertCodec
      s
      RiderClause.codec
      RiderClause.AsThoughNotActivated
      " {\"type\":\"AsThoughNotActivated\"} "
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s RiderClause.codec
