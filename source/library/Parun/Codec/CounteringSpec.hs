{-# LANGUAGE Safe #-}

module Parun.Codec.CounteringSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.Countering as Countering
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.Countering as Countering
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.PlayerId as PlayerId

spec :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> n ()
spec s =
  Spec.describe s "Parun.Codec.Countering" . Spec.it s "MkCountering" $
    CommonSpec.assertCodec
      s
      Countering.codec
      Countering.MkCountering
        { Countering.countered = ObjectId.MkObjectId 4,
          Countering.source = ObjectId.MkObjectId 5,
          Countering.controller = PlayerId.MkPlayerId 1,
          Countering.caster = Just (PlayerId.MkPlayerId 2),
          Countering.holder = PlayerId.MkPlayerId 3
        }
      " {\"countered\":4,\"source\":5,\"controller\":1,\"caster\":2,\"holder\":3} "
