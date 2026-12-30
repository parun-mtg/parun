{-# LANGUAGE Safe #-}

module Parun.Types.Actor where

import qualified Parun.Types.SlotName as SlotName

-- | Which end of a relation atom acted: the candidate, the evaluation's source,
-- or an object a slot binds (Parun.Types.DealtDamageTo's dealer,
-- Parun.Types.ActedOn's actor).
data Actor
  = -- | The candidate itself.
    Candidate
  | -- | The evaluation's source, by CR 400.7's id, so one that has since left still answers.
    Source
  | -- | An object this slot binds.
    --
    -- Unprinted: an ActedOn actor naming a slot;
    -- Parun.FilterPositionLintSpec's "CR 702.122c no card names a slot as the
    -- actor" keeps it out of card data.
    InSlot SlotName.SlotName
  deriving (Eq, Ord, Show)
