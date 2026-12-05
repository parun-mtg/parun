{-# LANGUAGE Safe #-}

module Parun.Codec.ObjectLinkSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.ObjectLink as ObjectLink
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.Spec as Spec
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.ObjectLink as ObjectLink

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.ObjectLink" $ do
  -- CR 607.2a: the permanent the card is exiled with.
  Spec.it s "exiled with" $
    Common.assertCodec
      s
      ObjectLink.codec
      (ObjectLink.ExiledWith (ObjectId.MkObjectId 3))
      " {\"type\":\"ExiledWith\",\"value\":3} "
  Spec.it s "has a schema" $
    Common.assertHasSchema s ObjectLink.codec
