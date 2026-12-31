{-# LANGUAGE Safe #-}

module Parun.Codec.EventExpirySpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.EventExpiry as Codec
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.DurationEvent as DurationEvent
import qualified Parun.Types.EventExpiry as EventExpiry
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.WhileLimit as WhileLimit

spec :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.EventExpiry" $ do
  -- CR 611.2a's event and CR 109.5's baked seat. Runtime-only, as
  -- Parun.Codec.PaidExpiry is.
  Spec.it s "MkEventExpiry, both keys" $
    CommonSpec.assertCodec
      s
      Codec.codec
      ( EventExpiry.MkEventExpiry
          { EventExpiry.controller = PlayerId.MkPlayerId 1,
            EventExpiry.event = DurationEvent.SourceTurnedFaceDown,
            EventExpiry.limit = WhileLimit.UntilEndOfTurn
          }
      )
      " {\"controller\":1,\"event\":{\"type\":\"SourceTurnedFaceDown\"},\"limit\":\"UntilEndOfTurn\"} "
