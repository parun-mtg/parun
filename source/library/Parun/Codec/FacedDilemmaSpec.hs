{-# LANGUAGE Safe #-}

module Parun.Codec.FacedDilemmaSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.FacedDilemma as FacedDilemma
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.FacedDilemma as FacedDilemma
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.PlayerId as PlayerId

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.FacedDilemma" $ do
  Spec.it s "MkFacedDilemma" $
    CommonSpec.assertCodec
      s
      FacedDilemma.codec
      ( FacedDilemma.MkFacedDilemma
          { FacedDilemma.player = PlayerId.MkPlayerId 0,
            FacedDilemma.object = ObjectId.MkObjectId 7
          }
      )
      " {\"player\":0,\"object\":7} "
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s FacedDilemma.codec
