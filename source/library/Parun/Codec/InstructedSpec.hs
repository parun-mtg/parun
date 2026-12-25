{-# LANGUAGE Safe #-}

module Parun.Codec.InstructedSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.Instructed as Instructed
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.Instructed as Instructed
import qualified Parun.Types.InstructedAct as InstructedAct
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.PlayerId as PlayerId

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.Instructed" $ do
  Spec.it s "MkInstructed" $
    CommonSpec.assertCodec
      s
      Instructed.codec
      ( Instructed.MkInstructed
          { Instructed.act = InstructedAct.Guess,
            Instructed.player = Just (PlayerId.MkPlayerId 0),
            Instructed.object = ObjectId.MkObjectId 7
          }
      )
      " {\"act\":\"Guess\",\"player\":0,\"object\":7} "
  Spec.it s "nobody asked is no key" $
    CommonSpec.assertCodec
      s
      Instructed.codec
      (Instructed.MkInstructed InstructedAct.GroupIntoPile Nothing (ObjectId.MkObjectId 7))
      " {\"act\":\"GroupIntoPile\",\"object\":7} "
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s Instructed.codec
