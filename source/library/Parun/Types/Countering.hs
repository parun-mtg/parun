{-# LANGUAGE Safe #-}

module Parun.Types.Countering where

import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.PlayerId as PlayerId

-- | CR 701.6a: one act of COUNTERING a spell or ability, recorded by
-- Parun.Engine.Event.Counterspell.counter, the one funnel.
--
-- TWO GameEvent arms over it, SpellCountered and AbilityCountered: "counters A
-- SPELL" must stay silent when an ability is countered
-- (data/scenarios/board-effect/cr-701-6a-a-countered-ability-is-recorded-so-a-watcher-of-it.json).
data Countering = MkCountering
  { -- | CR 701.6a: what was countered, by its id on the stack, dead once it is read (CR 400.7).
    countered :: ObjectId.ObjectId,
    -- | What did it: the resolving spell itself, or an ability's SOURCE PERMANENT (CR 113.7).
    source :: ObjectId.ObjectId,
    -- | CR 405.4: who controlled `source` AT THE MOMENT IT COUNTERED.
    --
    -- Captured, since by match time a countering SPELL is in a graveyard under
    -- a new id (CR 400.7, 608.2n) and an ABILITY's source may be gone or under
    -- other control.
    controller :: PlayerId.PlayerId,
    -- | CR 601.2i, 603.10e: who cast `countered`; Nothing for an ability or a spell nobody cast.
    caster :: Maybe PlayerId.PlayerId,
    -- | CR 109.4: who controlled `countered` as it was countered, a copy's controller included.
    holder :: PlayerId.PlayerId
  }
  deriving (Eq, Ord, Show)
