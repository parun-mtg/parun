{-# LANGUAGE Safe #-}

module Parun.Codec.MoveManaSpec where

import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.MoveMana as MoveMana
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.MoveMana as MoveMana
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.SlotName as SlotName

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.MoveMana" $ do
  -- CR 106.13: the loser and the gainer, spelled the same way -- Drain Power's
  -- "that player loses all unspent mana and you add the mana lost this way".
  Spec.it s "MkMoveMana, both keys" $
    CommonSpec.assertCodec
      s
      MoveMana.codec
      ( MoveMana.MkMoveMana
          { MoveMana.from = PlayerRef.InSlot (SlotName.MkSlotName (Text.pack "target")),
            MoveMana.to = Just (PlayerRef.Relative PlayerRelation.You),
            MoveMana.tally = Nothing
          }
      )
      " {\"from\":{\"type\":\"InSlot\",\"value\":\"target\"},\"to\":{\"type\":\"Relative\",\"value\":\"You\"}} "
  -- CR 106.4: Mana Short's "that player loses all unspent mana", no one adding it.
  Spec.it s "MkMoveMana, no to" $
    CommonSpec.assertCodec
      s
      MoveMana.codec
      ( MoveMana.MkMoveMana
          { MoveMana.from = PlayerRef.InSlot (SlotName.MkSlotName (Text.pack "target")),
            MoveMana.to = Nothing,
            MoveMana.tally = Nothing
          }
      )
      " {\"from\":{\"type\":\"InSlot\",\"value\":\"target\"}} "
  -- Pygmy Hippo's "the amount of mana that player lost this way".
  Spec.it s "MkMoveMana, a tally" $
    CommonSpec.assertCodec
      s
      MoveMana.codec
      ( MoveMana.MkMoveMana
          { MoveMana.from = PlayerRef.InSlot (SlotName.MkSlotName (Text.pack "thatPlayer")),
            MoveMana.to = Nothing,
            MoveMana.tally = Just (SlotName.MkSlotName (Text.pack "lost"))
          }
      )
      " {\"from\":{\"type\":\"InSlot\",\"value\":\"thatPlayer\"},\"tally\":\"lost\"} "
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s MoveMana.codec
