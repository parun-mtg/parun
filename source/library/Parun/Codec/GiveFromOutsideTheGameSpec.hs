{-# LANGUAGE Safe #-}

module Parun.Codec.GiveFromOutsideTheGameSpec where

import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.GiveFromOutsideTheGame as GiveFromOutsideTheGame
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.GiveFromOutsideTheGame as GiveFromOutsideTheGame
import qualified Parun.Types.SlotName as SlotName

spec :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> n ()
spec s =
  Spec.describe s "Parun.Codec.GiveFromOutsideTheGame"
    . Spec.it
      s
      "MkGiveFromOutsideTheGame"
      CommonSpec.assertCodec
      s
      GiveFromOutsideTheGame.codec
      ( GiveFromOutsideTheGame.MkGiveFromOutsideTheGame
          { GiveFromOutsideTheGame.filter = Filter.HasCardType CardType.Creature,
            GiveFromOutsideTheGame.player = SlotName.MkSlotName (Text.pack "recipient"),
            GiveFromOutsideTheGame.slot = SlotName.MkSlotName (Text.pack "gift")
          }
      )
      " {\"filter\":{\"type\":\"HasCardType\",\"value\":\"Creature\"},\"player\":\"recipient\",\"slot\":\"gift\"} "
