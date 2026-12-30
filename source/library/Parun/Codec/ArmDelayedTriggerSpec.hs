{-# LANGUAGE Safe #-}

module Parun.Codec.ArmDelayedTriggerSpec where

import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.ArmDelayedTrigger as ArmDelayedTrigger
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.AbilityName as AbilityName
import qualified Parun.Types.ArmDelayedTrigger as ArmDelayedTrigger
import qualified Parun.Types.Boon as Boon
import qualified Parun.Types.Duration as Duration
import qualified Parun.Types.Onset as Onset
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.SlotName as SlotName

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.ArmDelayedTrigger" $ do
  -- CR 603.7a/603.7b: both halves of the envelope at their default, which is
  -- Tidal Wave's shape and by far the common one.
  Spec.it s "MkArmDelayedTrigger, both defaults elided" $
    CommonSpec.assertCodec
      s
      (ArmDelayedTrigger.codec Common.text)
      ( ArmDelayedTrigger.MkArmDelayedTrigger
          { ArmDelayedTrigger.name = AbilityName.MkAbilityName (Text.pack "sacrifice it"),
            ArmDelayedTrigger.onset = Onset.Immediately,
            ArmDelayedTrigger.duration = Nothing,
            ArmDelayedTrigger.ability = Nothing,
            ArmDelayedTrigger.boon = Nothing
          }
      )
      " {\"name\":\"sacrifice it\"} "
  -- CR 603.7b's stated duration alone -- Full Throttle's "this turn".
  Spec.it s "MkArmDelayedTrigger, duration alone" $
    CommonSpec.assertCodec
      s
      (ArmDelayedTrigger.codec Common.text)
      ( ArmDelayedTrigger.MkArmDelayedTrigger
          { ArmDelayedTrigger.name = AbilityName.MkAbilityName (Text.pack "each combat"),
            ArmDelayedTrigger.onset = Onset.Immediately,
            ArmDelayedTrigger.duration = Just Duration.UntilEndOfTurn,
            ArmDelayedTrigger.ability = Nothing,
            ArmDelayedTrigger.boon = Nothing
          }
      )
      " {\"name\":\"each combat\",\"duration\":{\"type\":\"UntilEndOfTurn\"}} "
  -- Meandering Towershell's "on your next turn": the onset alone.
  Spec.it s "MkArmDelayedTrigger, onset alone" $
    CommonSpec.assertCodec
      s
      (ArmDelayedTrigger.codec Common.text)
      ( ArmDelayedTrigger.MkArmDelayedTrigger
          { ArmDelayedTrigger.name = AbilityName.MkAbilityName (Text.pack "return it"),
            ArmDelayedTrigger.onset = Onset.FromNextTurnOf (Just (PlayerRef.Relative PlayerRelation.You)),
            ArmDelayedTrigger.duration = Nothing,
            ArmDelayedTrigger.ability = Nothing,
            ArmDelayedTrigger.boon = Nothing
          }
      )
      " {\"name\":\"return it\",\"onset\":{\"type\":\"FromNextTurnOf\",\"value\":{\"type\":\"Relative\",\"value\":\"You\"}}} "
  -- CR 603.7a: the declaration carried by the arm itself, Splinter Twin's quoted
  -- "Exile that token at the beginning of the next end step".
  Spec.it s "MkArmDelayedTrigger, carried ability" $
    CommonSpec.assertCodec
      s
      (ArmDelayedTrigger.codec Common.text)
      ( ArmDelayedTrigger.MkArmDelayedTrigger
          { ArmDelayedTrigger.name = AbilityName.MkAbilityName (Text.pack "exile that token"),
            ArmDelayedTrigger.onset = Onset.Immediately,
            ArmDelayedTrigger.duration = Nothing,
            ArmDelayedTrigger.ability = Just (Text.pack "at end step"),
            ArmDelayedTrigger.boon = Nothing
          }
      )
      " {\"name\":\"exile that token\",\"ability\":\"at end step\"} "
  -- Loch Larent's "Target opponent gets a one-time boon".
  Spec.it s "MkArmDelayedTrigger, boon alone" $
    CommonSpec.assertCodec
      s
      (ArmDelayedTrigger.codec Common.text)
      ( ArmDelayedTrigger.MkArmDelayedTrigger
          { ArmDelayedTrigger.name = AbilityName.MkAbilityName (Text.pack "boon"),
            ArmDelayedTrigger.onset = Onset.Immediately,
            ArmDelayedTrigger.duration = Nothing,
            ArmDelayedTrigger.ability = Nothing,
            ArmDelayedTrigger.boon = Just (Boon.MkBoon (PlayerRef.InSlot (SlotName.MkSlotName (Text.pack "target"))) 1)
          }
      )
      " {\"name\":\"boon\",\"boon\":{\"player\":{\"type\":\"InSlot\",\"value\":\"target\"}}} "

  -- A boon that triggers twice.
  Spec.it s "MkArmDelayedTrigger, boon of two uses" $
    CommonSpec.assertCodec
      s
      (ArmDelayedTrigger.codec Common.text)
      ( ArmDelayedTrigger.MkArmDelayedTrigger
          { ArmDelayedTrigger.name = AbilityName.MkAbilityName (Text.pack "boon"),
            ArmDelayedTrigger.onset = Onset.Immediately,
            ArmDelayedTrigger.duration = Nothing,
            ArmDelayedTrigger.ability = Nothing,
            ArmDelayedTrigger.boon = Just (Boon.MkBoon (PlayerRef.InSlot (SlotName.MkSlotName (Text.pack "target"))) 2)
          }
      )
      " {\"name\":\"boon\",\"boon\":{\"player\":{\"type\":\"InSlot\",\"value\":\"target\"},\"uses\":2}} "
