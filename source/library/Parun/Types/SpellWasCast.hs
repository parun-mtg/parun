{-# LANGUAGE Safe #-}

module Parun.Types.SpellWasCast where

import qualified Data.Map.Strict as Map
import qualified Data.Set as Set
import qualified Numeric.Natural as Natural
import qualified Parun.Types.Color as Color
import qualified Parun.Types.Condition as Condition
import qualified Parun.Types.ExileLink as ExileLink
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.KeywordInstance as KeywordInstance
import qualified Parun.Types.Mana as Mana
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.ObjectSnapshot as ObjectSnapshot
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.ProjectedCharacteristics as ProjectedCharacteristics
import qualified Parun.Types.Zone as Zone

-- | CR 601.2i: a spell became cast -- who cast it, which object it is on the
-- stack, that object's characteristics as of the cast, and the zone CR 601.2a
-- moved it out of.

-- Named for the event rather than for the constructor, since Parun.Types.SpellCast
-- is already the TRIGGER CONDITION's payload. The two describe the same rule from
-- opposite ends: that one says which casts an ability watches for, this one says
-- a cast happened.
--
-- The characteristics are what a LOOK-BACK reader needs (CR 608.2i's "for each
-- spell you've cast this turn"): by the time the counting ability resolves, the
-- spell's stack incarnation is gone.
data SpellWasCast = MkSpellWasCast
  { player :: PlayerId.PlayerId,
    spell :: ObjectId.ObjectId,
    characteristics :: ProjectedCharacteristics.ProjectedCharacteristics,
    -- | CR 601.2b: its colors once the announcement fixed them (CR 719.3b's
    -- prototype), before CR 601.2g-h's mana abilities and costs could change
    -- them -- Mana Maze's "the spell most recently cast this turn" (ruling
    -- 2004-10-04; Count.castViewsThisTurn).
    announcedColors :: Set.Set Color.Color,
    -- | CR 601.2a's "moves that card ... from where it is to the stack": where
    -- it was. Recorded on the event for the reason the characteristics above are
    -- -- CR 400.7 makes the stack incarnation a new object with no memory of it,
    -- so a reader that came later could not derive it -- and it is the whole of
    -- what Parun.Types.SpellCast.zone matches against.
    --
    -- Nothing when the cast was proposed for a card no longer findable at that
    -- point, which is Parun.Engine.Cast's own `castFrom`, and for a CR 707.13
    -- copy or a card (Parun.Engine.Event.Outside.offerOutside) cast from outside the
    -- game (CR 400.11), which was in no zone.
    zone :: Maybe Zone.Zone,
    -- | CR 400.1: whose hand, library or graveyard `zone` was, copied off
    -- Object.castFromPileOf for `zone`'s reason.
    pileOf :: Maybe PlayerId.PlayerId,
    -- | CR 601.2b: the keyword whose cost the spell was cast for, copied off
    -- Object.castUsing as it became cast, since CR 400.7 leaves no object to
    -- read it off later -- CR 702.185c's "a spell was warped this turn"
    -- (Quantity.SpellsCastUsingThisTurn).
    castUsing :: Maybe Keyword.Keyword,
    -- | CR 601.2b: the additional costs announced for it, copied off
    -- Object.paidCosts as it became cast, for `castUsing`'s reason -- Vine
    -- Gecko's "the first kicked spell you cast each turn" (CR 702.33d).
    paidCosts :: Map.Map Keyword.Keyword (Map.Map KeywordInstance.KeywordInstance Natural.Natural),
    -- | CR 611.3a: the "as long as" clauses of its granted activated abilities
    -- that did not hold as it became cast, which `characteristics` carries
    -- unasked (Parun.Engine.Projection.View.lapsedGrantsOf).
    lapsedGrants :: Set.Set Condition.Condition,
    -- | CR 607.2a: the card's link to the object that exiled it, as CR 601.2a
    -- moved it out of exile, for `zone`'s reason (Parun.Types.LandPlayed.exiledWith).
    exiledWith :: Maybe ExileLink.ExileLink,
    -- | CR 601.2c's object targets, as they stood when announced, for
    -- `characteristics`' reason -- Head of the Class's "the first spell you
    -- cast ... that targets a creature" (Parun.Types.CostModifier.onlyNth).
    targets :: [ObjectSnapshot.ObjectSnapshot],
    -- | CR 601.3: the object whose Parun.Types.CastFromZone permission the cast
    -- was made under, for CR 607.2h's "when you do"
    -- (Parun.Types.SpellCast.thisWay).
    permission :: Maybe ObjectId.ObjectId,
    -- | CR 601.2h: the mana spent to cast it, copied off Object.manaSpent as it
    -- became cast, for `castUsing`'s reason -- Rain of Riches' "the first spell
    -- you cast each turn that mana from a Treasure was spent to cast".
    manaSpent :: Mana.Mana,
    -- | CR 708.4: it was cast face down. A status, so `characteristics` does not
    -- hold it (CR 110.5a) -- Kadena, Slinking Sorcerer's "the first face-down
    -- creature spell you cast each turn".
    faceDown :: Bool
  }
  deriving (Eq, Ord, Show)
