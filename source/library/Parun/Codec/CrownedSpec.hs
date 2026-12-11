{-# LANGUAGE Safe #-}

module Parun.Codec.CrownedSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.Crowned as Crowned
import qualified Parun.Codec.PlayerId as PlayerId
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.Spec as Spec
import qualified Parun.Types.Crown as Crown
import qualified Parun.Types.Crowned as Crowned.Type
import qualified Parun.Types.PlayerId as PlayerId.Type

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.Crowned" $ do
  Spec.it s "the monarch is the default crown" $
    Common.assertCodec s (Crowned.codec PlayerId.codec) (Crowned.Type.MkCrowned Crown.Monarch (PlayerId.Type.MkPlayerId 0)) " {\"player\":0} "
  Spec.it s "the head chef" $
    Common.assertCodec s (Crowned.codec PlayerId.codec) (Crowned.Type.MkCrowned Crown.HeadChef (PlayerId.Type.MkPlayerId 1)) " {\"crown\":\"HeadChef\",\"player\":1} "
  Spec.it s "has a schema" $ Common.assertHasSchema s (Crowned.codec PlayerId.codec)
