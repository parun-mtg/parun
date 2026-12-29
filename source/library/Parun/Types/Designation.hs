{-# LANGUAGE Safe #-}

module Parun.Types.Designation where

-- | A designation A PERMANENT can have and nothing else about it, neither an
-- ability nor part of its copiable values: CR 702.112b's renowned, CR 701.37b's
-- monstrous, CR 701.60b's suspected, CR 720.3b's solved, CR 723.3a's prepared,
-- CR 702.171b's saddled, CR 701.64b's harnessed, CR 702.158b's three sectors,
-- CR 702.128b's embalmed and the Unstable FAQ's three sprockets.
--
-- WHERE THE MARK ENDS is a sweep rather than a field: most last until the
-- permanent leaves the battlefield, which CR 400.7's new object gives for free.
-- Saddled also ends with the turn (Parun.Engine.Expiry.dropAtCleanup), and a
-- sector once no player controls a space sculptor
-- (Parun.Engine.SpaceSculptor.lapse).
--
-- CR 701.37c's X rides alongside in Object.designationValues, which only
-- "monstrosity X" writes.
--
-- NOT here, their shapes differing: the Ring-bearer (per player,
-- Object.ringBearerFor), the monarch (GameState.crowns), the city's blessing
-- and enduring story (Player.designations), day and night
-- (Parun.Types.Daytime), goaded (per player and expiring, Object.goadedBy), and
-- a Class level, a number (Object.classLevel).
data Designation
  = -- | CR 702.112b: renowned, the marker rule 702.112a's renown ability sets.
    Renowned
  | -- | CR 701.37b: monstrous, the marker CR 701.37a's monstrosity action sets.
    Monstrous
  | -- | CR 701.60b: suspected, which CR 701.60a's suspect instruction sets and
    -- which a spell or ability can take away again, as `Prepared`.
    Suspected
  | -- | CR 720.3b: solved, the marker CR 720.3a's "to solve" trigger sets and
    -- CR 720.3c's "Solved --" ability is gated on. Renowned's shape: set by a
    -- trigger of the permanent's own, and with no remover.
    Solved
  | -- | CR 702.171b: saddled, the marker CR 702.171a's saddle ability sets on
    -- resolution. Renowned's shape in what sets it and the only mark here that
    -- also ends at end of turn -- see the note above.
    Saddled
  | -- | CR 723.3a: prepared, which only a permanent with a prepare spell may
    -- gain and which mints a copy in exile as it does (CR 723.3c,
    -- Parun.Engine.Prepare). CR 723.3b lets a rule or effect take it away
    -- again.
    Prepared
  | -- | CR 701.64b: harnessed, which CR 701.64a's harness instruction sets and CR
    -- 702.186b's infinity ability is gated on.
    Harnessed
  | -- | CR 702.128b: embalmed, set as a resolving embalm ability creates the token.
    Embalmed
  | -- | CR 702.158b: the alpha sector, one of the three CR 704.5u assigns.
    AlphaSector
  | -- | CR 702.158b: the beta sector.
    BetaSector
  | -- | CR 702.158b: the gamma sector.
    GammaSector
  | -- | The Unstable FAQ's first sprocket, which a Contraption is assembled
    -- onto; CR 701.45a leaves it out of the rules.
    Sprocket1
  | -- | The Unstable FAQ's second sprocket.
    Sprocket2
  | -- | The Unstable FAQ's third sprocket, where the CRANK! counter starts.
    Sprocket3
  deriving (Bounded, Enum, Eq, Ord, Show)
