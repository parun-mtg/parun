{-# LANGUAGE Safe #-}

module Parun.Codec.PendingReplacementEffectSpec where

import qualified Data.Map as Map
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.PendingReplacementEffect as PendingReplacementEffect
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.CandidateId as CandidateId
import qualified Parun.Types.Cause as Cause
import qualified Parun.Types.Effect as Effect
import qualified Parun.Types.FloatingCandidate as FloatingCandidate
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.PendingOrigin as PendingOrigin
import qualified Parun.Types.PendingReplacementEffect as PendingReplacementEffect
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.Recipient as Recipient
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.StackObjectKind as StackObjectKind
import qualified Parun.Types.Timestamp as Timestamp

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.PendingReplacementEffect" $ do
  -- CR 614.1a: the program, plus the environment snapshotted when the rewrite
  -- applied. The slot map is what makes "that creature" nameable at the drain,
  -- so it is on the wire beside the effects.
  Spec.it s "a queued damage-replacement effect and the environment it runs in" $
    CommonSpec.assertCodec
      s
      PendingReplacementEffect.codec
      PendingReplacementEffect.MkPendingReplacementEffect
        { PendingReplacementEffect.effects = Seq.fromList [Effect.Proliferate Nothing],
          PendingReplacementEffect.ifCant = Seq.empty,
          PendingReplacementEffect.targets = Map.singleton (SlotName.MkSlotName (Text.pack "creature")) (Set.singleton (Recipient.ToObject (ObjectId.MkObjectId 5))),
          PendingReplacementEffect.controller = PlayerId.MkPlayerId 1,
          PendingReplacementEffect.source = ObjectId.MkObjectId 3,
          PendingReplacementEffect.origin = PendingOrigin.Ordinary,
          PendingReplacementEffect.replaced = Nothing,
          PendingReplacementEffect.amount = Nothing,
          PendingReplacementEffect.spent = Set.empty
        }
      " {\"effects\":[{\"type\":\"Proliferate\"}],\"targets\":{\"creature\":[{\"type\":\"ToObject\",\"value\":5}]},\"controller\":1,\"source\":3} "
  -- CR 400.7: a ZoneChangeR rider's flag, written only when set.
  Spec.it s "a queued zone-change rider binding the arrival" $
    CommonSpec.assertCodec
      s
      PendingReplacementEffect.codec
      PendingReplacementEffect.MkPendingReplacementEffect
        { PendingReplacementEffect.effects = Seq.fromList [Effect.Proliferate Nothing],
          PendingReplacementEffect.ifCant = Seq.empty,
          PendingReplacementEffect.targets = Map.empty,
          PendingReplacementEffect.controller = PlayerId.MkPlayerId 1,
          PendingReplacementEffect.source = ObjectId.MkObjectId 3,
          PendingReplacementEffect.origin = PendingOrigin.ZoneChangeRider,
          PendingReplacementEffect.replaced = Nothing,
          PendingReplacementEffect.amount = Nothing,
          PendingReplacementEffect.spent = Set.empty
        }
      " {\"effects\":[{\"type\":\"Proliferate\"}],\"targets\":{},\"controller\":1,\"source\":3,\"origin\":\"ZoneChangeRider\"} "
  -- CR 609.1 / 614.1a: the replaced event's cause, written only when set.
  Spec.it s "a queued rider substituting for an event a spell caused" $
    CommonSpec.assertCodec
      s
      PendingReplacementEffect.codec
      PendingReplacementEffect.MkPendingReplacementEffect
        { PendingReplacementEffect.effects = Seq.fromList [Effect.Proliferate Nothing],
          PendingReplacementEffect.ifCant = Seq.empty,
          PendingReplacementEffect.targets = Map.empty,
          PendingReplacementEffect.controller = PlayerId.MkPlayerId 1,
          PendingReplacementEffect.source = ObjectId.MkObjectId 3,
          PendingReplacementEffect.origin = PendingOrigin.ZoneChangeRider,
          PendingReplacementEffect.replaced = Just (Cause.MkCause (PlayerId.MkPlayerId 0) (ObjectId.MkObjectId 7) Nothing (Just StackObjectKind.Spell)),
          PendingReplacementEffect.amount = Nothing,
          PendingReplacementEffect.spent = Set.empty
        }
      " {\"effects\":[{\"type\":\"Proliferate\"}],\"targets\":{},\"controller\":1,\"source\":3,\"origin\":\"ZoneChangeRider\",\"replaced\":{\"controller\":0,\"source\":7,\"kind\":\"Spell\"}} "
  -- CR 614.6: the replaced event's amount, written only when set.
  Spec.it s "a queued damage-replacement effect reading that many" $
    CommonSpec.assertCodec
      s
      PendingReplacementEffect.codec
      PendingReplacementEffect.MkPendingReplacementEffect
        { PendingReplacementEffect.effects = Seq.fromList [Effect.Proliferate Nothing],
          PendingReplacementEffect.ifCant = Seq.empty,
          PendingReplacementEffect.targets = Map.empty,
          PendingReplacementEffect.controller = PlayerId.MkPlayerId 1,
          PendingReplacementEffect.source = ObjectId.MkObjectId 3,
          PendingReplacementEffect.origin = PendingOrigin.Ordinary,
          PendingReplacementEffect.replaced = Nothing,
          PendingReplacementEffect.amount = Just 4,
          PendingReplacementEffect.spent = Set.empty
        }
      " {\"effects\":[{\"type\":\"Proliferate\"}],\"targets\":{},\"controller\":1,\"source\":3,\"amount\":4} "
  -- CR 614.5: the rows spent on the replaced event, written only when any are.
  Spec.it s "a queued draw-replacement effect its own row has spent" $
    CommonSpec.assertCodec
      s
      PendingReplacementEffect.codec
      PendingReplacementEffect.MkPendingReplacementEffect
        { PendingReplacementEffect.effects = Seq.fromList [Effect.Proliferate Nothing],
          PendingReplacementEffect.ifCant = Seq.empty,
          PendingReplacementEffect.targets = Map.empty,
          PendingReplacementEffect.controller = PlayerId.MkPlayerId 1,
          PendingReplacementEffect.source = ObjectId.MkObjectId 3,
          PendingReplacementEffect.origin = PendingOrigin.Ordinary,
          PendingReplacementEffect.replaced = Nothing,
          PendingReplacementEffect.amount = Nothing,
          PendingReplacementEffect.spent = Set.singleton (CandidateId.OfFloating (FloatingCandidate.MkFloatingCandidate (ObjectId.MkObjectId 3) (Timestamp.MkTimestamp 8)))
        }
      " {\"effects\":[{\"type\":\"Proliferate\"}],\"targets\":{},\"controller\":1,\"source\":3,\"spent\":[{\"type\":\"OfFloating\",\"value\":{\"source\":3,\"timestamp\":8}}]} "
  -- CR 118.12: Nefarious Lich's "If you can't", written only when set.
  Spec.it s "a queued damage-replacement effect with an if-you-can't" $
    CommonSpec.assertCodec
      s
      PendingReplacementEffect.codec
      PendingReplacementEffect.MkPendingReplacementEffect
        { PendingReplacementEffect.effects = Seq.fromList [Effect.Proliferate Nothing],
          PendingReplacementEffect.ifCant = Seq.fromList [Effect.Proliferate Nothing],
          PendingReplacementEffect.targets = Map.empty,
          PendingReplacementEffect.controller = PlayerId.MkPlayerId 1,
          PendingReplacementEffect.source = ObjectId.MkObjectId 3,
          PendingReplacementEffect.origin = PendingOrigin.Ordinary,
          PendingReplacementEffect.replaced = Nothing,
          PendingReplacementEffect.amount = Nothing,
          PendingReplacementEffect.spent = Set.empty
        }
      " {\"effects\":[{\"type\":\"Proliferate\"}],\"ifCant\":[{\"type\":\"Proliferate\"}],\"targets\":{},\"controller\":1,\"source\":3} "
  Spec.it s "has a schema" $
    CommonSpec.assertHasSchema s PendingReplacementEffect.codec
