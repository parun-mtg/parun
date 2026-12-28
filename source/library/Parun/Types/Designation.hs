{-# LANGUAGE Safe #-}

module Parun.Types.Designation where

-- | A designation A PERMANENT can have and nothing else about it: CR 702.112b's
-- renowned, CR 701.37b's monstrous, CR 701.60b's suspected, CR 720.3b's solved,
-- CR 723.3a's prepared, CR 702.171b's saddled and CR 701.64b's harnessed. Those
-- rules word the mark alike -- only a permanent can have it, and it is "neither
-- an ability nor part of the permanent's copiable values", where CR 723.3a
-- leaves that half to CR 707.2's definition -- so they are one
-- payload rather than a field, an opcode and a read atom apiece
-- (Parun.Types.Object's `designations`, Effect.Designate,
-- Quantity.HasDesignation, Filter.HasDesignation). CR 702.158b makes its three
-- sectors permanent-only and not copiable too, so they join them, and so do the
-- Unstable FAQ's three sprockets, which only an assembled Contraption has. CR
-- 702.128b's embalmed is no characteristic (CR 109.3) and so not copiable
-- either, and joins them on that ground.
--
-- WHERE THE MARK ENDS is the one axis they do not share, and it is a sweep
-- rather than a field: all but saddled and the sectors last until the permanent
-- leaves the battlefield, which CR 400.7's new object gives for free, and CR
-- 702.171b adds "or the end of the turn" to saddled alone --
-- Parun.Engine.Expiry.dropAtCleanup's clearedSaddles. That is not the objection
-- that keeps goaded out below, which is per-PLAYER as well as expiring. CR
-- 702.158b ends a sector earlier still, once no player controls a space
-- sculptor (Parun.Engine.SpaceSculptor.lapse).
--
-- CR 701.37c's X rides alongside rather than inside: Object.designationValues
-- keys a number by which mark set it, and Quantity.DesignationValue reads one
-- back. Only "monstrosity X" writes one, so it is a second field and not a
-- payload on this type.
--
-- A payload and not a constructor apiece, by Parun.Types.Scaling's argument:
-- what separates renown from monstrosity is WHICH mark, which is a value.
--
-- NOT here, their shapes differing: the Ring-bearer (per player,
-- Object.ringBearerFor), the monarch (GameState.crowns), the city's blessing and
-- enduring story (Player.designations), day and night (Parun.Types.Daytime),
-- goaded (per player and expiring, Object.goadedBy), and a Class level, a number
-- (Object.classLevel).
--
-- Suspected alone carries rules of its own beyond the mark (CR 701.60c), read off
-- this constructor by Parun.Engine.Projection and Parun.Engine.CombatRestriction;
-- Prepared alone has a rule gating the gain (CR 723.3a, Parun.Engine.Prepare).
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
  | -- | CR 723.3b: prepared, which CR 723.3a's "becomes prepared" instruction
    -- sets and which CR 723.3b lets a rule or effect take away again --
    -- Suspected's shape rather than Renowned's.
    --
    -- Two clauses of CR 723.3a are gates the other marks have no counterpart for,
    -- and Parun.Engine.Prepare holds both: "a permanent can't gain this
    -- designation unless it has a prepare spell", and it may not gain one it
    -- already has -- which is Effect.Designate's standing transition guard.
    -- Gaining it is not only a write, either: CR 723.3c mints a copy of the
    -- permanent in exile at the same moment, which is
    -- Parun.Engine.Prepare.mintOnDesignated, run in the same breath as the
    -- set-insert the others take alone.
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
