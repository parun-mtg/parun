{-# LANGUAGE Safe #-}

module Parun.Codec.HandSightSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.HandSight as HandSight
import qualified Parun.Codec.ProjectedCharacteristicsSpec as ProjectedCharacteristicsSpec
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.EventGroup as EventGroup
import qualified Parun.Types.HandSight as HandSight

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.HandSight" $ do
  Spec.it s "a sight of a card" $
    CommonSpec.assertCodec
      s
      HandSight.codec
      HandSight.MkHandSight
        { HandSight.before = EventGroup.MkEventGroup 7,
          HandSight.characteristics = ProjectedCharacteristicsSpec.testCharacteristics
        }
      (" {\"before\":7,\"characteristics\":" <> ProjectedCharacteristicsSpec.testCharacteristicsJson <> "} ")
  Spec.it s "has a schema" $
    CommonSpec.assertHasSchema s HandSight.codec
