{-# LANGUAGE Safe #-}

module Parun.Types.AffectedBy where

import qualified Data.Set as Set
import qualified Parun.Types.CardName as CardName
import qualified Parun.Types.Expiry as Expiry
import qualified Parun.Types.Layer as Layer
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.RuleChange as RuleChange
import qualified Parun.Types.StepOfSeats as StepOfSeats

-- | CR 611: a source whose continuous effects apply to an object a seat sees,
-- by classification alone: which layers, which rules (CR 613.11) and how long,
-- never what they do
-- (Parun.Engine.PlayerView.affectedBy).
data AffectedBy = MkAffectedBy
  { -- | Nothing for a card in a hidden zone the seat may not see (CR 400.2).
    source :: Maybe ObjectId.ObjectId,
    -- | CR 113.7a: carried, since a resolved spell's id names nothing any more (CR 400.7); Nothing for a source nameless to the seat (CR 708.2a).
    name :: Maybe CardName.CardName,
    -- | CR 613.1: the layers they apply in.
    layers :: Set.Set Layer.Layer,
    -- | CR 613.11: what those that apply in no layer make true of it.
    rules :: Set.Set RuleChange.RuleChange,
    -- | CR 603.7: the delayed triggered abilities referring to it, each by the step it triggers at the next beginning of, where it waits for one; never what they do.
    triggers :: Set.Set (Maybe StepOfSeats.StepOfSeats),
    -- | CR 611.2a: how long a stored effect lasts; Nothing for a static ability's (CR 611.3b), and unsaid of a delayed trigger.
    expiry :: Maybe Expiry.Expiry
  }
  deriving (Eq, Ord, Show)
