{-# LANGUAGE Safe #-}

module Parun.Types.DeclarationTrigger where

import qualified Parun.Types.AttackCount as AttackCount
import qualified Parun.Types.Batching as Batching
import qualified Parun.Types.Condition as Condition
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.TriggerFrequency as TriggerFrequency

-- | CR 508.3c / 508.3d: which player's declaration fires the ability, and the
-- creatures it has to have declared -- Nothing for CR 508.3d's "whenever [a
-- player] attacks". The frequency narrows the event to the player's first such
-- declaration of the turn (Desert Were-Worm). The condition is a state that
-- holds as the player attacks (The Chief Warg), never re-checked as
-- TriggeredAbility.intervening would be (CR 603.4). A OneOrMore batching is
-- "whenever one or more creatures attack" (Lightmine Field), which names no
-- attacking player: once for a team's whole combined attack (CR 805.10b), where
-- EachOccurrence is once per declaring player.
data DeclarationTrigger = MkDeclarationTrigger
  { player :: PlayerRelation.PlayerRelation,
    attackers :: Maybe AttackCount.AttackCount,
    frequency :: TriggerFrequency.TriggerFrequency,
    while :: Maybe Condition.Condition,
    batching :: Batching.Batching
  }
  deriving (Eq, Ord, Show)
