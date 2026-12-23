{-# LANGUAGE Safe #-}

module Parun.Codec.EntryOriginSpec where

import qualified Data.Map.Strict as Map
import qualified GHC.Stack as Stack
import qualified Parun.Codec.EntryOrigin as EntryOrigin
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.CounterKind as CounterKind
import qualified Parun.Types.EntryOrigin as EntryOrigin
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.Zone as Zone

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.EntryOrigin" $ do
  Spec.it s "a card in a graveyard" $
    CommonSpec.assertCodec
      s
      EntryOrigin.codec
      EntryOrigin.MkEntryOrigin
        { EntryOrigin.zone = Zone.Graveyard,
          EntryOrigin.holder = Just (PlayerId.MkPlayerId 1),
          EntryOrigin.index = 2,
          EntryOrigin.counters = Map.singleton CounterKind.PlusOnePlusOne 3
        }
      " {\"counters\":[{\"key\":{\"type\":\"PlusOnePlusOne\"},\"value\":3}],\"holder\":1,\"index\":2,\"zone\":\"Graveyard\"} "
  Spec.it s "a card in exile" $
    CommonSpec.assertCodec
      s
      EntryOrigin.codec
      EntryOrigin.MkEntryOrigin
        { EntryOrigin.zone = Zone.Exile,
          EntryOrigin.holder = Nothing,
          EntryOrigin.index = 0,
          EntryOrigin.counters = Map.empty
        }
      " {\"zone\":\"Exile\"} "
  Spec.it s "has a schema" $
    CommonSpec.assertHasSchema s EntryOrigin.codec
