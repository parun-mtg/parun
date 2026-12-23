{-# LANGUAGE Safe #-}

module Parun.Codec.TurnWindowSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.TurnWindow as TurnWindow
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.EventGroup as EventGroup
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.Timestamp as Timestamp
import qualified Parun.Types.TurnWindow as TurnWindow

-- | One case per arm of the stored onset's life cycle (Parun.Types.TurnWindow): no
-- restriction, waiting for a player's next turn or for one extra turn,
-- settled on the turn that turned out to be, and lapsed at cleanup.
spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.TurnWindow" $ do
  Spec.it s "AnyTurn" $
    CommonSpec.assertCodec
      s
      TurnWindow.codec
      TurnWindow.AnyTurn
      " {\"type\":\"AnyTurn\"} "
  Spec.it s "NextTurnOf" $
    CommonSpec.assertCodec
      s
      TurnWindow.codec
      (TurnWindow.NextTurnOf (Just (PlayerId.MkPlayerId 3)))
      " {\"type\":\"NextTurnOf\",\"value\":3} "
  Spec.it s "NextTurnOf naming no player" $
    CommonSpec.assertCodec
      s
      TurnWindow.codec
      (TurnWindow.NextTurnOf Nothing)
      " {\"type\":\"NextTurnOf\"} "
  Spec.it s "OnTurn carries the settled turn number" $
    CommonSpec.assertCodec
      s
      TurnWindow.codec
      (TurnWindow.OnTurn 7)
      " {\"type\":\"OnTurn\",\"value\":7} "
  Spec.it s "OnExtraTurn names the extra turn by its creation stamp" $
    CommonSpec.assertCodec
      s
      TurnWindow.codec
      (TurnWindow.OnExtraTurn (Timestamp.MkTimestamp 12))
      " {\"type\":\"OnExtraTurn\",\"value\":12} "
  Spec.it s "InCombatPhase counts the combat phases behind the one it names" $
    CommonSpec.assertCodec
      s
      TurnWindow.codec
      (TurnWindow.InCombatPhase 1)
      " {\"type\":\"InCombatPhase\",\"value\":1} "
  Spec.it s "Lapsed names the event group its duration ended in" $
    CommonSpec.assertCodec
      s
      TurnWindow.codec
      (TurnWindow.Lapsed (EventGroup.MkEventGroup 5))
      " {\"type\":\"Lapsed\",\"value\":5} "
  Spec.it s "has a schema" $
    CommonSpec.assertHasSchema s TurnWindow.codec
