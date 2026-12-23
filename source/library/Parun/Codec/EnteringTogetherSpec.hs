{-# LANGUAGE Safe #-}

module Parun.Codec.EnteringTogetherSpec where

import qualified Data.Map.Strict as Map
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified GHC.Stack as Stack
import qualified Parun.Codec.EnteringTogether as EnteringTogether
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.CandidateId as CandidateId
import qualified Parun.Types.EnteringTogether as EnteringTogether
import qualified Parun.Types.FloatingCandidate as FloatingCandidate
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.OptionalDecision as OptionalDecision
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.Timestamp as Timestamp

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.EnteringTogether" $ do
  -- CR 613.7m: a moved card and a token, in arrival order; only the token waits
  -- for its CR 111.2 entry event.
  Spec.it s "a batch mid-action" $
    CommonSpec.assertCodec
      s
      EnteringTogether.codec
      EnteringTogether.MkEnteringTogether
        { EnteringTogether.arrivals = Seq.fromList [ObjectId.MkObjectId 7, ObjectId.MkObjectId 4],
          EnteringTogether.minted = Seq.singleton (ObjectId.MkObjectId 4),
          EnteringTogether.substitutions = Map.empty,
          EnteringTogether.creationOrder = Map.empty,
          EnteringTogether.creators = Set.singleton (PlayerId.MkPlayerId 1)
        }
      " {\"arrivals\":[7,4],\"minted\":[4],\"creators\":[1]} "
  -- CR 614.1a: a token row's controller chose to copy object 9 instead.
  Spec.it s "a batch a token replacement answered for" $
    CommonSpec.assertCodec
      s
      EnteringTogether.codec
      EnteringTogether.empty
        { EnteringTogether.substitutions =
            Map.singleton
              (CandidateId.OfFloating FloatingCandidate.MkFloatingCandidate {FloatingCandidate.source = ObjectId.MkObjectId 3, FloatingCandidate.timestamp = Timestamp.MkTimestamp 8})
              (OptionalDecision.Exercises, Just (ObjectId.MkObjectId 9), 0)
        }
      " {\"substitutions\":[{\"by\":{\"type\":\"OfFloating\",\"value\":{\"source\":3,\"timestamp\":8}},\"decision\":\"Exercises\",\"copied\":9}]} "
  -- CR 614.1a: a token row's controller chose the second token kind it offers.
  Spec.it s "a batch a token replacement offering kinds answered for" $
    CommonSpec.assertCodec
      s
      EnteringTogether.codec
      EnteringTogether.empty
        { EnteringTogether.substitutions =
            Map.singleton
              (CandidateId.OfFloating FloatingCandidate.MkFloatingCandidate {FloatingCandidate.source = ObjectId.MkObjectId 3, FloatingCandidate.timestamp = Timestamp.MkTimestamp 8})
              (OptionalDecision.Exercises, Nothing, 1)
        }
      " {\"substitutions\":[{\"by\":{\"type\":\"OfFloating\",\"value\":{\"source\":3,\"timestamp\":8}},\"decision\":\"Exercises\",\"kind\":1}]} "
  -- CR 616.1: player 1 applied the row of object 3 to this action's tokens.
  Spec.it s "a batch whose token creation a replacement was applied to" $
    CommonSpec.assertCodec
      s
      EnteringTogether.codec
      EnteringTogether.empty
        { EnteringTogether.creationOrder =
            Map.singleton
              (PlayerId.MkPlayerId 1)
              (Seq.singleton (CandidateId.OfFloating FloatingCandidate.MkFloatingCandidate {FloatingCandidate.source = ObjectId.MkObjectId 3, FloatingCandidate.timestamp = Timestamp.MkTimestamp 8}))
        }
      " {\"creationOrder\":{\"1\":[{\"type\":\"OfFloating\",\"value\":{\"source\":3,\"timestamp\":8}}]}} "
  Spec.it s "an empty batch" $
    CommonSpec.assertCodec s EnteringTogether.codec EnteringTogether.empty " {} "
  Spec.it s "has a schema" $
    CommonSpec.assertHasSchema s EnteringTogether.codec
