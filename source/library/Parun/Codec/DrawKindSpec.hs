{-# LANGUAGE Safe #-}

module Parun.Codec.DrawKindSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.DrawKind as DrawKind
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.DrawKind as DrawKind
import qualified Parun.Types.PlayerId as PlayerId

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.DrawKind" $ do
  -- CR 504.1.
  Spec.it s "TurnBased" $
    CommonSpec.assertCodec s DrawKind.codec (DrawKind.TurnBased (PlayerId.MkPlayerId 1)) " {\"type\":\"TurnBased\",\"value\":1} "
  -- CR 103.5.
  Spec.it s "OpeningHand" $
    CommonSpec.assertCodec s DrawKind.codec DrawKind.OpeningHand " {\"type\":\"OpeningHand\"} "
  -- CR 121.1.
  Spec.it s "Other" $
    CommonSpec.assertCodec s DrawKind.codec DrawKind.Other " {\"type\":\"Other\"} "
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s DrawKind.codec
