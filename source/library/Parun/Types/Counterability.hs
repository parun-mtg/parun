{-# LANGUAGE Safe #-}

module Parun.Types.Counterability where

import qualified Parun.Types.Condition as Condition

-- | Whether a spell can be countered (CR 701.6a).
--
-- CR 113.6g makes this a property of the OBJECT and not of the countering effect,
-- so Rending Volley carries it and Cancel does not -- the opposite arrangement
-- from Parun.Types.Regenerability, which rides the DESTRUCTION. A regeneration
-- prohibition printed apart from any destruction (Hurr Jackal's) does not
-- change that: CR 701.19c stores it and folds it into the destruction's
-- Regenerability, so it is a property of the permanent no more than Terror's is.
--
-- CR 101.2 is why a gate is the right shape rather than a negotiation: Cancel
-- still resolves and still legally targeted the spell (CR 113.6g grants no
-- targeting immunity, so this is not shroud); it simply fails to counter it.
--
-- Not a Bool, for the reason Regenerability, TapState and Sickness are not:
-- CantBeCountered names the rule at the site that reads it.
--
-- CantBeCountered's condition is an ability word's "if" (Exquisite Firecraft's
-- spell mastery, CR 207.2c), judged when a counter reaches the spell, with the
-- spell's controller as "you" (its ruling); Nothing is unconditional.
--
-- On the CARD rather than as a StaticAbility, though it is one under CR 604.1: it
-- has no layer, no affected set and modifies no characteristic.
--
-- SELF-referential (CR 113.6g), which separates it from
-- Parun.Types.PlayerEffect.CantBeCountered, a battlefield permanent's ability
-- about OTHER objects. A third carrier is the mana's (Parun.Types.ManaRider, CR
-- 106.6). Parun.Engine.Event.Counterspell.counterOne asks all three;
-- data/scenarios/cast-permission's Prowling Serpopard proves the first two apart.
data Counterability
  = Counterable
  | CantBeCountered (Maybe Condition.Condition)
  deriving (Eq, Ord, Show)
