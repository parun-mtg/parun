{-# LANGUAGE Safe #-}

module Parun.Codec.TimestampSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.Timestamp as Timestamp
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.Timestamp as Timestamp

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.Timestamp" $ do
  Spec.it s "zero" $
    CommonSpec.assertCodec s Timestamp.codec (Timestamp.MkTimestamp 0) " 0 "
  Spec.it s "a later stamp" $
    CommonSpec.assertCodec s Timestamp.codec (Timestamp.MkTimestamp 7) " 7 "
  Spec.it s "has a schema" $
    CommonSpec.assertHasSchema s Timestamp.codec
