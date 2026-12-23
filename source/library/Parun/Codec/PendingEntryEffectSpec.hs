{-# LANGUAGE Safe #-}

module Parun.Codec.PendingEntryEffectSpec where

import qualified Data.Sequence as Seq
import qualified GHC.Stack as Stack
import qualified Parun.Codec.PendingEntryEffect as PendingEntryEffect
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.Effect as Effect
import qualified Parun.Types.EntryRun as EntryRun
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.PendingEntryEffect as PendingEntryEffect
import qualified Parun.Types.PlayerId as PlayerId

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.PendingEntryEffect" $ do
  -- CR 614.1c: the program, plus the environment read at APPLICATION. The
  -- controller is not the permanent's owner and cannot be re-derived at drain
  -- time (CR 614.12), which is why it is on the wire beside the effects.
  Spec.it s "a queued entry effect and the environment it runs in" $
    CommonSpec.assertCodec
      s
      PendingEntryEffect.codec
      PendingEntryEffect.MkPendingEntryEffect
        { PendingEntryEffect.object = ObjectId.MkObjectId 3,
          PendingEntryEffect.controller = PlayerId.MkPlayerId 1,
          PendingEntryEffect.effects = Seq.fromList [Effect.Proliferate Nothing],
          PendingEntryEffect.run = EntryRun.AsEnters,
          PendingEntryEffect.attacking = False
        }
      " {\"object\":3,\"controller\":1,\"effects\":[{\"type\":\"Proliferate\"}]} "
  Spec.it s "a queued effect its putter runs after the entry (CR 614.1a)" $
    CommonSpec.assertCodec
      s
      PendingEntryEffect.codec
      PendingEntryEffect.MkPendingEntryEffect
        { PendingEntryEffect.object = ObjectId.MkObjectId 3,
          PendingEntryEffect.controller = PlayerId.MkPlayerId 2,
          PendingEntryEffect.effects = Seq.fromList [Effect.Proliferate Nothing],
          PendingEntryEffect.run = EntryRun.ThenByPutter,
          PendingEntryEffect.attacking = False
        }
      " {\"object\":3,\"controller\":2,\"effects\":[{\"type\":\"Proliferate\"}],\"run\":\"ThenByPutter\"} "
  Spec.it s "a queued entry into combat (CR 508.4)" $
    CommonSpec.assertCodec
      s
      PendingEntryEffect.codec
      PendingEntryEffect.MkPendingEntryEffect
        { PendingEntryEffect.object = ObjectId.MkObjectId 3,
          PendingEntryEffect.controller = PlayerId.MkPlayerId 1,
          PendingEntryEffect.effects = Seq.empty,
          PendingEntryEffect.run = EntryRun.AsEnters,
          PendingEntryEffect.attacking = True
        }
      " {\"object\":3,\"controller\":1,\"effects\":[],\"attacking\":true} "
  Spec.it s "has a schema" $
    CommonSpec.assertHasSchema s PendingEntryEffect.codec
