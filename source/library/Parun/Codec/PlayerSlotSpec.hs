{-# LANGUAGE Safe #-}

module Parun.Codec.PlayerSlotSpec where

import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.PlayerSlot as PlayerSlot
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.PlayerSlot as PlayerSlot
import qualified Parun.Types.SlotName as SlotName

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.PlayerSlot" $ do
  Spec.it s "MkPlayerSlot, each opponent (Riptide Gearhulk)" $
    CommonSpec.assertCodec
      s
      PlayerSlot.codec
      ( PlayerSlot.MkPlayerSlot
          { PlayerSlot.players = PlayerRelation.Opponent,
            PlayerSlot.slot = SlotName.MkSlotName (Text.pack "thatPlayer")
          }
      )
      " {\"players\":\"Opponent\",\"slot\":\"thatPlayer\"} "
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s PlayerSlot.codec
