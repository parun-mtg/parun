{-# LANGUAGE Safe #-}

module Parun.Types.RowSource where

import qualified Data.Map.Strict as Map
import qualified Data.Set as Set
import qualified Parun.Types.AbilityName as AbilityName
import qualified Parun.Types.EventGroup as EventGroup
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.SourceChoices as SourceChoices

-- | CR 113.7: the source of a player-effect row, runtime-only.
data RowSource = MkRowSource
  { -- | The object the row came from, Nothing for a row no object printed.
    object :: Maybe ObjectId.ObjectId,
    -- | CR 608.2h: a stored row's choices, baked as it began; Nothing reads a printed row's live.
    choices :: Maybe SourceChoices.SourceChoices,
    -- | CR 607.5: the name of the ability a stored row came from; Nothing for a printed row.
    ability :: Maybe AbilityName.AbilityName,
    -- | A stored row's bound slots, for a Filter.IsBound in the row; empty for a printed row.
    slots :: Map.Map SlotName.SlotName (Set.Set ObjectId.ObjectId),
    -- | CR 109.5: the row's "you"; Nothing for a source built only to match a filter against.
    controller :: Maybe PlayerId.PlayerId,
    -- | When a stored row began; Nothing for a printed row, applying at any moment (CR 611.3a).
    began :: Maybe EventGroup.EventGroup
  }
  deriving (Eq, Ord, Show)
