{-# LANGUAGE Safe #-}

module Parun.Codec.PhasedOutSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.PhasedOut as PhasedOut
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.EventGroup as EventGroup
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.PhasedOut as PhasedOut
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.ReturnEnding as ReturnEnding
import qualified Parun.Types.TapState as TapState

-- | Each arm under a DIFFERENT seat, so an encoder that wrote a constant tag
-- with the right payload, or the right tag with a constant payload, fails.
spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.PhasedOut" $ do
  -- CR 702.26a: phased out under that player, and phasing in during their next
  -- untap step.
  Spec.it s "Directly" $
    CommonSpec.assertCodec
      s
      PhasedOut.codec
      (PhasedOut.Directly (PlayerId.MkPlayerId 1))
      " {\"type\":\"Directly\",\"value\":1} "
  -- CR 702.26g: the seat is who controlled it, not a schedule -- an indirectly
  -- phased-out Aura phases in with its host.
  Spec.it s "Indirectly" $
    CommonSpec.assertCodec
      s
      PhasedOut.codec
      (PhasedOut.Indirectly (PlayerId.MkPlayerId 2))
      " {\"type\":\"Indirectly\",\"value\":2} "
  -- CR 702.26n: the seat has left the game (CR 800.4k), so the schedule is
  -- rescheduled while the stored player stays who CR 702.26a defines.
  Spec.it s "Orphaned" $
    CommonSpec.assertCodec
      s
      PhasedOut.codec
      (PhasedOut.Orphaned (PlayerId.MkPlayerId 3))
      " {\"type\":\"Orphaned\",\"value\":3} "
  -- CR 610.4: off the untap step's schedule until the ending happens.
  Spec.it s "Until" $
    CommonSpec.assertCodec
      s
      PhasedOut.codec
      (PhasedOut.Until (PlayerId.MkPlayerId 4) (Just (ReturnEnding.Planeswalked (Just (EventGroup.MkEventGroup 5)))) Nothing)
      " {\"type\":\"Until\",\"value\":{\"ending\":{\"type\":\"Planeswalked\",\"value\":5},\"under\":4}} "
  -- CR 610.4 / 101.2: the phase-in was held, so no ending is left.
  Spec.it s "Until with its ending spent" $
    CommonSpec.assertCodec
      s
      PhasedOut.codec
      (PhasedOut.Until (PlayerId.MkPlayerId 1) Nothing Nothing)
      " {\"type\":\"Until\",\"value\":{\"under\":1}} "
  Spec.it s "Until against a source leaving" $
    CommonSpec.assertCodec
      s
      PhasedOut.codec
      (PhasedOut.Until (PlayerId.MkPlayerId 2) (Just (ReturnEnding.Leaves (ObjectId.MkObjectId 6))) Nothing)
      " {\"type\":\"Until\",\"value\":{\"ending\":{\"type\":\"Leaves\",\"value\":6},\"under\":2}} "
  -- Oubliette: the permanent phases in tapped.
  Spec.it s "Until with a phase-in status" $
    CommonSpec.assertCodec
      s
      PhasedOut.codec
      (PhasedOut.Until (PlayerId.MkPlayerId 5) (Just (ReturnEnding.Leaves (ObjectId.MkObjectId 7))) (Just TapState.Tapped))
      " {\"type\":\"Until\",\"value\":{\"ending\":{\"type\":\"Leaves\",\"value\":7},\"phasesIn\":\"Tapped\",\"under\":5}} "
  Spec.it s "has a schema" $
    CommonSpec.assertHasSchema s PhasedOut.codec
