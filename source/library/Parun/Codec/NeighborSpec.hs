{-# LANGUAGE Safe #-}

module Parun.Codec.NeighborSpec where

import qualified Data.Either as Either
import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.Neighbor as Neighbor
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.Neighbor as Neighbor
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.SeatSide as SeatSide

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.Neighbor" $ do
  -- Hithlain Rope's "the player to your right".
  Spec.it s "any player" $
    CommonSpec.assertCodec
      s
      Neighbor.codec
      (Neighbor.MkNeighbor {Neighbor.side = Just SeatSide.Rightward, Neighbor.relation = PlayerRelation.AnyPlayer})
      " {\"side\":\"Rightward\"} "
  -- Barroom Brawl's "the opponent to your left".
  Spec.it s "an opponent" $
    CommonSpec.assertCodec
      s
      Neighbor.codec
      (Neighbor.MkNeighbor {Neighbor.side = Just SeatSide.Leftward, Neighbor.relation = PlayerRelation.Opponent})
      " {\"side\":\"Leftward\",\"relation\":\"Opponent\"} "
  Spec.it s "refuses one in turn order" $
    Spec.assertBool s (Either.isLeft (Common.parse (Text.pack " {} ") >>= Codec.decode Neighbor.codec)) "expected a decode failure"
  Spec.it s "refuses a slot's player's in turn order, held to a side" $
    Spec.assertBool s (Either.isLeft (Common.parse (Text.pack " {\"of\":\"player\"} ") >>= Codec.decode (Neighbor.anchored Neighbor.sided))) "expected a decode failure"
