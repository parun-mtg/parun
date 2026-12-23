{-# LANGUAGE Safe #-}

module Parun.Codec.PlaysLandSpec where

import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.PlaysLand as PlaysLand
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.PlaysLand as PlaysLand
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.Zone as Zone

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.PlaysLand" $ do
  -- Urianger Augurelt's "whenever you play a land from exile".
  Spec.it s "MkPlaysLand, every key" $
    CommonSpec.assertCodec
      s
      PlaysLand.codec
      ( PlaysLand.MkPlaysLand
          { PlaysLand.player = PlayerRelation.You,
            PlaysLand.from = Just Zone.Exile,
            PlaysLand.filter = Filter.IsBound (SlotName.MkSlotName (Text.pack "exiled")),
            PlaysLand.thisWay = True
          }
      )
      " {\"player\":\"You\",\"from\":\"Exile\",\"filter\":{\"type\":\"IsBound\",\"value\":\"exiled\"},\"thisWay\":true} "
  -- Fastbond's "whenever you play a land": no zone, so no key.
  Spec.it s "MkPlaysLand, from any zone" $
    CommonSpec.assertCodec
      s
      PlaysLand.codec
      (PlaysLand.MkPlaysLand {PlaysLand.player = PlayerRelation.You, PlaysLand.from = Nothing, PlaysLand.filter = Filter.And [], PlaysLand.thisWay = False})
      " {\"player\":\"You\",\"filter\":{\"type\":\"And\",\"value\":[]}} "
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s PlaysLand.codec
