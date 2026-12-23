{-# LANGUAGE Safe #-}

module Parun.Codec.AffectedPlayersSpec where

import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.AffectedPlayers as AffectedPlayers
import qualified Parun.Codec.PlayerId as PlayerId
import qualified Parun.Codec.PlayerRef as PlayerRef
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.AffectedPlayers as AffectedPlayers
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.PlayerScope as PlayerScope
import qualified Parun.Types.SlotName as SlotName

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.AffectedPlayers" $ do
  Spec.it s "Scoped" $
    CommonSpec.assertCodec
      s
      (AffectedPlayers.codec PlayerRef.codec)
      (AffectedPlayers.Scoped (PlayerScope.Related PlayerRelation.Opponent))
      " {\"type\":\"Scoped\",\"value\":{\"type\":\"Opponent\"}} "
  Spec.it s "Named" $
    CommonSpec.assertCodec
      s
      (AffectedPlayers.codec PlayerRef.codec)
      (AffectedPlayers.Named (PlayerRef.InSlot (SlotName.MkSlotName (Text.pack "target"))))
      " {\"type\":\"Named\",\"value\":{\"type\":\"InSlot\",\"value\":\"target\"}} "
  Spec.it s "AllBut" $
    CommonSpec.assertCodec
      s
      (AffectedPlayers.codec PlayerRef.codec)
      (AffectedPlayers.AllBut (PlayerRef.InSlot (SlotName.MkSlotName (Text.pack "champion"))))
      " {\"type\":\"AllBut\",\"value\":{\"type\":\"InSlot\",\"value\":\"champion\"}} "
  Spec.it s "AllBut at a seat rather than a reference" $
    CommonSpec.assertCodec
      s
      (AffectedPlayers.codec PlayerId.codec)
      (AffectedPlayers.AllBut (PlayerId.MkPlayerId 2))
      " {\"type\":\"AllBut\",\"value\":2} "
  -- The other instantiation, which Parun.Types.ActivePlayerEffect holds: the same
  -- two tags, with the seat the reference answered in place of the reference.
  Spec.it s "Named at a seat rather than a reference" $
    CommonSpec.assertCodec
      s
      (AffectedPlayers.codec PlayerId.codec)
      (AffectedPlayers.Named (PlayerId.MkPlayerId 2))
      " {\"type\":\"Named\",\"value\":2} "
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s (AffectedPlayers.codec PlayerRef.codec)
