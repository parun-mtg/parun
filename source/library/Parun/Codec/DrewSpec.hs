{-# LANGUAGE Safe #-}

module Parun.Codec.DrewSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.Drew as Drew
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.Drew as Drew
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.PlayerId as PlayerId

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.Drew" $ do
  -- CR 121.1, and WHICH draw of the turn it was.
  Spec.it s "MkDrew, turnBased omitted when False" $
    CommonSpec.assertCodec
      s
      Drew.codec
      (Drew.MkDrew {Drew.player = PlayerId.MkPlayerId 0, Drew.nth = 2, Drew.turnBased = False, Drew.card = ObjectId.MkObjectId 7})
      " {\"player\":0,\"nth\":2,\"card\":7} "
  -- CR 504.1: the drawer's own draw-step draw.
  Spec.it s "MkDrew, every key" $
    CommonSpec.assertCodec
      s
      Drew.codec
      (Drew.MkDrew {Drew.player = PlayerId.MkPlayerId 0, Drew.nth = 1, Drew.turnBased = True, Drew.card = ObjectId.MkObjectId 7})
      " {\"player\":0,\"nth\":1,\"turnBased\":true,\"card\":7} "
