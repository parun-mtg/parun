{-# LANGUAGE Safe #-}

module Parun.Codec.CrownedSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.Crown as Crown
import qualified Parun.Codec.Crowned as Crowned
import qualified Parun.Codec.PlayerId as PlayerId
import qualified Parun.Codec.SoleDesignation as SoleDesignation
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.Crown as Crown.Type
import qualified Parun.Types.Crowned as Crowned.Type
import qualified Parun.Types.PlayerId as PlayerId.Type
import qualified Parun.Types.SoleDesignation as SoleDesignation.Type

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.Crowned" $ do
  Spec.it s "the monarch is the default crown" $
    CommonSpec.assertCodec s (Crowned.codec Crown.Type.Monarch Crown.codec PlayerId.codec) (Crowned.Type.MkCrowned Crown.Type.Monarch (PlayerId.Type.MkPlayerId 0)) " {\"player\":0} "
  Spec.it s "the head chef" $
    CommonSpec.assertCodec s (Crowned.codec Crown.Type.Monarch Crown.codec PlayerId.codec) (Crowned.Type.MkCrowned Crown.Type.HeadChef (PlayerId.Type.MkPlayerId 1)) " {\"crown\":\"HeadChef\",\"player\":1} "
  Spec.it s "the initiative, for a question" $
    CommonSpec.assertCodec s (Crowned.codec (SoleDesignation.Type.Crown Crown.Type.Monarch) SoleDesignation.codec PlayerId.codec) (Crowned.Type.MkCrowned SoleDesignation.Type.Initiative (PlayerId.Type.MkPlayerId 1)) " {\"crown\":\"Initiative\",\"player\":1} "
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s (Crowned.codec Crown.Type.Monarch Crown.codec PlayerId.codec)
