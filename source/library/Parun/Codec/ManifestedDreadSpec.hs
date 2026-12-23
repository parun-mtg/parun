{-# LANGUAGE Safe #-}

module Parun.Codec.ManifestedDreadSpec where

import qualified Data.Sequence as Seq
import qualified GHC.Stack as Stack
import qualified Parun.Codec.ManifestedDread as ManifestedDread
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.ManifestedDread as ManifestedDread
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.PlayerId as PlayerId

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.ManifestedDread" $ do
  Spec.it s "MkManifestedDread" $
    CommonSpec.assertCodec
      s
      ManifestedDread.codec
      ( ManifestedDread.MkManifestedDread
          { ManifestedDread.player = PlayerId.MkPlayerId 0,
            ManifestedDread.cards = Seq.fromList [ObjectId.MkObjectId 7]
          }
      )
      " {\"player\":0,\"cards\":[7]} "
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s ManifestedDread.codec
