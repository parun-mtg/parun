{-# LANGUAGE Safe #-}

module Parun.Codec.DiscardedSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.Discarded as Discarded
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.Cause as Cause
import qualified Parun.Types.DiscardCause as DiscardCause
import qualified Parun.Types.Discarded as Discarded
import qualified Parun.Types.KeywordCost as KeywordCost
import qualified Parun.Types.ManaCost as ManaCost
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.PlayerId as PlayerId

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.Discarded" $ do
  -- CR 702.29a's cycle, which is the case the cause field exists for: one act
  -- that must answer both "was a card discarded?" and "was it cycled?".
  Spec.it s "MkDiscarded, a cycle" $
    CommonSpec.assertCodec
      s
      Discarded.codec
      ( Discarded.MkDiscarded
          { Discarded.player = PlayerId.MkPlayerId 0,
            Discarded.card = ObjectId.MkObjectId 7,
            Discarded.cause = DiscardCause.ToPayCyclingCost,
            Discarded.madness = Nothing,
            Discarded.causedBy = Nothing,
            Discarded.announcedX = Nothing
          }
      )
      " {\"player\":0,\"card\":7,\"cause\":\"ToPayCyclingCost\",\"madness\":null} "
  -- CR 702.35a's "exiled this way", the field's other value: an ordinary discard
  -- that rule 702.35a's own replacement redirected into exile.
  Spec.it s "MkDiscarded, a madness exile" $
    CommonSpec.assertCodec
      s
      Discarded.codec
      ( Discarded.MkDiscarded
          { Discarded.player = PlayerId.MkPlayerId 1,
            Discarded.card = ObjectId.MkObjectId 5,
            Discarded.cause = DiscardCause.Ordinary,
            Discarded.madness = Just (KeywordCost.ManaCostReducedBy (ManaCost.MkManaCost [])),
            Discarded.causedBy = Nothing,
            Discarded.announcedX = Nothing
          }
      )
      " {\"player\":1,\"card\":5,\"cause\":\"Ordinary\",\"madness\":{\"type\":\"ManaCostReducedBy\",\"value\":[]}} "
  -- CR 609.1's cause: a discard an opponent's effect made, the one shape the
  -- defaulted key appears in.
  Spec.it s "MkDiscarded, CR 609.1's discard an effect made" $
    CommonSpec.assertCodec
      s
      Discarded.codec
      ( Discarded.MkDiscarded
          { Discarded.player = PlayerId.MkPlayerId 0,
            Discarded.card = ObjectId.MkObjectId 4,
            Discarded.cause = DiscardCause.ByEffect,
            Discarded.madness = Nothing,
            Discarded.causedBy = Just (Cause.MkCause (PlayerId.MkPlayerId 1) (ObjectId.MkObjectId 7) Nothing Nothing),
            Discarded.announcedX = Nothing
          }
      )
      " {\"player\":0,\"card\":4,\"cause\":\"ByEffect\",\"madness\":null,\"causedBy\":{\"controller\":1,\"source\":7}} "
  -- CR 107.3e: a cycle whose cycling cost announced X (Webstrike Elite), the
  -- one shape the defaulted key appears in.
  Spec.it s "MkDiscarded, a cycle with an announced X" $
    CommonSpec.assertCodec
      s
      Discarded.codec
      ( Discarded.MkDiscarded
          { Discarded.player = PlayerId.MkPlayerId 0,
            Discarded.card = ObjectId.MkObjectId 7,
            Discarded.cause = DiscardCause.ToPayCyclingCost,
            Discarded.madness = Nothing,
            Discarded.causedBy = Nothing,
            Discarded.announcedX = Just 2
          }
      )
      " {\"player\":0,\"card\":7,\"cause\":\"ToPayCyclingCost\",\"madness\":null,\"announcedX\":2} "
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s Discarded.codec
