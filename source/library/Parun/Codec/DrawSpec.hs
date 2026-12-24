{-# LANGUAGE Safe #-}

module Parun.Codec.DrawSpec where

import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.Draw as Draw
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.Draw as Draw
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.SlotName as SlotName

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.Draw" $ do
  -- A draw nothing looks back at omits the slot key; one that does writes it.
  Spec.it s "MkDraw, no slot: the key is omitted" $
    CommonSpec.assertCodec
      s
      Draw.codec
      (Draw.MkDraw (PlayerRef.Relative PlayerRelation.You) (Quantity.Literal 2) Nothing Nothing Nothing Nothing)
      " {\"player\":{\"type\":\"Relative\",\"value\":\"You\"},\"quantity\":{\"type\":\"Literal\",\"value\":2}} "
  Spec.it s "MkDraw, CR 121.1's drawn card remembered: the key is written" $
    CommonSpec.assertCodec
      s
      Draw.codec
      ( Draw.MkDraw
          (PlayerRef.Relative PlayerRelation.You)
          (Quantity.Literal 1)
          (Just (SlotName.MkSlotName (Text.pack "drawn")))
          Nothing
          Nothing
          Nothing
      )
      " {\"player\":{\"type\":\"Relative\",\"value\":\"You\"},\"quantity\":{\"type\":\"Literal\",\"value\":1},\"slot\":\"drawn\"} "
  Spec.it s "MkDraw, the players who drew remembered: the key is written" $
    CommonSpec.assertCodec
      s
      Draw.codec
      ( Draw.MkDraw
          (PlayerRef.Relative PlayerRelation.Opponent)
          (Quantity.Literal 1)
          Nothing
          (Just (SlotName.MkSlotName (Text.pack "drew")))
          Nothing
          Nothing
      )
      " {\"drawers\":\"drew\",\"player\":{\"type\":\"Relative\",\"value\":\"Opponent\"},\"quantity\":{\"type\":\"Literal\",\"value\":1}} "
  Spec.it s "MkDraw, every card drawn this way remembered: the key is written" $
    CommonSpec.assertCodec
      s
      Draw.codec
      ( Draw.MkDraw
          (PlayerRef.Relative PlayerRelation.You)
          (Quantity.Literal 1)
          Nothing
          Nothing
          (Just (SlotName.MkSlotName (Text.pack "drawn")))
          Nothing
      )
      " {\"counted\":\"drawn\",\"player\":{\"type\":\"Relative\",\"value\":\"You\"},\"quantity\":{\"type\":\"Literal\",\"value\":1}} "
  Spec.it s "MkDraw, a resized instruction's cards remembered: the key is written" $
    CommonSpec.assertCodec
      s
      Draw.codec
      ( Draw.MkDraw
          (PlayerRef.Relative PlayerRelation.You)
          (Quantity.Literal 3)
          Nothing
          Nothing
          Nothing
          (Just (SlotName.MkSlotName (Text.pack "drawn")))
      )
      " {\"among\":\"drawn\",\"player\":{\"type\":\"Relative\",\"value\":\"You\"},\"quantity\":{\"type\":\"Literal\",\"value\":3}} "
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s Draw.codec
