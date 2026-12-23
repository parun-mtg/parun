{-# LANGUAGE Safe #-}

module Parun.Codec.StatusSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.Status as Status
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.Departure as Departure
import qualified Parun.Types.Status as Status

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.Status" $ do
  Spec.it s "Playing" $
    CommonSpec.assertCodec
      s
      Status.codec
      Status.Playing
      " {\"type\":\"Playing\"} "
  -- CR 104.3: HOW the player left is part of the state, not just that they did.
  Spec.it s "Departed carries the departure" $
    CommonSpec.assertCodec
      s
      Status.codec
      (Status.Departed Departure.Conceded)
      " {\"type\":\"Departed\",\"value\":\"Conceded\"} "
  Spec.it s "has a schema" $
    CommonSpec.assertHasSchema s Status.codec
