{-# LANGUAGE Safe #-}

module Parun.Types.CounterRestriction where

import qualified Parun.Types.Affected as Affected
import qualified Parun.Types.CounterAct as CounterAct
import qualified Parun.Types.CounterKind as CounterKind
import qualified Parun.Types.Keyword as Keyword

-- | CR 101.2 / CR 122.6: an effect saying counters "can't be put on" an object,
-- or "can't be removed from" one. Not a Parun.Types.ReplacementEffect
-- (CR 614.17), and outside the layer system (CR 613.11, 101.2a). One scoped to
-- a PLAYER is Parun.Types.PlayerEffect's CantGetCounters.
--
-- A placement consults this ahead of CR 616.1's loop (CR 614.17c), on the
-- battlefield and as the object enters, and so does CR 122.5's move.
--
-- Gathered LIVE from the battlefield on every placement or removal and never
-- captured. Parun.Engine.CounterRestriction is the only rules module that may
-- interpret it.
data CounterRestriction = MkCounterRestriction
  { -- | What can't be done with the counters.
    --
    -- Unprinted: a removal refused for any kind but a stun counter, which
    -- damage (CR 120.3c, 120.3h), CR 606.6's loyalty cost and what a removed
    -- counter prevents or replaces (CR 122.1c) would each have to answer.
    -- Parun.CardSpec's "no card forbids removing any but a stun counter"
    -- keeps it out of card data.
    act :: CounterAct.CounterAct,
    -- | The RESTRICTED objects, an Affected so that the set is re-derived on every ask.
    affected :: Affected.Affected,
    -- | Which KIND of counter the prohibition refuses, or Nothing for every kind.
    kind :: Maybe (CounterKind.CounterKind Keyword.Keyword)
  }
  deriving (Eq, Ord, Show)
