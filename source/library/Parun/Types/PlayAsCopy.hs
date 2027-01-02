{-# LANGUAGE Safe #-}

module Parun.Types.PlayAsCopy where

import qualified Parun.Types.CopiedFrom as CopiedFrom
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.PermissionLimit as PermissionLimit
import qualified Parun.Types.PlayedAs as PlayedAs

-- | CR 305.1 / 601.3 / 707.2: the payload of Parun.Types.PlayerEffect's PlayAsCopy arm.
-- The card played is bound at Parun.Engine.Binding.playedLand while
-- `original`'s filter is read, so Filter.ProducesColorOf names it.
data PlayAsCopy = MkPlayAsCopy
  { -- | Which cards may be played this way, as they lie: in hand for PlayedAs.LandAtRandom.
    cards :: Filter.Filter Keyword.Keyword,
    -- | Which cards one is chosen among, where `copiedFrom` finds them.
    original :: Filter.Filter Keyword.Keyword,
    -- | Read for PlayedAs.SpellOfChoice alone.
    --
    -- Unprinted: another way of playing a card as one in the game, which
    -- Parun.Codec.PlayAsCopy refuses.
    copiedFrom :: CopiedFrom.CopiedFrom,
    -- | Whether the card is played as a land or cast, and who picks the card it copies.
    playedAs :: PlayedAs.PlayedAs,
    -- | CR 601.3: how often. Read for PlayedAs.SpellNamed and PlayedAs.CardNamed alone.
    --
    -- Unprinted: a limited LandAtRandom or SpellOfChoice, which
    -- Parun.Codec.PlayAsCopy refuses.
    limit :: PermissionLimit.PermissionLimit
  }
  deriving (Eq, Ord, Show)
