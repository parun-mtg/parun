{-# LANGUAGE Safe #-}

module Parun.Codec.CrewRoleSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.CrewRole as CrewRole
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.CrewRole as CrewRole
import qualified Parun.Types.KeywordFamily as KeywordFamily
import qualified Parun.Types.TriggerFrequency as TriggerFrequency

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.CrewRole" $ do
  Spec.it s "Vehicle" $
    CommonSpec.assertCodec s CrewRole.codec (CrewRole.Vehicle TriggerFrequency.FirstTimeEachTurn) " {\"type\":\"Vehicle\",\"value\":\"FirstTimeEachTurn\"} "
  Spec.it s "Crewer" $
    CommonSpec.assertCodec s CrewRole.codec (CrewRole.Crewer KeywordFamily.Crew) " {\"type\":\"Crewer\",\"value\":\"Crew\"} "
  Spec.it s "Enlister" $
    CommonSpec.assertCodec s CrewRole.codec CrewRole.Enlister " {\"type\":\"Enlister\"} "
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s CrewRole.codec
