{-# LANGUAGE Safe #-}

module Parun.Codec.AimedPlayersSpec where

import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.AimedPlayers as AimedPlayers
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.AimedPlayers as AimedPlayers
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.PlayerScope as PlayerScope
import qualified Parun.Types.SlotName as SlotName

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.AimedPlayers" $ do
  Spec.it s "Scoped" $
    CommonSpec.assertCodec
      s
      AimedPlayers.codec
      (AimedPlayers.Scoped (PlayerScope.Related PlayerRelation.You))
      " {\"type\":\"Scoped\",\"value\":{\"type\":\"You\"}} "
  Spec.it s "EachInSlot" $
    CommonSpec.assertCodec
      s
      AimedPlayers.codec
      (AimedPlayers.EachInSlot (SlotName.MkSlotName (Text.pack "highest")))
      " {\"type\":\"EachInSlot\",\"value\":\"highest\"} "
  -- Runtime-only, and round-tripped because the codec is total.
  Spec.it s "BoundPlayer" $
    CommonSpec.assertCodec
      s
      AimedPlayers.codec
      (AimedPlayers.BoundPlayer (PlayerId.MkPlayerId 2))
      " {\"type\":\"BoundPlayer\",\"value\":2} "
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s AimedPlayers.codec
