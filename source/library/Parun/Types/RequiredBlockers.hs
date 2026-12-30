{-# LANGUAGE Safe #-}

module Parun.Types.RequiredBlockers where

import qualified Numeric.Natural as Natural

-- | CR 509.1c: how many creatures blocking an attacker obey a group blocking
-- requirement (Parun.Types.RequirementArity.AnySubject).
data RequiredBlockers
  = -- | This many or more; one is "must be blocked if able".
    AtLeast Natural.Natural
  | -- | Exactly one, as ONE requirement, so a second blocker un-obeys it (Nacatl War-Pride).
    ExactlyOne
  deriving (Eq, Ord, Show)
