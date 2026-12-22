{-# LANGUAGE Safe #-}

module Parun.Codec.LoopPickSpec where

import qualified Data.Set as Set
import qualified GHC.Stack as Stack
import qualified Parun.Codec.LoopPick as LoopPick
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.Spec as Spec
import qualified Parun.Types.LoopPick as LoopPick
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.PlayerId as PlayerId

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.LoopPick" $ do
  Spec.it s "MkLoopPick, a pick in the open" $
    Common.assertCodec
      s
      LoopPick.codec
      (LoopPick.MkLoopPick (PlayerId.MkPlayerId 0) (Set.fromList [ObjectId.MkObjectId 7]) False)
      " {\"chooser\":0,\"picked\":[7]} "
  Spec.it s "MkLoopPick, a secret pick" $
    Common.assertCodec
      s
      LoopPick.codec
      (LoopPick.MkLoopPick (PlayerId.MkPlayerId 1) (Set.fromList [ObjectId.MkObjectId 7]) True)
      " {\"chooser\":1,\"picked\":[7],\"secret\":true} "
  Spec.it s "has a schema" $ Common.assertHasSchema s LoopPick.codec
