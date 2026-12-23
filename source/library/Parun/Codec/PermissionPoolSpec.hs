{-# LANGUAGE Safe #-}

module Parun.Codec.PermissionPoolSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.PermissionPool as PermissionPool
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.ExiledPile as ExiledPile
import qualified Parun.Types.PermissionPool as PermissionPool

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.PermissionPool" $ do
  Spec.it s "EveryCard" $
    CommonSpec.assertCodec
      s
      PermissionPool.codec
      PermissionPool.EveryCard
      " {\"type\":\"EveryCard\"} "
  Spec.it s "InExiledPile" $
    CommonSpec.assertCodec
      s
      PermissionPool.codec
      (PermissionPool.InExiledPile ExiledPile.OwnAbilities)
      " {\"type\":\"InExiledPile\",\"value\":{\"type\":\"OwnAbilities\"}} "
  Spec.it s "ExiledByYou" $
    CommonSpec.assertCodec
      s
      PermissionPool.codec
      PermissionPool.ExiledByYou
      " {\"type\":\"ExiledByYou\"} "
  Spec.it s "TopCard" $
    CommonSpec.assertCodec
      s
      PermissionPool.codec
      PermissionPool.TopCard
      " {\"type\":\"TopCard\"} "
  Spec.it s "has a schema" $
    CommonSpec.assertHasSchema s PermissionPool.codec
