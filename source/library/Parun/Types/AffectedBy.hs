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
-- never what they do.
data AffectedBy = MkAffectedBy
  { -- | Nothing for a card in a hidden zone the seat may not see (CR 400.2).
    source :: Maybe ObjectId.ObjectId,
    -- | CR 113.7a: carried, as its id can die (CR 400.7); Nothing if nameless (CR 708.2a).
    name :: Maybe CardName.CardName,
    -- | CR 613.1: the layers they apply in.
    layers :: Set.Set Layer.Layer,
    -- | CR 613.11: what those that apply in no layer make true of it.
    rules :: Set.Set RuleChange.RuleChange,
    -- | CR 603.7: the delayed triggers referring to it, each by the step it waits for, if any.
    triggers :: Set.Set (Maybe StepOfSeats.StepOfSeats),
    -- | CR 611.2a: how long a stored effect lasts; Nothing if static (CR 611.3b) or a trigger.
    expiry :: Maybe Expiry.Expiry
  }
  deriving (Eq, Ord, Show)
