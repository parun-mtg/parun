{-# LANGUAGE Safe #-}

module Parun.Codec.TrackerChangeSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.TrackerChange as TrackerChange
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.TrackerChange as TrackerChange
import qualified Parun.Types.TrackerPlace as TrackerPlace

spec :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.TrackerChange" $ do
  Spec.it s "round-trips" $
    CommonSpec.assertCodec
      s
      TrackerChange.codec
      (TrackerChange.MkTrackerChange (ObjectId.MkObjectId 3) (TrackerPlace.OfPlayer (PlayerId.MkPlayerId 2)) 4 5)
      " {\"object\":3,\"place\":{\"type\":\"OfPlayer\",\"value\":2},\"before\":4,\"after\":5} "
