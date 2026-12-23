{-# LANGUAGE Safe #-}

module Parun.Codec.AfterObjectTurnSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.AfterObjectTurn as AfterObjectTurn
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.AfterObjectTurn as AfterObjectTurn
import qualified Parun.Types.ObjectId as ObjectId

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.AfterObjectTurn" $ do
  -- Runtime-only, Parun.Codec.AfterTurnSpec's reason.
  Spec.it s "MkAfterObjectTurn, both keys" $
    CommonSpec.assertCodec
      s
      AfterObjectTurn.codec
      ( AfterObjectTurn.MkAfterObjectTurn
          { AfterObjectTurn.object = ObjectId.MkObjectId 5,
            AfterObjectTurn.turn = 7
          }
      )
      " {\"object\":5,\"turn\":7} "
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s AfterObjectTurn.codec
