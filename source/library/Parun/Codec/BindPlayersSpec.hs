{-# LANGUAGE Safe #-}

module Parun.Codec.BindPlayersSpec where

import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.BindPlayers as BindPlayers
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.BindPlayers as BindPlayers
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.SlotName as SlotName

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.BindPlayers" $ do
  Spec.it s "round-trips" $
    CommonSpec.assertCodec
      s
      BindPlayers.codec
      (BindPlayers.MkBindPlayers {BindPlayers.players = PlayerRef.Relative PlayerRelation.AnyPlayer, BindPlayers.slot = SlotName.MkSlotName (Text.pack "contenders")})
      " {\"players\":{\"type\":\"Relative\",\"value\":\"AnyPlayer\"},\"slot\":\"contenders\"} "
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s BindPlayers.codec
