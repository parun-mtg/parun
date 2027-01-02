{-# LANGUAGE Safe #-}

module Parun.Types.Designation where

-- | A designation A PERMANENT can have and nothing else about it, neither an
-- ability nor part of its copiable values. One held per player, by a player or
-- by the game is stored elsewhere, as is a Class level.
--
-- Most last until the permanent leaves the battlefield, which CR 400.7's new
-- object gives for free. Saddled also ends with the turn
-- (Parun.Engine.Expiry.dropAtCleanup), and a sector once no player controls a
-- space sculptor (Parun.Engine.SpaceSculptor.lapse).
--
-- CR 701.37c's X rides alongside in Object.designationValues.
data Designation
  = -- | CR 702.112b: renowned, the marker rule 702.112a's renown ability sets.
    Renowned
  | -- | CR 701.37b: monstrous, the marker CR 701.37a's monstrosity action sets.
    Monstrous
  | -- | CR 701.60b: suspected, which a spell or ability can take away again.
    Suspected
  | -- | The Miniaturizer's soospected: first strike and "can't block", and not suspected.
    Soospected
  | -- | CR 720.3b: solved, which CR 720.3c's "Solved --" ability is gated on.
    Solved
  | -- | CR 702.171b: saddled, the only mark here that also ends at end of turn.
    Saddled
  | -- | CR 723.3a: prepared, which mints a copy in exile (CR 723.3c) and can be lost (CR 723.3b).
    Prepared
  | -- | CR 701.64b: harnessed, which CR 702.186b's infinity ability is gated on.
    Harnessed
  | -- | CR 702.128b: embalmed, set as a resolving embalm ability creates the token.
    Embalmed
  | -- | CR 702.158b: the alpha sector, one of the three CR 704.5u assigns.
    AlphaSector
  | -- | CR 702.158b: the beta sector.
    BetaSector
  | -- | CR 702.158b: the gamma sector.
    GammaSector
  | -- | The Unstable FAQ's first sprocket; CR 701.45a leaves it out of the rules.
    Sprocket1
  | -- | The Unstable FAQ's second sprocket.
    Sprocket2
  | -- | The Unstable FAQ's third sprocket, where the CRANK! counter starts.
    Sprocket3
  | -- | It shared its feelings, which no rule defines (The Sad Creaturez).
    SharedFeelings
  | -- | Four-faced's stage, which no rule defines: its number is the designation's value, 1 without one.
    Stage
  deriving (Bounded, Enum, Eq, Ord, Show)
