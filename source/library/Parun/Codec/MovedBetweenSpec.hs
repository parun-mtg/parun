{-# LANGUAGE Safe #-}

module Parun.Codec.MovedBetweenSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.MovedBetween as MovedBetween
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.MovedBetween as MovedBetween
import qualified Parun.Types.Zone as Zone

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.MovedBetween" $ do
  -- BOTH keys are a Zone, so the fixture names them differently on purpose:
  -- only an asymmetric case catches a codec that matched the move backwards.
  Spec.it s "MkMovedBetween, both keys" $
    CommonSpec.assertCodec
      s
      MovedBetween.codec
      (MovedBetween.MkMovedBetween {MovedBetween.from = Zone.Battlefield, MovedBetween.to = Zone.Graveyard})
      " {\"from\":\"Battlefield\",\"to\":\"Graveyard\"} "
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s MovedBetween.codec
