{-# LANGUAGE Safe #-}

module Parun.Codec.AcquisitionSpec where

import qualified Data.List.NonEmpty as NonEmpty
import qualified GHC.Stack as Stack
import qualified Parun.Codec.Acquisition as Acquisition
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.Acquisition as Acquisition
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.Timestamp as Timestamp

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.Acquisition" $ do
  Spec.it s "Own" $
    CommonSpec.assertCodec s Acquisition.codec Acquisition.Own " {\"type\":\"Own\"} "
  Spec.it s "Copied" $
    CommonSpec.assertCodec s Acquisition.codec (Acquisition.Copied (Timestamp.MkTimestamp 7)) " {\"type\":\"Copied\",\"value\":7} "
  Spec.it s "Lent" $
    CommonSpec.assertCodec s Acquisition.codec (Acquisition.Lent (NonEmpty.singleton (ObjectId.MkObjectId 5))) " {\"type\":\"Lent\",\"value\":[5]} "
  Spec.it s "has a schema" $
    CommonSpec.assertHasSchema s Acquisition.codec
