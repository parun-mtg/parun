{-# LANGUAGE Safe #-}

module Parun.Codec.ResolvingSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.Resolving as Resolving
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.ResolutionMoment as ResolutionMoment
import qualified Parun.Types.Resolving as Resolving
import qualified Parun.Types.StackObjectKind as StackObjectKind

spec :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> n ()
spec s =
  Spec.describe s "Parun.Codec.Resolving" . Spec.it s "MkResolving" $
    CommonSpec.assertCodec
      s
      Resolving.codec
      Resolving.MkResolving
        { Resolving.moment = ResolutionMoment.NoLegalTarget,
          Resolving.object = ObjectId.MkObjectId 4,
          Resolving.kind = StackObjectKind.TriggeredAbility,
          Resolving.source = Just (ObjectId.MkObjectId 5),
          Resolving.controller = PlayerId.MkPlayerId 1
        }
      " {\"moment\":\"NoLegalTarget\",\"object\":4,\"kind\":\"TriggeredAbility\",\"source\":5,\"controller\":1} "
