{-# LANGUAGE Safe #-}

module Parun.Types.AttachRestriction where

import qualified Parun.Types.Affected as Affected
import qualified Parun.Types.Condition as Condition
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.Keyword as Keyword

-- | CR 303.4's last sentence -- "other effects can limit what a permanent can
-- be enchanted by" -- and CR 301.5's equivalent for an Equipment, as one
-- printed prohibition: a permanent saying what may not become attached TO IT.
--
-- CR 101.2 gives it force over CR 701.3a's permission. The moving permanent's
-- own text is the other half (CR 702.5a, 301.5);
-- Parun.Engine.Attach.attachmentFor is where the two meet.
--
-- Not a Parun.Types.Modification, for Parun.Types.ObjectRestriction's reason
-- (CR 613.11, 101.2a).
--
-- Protection's instances (CR 702.16c, 702.16d) are MINTED rather than printed
-- (Parun.Engine.Keyword.mintedAttachRestrictionsFor) and never serialised.
--
-- NOT a targeting restriction: an Aura spell may still target a permanent that
-- refuses it, and it still resolves, though the Aura then never enters
-- (docs/decisions/whether-an-aura-spell-enters-attached-to-a-permanent-that-cant-be-enchanted.md).
--
-- NO "unless" gate, CR 701.3a having no counterpart to CR 508.1c's. CR 611.3a's
-- "as long as" is `while`.
--
-- Gathered LIVE from the battlefield on every read and never captured.
-- Parun.Engine.AttachRestriction is the only rules module that may
-- interpret it.
data AttachRestriction = MkAttachRestriction
  { -- | Which permanents may not be attached to. An Affected, not a bare
    -- ObjectId, so the set is re-derived on every read -- Consecrate Land's
    -- Affected.Attached follows the Aura as an effect moves it, and Goblin
    -- Brawler's Matching IsSource names the printing itself. The field name
    -- Parun.Types.ObjectRestriction and every Parun.Types.CombatRestriction arm
    -- spell, and for its reason: it names the RESTRICTED permanents, never
    -- something they act on.
    affected :: Affected.Affected,
    -- | Which permanents may not become attached to them. Matched with the
    -- RESTRICTING permanent as the filter's source and its controller as CR
    -- 109.5's "you": Consecrate Land's "other Auras" is @Not IsSource@
    -- conjoined with the Aura subtype.
    --
    -- Asked of the moving permanent's CR 613 PROJECTION.
    attachers :: Filter.Filter Keyword.Keyword,
    -- | CR 611.3a's "as long as" -- Guardian Beast's "as long as this creature
    -- is untapped". Nothing is the ungated prohibition;
    -- Parun.Types.ObjectRestriction's `while`.
    while :: Maybe Condition.Condition,
    -- | The attachers this effect doesn't remove once attached -- Guardian
    -- Beast's "doesn't remove Auras already attached" -- in `attachers`' frame,
    -- or Nothing where it removes all it refuses. CR 702.16n's spare
    -- (Parun.Types.Protection's `spares`) on a printed row: CR 704.5m and CR
    -- 704.5n stop asking, and CR 701.3a still refuses.
    spares :: Maybe (Filter.Filter Keyword.Keyword)
  }
  deriving (Eq, Ord, Show)
