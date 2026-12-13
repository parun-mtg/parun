{-# LANGUAGE Safe #-}

module Parun.Codec.NotedSpec where

import qualified Data.Map as Map
import qualified Data.Sequence as Seq
import qualified GHC.Stack as Stack
import qualified Parun.Codec.Noted as Noted
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.Spec as Spec
import qualified Parun.Types.ManaType as ManaType
import qualified Parun.Types.Noted as Noted
import qualified Parun.Types.PlayerId as PlayerId

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.Noted" $ do
  Spec.it s "NotedMana" $
    Common.assertCodec
      s
      Noted.codec
      (Noted.NotedMana (Seq.singleton ManaType.Colorless))
      " {\"type\":\"NotedMana\",\"value\":[{\"type\":\"Colorless\"}]} "
  Spec.it s "NotedNumber" $
    Common.assertCodec
      s
      Noted.codec
      (Noted.NotedNumber (-3))
      " {\"type\":\"NotedNumber\",\"value\":-3} "
  Spec.it s "NotedTally" $
    Common.assertCodec
      s
      Noted.codec
      (Noted.NotedTally (Map.singleton (PlayerId.MkPlayerId 1) 19))
      " {\"type\":\"NotedTally\",\"value\":{\"1\":19}} "
  Spec.it s "has a schema" $ Common.assertHasSchema s Noted.codec
