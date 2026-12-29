{-# LANGUAGE Safe #-}

module Parun.Types.TriggerEntry where

import qualified Parun.Types.Card as Card
import qualified Parun.Types.GrantedAbility as GrantedAbility
import qualified Parun.Types.TriggerSource as TriggerSource
import qualified Parun.Types.TriggeredAbility as TriggeredAbility

-- | CR 603.3b: ONE ENTRY of the ordering choice, in which each player puts the
-- triggered abilities they control on the stack in any order they choose: the
-- part of a Parun.Types.PendingTrigger the player being asked is shown.
--
-- `bindings` is deliberately ABSENT: a Soul Warden watching two creatures enter
-- contributes two entries differing only in which creature each remembers (CR
-- 603.2c), and showing it would raise a question with no answer. Equal entries
-- need NOT be interchangeable (Aether Flash's are not), and
-- Parun.Engine.Engine.orderInert, not this type, tells them apart.
--
-- `source` is what the ability hangs on (CR 113.7), or CR 726.2's absence of
-- one. `ability` is the DISCRIMINATOR (#61): a source with two DISTINCT
-- triggered abilities keyed on one event puts two entries into a single choice
-- -- Hero of Bladehold's battle cry (CR 702.91a) beside its printed attack
-- trigger, whose order decides whether the tokens are pumped.
--
-- The ABILITY ITSELF rather than an ordinal index: value equality makes a card
-- printing the same ability TWICE offer equal entries, and there is no one list
-- to index into, a trigger also reaching the batch from last known information,
-- a minted keyword or the CR 603.7 delayed store.
--
-- The ability's name is shown as written (Parun.Engine.Engine.entryOf), not as
-- Parun.Engine.Binding.acquiredFrom names a rider grant for its granter, so two
-- granters' grants of one ability stay equal entries here.
data TriggerEntry = MkTriggerEntry
  { source :: TriggerSource.TriggerSource,
    ability :: TriggeredAbility.TriggeredAbility Card.Card (GrantedAbility.GrantedAbility Card.Card)
  }
  deriving (Eq, Ord, Show)
