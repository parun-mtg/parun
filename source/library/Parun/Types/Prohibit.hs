{-# LANGUAGE Safe #-}

module Parun.Types.Prohibit where

import qualified Parun.Types.Duration as Duration
import qualified Parun.Types.ObjectRef as ObjectRef
import qualified Parun.Types.Prohibition as Prohibition
import qualified Parun.Types.RestrictedCreatures as RestrictedCreatures

-- | The payload of Parun.Types.Effect's Prohibit arm: CR 101.2's "can't",
-- standing over the objects 'affected' describes for 'duration' (CR 611.2a). It
-- outlives its source, where a printed carrier
-- (Parun.Types.ActivationProhibition and its siblings) is gathered live off
-- one.
--
-- Hurr Jackal's is @Prohibit Regenerate UntilEndOfTurn (Named (InSlot
-- target))@, and Bad Wolf Bay's @Prohibit (EnterFrom Exile) UntilEndOfTurn
-- (Matching IsCard)@.
--
-- Teferi, Timeless Voyager's "they can't phase in" is written BEFORE its
-- PhaseOut: a Named ref reads the battlefield, which they have left once that
-- has resolved. The reversed order is not observable.
--
-- No CR 605.1a kind for Activate and no CR 509.1b "unless" gate for Block: no
-- printing of the sentence states one.
data Prohibit = MkProhibit
  { what :: Prohibition.Prohibition,
    duration :: Duration.Duration,
    -- | Named for the permanents a ref picks at resolution (Hurr Jackal), Matching
    -- for CR 611.2c's class re-read whenever the prohibition is asked
    -- (Exhaustion).
    affected :: RestrictedCreatures.RestrictedCreatures ObjectRef.ObjectRef
  }
  deriving (Eq, Ord, Show)
