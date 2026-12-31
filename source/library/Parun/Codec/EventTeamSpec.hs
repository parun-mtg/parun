{-# LANGUAGE Safe #-}

module Parun.Codec.EventTeamSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.EventTeam as EventTeam
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.EventTeam as EventTeam

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.EventTeam" $ do
  Spec.it s "Cloudspire" $ CommonSpec.assertCodec s EventTeam.codec EventTeam.Cloudspire " \"Cloudspire\" "
  Spec.it s "Mirran" $ CommonSpec.assertCodec s EventTeam.codec EventTeam.Mirran " \"Mirran\" "
  Spec.it s "Phyrexian" $ CommonSpec.assertCodec s EventTeam.codec EventTeam.Phyrexian " \"Phyrexian\" "
  Spec.it s "SpeedDemons" $ CommonSpec.assertCodec s EventTeam.codec EventTeam.SpeedDemons " \"SpeedDemons\" "
