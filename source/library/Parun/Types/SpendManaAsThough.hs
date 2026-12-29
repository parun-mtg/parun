{-# LANGUAGE Safe #-}

module Parun.Types.SpendManaAsThough where

import qualified Data.Set as Set
import qualified Parun.Types.ManaFilter as ManaFilter
import qualified Parun.Types.ManaType as ManaType
import qualified Parun.Types.SpendScope as SpendScope

-- | The payload of Parun.Types.PlayerEffect's SpendManaAsThough arm: one clause
-- of CR 609.4b, "spend [this] mana as though it were mana of [these types]".
-- Parun.Types.GrantedAbility's SelfSpendManaAsThough carries one scoped to
-- casting its own object (Tome of the Infinite).
--
-- CR 609.4b's own limit is what this type is shaped by -- "this affects only how
-- the player may pay a cost. It doesn't change that cost, and it doesn't change
-- what mana was actually spent to pay that cost." So this never reaches a
-- Parun.Types.ManaCost and never reaches a Parun.Types.ManaUnit: Parun.Engine.Mana
-- applies it to the SUPPLY one unit offers, leaving the pool and the cost alone
-- -- all but a `manaCost` clause, applied to the mana cost's demands.
--
-- The SUPPLY side is what separates this from Parun.Types.ManaSpending, which is
-- CR 118.14's per-cost widening and is applied to a cost's DEMANDS. The two are
-- not interchangeable: a demand-side transform cannot depend on which unit is
-- being spent, and Celestial Dawn's sentence says different things about
-- different manas of the same pool.
data SpendManaAsThough = MkSpendManaAsThough
  { -- | Which of this player's mana the clause speaks about. Celestial Dawn's
    -- two clauses are exactly a type and its complement -- white, and "other
    -- mana".
    which :: ManaFilter.ManaFilter,
    -- | CR 106.1b's types that mana may be spent as. "Mana of any color" is the
    -- five of CR 106.1a and not the six, so a mana widened by it still cannot
    -- pay CR 107.4c's {C}; a set says which without the engine having to know
    -- the difference.
    --
    -- TYPES only, never Parun.Types.ProductionTag: {S} demands mana produced by a
    -- snow source, which is a fact about where the mana came from rather than
    -- about what it is, and CR 609.4b speaks only of types and colors. So the
    -- tags ride through untouched (Parun.Engine.Mana.rewriteSupply).
    asThough :: Set.Set ManaType.ManaType,
    -- | The card's own word: Celestial Dawn's "you may spend other mana ONLY as
    -- though it were colorless mana" takes the mana's own type away as well as
    -- granting a new one. A clause without the word only adds. Neither is CR
    -- 101.2's prohibition: an exclusive clause still names types the mana may
    -- be spent as (Parun.Engine.Mana.spendableAs).
    --
    -- Sunglasses of Urza tells adding from replacing:
    -- data/scenarios/mana-symbol's "CR 609.4b a white mana pays {W} and under
    -- Sunglasses of Urza also {R} but not {U}" proves white mana still pays {W}
    -- under it.
    only :: Bool,
    -- | The payments this clause speaks about: Vizier of the Menagerie's "to cast
    -- creature spells" (CR 118.14), Agatha's Soul Cauldron's "to activate abilities
    -- of creatures you control". Read against the payment's own subject
    -- (Parun.Engine.PlayerEffect.spendManaAsThoughFor), so a clause about a cast
    -- reaches neither an activation nor a mana ability's own cost.
    scope :: SpendScope.SpendScope,
    -- | CR 601.2f / 609.4b: the clause speaks only about the cast spell's mana
    -- cost, not its additional costs (North Star). Applied to that cost's
    -- demands, as ManaSpending.AnyTypeOn, by Parun.Engine.Cast, and never to a
    -- supply.
    --
    -- Unprinted: such a clause outside a SpendScope.Casting scope, over a
    -- ManaFilter other than Any, as other than every type or as `only`; the
    -- lint "no card writes a mana-cost clause North Star does not" keeps it
    -- out of card data.
    manaCost :: Bool
  }
  deriving (Eq, Ord, Show)
