{-# LANGUAGE Safe #-}

module Parun.Codec.UntapHoldSpec where

import Data.List.NonEmpty (NonEmpty ((:|)))
import qualified GHC.Stack as Stack
import qualified Parun.Codec.UntapHold as UntapHold
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.CounterKind as CounterKind
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.UntapHold as UntapHold

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.UntapHold" $ do
  Spec.it s "Forbidden" $
    CommonSpec.assertCodec
      s
      UntapHold.codec
      UntapHold.Forbidden
      " {\"type\":\"Forbidden\"} "
  Spec.it s "Elective" $
    CommonSpec.assertCodec
      s
      UntapHold.codec
      (UntapHold.Elective Nothing)
      " {\"type\":\"Elective\"} "
  Spec.it s "Elective with a counter" $
    CommonSpec.assertCodec
      s
      UntapHold.codec
      (UntapHold.Elective (Just CounterKind.Time))
      " {\"type\":\"Elective\",\"value\":{\"type\":\"Time\"}} "
  Spec.it s "AtMost" $
    CommonSpec.assertCodec
      s
      UntapHold.codec
      (UntapHold.AtMost 2)
      " {\"type\":\"AtMost\",\"value\":2} "
  Spec.it s "DuringOthersSteps" $
    CommonSpec.assertCodec
      s
      UntapHold.codec
      (UntapHold.DuringOthersSteps PlayerRelation.Opponent)
      " {\"type\":\"DuringOthersSteps\",\"value\":\"Opponent\"} "
  Spec.it s "OfChosenType" $
    CommonSpec.assertCodec
      s
      UntapHold.codec
      (UntapHold.OfChosenType (CardType.Artifact :| [CardType.Land]))
      " {\"type\":\"OfChosenType\",\"value\":[\"Artifact\",\"Land\"]} "
  Spec.it s "Never" $
    CommonSpec.assertCodec
      s
      UntapHold.codec
      UntapHold.Never
      " {\"type\":\"Never\"} "
