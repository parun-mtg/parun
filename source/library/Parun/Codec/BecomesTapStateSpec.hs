{-# LANGUAGE Safe #-}

module Parun.Codec.BecomesTapStateSpec where

import qualified Data.Either as Either
import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.BecomesTapState as BecomesTapState
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.ActingPermanent as ActingPermanent
import qualified Parun.Types.Batching as Batching
import qualified Parun.Types.BecomesTapState as BecomesTapState
import qualified Parun.Types.BeginningStep as BeginningStep
import qualified Parun.Types.Condition as Condition
import qualified Parun.Types.ControllerRelation as ControllerRelation
import qualified Parun.Types.DuringPhase as DuringPhase
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.Holder as Holder
import qualified Parun.Types.KeywordFamily as KeywordFamily
import qualified Parun.Types.Phase as Phase
import qualified Parun.Types.PhaseSelector as PhaseSelector
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.TapCause as TapCause
import qualified Parun.Types.TapState as TapState
import qualified Parun.Types.TurnScope as TurnScope

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.BecomesTapState" $ do
  Spec.it s "MkBecomesTapState, both keys" $
    CommonSpec.assertCodec
      s
      BecomesTapState.codec
      ( BecomesTapState.MkBecomesTapState
          { BecomesTapState.status = TapState.Untapped,
            BecomesTapState.actor = ActingPermanent.Matching (Filter.HeldBy Holder.Controller (ControllerRelation.Related PlayerRelation.You)),
            BecomesTapState.batching = Batching.EachOccurrence,
            BecomesTapState.paying = Nothing,
            BecomesTapState.tapper = Nothing,
            BecomesTapState.cause = Nothing,
            BecomesTapState.while = Nothing
          }
      )
      " {\"actor\":{\"type\":\"Matching\",\"value\":{\"type\":\"HeldBy\",\"value\":{\"holder\":\"Controller\",\"relation\":\"You\"}}},\"status\":\"Untapped\"} "
  -- Deeproot Pilgrimage's "one or more", the batching key written.
  Spec.it s "MkBecomesTapState, a batch" $
    CommonSpec.assertCodec
      s
      BecomesTapState.codec
      (BecomesTapState.MkBecomesTapState TapState.Tapped (ActingPermanent.Matching (Filter.Not Filter.IsToken)) Batching.OneOrMore Nothing Nothing Nothing Nothing)
      " {\"actor\":{\"type\":\"Matching\",\"value\":{\"type\":\"Not\",\"value\":{\"type\":\"IsToken\"}}},\"status\":\"Tapped\",\"batching\":\"OneOrMore\"} "
  -- Agent Maria Hill's "to pay a teamwork cost", the paying key written.
  Spec.it s "MkBecomesTapState, paying a keyword's cost" $
    CommonSpec.assertCodec
      s
      BecomesTapState.codec
      (BecomesTapState.MkBecomesTapState TapState.Tapped ActingPermanent.Self Batching.EachOccurrence (Just KeywordFamily.Teamwork) Nothing Nothing Nothing)
      " {\"actor\":{\"type\":\"Self\"},\"status\":\"Tapped\",\"paying\":\"Teamwork\"} "
  -- The Ninth Doctor's "during your untap step", the while key written.
  Spec.it s "MkBecomesTapState, while a condition holds" $
    CommonSpec.assertCodec
      s
      BecomesTapState.codec
      (BecomesTapState.MkBecomesTapState TapState.Untapped ActingPermanent.Self Batching.EachOccurrence Nothing Nothing Nothing (Just (Condition.During (DuringPhase.MkDuringPhase (PhaseSelector.Step (Phase.Beginning BeginningStep.Untap)) (TurnScope.PlayersTurn (PlayerRef.Relative PlayerRelation.You))))))
      " {\"actor\":{\"type\":\"Self\"},\"status\":\"Untapped\",\"while\":{\"type\":\"During\",\"value\":{\"window\":{\"type\":\"Step\",\"value\":{\"type\":\"Beginning\",\"value\":\"Untap\"}},\"scope\":{\"type\":\"PlayersTurn\",\"value\":{\"type\":\"Relative\",\"value\":\"You\"}}}}} "
  -- Hylda of the Icy Crown's "whenever you tap".
  Spec.it s "MkBecomesTapState, a tapper" $
    CommonSpec.assertCodec
      s
      BecomesTapState.codec
      (BecomesTapState.MkBecomesTapState TapState.Tapped (ActingPermanent.Matching Filter.IsToken) Batching.EachOccurrence Nothing (Just PlayerRelation.You) Nothing Nothing)
      " {\"actor\":{\"type\":\"Matching\",\"value\":{\"type\":\"IsToken\"}},\"status\":\"Tapped\",\"tapper\":\"You\"} "
  -- Ham Sandwich's "whenever you untap".
  Spec.it s "MkBecomesTapState, a tapper beside an untap" $
    CommonSpec.assertCodec
      s
      BecomesTapState.codec
      (BecomesTapState.MkBecomesTapState TapState.Untapped ActingPermanent.Self Batching.EachOccurrence Nothing (Just PlayerRelation.You) Nothing Nothing)
      " {\"actor\":{\"type\":\"Self\"},\"status\":\"Untapped\",\"tapper\":\"You\"} "
  -- Verity Circle's "if it isn't being declared as an attacker".
  Spec.it s "MkBecomesTapState, a cause" $
    CommonSpec.assertCodec
      s
      BecomesTapState.codec
      (BecomesTapState.MkBecomesTapState TapState.Tapped (ActingPermanent.Matching Filter.IsToken) Batching.EachOccurrence Nothing Nothing (Just TapCause.OtherTap) Nothing)
      " {\"actor\":{\"type\":\"Matching\",\"value\":{\"type\":\"IsToken\"}},\"status\":\"Tapped\",\"cause\":\"OtherTap\"} "
  Spec.it s "rejects a cause naming the attack declaration" $
    Spec.assertBool
      s
      (Either.isLeft (Codec.decode BecomesTapState.codec =<< Common.parse (Text.pack "{\"actor\":{\"type\":\"Self\"},\"status\":\"Tapped\",\"cause\":\"DeclaredAsAttacker\"}")))
      "expected a decode failure"
  Spec.it s "rejects a cause beside an untap" $
    Spec.assertBool
      s
      (Either.isLeft (Codec.decode BecomesTapState.codec =<< Common.parse (Text.pack "{\"actor\":{\"type\":\"Self\"},\"status\":\"Untapped\",\"cause\":\"OtherTap\"}")))
      "expected a decode failure"
  Spec.it s "rejects a cause beside a paying keyword" $
    Spec.assertBool
      s
      (Either.isLeft (Codec.decode BecomesTapState.codec =<< Common.parse (Text.pack "{\"actor\":{\"type\":\"Self\"},\"status\":\"Tapped\",\"paying\":\"Teamwork\",\"cause\":\"OtherTap\"}")))
      "expected a decode failure"
  Spec.it s "rejects a cause beside a tapper" $
    Spec.assertBool
      s
      (Either.isLeft (Codec.decode BecomesTapState.codec =<< Common.parse (Text.pack "{\"actor\":{\"type\":\"Self\"},\"status\":\"Tapped\",\"tapper\":\"You\",\"cause\":\"OtherTap\"}")))
      "expected a decode failure"
  Spec.it s "rejects a tapper beside a paying keyword" $
    Spec.assertBool
      s
      (Either.isLeft (Codec.decode BecomesTapState.codec =<< Common.parse (Text.pack "{\"actor\":{\"type\":\"Self\"},\"status\":\"Tapped\",\"paying\":\"Teamwork\",\"tapper\":\"You\"}")))
      "expected a decode failure"
