{-# LANGUAGE Safe #-}

module Parun.Types.ReturnPermanents where

import qualified Parun.Types.CostAmount as CostAmount
import qualified Parun.Types.Filter as Filter

-- | The payload of Parun.Types.CostComponent's ReturnPermanents arm: CR 118.1's
-- cost written as a return to hand, spent by returning exactly this many
-- permanents the payer chooses out of the ones the Filter admits. Meloku the
-- Clouded Mirror's "Return a land you control to its owner's hand" is the
-- printing, Infernal Harvest's "return X Swamps" the announced count (CR
-- 107.3a, 601.2b), and CR 400.3 is what makes the destination its OWNER's hand.
--
-- PARAMETRIC in the keyword for the Filter it carries, exactly as
-- Parun.Types.CostComponent is.
--
-- Parun.Types.TapPermanents' fields, and a record of its own for that type's
-- reason: count is HOW MANY objects and must be matched exactly. The two are
-- separate types because the ACTIONS differ -- Parun.Engine.Cost pays one with a
-- tap and this one through Parun.Engine.Event.Core.changeZone.
data ReturnPermanents keyword = MkReturnPermanents
  { count :: CostAmount.CostAmount,
    whichPermanents :: Filter.Filter keyword
  }
  deriving (Eq, Ord, Show)
