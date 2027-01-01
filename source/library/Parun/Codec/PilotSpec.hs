{-# LANGUAGE Safe #-}

module Parun.Codec.PilotSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.Pilot as Pilot
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.BotPlay as BotPlay.Type
import qualified Parun.Types.Difficulty as Difficulty.Type
import qualified Parun.Types.Persona as Persona.Type
import qualified Parun.Types.Pilot as Pilot.Type

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.Pilot" $ do
  Spec.it s "Person" $ CommonSpec.assertCodec s Pilot.codec Pilot.Type.Person " \"Person\" "
  Spec.it s "Goldfish" $ CommonSpec.assertCodec s Pilot.codec Pilot.Type.Goldfish " \"Goldfish\" "
  Spec.it s "Random" $ CommonSpec.assertCodec s Pilot.codec Pilot.Type.Random " \"Random\" "
  Spec.it s "Search" $
    CommonSpec.assertCodec
      s
      Pilot.codec
      (Pilot.Type.Search (BotPlay.Type.MkBotPlay (Right Difficulty.Type.MkHard) (Right Persona.Type.MkBalanced)))
      " {\"Search\":{\"level\":\"hard\",\"style\":\"balanced\"}} "
