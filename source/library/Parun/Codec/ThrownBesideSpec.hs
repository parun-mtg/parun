{-# LANGUAGE Safe #-}

module Parun.Codec.ThrownBesideSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.ThrownBeside as ThrownBeside
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.CoinFace as CoinFace
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.Recipient as Recipient
import qualified Parun.Types.ThrowResult as ThrowResult
import qualified Parun.Types.ThrownBeside as ThrownBeside

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.ThrownBeside" $ do
  Spec.it s "MkThrownBeside" $
    CommonSpec.assertCodec
      s
      ThrownBeside.codec
      (ThrownBeside.MkThrownBeside (PlayerId.MkPlayerId 1) [(Nothing, ThrowResult.DieCameUp 10), (Just (Recipient.ToPlayer (PlayerId.MkPlayerId 2)), ThrowResult.CoinCameUp CoinFace.Tails)])
      " {\"thrower\":1,\"results\":[[null,{\"type\":\"DieCameUp\",\"value\":10}],[{\"type\":\"ToPlayer\",\"value\":2},{\"type\":\"CoinCameUp\",\"value\":\"Tails\"}]]} "
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s ThrownBeside.codec
