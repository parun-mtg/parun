{-# LANGUAGE Safe #-}

module Parun.Codec.ChoosePlayerAtRandomSpec where

import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.ChoosePlayerAtRandom as ChoosePlayerAtRandom
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.AttackedDuring as AttackedDuring
import qualified Parun.Types.ChoosePlayerAtRandom as ChoosePlayerAtRandom
import qualified Parun.Types.Condition as Condition
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.PlayerScope as PlayerScope
import qualified Parun.Types.SlotName as SlotName

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.ChoosePlayerAtRandom" $ do
  -- The two printed sentences, so the pair catches a codec that read the scope
  -- off anything but the wire.
  Spec.it s "MkChoosePlayerAtRandom, an opponent (Ruhan of the Fomori)" $
    CommonSpec.assertCodec
      s
      ChoosePlayerAtRandom.codec
      ( ChoosePlayerAtRandom.MkChoosePlayerAtRandom
          { ChoosePlayerAtRandom.scope = PlayerScope.Related PlayerRelation.Opponent,
            ChoosePlayerAtRandom.slot = SlotName.MkSlotName (Text.pack "opponent"),
            ChoosePlayerAtRandom.excluding = Nothing,
            ChoosePlayerAtRandom.whose = Nothing
          }
      )
      " {\"scope\":{\"type\":\"Opponent\"},\"slot\":\"opponent\"} "
  Spec.it s "MkChoosePlayerAtRandom, a player (Strax, Sontaran Nurse)" $
    CommonSpec.assertCodec
      s
      ChoosePlayerAtRandom.codec
      ( ChoosePlayerAtRandom.MkChoosePlayerAtRandom
          { ChoosePlayerAtRandom.scope = PlayerScope.Related PlayerRelation.AnyPlayer,
            ChoosePlayerAtRandom.slot = SlotName.MkSlotName (Text.pack "chosen"),
            ChoosePlayerAtRandom.excluding = Nothing,
            ChoosePlayerAtRandom.whose = Nothing
          }
      )
      " {\"scope\":{\"type\":\"AnyPlayer\"},\"slot\":\"chosen\"} "
  Spec.it s "MkChoosePlayerAtRandom, leaving players out (Territorial Hellkite)" $
    CommonSpec.assertCodec
      s
      ChoosePlayerAtRandom.codec
      ( ChoosePlayerAtRandom.MkChoosePlayerAtRandom
          { ChoosePlayerAtRandom.scope = PlayerScope.Related PlayerRelation.Opponent,
            ChoosePlayerAtRandom.slot = SlotName.MkSlotName (Text.pack "opponent"),
            ChoosePlayerAtRandom.excluding = Just (PlayerRef.AttackedByBound (Just AttackedDuring.TheirLastCombat) (SlotName.MkSlotName (Text.pack "self"))),
            ChoosePlayerAtRandom.whose = Nothing
          }
      )
      " {\"scope\":{\"type\":\"Opponent\"},\"slot\":\"opponent\",\"excluding\":{\"type\":\"AttackedLastCombatByBound\",\"value\":\"self\"}} "
  Spec.it s "MkChoosePlayerAtRandom, among the players a condition holds for" $
    CommonSpec.assertCodec
      s
      ChoosePlayerAtRandom.codec
      ( ChoosePlayerAtRandom.MkChoosePlayerAtRandom
          { ChoosePlayerAtRandom.scope = PlayerScope.Related PlayerRelation.AnyPlayer,
            ChoosePlayerAtRandom.slot = SlotName.MkSlotName (Text.pack "chosen"),
            ChoosePlayerAtRandom.excluding = Nothing,
            ChoosePlayerAtRandom.whose = Just (Condition.Any [])
          }
      )
      " {\"scope\":{\"type\":\"AnyPlayer\"},\"slot\":\"chosen\",\"whose\":{\"type\":\"Any\",\"value\":[]}} "
