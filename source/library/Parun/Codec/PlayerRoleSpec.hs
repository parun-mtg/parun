{-# LANGUAGE Safe #-}

module Parun.Codec.PlayerRoleSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.PlayerRole as PlayerRole
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.Crown as Crown
import qualified Parun.Types.PlayerRole as PlayerRole
import qualified Parun.Types.SoleDesignation as SoleDesignation

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.PlayerRole" $ do
  Spec.it s "Active" $
    CommonSpec.assertCodec
      s
      PlayerRole.codec
      PlayerRole.Active
      " \"Active\" "
  Spec.it s "Defending" $
    CommonSpec.assertCodec
      s
      PlayerRole.codec
      PlayerRole.Defending
      " \"Defending\" "
  Spec.it s "Holding, by the designation's own name" $ do
    CommonSpec.assertCodec s PlayerRole.codec (PlayerRole.Holding (SoleDesignation.Crown Crown.Monarch)) " \"Monarch\" "
    CommonSpec.assertCodec s PlayerRole.codec (PlayerRole.Holding (SoleDesignation.Crown Crown.HeadChef)) " \"HeadChef\" "
    CommonSpec.assertCodec s PlayerRole.codec (PlayerRole.Holding SoleDesignation.Initiative) " \"Initiative\" "
  Spec.it s "has a schema" $
    CommonSpec.assertHasSchema s PlayerRole.codec
