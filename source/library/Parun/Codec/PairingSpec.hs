{-# LANGUAGE Safe #-}

module Parun.Codec.PairingSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.Pairing as Pairing
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.Pairing as Pairing
import qualified Parun.Types.PlayerId as PlayerId

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.Pairing" $ do
  -- CR 702.95b's pairing. The two numbers differ so that a codec which read the
  -- partner out of the seat, or the other way round, cannot pass.
  Spec.it s "MkPairing, both keys" $
    CommonSpec.assertCodec
      s
      Pairing.codec
      ( Pairing.MkPairing
          { Pairing.partner = ObjectId.MkObjectId 7,
            Pairing.under = PlayerId.MkPlayerId 3
          }
      )
      " {\"partner\":7,\"under\":3} "
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s Pairing.codec
