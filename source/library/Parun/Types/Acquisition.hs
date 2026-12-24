{-# LANGUAGE Safe #-}

module Parun.Types.Acquisition where

import qualified Data.List.NonEmpty as NonEmpty
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.Timestamp as Timestamp

-- | CR 607.5: which acquisition of an object's abilities an ability came with.
-- A pair of linked abilities acquired by one effect is linked only to each
-- other, so information one of them notes is keyed by this, and the other reads
-- only what was noted under its own.
--
-- Parun.Engine.Game.acquisitionOf says which one an object's copiable abilities
-- have now, Parun.Engine.Game.acquisitionFor which one a named ability has, and
-- Parun.Types.TriggeredAbilitySource and Parun.Types.ActivatedAbilitySource
-- freeze it as an ability goes on the stack.
data Acquisition
  = -- | CR 607.1: the abilities the object has of its own -- printed, or the
    -- copiable values it entered with (CR 707.5).
    Own
  | -- | CR 607.5: the abilities a copy effect, or an exchange of text boxes (CR
    -- 612.5), gave it after it entered, named by that effect's timestamp (CR 613.7).
    Copied Timestamp.Timestamp
  | -- | CR 607.5: abilities another object lends it, named by each lender, the last first (Parun.Engine.Binding.acquiredSources).
    Lent (NonEmpty.NonEmpty ObjectId.ObjectId)
  deriving (Eq, Ord, Show)
