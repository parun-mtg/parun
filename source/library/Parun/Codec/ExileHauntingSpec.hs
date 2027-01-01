{-# LANGUAGE Safe #-}

module Parun.Codec.ExileHauntingSpec where

import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.ExileHaunting as ExileHaunting
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.ExileHaunting as ExileHaunting
import qualified Parun.Types.MoveDuration as MoveDuration
import qualified Parun.Types.SlotName as SlotName

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.ExileHaunting" $ do
  -- CR 702.55's haunt. Both slots are a SlotName, so the fixture names them
  -- differently on purpose: only an asymmetric case catches a codec that
  -- exiled the wrong object and haunted the wrong one.
  Spec.it s "MkExileHaunting, both keys" $
    CommonSpec.assertCodec
      s
      ExileHaunting.codec
      ( ExileHaunting.MkExileHaunting
          { ExileHaunting.card = SlotName.MkSlotName (Text.pack "haunter"),
            ExileHaunting.host = SlotName.MkSlotName (Text.pack "haunted"),
            ExileHaunting.duration = Nothing
          }
      )
      " {\"card\":\"haunter\",\"host\":\"haunted\"} "
  -- CR 610.3: Kaya, Ghost Haunter's "for as long as that creature remains".
  Spec.it s "MkExileHaunting with a duration" $
    CommonSpec.assertCodec
      s
      ExileHaunting.codec
      ( ExileHaunting.MkExileHaunting
          { ExileHaunting.card = SlotName.MkSlotName (Text.pack "self"),
            ExileHaunting.host = SlotName.MkSlotName (Text.pack "target"),
            ExileHaunting.duration = Just (MoveDuration.UntilLeavesTheBattlefield (Just (SlotName.MkSlotName (Text.pack "target"))))
          }
      )
      " {\"card\":\"self\",\"host\":\"target\",\"duration\":{\"type\":\"UntilLeavesTheBattlefield\",\"value\":\"target\"}} "
