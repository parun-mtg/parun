{-# LANGUAGE Safe #-}

module Parun.Types.UntapRestriction where

import qualified Parun.Types.Affected as Affected
import qualified Parun.Types.Condition as Condition
import qualified Parun.Types.UntapHold as UntapHold

-- | CR 502.3 / CR 101.2: one printed rule about the untap step's untaps: a
-- subject, what holds it back, and the "as long as" it applies under
-- (CR 611.3a). Outside the layer system (CR 613.11), and gathered live at each
-- untap step.
--
-- An untap the untap step does not perform (CR 701.26b) is not touched, but for
-- UntapHold.Never. A one-shot "next untap step" is Object.doesNotUntapFor, an
-- exert payment Object.exertedBy (CR 508.1g), and a resolution's row
-- Parun.Types.ActiveObjectProhibition.
data UntapRestriction = MkUntapRestriction
  { -- | CR 611.3a: which permanents it holds back or a cap counts, re-derived every untap step.
    affected :: Affected.Affected,
    hold :: UntapHold.UntapHold,
    -- | CR 611.3a: the condition it applies under, read at each untap step; Nothing is always.
    while :: Maybe Condition.Condition
  }
  deriving (Eq, Ord, Show)
