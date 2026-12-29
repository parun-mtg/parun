{-# LANGUAGE Safe #-}

module Parun.Types.RequireAttack where

import qualified Parun.Types.Duration as Duration
import qualified Parun.Types.ObjectRef as ObjectRef
import qualified Parun.Types.RecipientRef as RecipientRef
import qualified Parun.Types.RestrictedCreatures as RestrictedCreatures

-- | The payload of Parun.Types.Effect's RequireAttack arm: CR 508.1d's
-- requirement that the creatures named attack what the defender names, or
-- anything when it names nothing, for this duration. The defender is a
-- Parun.Types.RecipientRef, since a creature attacks a player, a planeswalker
-- or a battle (CR 508.1b).
data RequireAttack = MkRequireAttack
  { duration :: Duration.Duration,
    -- | Named for a creature a ref picks at resolution (Alluring Siren), Matching
    -- for CR 611.2c's class re-read at each declaration (Taunt).
    attacker :: RestrictedCreatures.RestrictedCreatures ObjectRef.ObjectRef,
    -- | Nothing names none, "attacks this turn if able" (Courtly Provocateur):
    -- any announcement CR 508.1b admits obeys it.
    defender :: Maybe RecipientRef.RecipientRef
  }
  deriving (Eq, Ord, Show)
