{-# LANGUAGE Safe #-}

module Parun.Codec.PermissionPoolSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.PermissionPool as PermissionPool
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.Spec as Spec
import qualified Parun.Types.ExiledPile as ExiledPile
import qualified Parun.Types.PermissionPool as PermissionPool

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.PermissionPool" $ do
  Spec.it s "EveryCard" $
    Common.assertCodec
      s
      PermissionPool.codec
      PermissionPool.EveryCard
      " {\"type\":\"EveryCard\"} "
  Spec.it s "InExiledPile" $
    Common.assertCodec
      s
      PermissionPool.codec
      (PermissionPool.InExiledPile ExiledPile.OwnAbilities)
      " {\"type\":\"InExiledPile\",\"value\":{\"type\":\"OwnAbilities\"}} "
  Spec.it s "ExiledByYou" $
    Common.assertCodec
      s
      PermissionPool.codec
      PermissionPool.ExiledByYou
      " {\"type\":\"ExiledByYou\"} "
  Spec.it s "TopCard" $
    Common.assertCodec
      s
      PermissionPool.codec
      PermissionPool.TopCard
      " {\"type\":\"TopCard\"} "
  Spec.it s "has a schema" $
    Common.assertHasSchema s PermissionPool.codec
