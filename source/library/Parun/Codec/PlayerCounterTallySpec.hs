{-# LANGUAGE Safe #-}

module Parun.Codec.PlayerCounterTallySpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.PlayerCounterTally as PlayerCounterTally
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.PlayerCounterKind as PlayerCounterKind
import qualified Parun.Types.PlayerCounterTally as PlayerCounterTally
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.PlayerRelation as PlayerRelation

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.PlayerCounterTally" $ do
  -- CR 122: how many counters of a kind a player already has -- a LEAF, so
  -- nothing here is a Quantity.
  Spec.it s "MkPlayerCounterTally" $
    CommonSpec.assertCodec
      s
      PlayerCounterTally.codec
      ( PlayerCounterTally.MkPlayerCounterTally
          { PlayerCounterTally.player = PlayerRef.Relative PlayerRelation.AnyPlayer,
            PlayerCounterTally.kind = Just PlayerCounterKind.Energy
          }
      )
      " {\"player\":{\"type\":\"Relative\",\"value\":\"AnyPlayer\"},\"kind\":\"Energy\"} "
  Spec.it s "MkPlayerCounterTally, of every kind" $
    CommonSpec.assertCodec
      s
      PlayerCounterTally.codec
      ( PlayerCounterTally.MkPlayerCounterTally
          { PlayerCounterTally.player = PlayerRef.Candidate,
            PlayerCounterTally.kind = Nothing
          }
      )
      " {\"player\":{\"type\":\"Candidate\"}} "
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s PlayerCounterTally.codec
