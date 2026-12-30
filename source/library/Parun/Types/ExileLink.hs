{-# LANGUAGE Safe #-}

module Parun.Types.ExileLink where

import qualified Data.Set as Set
import qualified Parun.Types.AbilityName as AbilityName
import qualified Parun.Types.Acquisition as Acquisition
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.PlayerId as PlayerId

-- | CR 607.2a: what an exiled card is linked to: the object whose ability
-- exiled it, and that ability's name when it has one, so a reference naming one
-- of two exiling abilities reads only its own pile.
--
-- CR 614.14's as-enters exile carries the reserved
-- Parun.Engine.Binding.entryExileLink, and CR 702.167c's craft materials
-- Parun.Engine.Binding.craftLink.
data ExileLink = MkExileLink
  { source :: ObjectId.ObjectId,
    ability :: Maybe AbilityName.AbilityName,
    -- | CR 607.5: which acquisition of the source's abilities exiled it, alone referring to it.
    acquisition :: Acquisition.Acquisition,
    -- | CR 607.2d: whether this is the card last chosen from among those that acquisition exiled.
    chosen :: Bool,
    -- | CR 113.8: the exiling spell or ability's controller; Nothing where none can be read.
    controller :: Maybe PlayerId.PlayerId,
    -- | CR 607.1d: the tokens the exiling ability created whose OfCreator pile holds this card.
    tokens :: Set.Set ObjectId.ObjectId,
    -- | CR 707.10: the copies of the spell it was exiled to pay for, and the tokens they became.
    copies :: Set.Set ObjectId.ObjectId
  }
  deriving (Eq, Ord, Show)
