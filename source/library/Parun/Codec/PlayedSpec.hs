{-# LANGUAGE Safe #-}

module Parun.Codec.PlayedSpec where

import Data.List.NonEmpty (NonEmpty ((:|)))
import qualified Data.Map.Strict as Map
import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.Played as Played
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.Label as Label.Type
import qualified Parun.Types.Pilot as Pilot.Type
import qualified Parun.Types.Played as Played.Type
import qualified Parun.Types.Sitting as Sitting.Type

spec :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.Played" $ do
  Spec.it s "the version, and who played each seat in order" $
    CommonSpec.assertCodec
      s
      Played.codec
      Played.Type.MkPlayed
        { Played.Type.version = Text.pack "0.1",
          Played.Type.seats = Map.fromList [(Label.Type.MkLabel (Text.pack "alice"), Sitting.Type.MkSitting 0 Pilot.Type.Person :| [Sitting.Type.MkSitting 3 Pilot.Type.Goldfish]), (Label.Type.MkLabel (Text.pack "bob"), Sitting.Type.MkSitting 0 Pilot.Type.Random :| [])]
        }
      " {\"version\":\"0.1\",\"seats\":{\"alice\":[{\"pilot\":\"Person\"},{\"from\":3,\"pilot\":\"Goldfish\"}],\"bob\":[{\"pilot\":\"Random\"}]}} "
