{-# LANGUAGE Safe #-}

module Parun.Codec.VisitRollSpec where

import qualified Data.Set as Set
import qualified GHC.Stack as Stack
import qualified Parun.Codec.VisitRoll as Codec
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.DieResult as DieResult
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.RollReading as RollReading
import qualified Parun.Types.VisitRoll as VisitRoll

spec :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.VisitRoll" $ do
  -- CR 701.52a.
  Spec.it s "MkVisitRoll, both keys" $
    CommonSpec.assertCodec
      s
      Codec.codec
      ( VisitRoll.MkVisitRoll
          { VisitRoll.rolled = DieResult.MkDieResult {DieResult.roller = PlayerId.MkPlayerId 1, DieResult.sides = 6, DieResult.result = 3, DieResult.reading = RollReading.FinalResult, DieResult.nth = Nothing, DieResult.cause = Nothing},
            VisitRoll.visited = Set.singleton (ObjectId.MkObjectId 4)
          }
      )
      " {\"rolled\":{\"roller\":1,\"sides\":6,\"result\":3},\"visited\":[4]} "
