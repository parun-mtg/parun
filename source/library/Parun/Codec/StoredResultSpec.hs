{-# LANGUAGE Safe #-}

module Parun.Codec.StoredResultSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.StoredResult as StoredResult
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.StoredResult as StoredResult

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.StoredResult" $ do
  -- Distinct numbers, so a codec that swapped the fields would not round-trip.
  Spec.it s "MkStoredResult" $
    CommonSpec.assertCodec
      s
      StoredResult.codec
      StoredResult.MkStoredResult {StoredResult.sides = 6, StoredResult.value = 4}
      " {\"sides\":6,\"value\":4} "
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s StoredResult.codec
