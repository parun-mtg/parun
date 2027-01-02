{-# LANGUAGE Safe #-}

module Parun.Codec.PermanentActsTriggerSpec where

import qualified Data.Either as Either
import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.PermanentActsTrigger as PermanentActsTrigger
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.AbilityName as AbilityName
import qualified Parun.Types.ActingPermanent as ActingPermanent
import qualified Parun.Types.Batching as Batching
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.PermanentActed as PermanentActed
import qualified Parun.Types.PermanentAction as PermanentAction
import qualified Parun.Types.PermanentActsTrigger as PermanentActsTrigger
import qualified Parun.Types.PlayerRelation as PlayerRelation

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.PermanentActsTrigger" $ do
  -- Teferi's Imp: each occurrence writes no batching key.
  Spec.it s "writes no batching for EachOccurrence" $
    CommonSpec.assertCodec
      s
      PermanentActsTrigger.codec
      (PermanentActsTrigger.MkPermanentActsTrigger (PermanentActed.MkPermanentActed PermanentAction.PhaseOut ActingPermanent.Self Nothing () Nothing Nothing) Batching.EachOccurrence)
      " {\"action\":\"PhaseOut\",\"permanent\":{\"type\":\"Self\"}} "
  -- The War Doctor: one or more other permanents.
  Spec.it s "round-trips OneOrMore" $
    CommonSpec.assertCodec
      s
      PermanentActsTrigger.codec
      (PermanentActsTrigger.MkPermanentActsTrigger (PermanentActed.MkPermanentActed PermanentAction.PhaseOut (ActingPermanent.Matching (Filter.Not Filter.IsSource)) Nothing () Nothing Nothing) Batching.OneOrMore)
      " {\"action\":\"PhaseOut\",\"permanent\":{\"type\":\"Matching\",\"value\":{\"type\":\"Not\",\"value\":{\"type\":\"IsSource\"}}},\"batching\":\"OneOrMore\"} "
  -- Nicanzil, Current Conductor: the revealed card's Filter survives the trip.
  Spec.it s "round-trips a revealed-card Filter" $
    CommonSpec.assertCodec
      s
      PermanentActsTrigger.codec
      (PermanentActsTrigger.MkPermanentActsTrigger (PermanentActed.MkPermanentActed PermanentAction.Explore ActingPermanent.Self (Just (Filter.HasCardType CardType.Land)) () Nothing Nothing) Batching.EachOccurrence)
      " {\"action\":\"Explore\",\"permanent\":{\"type\":\"Self\"},\"revealed\":{\"type\":\"HasCardType\",\"value\":\"Land\"}} "
  -- Hibernation's End: the payer's relation survives the trip.
  Spec.it s "round-trips a payer" $
    CommonSpec.assertCodec
      s
      PermanentActsTrigger.codec
      (PermanentActsTrigger.MkPermanentActsTrigger (PermanentActed.MkPermanentActed PermanentAction.PayCumulativeUpkeep ActingPermanent.Self Nothing () (Just PlayerRelation.You) Nothing) Batching.EachOccurrence)
      " {\"action\":\"PayCumulativeUpkeep\",\"permanent\":{\"type\":\"Self\"},\"payer\":\"You\"} "
  -- Surgeon General Commander: who augmented it survives the trip.
  Spec.it s "round-trips who augmented" $
    CommonSpec.assertCodec
      s
      PermanentActsTrigger.codec
      (PermanentActsTrigger.MkPermanentActsTrigger (PermanentActed.MkPermanentActed PermanentAction.Augment ActingPermanent.Self Nothing () (Just PlayerRelation.You) Nothing) Batching.EachOccurrence)
      " {\"action\":\"Augment\",\"permanent\":{\"type\":\"Self\"},\"payer\":\"You\"} "
  -- Glory-Bound Initiate: the exert paragraph's name survives the trip.
  Spec.it s "round-trips an exert paragraph" $
    CommonSpec.assertCodec
      s
      PermanentActsTrigger.codec
      (PermanentActsTrigger.MkPermanentActsTrigger (PermanentActed.MkPermanentActed PermanentAction.Exert ActingPermanent.Self Nothing () Nothing (Just (AbilityName.MkAbilityName (Text.pack "when you do")))) Batching.EachOccurrence)
      " {\"action\":\"Exert\",\"permanent\":{\"type\":\"Self\"},\"linked\":\"when you do\"} "
  Spec.it s "rejects a payer beside an action no player is named for" $
    Spec.assertBool
      s
      (Either.isLeft (Codec.decode PermanentActsTrigger.codec =<< Common.parse (Text.pack "{\"action\":\"Explore\",\"permanent\":{\"type\":\"Self\"},\"payer\":\"You\"}")))
      "expected a decode failure"
  Spec.it s "rejects TurnFaceUp, which TurnedFaceUp watches" $
    Spec.assertBool
      s
      (Either.isLeft (Codec.decode PermanentActsTrigger.codec =<< Common.parse (Text.pack "{\"action\":\"TurnFaceUp\",\"permanent\":{\"type\":\"Self\"}}")))
      "expected a decode failure"
