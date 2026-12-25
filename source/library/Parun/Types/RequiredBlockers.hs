{-# LANGUAGE Safe #-}

module Parun.Types.RequiredBlockers where

import qualified Numeric.Natural as Natural

-- | CR 509.1c: how many creatures blocking an attacker obey a group blocking
-- requirement (Parun.Types.RequirementArity.AnySubject).
data RequiredBlockers
  = -- | This many or more: one for "must be blocked if able" (Gaea's Protector),
    -- two for "by two or more creatures" (Gorm the Great).
    AtLeast Natural.Natural
  | -- | Exactly one, as ONE requirement, so a second blocker un-obeys it
    -- (Nacatl War-Pride and its ruling).
    ExactlyOne
  deriving (Eq, Ord, Show)
