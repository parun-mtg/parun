{-# LANGUAGE Safe #-}

module Parun.Types.TriggeredAbilitySource where

import qualified Data.Map.Strict as Map
import qualified Parun.Types.AbilityName as AbilityName
import qualified Parun.Types.Acquisition as Acquisition
import qualified Parun.Types.Card as Card
import qualified Parun.Types.GrantedAbility as GrantedAbility
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.Timestamp as Timestamp
import qualified Parun.Types.TriggeredAbility as TriggeredAbility

-- | CR 603.3: a triggered ability on the stack -- the source permanent's id
-- plus the ability, which travels with the object so it resolves even if the
-- source leaves (CR 113.7a). Parun.Types.TriggerSource is the PRE-stack notion,
-- while CR 603.3b's ordering is still being chosen.
data TriggeredAbilitySource = MkTriggeredAbilitySource
  { source :: ObjectId.ObjectId,
    ability :: TriggeredAbility.TriggeredAbility Card.Card (GrantedAbility.GrantedAbility Card.Card),
    -- | CR 603.7a: when the DELAYED ability this object came from was created,
    -- and Nothing for an ability the source itself has. CR 701.27g and CR
    -- 701.28f measure a delayed ability's transform or convert from its
    -- creation and every other ability's from CR 613.7d's placement stamp
    -- (Parun.Engine.Resolve.Common.alreadyTurnedFor).
    --
    -- Carried rather than looked up: a one-shot entry is retired as it fires
    -- (Parun.Engine.Event.Trigger.delayedPending).
    createdAt :: Maybe Timestamp.Timestamp,
    -- | CR 113.7a / 603.7: the delayed abilities the source's rules text
    -- declared as this ability triggered (PendingTrigger.delayed), frozen with
    -- it: the ability exists independently of its source, so a copy effect or
    -- text change on the source afterwards does not change what its arms
    -- create.
    delayed :: Map.Map AbilityName.AbilityName (TriggeredAbility.TriggeredAbility Card.Card (GrantedAbility.GrantedAbility Card.Card)),
    -- | CR 607.5: the acquisition the ability came with on its source, frozen
    -- as it was put on the stack (CR 113.7a), so what it notes is linked to the
    -- pair it belongs to whatever the source becomes a copy of afterwards.
    -- Parun.Engine.Game.acquisitionFor's answer for an ability the source has,
    -- and Own for a delayed one, which is linked to nothing on the source.
    acquisition :: Acquisition.Acquisition,
    -- | CR 612.1: `ability` as its source's copiable values print it, frozen
    -- as it was put on the stack, where a text change had rewritten it, and Nothing
    -- where none had (Parun.Engine.Projection.unrewrittenTriggeredAbility). What a
    -- per-turn memory of the ability is keyed by, a text change leaving it the
    -- same ability.
    printed :: !(Maybe (TriggeredAbility.TriggeredAbility Card.Card (GrantedAbility.GrantedAbility Card.Card)))
  }
  deriving (Eq, Ord, Show)
