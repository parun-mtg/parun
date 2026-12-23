{-# LANGUAGE Safe #-}

module Parun.Codec.LifeTallySpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.LifeTally as LifeTally
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.LifeDirection as LifeDirection
import qualified Parun.Types.LifeTally as LifeTally
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.WhichTurn as WhichTurn

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.LifeTally" $ do
  Spec.it s "this turn omits the turn" $
    CommonSpec.assertCodec
      s
      LifeTally.codec
      (LifeTally.MkLifeTally {LifeTally.player = PlayerRef.Relative PlayerRelation.You, LifeTally.direction = LifeDirection.Gained, LifeTally.turn = WhichTurn.ThisTurn})
      " {\"player\":{\"type\":\"Relative\",\"value\":\"You\"},\"direction\":\"Gained\"} "
  Spec.it s "last turn" $
    CommonSpec.assertCodec
      s
      LifeTally.codec
      (LifeTally.MkLifeTally {LifeTally.player = PlayerRef.Candidate, LifeTally.direction = LifeDirection.Lost, LifeTally.turn = WhichTurn.LastTurn})
      " {\"player\":{\"type\":\"Candidate\"},\"direction\":\"Lost\",\"turn\":\"LastTurn\"} "
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s LifeTally.codec
