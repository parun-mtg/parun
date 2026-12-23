{-# LANGUAGE Safe #-}

module Parun.Codec.LoopTallySpec where

import qualified Data.Map.Strict as Map
import qualified GHC.Stack as Stack
import qualified Parun.Codec.LoopTally as LoopTally
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.LoopTally as LoopTally
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.Phase as Phase
import qualified Parun.Types.Timestamp as Timestamp

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.LoopTally" $ do
  Spec.it s "MkLoopTally, just restarted" $
    CommonSpec.assertCodec
      s
      LoopTally.codec
      ( LoopTally.MkLoopTally
          { LoopTally.links = Map.empty,
            LoopTally.current = 0,
            LoopTally.longest = 0,
            LoopTally.steps = Map.empty,
            LoopTally.passes = [],
            LoopTally.halfway = Timestamp.MkTimestamp 0
          }
      )
      " {} "

  Spec.it s "MkLoopTally, every measure begun" $
    CommonSpec.assertCodec
      s
      LoopTally.codec
      ( LoopTally.MkLoopTally
          { LoopTally.links = Map.singleton (ObjectId.MkObjectId 7) 3,
            LoopTally.current = 2,
            LoopTally.longest = 4,
            LoopTally.steps = Map.singleton Phase.PrecombatMain 5,
            LoopTally.passes = [6, 1],
            LoopTally.halfway = Timestamp.MkTimestamp 8
          }
      )
      " { \"links\": { \"7\": 3 }, \"current\": 2, \"longest\": 4, \"steps\": [{ \"key\": { \"type\": \"PrecombatMain\" }, \"value\": 5 }], \"passes\": [6, 1], \"halfway\": 8 } "
