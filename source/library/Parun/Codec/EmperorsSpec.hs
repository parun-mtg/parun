{-# LANGUAGE Safe #-}

module Parun.Codec.EmperorsSpec where

import qualified Data.Map.Strict as Map
import qualified GHC.Stack as Stack
import qualified Parun.Codec.Emperors as Emperors
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.Emperors as Emperors
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.TeamId as TeamId

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.Emperors" $ do
  Spec.it s "no emperors" $
    CommonSpec.assertCodec
      s
      Emperors.codec
      Emperors.none
      " {} "

  -- CR 809.2: one emperor per team.
  Spec.it s "two emperors" $
    CommonSpec.assertCodec
      s
      Emperors.codec
      (Emperors.MkEmperors (Map.fromList [(TeamId.MkTeamId 0, PlayerId.MkPlayerId 1), (TeamId.MkTeamId 1, PlayerId.MkPlayerId 4)]))
      " {\"0\":1,\"1\":4} "

  Spec.it s "has a schema" $
    CommonSpec.assertHasSchema s Emperors.codec
