{-# LANGUAGE Safe #-}

module Parun.Types.ExileLink where

import qualified Data.Set as Set
import qualified Parun.Types.AbilityName as AbilityName
import qualified Parun.Types.Acquisition as Acquisition
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.PlayerId as PlayerId

-- | CR 607.2a: what an exiled card is linked to -- the object whose ability
-- exiled it, and that ability's name when it has one, so a reference naming one
-- of two exiling abilities reads only its own pile.
--
-- Nothing where the exiling ability is unnamed. CR 614.14's as-enters exile
-- carries the reserved Parun.Engine.Binding.entryExileLink, and CR 702.167c's
-- craft materials Parun.Engine.Binding.craftLink.
data ExileLink = MkExileLink
  { source :: ObjectId.ObjectId,
    ability :: Maybe AbilityName.AbilityName,
    -- | CR 607.5: the acquisition of the source's abilities the exiling ability
    -- came with, since only that acquisition's abilities refer to the card.
    acquisition :: Acquisition.Acquisition,
    -- | CR 607.2d: whether this is the card last chosen from among those the
    -- source's abilities of that acquisition exiled (ChosenQuality.ExiledCard).
    chosen :: Bool,
    -- | CR 113.8: the exiling spell or ability's controller as it exiled the
    -- card; Nothing where none can be read (a replacement whose source left).
    controller :: Maybe PlayerId.PlayerId,
    -- | CR 607.1d: the tokens the exiling ability created whose OfCreator pile
    -- holds this card (Hofri Ghostforge's Spirits).
    tokens :: Set.Set ObjectId.ObjectId,
    -- | CR 707.10: the copies of the spell the card was exiled to pay for, and
    -- the tokens they became, which refer to it as the source does.
    copies :: Set.Set ObjectId.ObjectId
  }
  deriving (Eq, Ord, Show)
