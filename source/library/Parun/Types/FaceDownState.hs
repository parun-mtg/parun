{-# LANGUAGE Safe #-}

module Parun.Types.FaceDownState where

import qualified Data.Set as Set
import qualified Parun.Types.FaceDownCharacteristics as FaceDownCharacteristics
import qualified Parun.Types.FaceDownReason as FaceDownReason
import qualified Parun.Types.TurnUpEvent as TurnUpEvent

-- | CR 708.2: what the game knows about a face-down object: the ability or
-- rules that allowed it to be face down (CR 708.6), the characteristics that
-- allower listed for it, and the one replacement an allower has scoped to the
-- status.
data FaceDownState ability = MkFaceDownState
  { reason :: FaceDownReason.FaceDownReason,
    listed :: FaceDownCharacteristics.FaceDownCharacteristics ability,
    -- | CR 614.1a: the events the allower turns this object face up before, ending with the status.
    turnsUpBefore :: Set.Set TurnUpEvent.TurnUpEvent
  }
  deriving (Eq, Ord, Show)

-- | CR 708.2a's list for a producer that specifies no characteristics of its
-- own; a hidden agenda's conspiracy has none at all (CR 315.5b), nor a secret commander
-- (docs/decisions/whether-a-commander-kept-secret-has-its-characteristics.md).
defaultFor :: FaceDownReason.FaceDownReason -> FaceDownState ability
defaultFor r =
  let listing = case r of
        FaceDownReason.HiddenAgenda -> FaceDownCharacteristics.noneValue
        FaceDownReason.SecretCommander -> FaceDownCharacteristics.noneValue
        _ -> FaceDownCharacteristics.defaultValue
   in MkFaceDownState {reason = r, listed = listing, turnsUpBefore = Set.empty}
