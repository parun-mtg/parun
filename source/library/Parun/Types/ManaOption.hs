{-# LANGUAGE Safe #-}

module Parun.Types.ManaOption where

import qualified Data.Map.Strict as Map
import qualified Parun.Types.ActivatedAbility as ActivatedAbility
import qualified Parun.Types.ActivationRestriction as ActivationRestriction
import qualified Parun.Types.Card as Card
import qualified Parun.Types.Clause as Clause
import qualified Parun.Types.Cost as Cost
import qualified Parun.Types.GrantedAbility as GrantedAbility
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.Mana as Mana
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.PlayerRef as PlayerRef

-- | CR 106.12: one way to tap a permanent for mana: the cost CR 602.2b makes
-- that activation pay, paired with the whole yield it adds. Both, because the
-- yield alone cannot separate an Urborg'd Mana Confluence's free {B} from the
-- {B} it charges 1 life for (#1117), and the cost alone cannot separate Birds
-- of Paradise's five colours (CR 105.4).
--
-- The rider the ability prints about when it may be activated (CR 602.5) rides
-- along because CR 605.3b gives a mana ability no stack window for
-- Parun.Engine.Activate to gate it in; Parun.Engine.Cost.manaActivations asks
-- instead.
--
-- The ability rides along for CR 602.5b's counted rider, which is a fact about
-- the ability rather than about the route. Nothing for CR 305.6's intrinsic
-- route, which is no ability's. data/scenarios/mana's Loot boards prove it.
--
-- Values throughout, rather than an ordinal into the source's mana abilities:
-- two equal abilities have to stay interchangeable, and there is no one list to
-- index into. Two abilities alike in cost and yield but not in themselves are
-- two options, since spending one leaves the other (CR 602.5b).
data ManaOption = MkManaOption
  { cost :: Cost.Cost Keyword.Keyword,
    restrictions :: [ActivationRestriction.ActivationRestriction],
    -- | CR 602.5b: the ability this route is one selection of, or Nothing for CR
    -- 305.6's intrinsic one. See the note above the record.
    ability :: Maybe (ActivatedAbility.ActivatedAbility Card.Card (GrantedAbility.GrantedAbility Card.Card)),
    -- | CR 106.4: WHO gets WHAT -- the mana this activation adds, keyed by the
    -- reference each AddMana named its recipient with: Llanowar Elves' is
    -- @Relative You@, Yurlok of Scorch Thrash's "Each player" @Relative
    -- AnyPlayer@.
    --
    -- Keyed by the REFERENCE and not by a resolved PlayerId, the roster being a
    -- fact about the board at activation. Parun.Engine.Mana.recipientsOf is the
    -- one resolver, so the payment and the supply model cannot disagree about
    -- whose pool a route fills.
    --
    -- A Map, so two additions naming one reference collapse into one entry and
    -- Eq on the option stays the question "does this put the same mana in the
    -- same pools". Printed order survives WITHIN a recipient's units.
    yield :: Map.Map PlayerRef.PlayerRef Mana.Mana,
    -- | CR 608.2c: the selection's clauses in printed order, each with its
    -- share of `yield`, so the payment can decide each clause after the cost is
    -- paid (Parun.Engine.Cost.tapForManaWith) and CR 405.6c's other effects run
    -- from the clauses that happen. Ancient Tomb's "This land deals 2 damage to
    -- you" is a clause with no share.
    --
    -- Part of the option, since two routes alike in cost and yield but not in
    -- what else they do are two options rather than one (ListUtils.nubOrd in
    -- Parun.Engine.Production.manaOptionsOfGiven compares this too).
    steps :: [(Clause.Clause Card.Card (GrantedAbility.GrantedAbility Card.Card), Map.Map PlayerRef.PlayerRef Mana.Mana)],
    -- | CR 109.5: the player who picks this among the options alike but for its
    -- types, where a replacement gives that choice to somebody other than the
    -- activator (Parun.Types.ManaRewrite.chooser).
    chooser :: Maybe PlayerId.PlayerId
  }
  deriving (Eq, Ord, Show)
