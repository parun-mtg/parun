{-# LANGUAGE Safe #-}

module Parun.Types.ActiveObjectProhibition where

import qualified Parun.Types.Expiry as Expiry
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.Prohibition as Prohibition
import qualified Parun.Types.RestrictedCreatures as RestrictedCreatures
import qualified Parun.Types.Timestamp as Timestamp

-- | CR 611.2a / 613.11: a stored, resolution-generated prohibition over the
-- objects it names or a class of them, outside the layer system, so an
-- ability-removing effect leaves it standing. Runtime-only: card data writes
-- Parun.Types.Prohibit.
--
-- A Named row holds the ObjectId the ref named as the ability resolved, so a
-- permanent bounced and replayed is a new object it never named (CR 400.7)
-- (data/scenarios/activation-prohibition/cr-400-7-a-troll-bounced-by-unsummon-and-replayed-the-same-turn-is-no-longer-prohibited.json).
-- A Matching row is CR 611.2c's class, read against the live board.
--
-- No rule observes `timestamp`, since two prohibitions cannot conflict;
-- Parun.Engine.PlayerView.ruleChanges reads it.
data ActiveObjectProhibition = MkActiveObjectProhibition
  { source :: ObjectId.ObjectId,
    -- | CR 109.5's "you" for a Matching class, baked at resolution: the source may be gone.
    controller :: PlayerId.PlayerId,
    timestamp :: Timestamp.Timestamp,
    expiry :: Expiry.Expiry,
    what :: Prohibition.Prohibition,
    -- | The objects the prohibition covers.
    affected :: RestrictedCreatures.RestrictedCreatures ObjectId.ObjectId
  }
  deriving (Eq, Ord, Show)
