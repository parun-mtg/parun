{-# LANGUAGE Safe #-}

module Parun.Types.AttachRestriction where

import qualified Parun.Types.Affected as Affected
import qualified Parun.Types.Condition as Condition
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.Keyword as Keyword

-- | CR 303.4's last sentence, and CR 301.5's equivalent for an Equipment, as
-- one printed prohibition: a permanent saying what may not become attached TO
-- IT. CR 101.2 gives it force over CR 701.3a's permission.
--
-- Not a Parun.Types.Modification (CR 613.11, 101.2a).
--
-- Protection's instances (CR 702.16c, 702.16d) are MINTED rather than printed
-- (Parun.Engine.Keyword.mintedAttachRestrictionsFor) and never serialised.
--
-- NOT a targeting restriction: an Aura spell may still target the permanent,
-- and resolves without entering
-- (docs/decisions/whether-an-aura-spell-enters-attached-to-a-permanent-that-cant-be-enchanted.md).
--
-- Gathered LIVE from the battlefield on every read and never captured.
-- Parun.Engine.AttachRestriction is the only rules module that may interpret
-- it.
data AttachRestriction = MkAttachRestriction
  { -- | Which permanents may not be attached to, re-derived on every read.
    affected :: Affected.Affected,
    -- | Which permanents may not become attached to them, asked of the mover's CR 613 PROJECTION.
    --
    -- Matched with the RESTRICTING permanent as the filter's source and its
    -- controller as CR 109.5's "you".
    attachers :: Filter.Filter Keyword.Keyword,
    -- | CR 611.3a's "as long as"; Nothing is the ungated prohibition.
    while :: Maybe Condition.Condition,
    -- | The attachers not removed once attached, in `attachers`' frame, or Nothing.
    --
    -- CR 704.5m and CR 704.5n stop asking about these, and CR 701.3a still
    -- refuses them.
    spares :: Maybe (Filter.Filter Keyword.Keyword)
  }
  deriving (Eq, Ord, Show)
