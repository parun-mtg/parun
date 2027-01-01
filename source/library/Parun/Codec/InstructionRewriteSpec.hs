{-# LANGUAGE Safe #-}

module Parun.Codec.InstructionRewriteSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.InstructionRewrite as InstructionRewrite
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.CounterKind as CounterKind
import qualified Parun.Types.CountersInstead as CountersInstead
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.InstructionRewrite as InstructionRewrite
import qualified Parun.Types.PlayerInstruction as PlayerInstruction
import qualified Parun.Types.Scaling as Scaling

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.InstructionRewrite" $ do
  -- Bruvac the Grandiloquent's "they mill twice that many cards instead".
  Spec.it s "Scaled" $
    CommonSpec.assertCodec
      s
      InstructionRewrite.codec
      (InstructionRewrite.Scaled (Scaling.Multiply 2))
      " {\"type\":\"Scaled\",\"value\":{\"type\":\"Multiply\",\"value\":2}} "
  -- Eligeth, Crossroads Augur's "draw that many cards instead".
  Spec.it s "DrawInstead" $
    CommonSpec.assertCodec
      s
      InstructionRewrite.codec
      InstructionRewrite.DrawInstead
      " {\"type\":\"DrawInstead\"} "
  -- Pokey, the Scallywagg's "you may instead roll a d20".
  Spec.it s "RollD20Instead" $
    CommonSpec.assertCodec
      s
      InstructionRewrite.codec
      InstructionRewrite.RollD20Instead
      " {\"type\":\"RollD20Instead\"} "
  -- Leader, Super-Genius's "instead you draw a card, then that creature connives".
  Spec.it s "PerformFirst" $
    CommonSpec.assertCodec
      s
      InstructionRewrite.codec
      (InstructionRewrite.PerformFirst PlayerInstruction.DrawCards)
      " {\"type\":\"PerformFirst\",\"value\":\"DrawCards\"} "
  -- Plots That Span Centuries' "set three schemes in motion instead".
  Spec.it s "SetTo" $
    CommonSpec.assertCodec
      s
      InstructionRewrite.codec
      (InstructionRewrite.SetTo 3)
      " {\"type\":\"SetTo\",\"value\":3} "
  -- Retriever Phoenix's "you may instead return this card to the battlefield".
  Spec.it s "ReturnSourceInstead" $
    CommonSpec.assertCodec
      s
      InstructionRewrite.codec
      InstructionRewrite.ReturnSourceInstead
      " {\"type\":\"ReturnSourceInstead\"} "
  -- Remnants of Beleren's "put that many loyalty counters on a Jace you control".
  Spec.it s "PutCountersInstead" $
    CommonSpec.assertCodec
      s
      InstructionRewrite.codec
      (InstructionRewrite.PutCountersInstead (CountersInstead.MkCountersInstead CounterKind.Loyalty Filter.IsSource))
      " {\"type\":\"PutCountersInstead\",\"value\":{\"kind\":{\"type\":\"Loyalty\"},\"filter\":{\"type\":\"IsSource\"}}} "
