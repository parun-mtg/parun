{-# LANGUAGE Safe #-}

module Parun.Codec.PendingSkipEffectSpec where

import qualified Data.Map as Map
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified GHC.Stack as Stack
import qualified Parun.Codec.PendingSkipEffect as PendingSkipEffect
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.Effect as Effect
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.PendingOrigin as PendingOrigin
import qualified Parun.Types.PendingReplacementEffect as PendingReplacementEffect
import qualified Parun.Types.PendingSkipEffect as PendingSkipEffect
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.Timestamp as Timestamp

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.PendingSkipEffect" $ do
  -- CR 614.10b / 733.3: the queued action and the turns to come as it was queued.
  Spec.it s "a queued skip action and the turn position it was queued at" $
    CommonSpec.assertCodec
      s
      PendingSkipEffect.codec
      PendingSkipEffect.MkPendingSkipEffect
        { PendingSkipEffect.pending =
            PendingReplacementEffect.MkPendingReplacementEffect
              { PendingReplacementEffect.effects = Seq.fromList [Effect.Proliferate Nothing],
                PendingReplacementEffect.ifCant = Seq.empty,
                PendingReplacementEffect.targets = Map.empty,
                PendingReplacementEffect.controller = PlayerId.MkPlayerId 1,
                PendingReplacementEffect.source = ObjectId.MkObjectId 3,
                PendingReplacementEffect.origin = PendingOrigin.Ordinary,
                PendingReplacementEffect.replaced = Nothing,
                PendingReplacementEffect.amount = Nothing,
                PendingReplacementEffect.spent = Set.empty
              },
          PendingSkipEffect.extraTurns = [],
          PendingSkipEffect.turnMarkers = [],
          PendingSkipEffect.replacements = Set.empty
        }
      " {\"pending\":{\"effects\":[{\"type\":\"Proliferate\"}],\"targets\":{},\"controller\":1,\"source\":3}} "
  -- CR 733.3: the floating replacement rows standing as it was queued.
  Spec.it s "a queued skip action and the replacement rows it was queued beside" $
    CommonSpec.assertCodec
      s
      PendingSkipEffect.codec
      PendingSkipEffect.MkPendingSkipEffect
        { PendingSkipEffect.pending =
            PendingReplacementEffect.MkPendingReplacementEffect
              { PendingReplacementEffect.effects = Seq.fromList [Effect.Proliferate Nothing],
                PendingReplacementEffect.ifCant = Seq.empty,
                PendingReplacementEffect.targets = Map.empty,
                PendingReplacementEffect.controller = PlayerId.MkPlayerId 1,
                PendingReplacementEffect.source = ObjectId.MkObjectId 3,
                PendingReplacementEffect.origin = PendingOrigin.Ordinary,
                PendingReplacementEffect.replaced = Nothing,
                PendingReplacementEffect.amount = Nothing,
                PendingReplacementEffect.spent = Set.empty
              },
          PendingSkipEffect.extraTurns = [],
          PendingSkipEffect.turnMarkers = [],
          PendingSkipEffect.replacements = Set.fromList [Timestamp.MkTimestamp 4, Timestamp.MkTimestamp 7]
        }
      " {\"pending\":{\"effects\":[{\"type\":\"Proliferate\"}],\"targets\":{},\"controller\":1,\"source\":3},\"replacements\":[4,7]} "
  Spec.it s "has a schema" $
    CommonSpec.assertHasSchema s PendingSkipEffect.codec
