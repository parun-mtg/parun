{-# LANGUAGE Safe #-}

module Parun.Types.TargetedSubject where

import qualified Parun.Types.ActingPermanent as ActingPermanent
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.SourcePlayer as SourcePlayer

-- | CR 115.1 / 601.2c: which targets a becomes-targeted condition watches --
-- permanents, players standing in a relation to CR 109.5's "you", or both.
data TargetedSubject
  = -- | CR 702.21a / 601.2c: a permanent, or a spell or card under BecomesTargetedTrigger.zones.
    Permanent ActingPermanent.ActingPermanent
  | -- | CR 109.5: a player alone.
    Player PlayerRelation.PlayerRelation
  | -- | CR 115.1: a player or a permanent.
    PlayerOrPermanent PlayerRelation.PlayerRelation ActingPermanent.ActingPermanent
  | -- | CR 303.4b / 607.2d: the player this ability's source names.
    --
    -- Unprinted: the enchanted player. Parun.EffectLintSpec's "CR 303.4b no
    -- card watches the enchanted player become a target" keeps it out.
    NamedBySource SourcePlayer.SourcePlayer
  deriving (Eq, Ord, Show)

-- | The permanent the subject admits, if any.
permanentOf :: TargetedSubject -> Maybe ActingPermanent.ActingPermanent
permanentOf x = case x of
  Permanent p -> Just p
  Player _ -> Nothing
  PlayerOrPermanent _ p -> Just p
  NamedBySource _ -> Nothing

-- | How a targeted player must stand to CR 109.5's "you" to be admitted;
-- Nothing where no relation decides, NamedBySource included.
playerOf :: TargetedSubject -> Maybe PlayerRelation.PlayerRelation
playerOf x = case x of
  Permanent _ -> Nothing
  Player r -> Just r
  PlayerOrPermanent r _ -> Just r
  NamedBySource _ -> Nothing
