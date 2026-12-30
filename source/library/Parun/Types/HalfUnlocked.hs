{-# LANGUAGE Safe #-}

module Parun.Types.HalfUnlocked where

import qualified Parun.Types.CardName as CardName
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.PlayerId as PlayerId

-- | CR 709.5e: a door of a Room was unlocked -- which permanent, who unlocked
-- it, which half, and whether that unlock completed the card.

-- The Bool is CR 709.5i's "fully unlocks", carried because the Room may have
-- left the battlefield or opened its other door by the time a trigger is
-- matched.
--
-- A write that gives both designations at once records one event per
-- designation (CR 709.5h) and sets this on exactly one, so CR 709.5i's ability
-- triggers once.
--
-- The PLAYER is rule 709.5e's payer, rule 709.5f's resolving object's
-- controller, or the controller of rule 709.5d's entering permanent.
data HalfUnlocked = MkHalfUnlocked
  { object :: ObjectId.ObjectId,
    actor :: PlayerId.PlayerId,
    name :: CardName.CardName,
    fully :: Bool
  }
  deriving (Eq, Ord, Show)
