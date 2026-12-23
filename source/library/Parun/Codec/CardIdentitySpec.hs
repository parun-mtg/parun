{-# LANGUAGE Safe #-}

module Parun.Codec.CardIdentitySpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.CardIdentity as CardIdentity
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.CardIdentity as CardIdentity
import qualified Parun.Types.PlayerId as PlayerId

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.CardIdentity" $ do
  Spec.it s "MkCardIdentity, every key" $
    CommonSpec.assertCodec
      s
      CardIdentity.codec
      ( CardIdentity.MkCardIdentity
          { CardIdentity.serial = 4,
            CardIdentity.startingOwner = PlayerId.MkPlayerId 2
          }
      )
      " {\"serial\":4,\"startingOwner\":2} "
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s CardIdentity.codec
