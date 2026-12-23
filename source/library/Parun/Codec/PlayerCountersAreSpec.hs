{-# LANGUAGE Safe #-}

module Parun.Codec.PlayerCountersAreSpec where

import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.PlayerCountersAre as PlayerCountersAre
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.Label as Label.Type
import qualified Parun.Types.PlayerCounterKind as PlayerCounterKind.Type
import qualified Parun.Types.PlayerCountersAre as PlayerCountersAre.Type

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.PlayerCountersAre" $ do
  Spec.it s "a player, a kind and a count" $
    CommonSpec.assertCodec s PlayerCountersAre.codec (PlayerCountersAre.Type.MkPlayerCountersAre (Label.Type.MkLabel (Text.pack "bob")) PlayerCounterKind.Type.Poison 3) " {\"player\":\"bob\",\"kind\":\"Poison\",\"count\":3} "
  Spec.it s "has a schema" $
    CommonSpec.assertHasSchema s PlayerCountersAre.codec
