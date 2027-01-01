{-# LANGUAGE Safe #-}

-- CR 601.2f / 118.7: a cost's mana part with increases and reductions applied,
-- pure and board-free. Apart from Parun.Engine.Cost, which
-- Parun.Engine.Keyword.keywordCostFor cannot reach.
module Parun.Engine.CostAdjustments where

import qualified Data.Foldable as Foldable
import qualified Data.List as List
import qualified Data.Maybe as Maybe
import qualified Numeric.Natural as Natural.Type
import qualified Parun.Engine.ManaFilter as ManaFilter
import qualified Parun.Extra.Natural as Natural
import qualified Parun.Types.AppliedReduction as AppliedReduction
import qualified Parun.Types.CostAdjustments as CostAdjustments
import qualified Parun.Types.KeywordCostChange as KeywordCostChange
import qualified Parun.Types.ManaCost as ManaCost
import qualified Parun.Types.ManaSymbol as ManaSymbol
import qualified Parun.Types.ManaType as ManaType

-- CR 118.7: one object's mana cost with an amount taken off it. An empty amount
-- takes nothing off. The result stays a cost rather than becoming a CR 601.2f
-- reduction; see grantedForetellCost's haddock.
reducedManaCost :: ManaCost.ManaCost -> ManaCost.ManaCost -> ManaCost.ManaCost
reducedManaCost amount = applyAdjustments (plusReductions [AppliedReduction.MkAppliedReduction amount 0 Nothing] noAdjustments)

noAdjustments :: CostAdjustments.CostAdjustments
noAdjustments =
  CostAdjustments.MkCostAdjustments
    { CostAdjustments.increases = [],
      CostAdjustments.reductions = [],
      CostAdjustments.components = [],
      CostAdjustments.floors = [],
      CostAdjustments.keywordCost = KeywordCostChange.none
    }

-- CR 601.2f: the reductions a CANDIDATE COST brings with it
-- (Parun.Types.CandidateCost's @reductions@) folded into the adjustments the board
-- states.
plusReductions :: [AppliedReduction.AppliedReduction] -> CostAdjustments.CostAdjustments -> CostAdjustments.CostAdjustments
plusReductions extra adjustments =
  adjustments {CostAdjustments.reductions = CostAdjustments.reductions adjustments <> extra}

genericIn :: ManaCost.ManaCost -> Natural.Type.Natural
genericIn = Foldable.sum . fmap costGenericOf . ManaCost.unwrap

-- Enumerated rather than defaulted so that a new CR 107.4 symbol has to say
-- whether it is generic.
costGenericOf :: ManaSymbol.ManaSymbol -> Natural.Type.Natural
costGenericOf symbol = case symbol of
  ManaSymbol.Generic n -> n
  ManaSymbol.OfType _ -> 0
  -- CR 107.4e: a colour/colour hybrid is paid with one mana of a stated
  -- type, so it is no part of the generic component.
  ManaSymbol.Hybrid {} -> 0
  -- A monocolored hybrid's {2} half IS generic mana once CR 601.2b's
  -- nonhybrid equivalent names it, and a symbol still spelled {2/R} is one
  -- CR 601.2b has NOT named -- Flame Javelin's own ruling.
  ManaSymbol.MonocoloredHybrid _ -> 0
  -- CR 107.4f makes this a COLOURED symbol whose other half is life.
  ManaSymbol.Phyrexian _ -> 0
  ManaSymbol.HybridPhyrexian _ -> 0
  -- CR 107.4h, which is why it is not spelled Generic 1. The one arm where
  -- this function and reducingGenericOf part company (Parun.PlayerEffectSpec's
  -- "CR 107.4h a generic reduction does not affect an {S} in the cost").
  ManaSymbol.FromSource _ -> 0
  -- {X} is no part of the generic component: CR 107.3 makes it a value a
  -- player announces, and CR 601.2b's announcement precedes rule 601.2f. LIVE
  -- all the same: grantedForetellCost applies rule 702.143d's reduction to a
  -- PRINTED mana cost ahead of any announcement, so an {X} card an effect
  -- foretold carries its symbol through here untouched and announces it at the
  -- cast.
  ManaSymbol.Variable -> 0
  -- A confined X is laid on after every reduction (Cost.confineX), so
  -- none reaches it; here and below it is left untouched. CR 702.132a's
  -- helper may pay it, which Cost.genericMana counts for itself.
  ManaSymbol.ConfinedX _ -> 0
  -- No amount: Cost.assistable reads it for itself.
  ManaSymbol.Endless _ -> 0

-- The arithmetic half, pure and board-free.
--
-- 0. First, what effects do to the keyword's cost within the cost
--    (Parun.Types.KeywordCostChange): its increase, then its reduction off what
--    generic mana that part has, never off the rest
--    (docs/decisions/whether-a-discount-on-a-keywords-cost-reaches-the-rest-of-the-total.md).
-- 1. Every increase is added to the cost, its generic part to the generic
--    component and its typed symbols after the printed ones (CR 601.2f's
--    order).
-- 2. A reduction's generic part comes off the generic component only (CR
--    118.7a), floored at zero; its typed part cancels matching typed symbols
--    one for one. CR 118.7f puts a Phyrexian symbol on the typed side, and CR
--    118.7g sends a snow symbol the other way, where CR 107.4h keeps an {S} in
--    a cost out of the generic component, so each question below is asked by
--    two functions, one per side.
-- 3. An excess typed symbol comes off the generic component instead, one
--    generic mana per symbol (CR 118.7b-d). A reduction whose own text confines
--    it to the coloured mana paid drops the excess (CR 101.1): Edgewalker's
--    reminder text makes a {1}{W} Cleric spell cost {1}, not {0}.
-- 4. CR 601.2f's floor at {0} needs no special case: the empty list is {0}.
-- 5. A reducing effect's own floor is applied as that reduction lands, never as
--    a clamp on the pooled result (CR 101.1): Heartstone beside Blossoming
--    Tortoise on an animated Mutavault's {1} tells the two readings apart. The
--    shortfall is generic mana, and it never raises a cost already below the
--    floor.
-- 6. Last, CR 601.2f's "effects that directly affect the total cost": a mana
--    component of fewer mana than the highest of the `floors` gains the
--    shortfall as generic mana.
--
-- Reductions are folded one at a time, in the list's own order, which the payer
-- chose (CR 601.2f, Parun.Engine.Cost.announceReductions); nothing here sorts.
-- The gate, through Parun.Engine.Cost.totalManas, enumerates the orders itself
-- rather than picking one.
--
-- Every step's result is canonical, which the next reduction in the fold reads:
-- one leading Generic symbol carrying the whole generic component (omitted at
-- zero), then the surviving printed typed symbols in their original order.
applyAdjustments :: CostAdjustments.CostAdjustments -> ManaCost.ManaCost -> ManaCost.ManaCost
applyAdjustments adjustments cost =
  let increases = CostAdjustments.increases adjustments
      reductions = CostAdjustments.reductions adjustments
      -- The REDUCTION's generic amount, two functions rather than one because CR
      -- 118.7g makes the two sides read an {S} differently.
      reducingGenericOf symbol = case symbol of
        ManaSymbol.Generic n -> n
        -- The typed side reads an OfType, and CR 118.7b-d spill what it strands
        -- back here (point 3 above), counted after the cancellation.
        ManaSymbol.OfType _ -> 0
        -- CR 107.4e's colour/colour hybrid has no generic half at all, and a
        -- symbol still spelled {2/R} is one CR 118.7e's choice has not been made
        -- for -- announceReductions leaves a Generic behind when the {2} half is
        -- taken, and the gate enumerates the same halves.
        ManaSymbol.Hybrid {} -> 0
        ManaSymbol.MonocoloredHybrid _ -> 0
        -- CR 118.7f gives a Phyrexian reduction to the typed side whole.
        ManaSymbol.Phyrexian _ -> 0
        -- Neither of its halves is generic mana (Production.hybridHalvesOf).
        ManaSymbol.HybridPhyrexian _ -> 0
        -- CR 118.7g; CR 107.4h is about the other side.
        ManaSymbol.FromSource _ -> 1
        ManaSymbol.Variable -> 0
        ManaSymbol.ConfinedX _ -> 0
        ManaSymbol.Endless _ -> 0
      -- "Typed" here means "not generic".
      isTyped symbol = case symbol of
        ManaSymbol.Generic _ -> False
        ManaSymbol.OfType _ -> True
        ManaSymbol.Hybrid {} -> True
        ManaSymbol.MonocoloredHybrid _ -> True
        ManaSymbol.Phyrexian _ -> True
        ManaSymbol.HybridPhyrexian _ -> True
        ManaSymbol.FromSource _ -> True
        ManaSymbol.Variable -> True
        ManaSymbol.ConfinedX _ -> True
        ManaSymbol.Endless _ -> True
      -- The two SIDES of the cancellation, two functions because CR 118.7f makes
      -- them disagree: {G/P} names green when a reduction says it and nothing
      -- when a cost does (Parun.PlayerEffectSpec's SyntheticPhyrexianDiscount).
      costManaTypeOf symbol = case symbol of
        ManaSymbol.Generic _ -> Nothing
        ManaSymbol.OfType manaType -> Just manaType
        -- CR 107.4e names TWO types, and a symbol still spelled {G/U} here is one
        -- CR 601.2b has not named -- Mana.announce leaves an OfType behind when
        -- it does.
        ManaSymbol.Hybrid {} -> Nothing
        ManaSymbol.MonocoloredHybrid _ -> Nothing
        -- EXACT rather than an elision: the symbol is necessarily UNANNOUNCED, CR
        -- 601.2b's announcement leaving behind either an OfType or a payment of
        -- life. Edgewalker's ruling says so outright.
        ManaSymbol.Phyrexian _ -> Nothing
        ManaSymbol.HybridPhyrexian _ -> Nothing
        -- CR 107.4h: {S} is paid with one mana of ANY type, so it names none.
        ManaSymbol.FromSource _ -> Nothing
        ManaSymbol.Variable -> Nothing
        ManaSymbol.ConfinedX _ -> Nothing
        ManaSymbol.Endless _ -> Nothing
      reducingManaTypeOf symbol = case symbol of
        ManaSymbol.Generic _ -> Nothing
        ManaSymbol.OfType manaType -> Just manaType
        -- CR 118.7e: the choice of half belongs to the PLAYER PAYING, so
        -- answering it here would be the engine making it. A symbol still spelled
        -- {W/U} or {2/R} is one nobody has been asked about; announceReductions
        -- leaves the chosen half's symbol behind when they have.
        ManaSymbol.Hybrid {} -> Nothing
        ManaSymbol.MonocoloredHybrid _ -> Nothing
        -- CR 118.7f. The one arm where the two sides part company: unlike CR
        -- 118.7e's hybrid this asks the player nothing.
        ManaSymbol.Phyrexian color -> Just (ManaType.Colored color)
        -- The hybrid arms' reason: its two colours are halves the payer chooses
        -- between (Production.hybridHalvesOf), so one still spelled {G/U/P} is unasked.
        ManaSymbol.HybridPhyrexian _ -> Nothing
        -- CR 118.7g: reducingGenericOf's FromSource arm counts it.
        ManaSymbol.FromSource _ -> Nothing
        ManaSymbol.Variable -> Nothing
        ManaSymbol.ConfinedX _ -> Nothing
        ManaSymbol.Endless _ -> Nothing
      -- The canonical form the header describes.
      canonical generic typed = ManaCost.MkManaCost ((if generic == 0 then [] else [ManaSymbol.Generic generic]) <> typed)
      -- Point 1: every increase, before any reduction.
      raise (ManaCost.MkManaCost printed) =
        let symbols = printed <> Foldable.concatMap ManaCost.unwrap increases
         in canonical (Foldable.sum (fmap costGenericOf symbols)) (filter isTyped symbols)
      -- Point 0. The mana beside the keyword's cost is out of its reduction's
      -- reach.
      changeKeywordCost (ManaCost.MkManaCost symbols) =
        let change = CostAdjustments.keywordCost adjustments
            grown = Foldable.sum (fmap costGenericOf symbols) + KeywordCostChange.more change
            beside = min grown (KeywordCostChange.beside change)
         in canonical (beside + Natural.minusSaturating (Natural.minusSaturating grown beside) (KeywordCostChange.less change)) (filter isTyped symbols)
      -- ONE reduction, with the floor and the coloured-mana confinement its own
      -- effect states.
      reduce (ManaCost.MkManaCost symbols) reduction =
        let reducingSymbols = ManaCost.unwrap (AppliedReduction.amount reduction)
            floor_ = AppliedReduction.atLeast reduction
            generic = Foldable.sum (fmap costGenericOf symbols)
            typed = filter isTyped symbols
            -- A confinement admits only the typed reduction of mana it names
            -- (CR 612.2).
            --
            -- Unprinted: a generic reduction beside a confinement, which comes
            -- off the generic component as ever.
            admitted manaType = maybe True (\x -> ManaFilter.matchesType x manaType) (AppliedReduction.reducesOnly reduction)
            (survivors, unspent) = cancel (filter admitted (Maybe.mapMaybe reducingManaTypeOf reducingSymbols)) typed
            -- Point 3.
            spilled = if Maybe.isJust (AppliedReduction.reducesOnly reduction) then 0 else Natural.length unspent
            taken = Foldable.sum (fmap reducingGenericOf reducingSymbols) + spilled
            lowered = if generic >= taken then generic - taken else 0
            -- Point 5 above. Every typed symbol is at least one mana (CR
            -- 107.4e/107.4f/107.4h), so the mana left in the cost is `lowered`
            -- plus how many survivors there are.
            typedCount = Natural.length survivors
            required = min floor_ (generic + Natural.length typed)
            floored = if lowered + typedCount >= required then lowered else required - typedCount
         in canonical floored survivors
      -- Each reducing symbol cancels ONE matching symbol in the cost, walking the
      -- printed order so the survivors keep it. What is left of `unspent` is
      -- point 3's excess.
      cancel unspent remaining = case remaining of
        [] -> ([], unspent)
        symbol : rest -> case costManaTypeOf symbol of
          Just manaType | Foldable.elem manaType unspent -> cancel (List.delete manaType unspent) rest
          _ -> let (survivors, left) = cancel unspent rest in (symbol : survivors, left)
      -- Point 6, counting mana as point 5 does.
      floorTotal (ManaCost.MkManaCost symbols) =
        let generic = Foldable.sum (fmap costGenericOf symbols)
            typed = filter isTyped symbols
            present = generic + Natural.length typed
            required = Foldable.maximum (0 : CostAdjustments.floors adjustments)
         in canonical (if present >= required then generic else generic + (required - present)) typed
   in floorTotal (Foldable.foldl' reduce (raise (changeKeywordCost cost)) reductions)
