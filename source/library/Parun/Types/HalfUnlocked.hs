{-# LANGUAGE Safe #-}

module Parun.Types.HalfUnlocked where

import qualified Parun.Types.CardName as CardName
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.PlayerId as PlayerId

-- | CR 709.5e: a door of a Room was unlocked -- which permanent, who unlocked
-- it, which half, and whether that unlock completed the card.

-- The Bool is CR 709.5i's "fully unlocks", carried rather than re-derived when
-- a trigger is matched, because by then the Room may have left the battlefield
-- or opened its other door.
--
-- A write that gives both designations at once records one event per
-- designation (CR 709.5h) and sets this on exactly one of them, so CR 709.5i's
-- "has neither designation and gains both" ability triggers once. Which of the
-- events carries it is unobservable.
--
-- The PLAYER is CR 709.5h/709.5i's "a player unlocks": rule 709.5e's payer,
-- rule 709.5f's resolving object's controller, and for rule 709.5d's entry
-- designation the controller of the permanent that entered.
data HalfUnlocked = MkHalfUnlocked
  { object :: ObjectId.ObjectId,
    actor :: PlayerId.PlayerId,
    name :: CardName.CardName,
    fully :: Bool
  }
  deriving (Eq, Ord, Show)
