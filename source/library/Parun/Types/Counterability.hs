{-# LANGUAGE Safe #-}

module Parun.Types.Counterability where

import qualified Parun.Types.Condition as Condition

-- | Whether a spell can be countered (CR 701.6a). A property of the OBJECT (CR
-- 113.6g) and not of the countering effect, where Parun.Types.Regenerability
-- rides the DESTRUCTION. The counterspell still resolves and still legally
-- targeted the spell; it simply fails to counter it (CR 101.2).
--
-- CantBeCountered's condition is an ability word's "if" (Exquisite Firecraft's
-- spell mastery, CR 207.2c), judged when a counter reaches the spell, with the
-- spell's controller as "you" (its ruling); Nothing is unconditional.
--
-- SELF-referential, unlike Parun.Types.PlayerEffect.CantBeCountered, a
-- battlefield permanent's ability about OTHER objects. A third carrier is the
-- mana's (Parun.Types.ManaRider, CR 106.6).
-- Parun.Engine.Event.Counterspell.counterOne asks all three;
-- data/scenarios/cast-permission's Prowling Serpopard proves the first two
-- apart.
data Counterability
  = Counterable
  | CantBeCountered (Maybe Condition.Condition)
  deriving (Eq, Ord, Show)
