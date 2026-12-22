{-# LANGUAGE Safe #-}

module Parun.Codec.NeighborSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.Neighbor as Neighbor
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.Spec as Spec
import qualified Parun.Types.Neighbor as Neighbor
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.SeatSide as SeatSide

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.Neighbor" $ do
  -- Hithlain Rope's "the player to your right".
  Spec.it s "any player" $
    Common.assertCodec
      s
      Neighbor.codec
      (Neighbor.MkNeighbor {Neighbor.side = SeatSide.Rightward, Neighbor.relation = PlayerRelation.AnyPlayer})
      " {\"side\":\"Rightward\"} "
  -- Barroom Brawl's "the opponent to your left".
  Spec.it s "an opponent" $
    Common.assertCodec
      s
      Neighbor.codec
      (Neighbor.MkNeighbor {Neighbor.side = SeatSide.Leftward, Neighbor.relation = PlayerRelation.Opponent})
      " {\"side\":\"Leftward\",\"relation\":\"Opponent\"} "
  Spec.it s "has a schema" $ Common.assertHasSchema s Neighbor.codec
