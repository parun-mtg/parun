{-# LANGUAGE Safe #-}

module Parun.Types.Counterability where

import qualified Parun.Types.Condition as Condition

-- | Whether a spell can be countered (CR 701.6a), a property of the OBJECT
-- (CR 113.6g). The counterspell still resolves and still legally targeted the
-- spell (CR 101.2).
--
-- CantBeCountered's condition is judged when a counter reaches the spell, with
-- the spell's controller as "you"; Nothing is unconditional.
--
-- SELF-referential, unlike Parun.Types.PlayerEffect.CantBeCountered, a
-- battlefield permanent's ability about OTHER objects, and
-- Parun.Types.ManaRider's (CR 106.6).
-- Parun.Engine.Event.Counterspell.counterOne asks all three
-- (data/scenarios/cast-permission/cr-113-6g-a-prowling-serpopard-spell-can-t-be-countered-with.json).
data Counterability
  = Counterable
  | CantBeCountered (Maybe Condition.Condition)
  deriving (Eq, Ord, Show)
