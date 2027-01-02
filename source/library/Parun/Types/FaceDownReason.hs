{-# LANGUAGE Safe #-}

module Parun.Types.FaceDownReason where

-- | CR 708.6: what ability or rules caused a permanent to be face down, which
-- decides the turn-face-up procedures that exist (CR 708.7).
--
-- Rides Facing.FaceDown and not Object: turning face up and CR 400.7's new
-- incarnation both erase the status, and so the reason with it.
data FaceDownReason
  = -- | CR 702.37c: cast face down using a morph ability.
    Morphed
  | -- | CR 702.168b: cast face down using a disguise ability.
    Disguised
  | -- | CR 701.40a: manifested, the one reason that unlocks CR 701.40b's procedure.
    Manifested
  | -- | CR 701.58a: cloaked, the reason CR 701.58b's procedure asks for.
    Cloaked
  | -- | CR 708.2a: a face-up permanent turned face down, which itself opens no way back (CR 708.7).
    --
    -- CR 702.37e still turns it face up if the card would have a morph cost,
    -- asking about the card rather than this.
    TurnedFaceDown
  | -- | CR 708.3: put onto the battlefield face down by an effect that names no keyword action.
    --
    -- Opens no procedure, but CR 702.37e and CR 702.168d ask about the card, so
    -- may still turn it.
    EnteredFaceDown
  | -- | CR 708.2a / 708.4: cast face down by an effect that allowed it. Opens no procedure.
    CastFaceDown
  | -- | CR 702.106a: a hidden agenda's conspiracy card, whose own way back up is CR 702.106c.
    HiddenAgenda
  | -- | Command From the Shadows: a commander secret in the command zone until first cast or revealed.
    SecretCommander
  deriving (Bounded, Enum, Eq, Ord, Show)
