{-# LANGUAGE Safe #-}

module Parun.Codec.DepartureSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.Departure as Departure
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.Departure as Departure

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.Departure" $ do
  Spec.it s "Lost" $
    CommonSpec.assertCodec
      s
      Departure.codec
      Departure.Lost
      " \"Lost\" "
  Spec.it s "Conceded" $
    CommonSpec.assertCodec
      s
      Departure.codec
      Departure.Conceded
      " \"Conceded\" "
  Spec.it s "Drew" $
    CommonSpec.assertCodec
      s
      Departure.codec
      Departure.Drew
      " \"Drew\" "
  -- Exhaustive where the literals above are representative: Arm.enum derives
  -- the arm list from the type, so this is what would catch a constructor the
  -- derivation missed or two that encode alike.
  Spec.it s "round trips every constructor" $ CommonSpec.assertEnumCodec s Departure.codec
  Spec.it s "has a schema" $
    CommonSpec.assertHasSchema s Departure.codec
