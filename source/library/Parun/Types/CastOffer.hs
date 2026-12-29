{-# LANGUAGE Safe #-}

module Parun.Types.CastOffer where

import qualified Data.Set as Set
import qualified Numeric.Natural as Natural
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.InsteadCost as InsteadCost
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.ManaCost as ManaCost
import qualified Parun.Types.ManaSpending as ManaSpending
import qualified Parun.Types.ManaValuePayment as ManaValuePayment
import qualified Parun.Types.TurnUpEvent as TurnUpEvent

-- | What an effect says about a cast IT offers, beyond what casting the card
-- would ordinarily mean (CR 310.12b). Carried by the OPCODE (OfferCast) and
-- not by the card: no rider is a characteristic of the object (CR 109.3).
--
-- `transformed` is CR 712.8a's, about which FACE is put onto the stack.
-- `withoutPayingManaCost` is CR 118.9's alternative cost, and `payingInstead`
-- that rule's OTHER wording, "you may pay [cost] rather than its mana cost".
--
-- CR 118.9a allows a spell only ONE alternative cost, so the cost riders
-- (`payingManaValue` among them) are never meaningful together;
-- Parun.Engine.Resolve.Effect.offerCastOnce reads `withoutPayingManaCost`,
-- then `payingManaValue`, and no producer sets two.
data CastOffer = MkCastOffer
  { transformed :: Bool,
    withoutPayingManaCost :: Bool,
    payingInstead :: Maybe InsteadCost.InsteadCost,
    -- | CR 118.9 / 202.3d: the mana value of the half being cast, paid as the
    -- payload says -- Parun.Types.PermissionCost's PayManaValue on an offer, and
    -- not a `payingInstead` cost, which names no amount computed from the half.
    payingManaValue :: Maybe ManaValuePayment.ManaValuePayment,
    -- | CR 118.14's "and mana of any type can be spent to cast that spell"
    -- (Tinybones, the Pickpocket). The permission is the offering effect's,
    -- so the same card cast any other way pays its printed colours.
    spending :: ManaSpending.ManaSpending,
    -- | CR 702.85a's second condition -- "if the RESULTING SPELL's mana value
    -- is less than this spell's mana value" -- as a quality the half being
    -- offered must have, asked per castable half (CR 709.3a, 712.8c): the
    -- CARD's mana value already passed the walk that exiled it, but an
    -- adventurer card's other half may not.
    --
    -- Matched in Parun.Engine.Resolve.Effect.offerCast against the SPELL's own
    -- view, the one that carries CR 107.3c's defined X (CR 202.3e), so any
    -- offer's "a spell with mana value ..." goes here too (Electrodominance).
    restriction :: Maybe (Filter.Filter Keyword.Keyword),
    -- | CR 601.2b: the keyword ability whose cost this offer states (CR
    -- 702.62a, CR 702.35a, CR 702.88a), or Nothing for an offer no keyword
    -- ability is behind. Parun.Engine.Resolve.Effect.offerCast writes it
    -- onto the candidate it builds, so it reaches Parun.Types.Object's
    -- castUsing.
    offeredBy :: Maybe Keyword.Keyword,
    -- | CR 708.4: cast the card face down, as CR 708.2a's 2\/2 under
    -- FaceDownReason.CastFaceDown. The set is the events the offering effect
    -- turns the permanent face up before (Parun.Types.FaceDownState's
    -- `turnsUpBefore`). Nothing for a face-up cast.
    faceDown :: Maybe (Set.Set TurnUpEvent.TurnUpEvent),
    -- | Illusionary Mask's "a creature card in your hand whose mana cost could be
    -- paid by some amount of, or all of, the mana you spent on {X}": only a card
    -- whose mana cost the mana spent on the offering ability's {X} could pay is
    -- on offer, colours and all -- the activation's mana (CR 602.2b,
    -- Parun.Types.Object.manaSpent) less what paid the rest of its total, a cost
    -- increase's included (Object.manaSpentOnX).
    payableFromSpent :: Bool,
    -- | CR 601.2f: the generic mana the offered cast costs less -- God-Eternal
    -- Kefnet's "that copy costs {2} less to cast" -- in Parun.Types.CandidateCost's
    -- `reductions` shape, so it applies after every increase. 0 for none.
    -- Parun.Types.CastFromZone's `reduction` on the offer rather than a
    -- permission.
    reduction :: Natural.Natural,
    -- | CR 118.8 / 601.2f: the additional cost's mana -- Ogre Battlecaster's "by
    -- paying {R}{R} in addition to its other costs" -- owed on every candidate,
    -- the printed cost and an alternative alike (CR 118.9d).
    -- Parun.Types.FlashPermission's field of the same name, on the offer.
    additionalMana :: Maybe ManaCost.ManaCost
  }
  deriving (Eq, Ord, Show)
