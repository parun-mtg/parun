{-# LANGUAGE Safe #-}

module Parun.Types.ActiveObjectProhibition where

import qualified Parun.Types.Expiry as Expiry
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.Prohibition as Prohibition
import qualified Parun.Types.RestrictedCreatures as RestrictedCreatures
import qualified Parun.Types.Timestamp as Timestamp

-- | CR 611.2a / 613.11: a stored, resolution-generated prohibition over the
-- objects it names or a class of them, held in StoredEffects.objectProhibitions
-- and left by Parun.Types.Effect's Prohibit. Read through
-- Parun.Engine.RestrictedCreatures.prohibited. Runtime-only: card data writes
-- Parun.Types.Prohibit.
--
-- OUTSIDE the layer system (CR 613.11), so an ability-removing effect leaves it
-- standing.
--
-- A Named row holds the ObjectId the ref named as the ability resolved. A
-- permanent bounced and replayed is a new object the row never named (CR
-- 400.7), and the row dangles until its expiry sweeps it;
-- data/scenarios/activation-prohibition/'s CR 400.7 Troll proves it. A Matching
-- row is CR 611.2c's class, read against the live board whenever the
-- prohibition is asked.
--
-- `expiry` decides when a Parun.Engine.Expiry sweep drops it (CR 514.2, 611.2a,
-- 611.2b). `timestamp` is stored for CR 613.7. No rule observes it, since two
-- prohibitions cannot conflict; Parun.Engine.PlayerView.ruleChanges reads it.
--
-- No CR 116.2d name: a stored row has outlived the ability that made it, so
-- Parun.Engine.IgnoredAbility is never asked about one.
data ActiveObjectProhibition = MkActiveObjectProhibition
  { source :: ObjectId.ObjectId,
    -- | CR 109.5's "you" for a Matching class, baked at resolution:
    -- Parun.Types.ActiveAttackRequirement's reason.
    controller :: PlayerId.PlayerId,
    timestamp :: Timestamp.Timestamp,
    expiry :: Expiry.Expiry,
    what :: Prohibition.Prohibition,
    -- | The objects the prohibition covers.
    affected :: RestrictedCreatures.RestrictedCreatures ObjectId.ObjectId
  }
  deriving (Eq, Ord, Show)
