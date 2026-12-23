{-# LANGUAGE Safe #-}

module Parun.Codec.CastUnderWaySpec where

import qualified Data.Set as Set
import qualified GHC.Stack as Stack
import qualified Parun.Codec.CastUnderWay as CastUnderWay
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.CastUnderWay as CastUnderWay
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.PlayerId as PlayerId

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.CastUnderWay" $ do
  -- CR 601.2.
  Spec.it s "MkCastUnderWay" $
    CommonSpec.assertCodec
      s
      CastUnderWay.codec
      CastUnderWay.MkCastUnderWay {CastUnderWay.player = PlayerId.MkPlayerId 1, CastUnderWay.keywords = Set.singleton Keyword.Flying}
      " {\"player\":1,\"keywords\":[{\"type\":\"Flying\"}]} "
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s CastUnderWay.codec
