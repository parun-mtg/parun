{-# LANGUAGE Safe #-}

module Parun.Types.Facing where

import qualified Parun.Types.Card as Card
import qualified Parun.Types.FaceDownReason as FaceDownReason
import qualified Parun.Types.FaceDownState as FaceDownState
import qualified Parun.Types.GrantedAbility as GrantedAbility

-- | CR 110.5: face up or face down. A second type rather than more
-- constructors on TapState, CR 110.5 making the status categories
-- INDEPENDENT.
--
-- CR 110.5d scopes the STATUS to permanents, but this field is not: a
-- face-down SPELL (CR 708.4) and a face-down CONSPIRACY in the command zone
-- (CR 702.106a) carry it too. A card in a hand, a library or a graveyard never
-- does: nothing writes FaceDown there, and Object.newIncarnation puts every
-- such card back to FaceUp.
--
-- CR 406.3's face-down EXILE has no relation to this status (CR 110.5d); that
-- is Object.exiledFaceDown.
data Facing
  = FaceUp
  | -- | CR 708.2: what the game knows about a face-down object, which
    -- Parun.Types.FaceDownState carries and documents.
    FaceDown (FaceDownState.FaceDownState (GrantedAbility.GrantedAbility Card.Card))
  deriving (Eq, Ord, Show)

-- | CR 708.2a's face-down status -- what every producer that lists no
-- characteristics writes, named by the rule that allowed it.
faceDown :: FaceDownReason.FaceDownReason -> Facing
faceDown r = FaceDown (FaceDownState.defaultFor r)

-- | Whether an object is face down at all, for a reader that wants the CR 110.5
-- STATUS rather than the list on it.
isFaceDown :: Facing -> Bool
isFaceDown x = case x of
  FaceUp -> False
  FaceDown _ -> True

-- | CR 708.6's fact on its own: which ability or rules turned this object over,
-- or Nothing for an object that is face up and so was turned over by none.
reasonOf :: Facing -> Maybe FaceDownReason.FaceDownReason
reasonOf x = case x of
  FaceUp -> Nothing
  FaceDown state -> Just (FaceDownState.reason state)
