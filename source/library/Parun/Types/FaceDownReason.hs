{-# LANGUAGE Safe #-}

module Parun.Types.FaceDownReason where

-- | CR 708.6: what ability or rules caused a permanent to be face down, which
-- decides the turn-face-up procedures that exist (CR 708.7).
--
-- Rides Facing.FaceDown and not Object: turning face up and CR 400.7's new
-- incarnation both erase the status, and so the reason with it (CR 701.40a).
-- Not a characteristic, so not a field of FaceDownCharacteristics (CR 708.2).
data FaceDownReason
  = -- | CR 702.37c: cast face down using a morph ability, "turn it face down and
    -- announce that you're using a morph ability".
    Morphed
  | -- | CR 702.168b: cast face down using a disguise ability. Its own arm and
    -- not Morphed because a player must be able to answer CR 708.6's question;
    -- the listing rides Facing.FaceDown.
    Disguised
  | -- | CR 701.40a: manifested, i.e. put onto the battlefield face down by the
    -- keyword action. The one reason that unlocks CR 701.40b's procedure.
    Manifested
  | -- | CR 701.58a: cloaked, i.e. put onto the battlefield face down by that
    -- keyword action. Neither Manifested nor Disguised, because CR 701.58b's
    -- procedure has this reason for its subject.
    Cloaked
  | -- | CR 708.2a's other producer: a face-up permanent turned face down by a
    -- spell or ability, Backslide's "turn target creature with a morph ability
    -- face down". CR 708.7's permission does NOT follow from this one -- nothing
    -- about being turned face down allows turning back up -- which is why it is
    -- its own arm rather than folded in with Morphed. A permanent turned face
    -- down this way is still turnable by CR 702.37e if the card would have a
    -- morph cost, and that rule asks about the CARD rather than about this.
    TurnedFaceDown
  | -- | CR 708.3: put onto the battlefield face down by an effect that names no
    -- keyword action (Yedora, Grave Gardener; Missy).
    --
    -- Not Manifested, whose allower also allows turning face up (CR 701.40b,
    -- 708.7), and not TurnedFaceDown, since CR 708.3 turns the object face down
    -- before it enters. Opens no procedure, but CR 702.37e's and CR 702.168d's
    -- subjects ask about the card, so a Yedora'd morph card is still turnable
    -- by those.
    EnteredFaceDown
  | -- | CR 708.2a / 708.4: cast face down by an effect that allowed it, no
    -- keyword behind it (Illusionary Mask). Opens no procedure of its own,
    -- EnteredFaceDown's posture one rule over.
    CastFaceDown
  | -- | CR 702.106a: a conspiracy card put into the command zone face down by its
    -- hidden agenda. CR 702.106c is its own way back up
    -- (Parun.Types.Action.TurnConspiracyFaceUp), so no
    -- Parun.Types.TurnUpProcedure arm opens for it.
    HiddenAgenda
  deriving (Bounded, Enum, Eq, Ord, Show)
