{-# LANGUAGE Safe #-}

module Parun.Codec.ViewpointSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.Viewpoint as Viewpoint
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.Viewpoint as Viewpoint

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.Viewpoint" $ do
  Spec.it s "Seat" $ CommonSpec.assertCodec s Viewpoint.codec (Viewpoint.Seat (PlayerId.MkPlayerId 1)) " {\"type\":\"Seat\",\"value\":1} "
  Spec.it s "Public" $ CommonSpec.assertCodec s Viewpoint.codec Viewpoint.Public " {\"type\":\"Public\"} "
  Spec.it s "EverySeat" $ CommonSpec.assertCodec s Viewpoint.codec Viewpoint.EverySeat " {\"type\":\"EverySeat\"} "
  Spec.it s "Everything" $ CommonSpec.assertCodec s Viewpoint.codec Viewpoint.Everything " {\"type\":\"Everything\"} "
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s Viewpoint.codec
