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
-- would ordinarily mean (CR 310.12b). Carried by the OPCODE and not by the
-- card: no rider is a characteristic of the object (CR 109.3).
--
-- `transformed` is CR 712.8a's, about which FACE is put onto the stack.
-- `payingInstead` is CR 118.9's "you may pay [cost] rather than its mana cost".
--
-- CR 118.9a allows a spell only ONE alternative cost, so the cost riders are
-- never meaningful together; Parun.Engine.Resolve.Effect.offerCastOnce reads
-- `withoutPayingManaCost`, then `payingManaValue`.
data CastOffer = MkCastOffer
  { transformed :: Bool,
    withoutPayingManaCost :: Bool,
    payingInstead :: Maybe InsteadCost.InsteadCost,
    -- | CR 118.9 / 202.3d: the mana value of the half being cast, paid as the payload says.
    payingManaValue :: Maybe ManaValuePayment.ManaValuePayment,
    -- | CR 118.14: how mana may be spent on this cast, and on no other of the same card.
    spending :: ManaSpending.ManaSpending,
    -- | CR 702.85a: a quality the half being cast must have, asked per half (CR 709.3a, 712.8c).
    --
    -- Matched against the SPELL's own view, the one that carries CR 107.3c's
    -- defined X (CR 202.3e), and not against the CARD's.
    restriction :: Maybe (Filter.Filter Keyword.Keyword),
    -- | CR 601.2b: the keyword ability whose cost this offer states, or Nothing.
    offeredBy :: Maybe Keyword.Keyword,
    -- | CR 708.4: cast the card face down (CR 708.2a); Nothing for a face-up cast.
    --
    -- The set is the events the offering effect turns the permanent face up
    -- before (Parun.Types.FaceDownState's `turnsUpBefore`).
    faceDown :: Maybe (Set.Set TurnUpEvent.TurnUpEvent),
    -- | Only a card whose mana cost the mana spent on this {X} could pay (Illusionary Mask).
    --
    -- Colours and all: the activation's mana (CR 602.2b) less what paid the
    -- rest of its total.
    payableFromSpent :: Bool,
    -- | CR 601.2f: the generic mana the offered cast costs less, after every increase; 0 for none.
    reduction :: Natural.Natural,
    -- | CR 118.8 / 601.2f: the additional cost's mana, owed on every candidate (CR 118.9d).
    additionalMana :: Maybe ManaCost.ManaCost,
    -- | CR 107.3b: X for a spell whose mana cost has {X}, cast at an alternative cost with none; Nothing for 0.
    x :: Maybe Natural.Natural,
    -- | CR 700.2: how many more modes than printed the caster may choose for a modal spell.
    additionalModes :: Natural.Natural,
    -- | CR 101.2 / 500.7: the spell cast can't cause its caster to take extra turns.
    withoutExtraTurns :: Bool
  }
  deriving (Eq, Ord, Show)
