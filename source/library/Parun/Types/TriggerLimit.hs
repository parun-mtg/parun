{-# LANGUAGE Safe #-}

module Parun.Types.TriggerLimit where

import qualified Parun.Types.SpentOn as SpentOn

-- | The printed riders "This ability triggers only once [each turn]" and
-- CR 603.2h's "Do this only once each turn", a property of the ability, and the
-- sharing of docs/decisions/whether-two-fioran-reformists-make-two-democracies.md.
--
-- An ability gained after the turn's first matching event still triggers under
-- this rider (Cursed Wombat's ruling), and not under
-- Parun.Types.TriggerFrequency's narrowing of the event (Attended Healer's
-- ruling).
data TriggerLimit
  = -- | CR 603.2c: every occurrence of its trigger event.
    Unlimited
  | -- | A limit renewed each turn, spent by what the payload names.
    PerTurn SpentOn.SpentOn
  | -- | At most one triggering per game (Parun.Types.History.triggeredThisGame).
    OncePerGame
  | -- | One triggering for each occurrence, however many objects have the ability (Fioran Reformist).
    SharedByBearers
  deriving (Eq, Ord, Show)
