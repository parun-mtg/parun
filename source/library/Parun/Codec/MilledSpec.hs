{-# LANGUAGE Safe #-}

module Parun.Codec.MilledSpec where

import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified GHC.Stack as Stack
import qualified Parun.Codec.Milled as Milled
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.Milled as Milled
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.PlayerId as PlayerId

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.Milled" $ do
  -- Two cards in one event, milled "all at once" (Contaminated Drink's ruling),
  -- the reason the payload holds a sequence rather than one card.
  Spec.it s "MkMilled" $
    CommonSpec.assertCodec
      s
      Milled.codec
      ( Milled.MkMilled
          { Milled.player = PlayerId.MkPlayerId 0,
            Milled.cards = Seq.fromList [ObjectId.MkObjectId 7, ObjectId.MkObjectId 8],
            Milled.revealed = Set.singleton (ObjectId.MkObjectId 8)
          }
      )
      " {\"player\":0,\"cards\":[7,8],\"revealed\":[8]} "
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s Milled.codec
