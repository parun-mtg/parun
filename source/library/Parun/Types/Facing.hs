{-# LANGUAGE Safe #-}

module Parun.Types.Facing where

import qualified Parun.Types.Card as Card
import qualified Parun.Types.FaceDownReason as FaceDownReason
import qualified Parun.Types.FaceDownState as FaceDownState
import qualified Parun.Types.GrantedAbility as GrantedAbility

-- | CR 110.5: face up or face down.
--
-- CR 110.5d scopes the status to permanents, but this field is not: a face-down
-- spell (CR 708.4) and a face-down conspiracy in the command zone (CR 702.106a)
-- carry it too. A card in a hand, a library or a graveyard never does.
--
-- CR 406.3's face-down exile has no relation to it (CR 110.5d); that is
-- Object.exiledFaceDown.
data Facing
  = FaceUp
  | -- | CR 708.2: what the game knows about a face-down object.
    FaceDown (FaceDownState.FaceDownState (GrantedAbility.GrantedAbility Card.Card))
  deriving (Eq, Ord, Show)

-- | A face-down status that lists no characteristics (CR 708.2a), named by the
-- rule that allowed it.
faceDown :: FaceDownReason.FaceDownReason -> Facing
faceDown r = FaceDown (FaceDownState.defaultFor r)

-- | Whether an object has the CR 110.5 status of being face down.
isFaceDown :: Facing -> Bool
isFaceDown x = case x of
  FaceUp -> False
  FaceDown _ -> True

-- | CR 708.6: which ability or rules turned this object over.
reasonOf :: Facing -> Maybe FaceDownReason.FaceDownReason
reasonOf x = case x of
  FaceUp -> Nothing
  FaceDown state -> Just (FaceDownState.reason state)
