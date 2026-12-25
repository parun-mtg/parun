{-# LANGUAGE Safe #-}

module Parun.Codec.CostModifier where

import qualified Data.Foldable as Foldable
import qualified Data.Maybe as Maybe
import qualified Data.Text as Text
import qualified Parun.Codec.CostChange as CostChange
import qualified Parun.Codec.CostSubject as CostSubject
import qualified Parun.Codec.CountedAgainst as CountedAgainst
import qualified Parun.Codec.Filter as Filter
import qualified Parun.Codec.Keyword as Keyword
import qualified Parun.Codec.PerTarget as PerTarget
import qualified Parun.Codec.Quantity as Quantity
import qualified Parun.Codec.TurnOrdinal as TurnOrdinal
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.ActivationCriteria as ActivationCriteria
import qualified Parun.Types.AppliedReduction as AppliedReduction
import qualified Parun.Types.CostAddition as CostAddition
import qualified Parun.Types.CostChange as CostChange.Type
import qualified Parun.Types.CostModifier as CostModifier
import qualified Parun.Types.CostSubject as CostSubject.Type
import qualified Parun.Types.CountedAgainst as CountedAgainst.Type
import qualified Parun.Types.Filter as Filter.Type
import qualified Parun.Types.KeywordDesignator as KeywordDesignator
import qualified Parun.Types.KeywordFamily as KeywordFamily
import qualified Parun.Types.ManaCost as ManaCost
import qualified Parun.Types.ManaSymbol as ManaSymbol
import qualified Parun.Types.TurnOrdinal as TurnOrdinal.Type

-- | A bare object keyed by the record's field names. The four Maybe criteria
-- are DEFAULTED to Nothing, a sentence that names no target, no "for each"
-- and no "first" or "second", so a card file writes only the ones it prints;
-- `countedAgainst` to the change's source, and refused beside no `perEach`;
-- `leastTargets` to one, and refused at none, or past one beside no `whichTargets`.
--
-- Refused ('Fields.objectWith''s check): `onlyNth` beside `whichLoyalty`, which no card
-- exercises -- Scryfall o:"first" o:"loyalty abilit" o:"cost", 2026-10-10,
-- finds no printing combining them; an ordinal past the first on an
-- activation -- Scryfall o:"second" o:"abilit" o:"costs" o:"less",
-- 2026-11-14, finds spells only; and a target criterion on an
-- addition to an activation, whose components Parun.Engine.Activate measures
-- before CR 601.2c announces the targets -- Scryfall o:"abilities"
-- o:"activate that target" o:"additional", 2026-10-10, no printing; and a
-- target criterion or an ordinal on an unlock, which CR 709.5e gives neither
-- (Inquisitive Glimmer is the one printing, MTGJSON 2026-11-15); and an
-- optional addition other than to a spell or beside a target criterion or a
-- `perEach`, which Parun.Engine.Cost.withOptionalAdditions offers at CR 601.2b
-- unrepeated -- none of its printings (the five Defilers, Chorus of the
-- Conclave; MTGJSON 2026-11-19) names a target, a count or an activation;
-- and a floor other than on a spell, or beside a target criterion, an ordinal,
-- a target count or a `perEach` -- Trinisphere, a floor on every spell, is the
-- one printing (MTGJSON atomic text "costs? less than", 2026-12-12);
-- and `leastTargets` past one beside `onlyNth`, whose earlier casts and
-- activations Parun.Engine.PlayerEffect.aimedAtSome asks for one target -- Wayta,
-- Trainer Prodigy is the one printing counting them (MTGJSON atomic text "if
-- (it|this spell|that spell|this ability) targets? (two|three|four)", 2026-12-25).
--
-- Unprinted: a keyword's cost changed other than by generic mana with no floor
-- or confinement, or only for some objects, or reading a target or an ordinal,
-- or of a keyword besides those listed. Scryfall o:/costs( you pay| your
-- opponents pay)? cost/, 2026-12-23, finds Memory Crystal, Catalyst Stone,
-- Warbringer, Henzie "Toolbox" Torre, Auriok Steelshaper and two un-cards worded
-- as it is; Exiled Doomsayer's morph and Inquisitive Glimmer's unlock costs are
-- SpecialActions.
codec :: Codec.Codec CostModifier.CostModifier
codec =
  let check modifier = case (CostModifier.perEach modifier, CostModifier.countedAgainst modifier) of
        (Nothing, CountedAgainst.Type.PaidFor) -> Left (Text.pack "CostModifier: countedAgainst without perEach counts nothing")
        _ -> leastTargetsCheck modifier
      leastTargetsCheck modifier
        | CostModifier.leastTargets modifier == 0 = Left (Text.pack "CostModifier: leastTargets of none asks nothing")
        | CostModifier.leastTargets modifier > 1 && Maybe.isNothing (CostModifier.whichTargets modifier) = Left (Text.pack "CostModifier: leastTargets without whichTargets counts nothing")
        | CostModifier.leastTargets modifier > 1 && Maybe.isJust (CostModifier.onlyNth modifier) = Left (Text.pack "CostModifier: leastTargets beside onlyNth has no printing")
        | otherwise = thisAbilityCheck modifier
      thisAbilityCheck modifier = case CostModifier.subject modifier of
        CostSubject.Type.Activations criteria
          | ActivationCriteria.thisAbility criteria,
            not (Foldable.any wholeKeyword (ActivationCriteria.grantedBy criteria)) || CostModifier.matching modifier /= Filter.Type.IsSource ->
              Left (Text.pack "CostModifier: thisAbility is said of the source's own keyword ability, named whole")
        _ -> onlyNthCheck modifier
      -- CR 113.2c: a family would reach another instance the source was granted.
      wholeKeyword designator = case designator of
        KeywordDesignator.OfKeyword _ -> True
        KeywordDesignator.OfFamily _ -> False
        KeywordDesignator.Printed _ -> False
        KeywordDesignator.OfInstance _ _ -> False
      onlyNthCheck modifier = case (CostModifier.subject modifier, CostModifier.onlyNth modifier) of
        (CostSubject.Type.SpecialActions _, _) -> specialActionCheck modifier
        (CostSubject.Type.KeywordCosts family, _) -> keywordCostCheck family modifier
        (_, Nothing) -> additionCheck modifier
        (CostSubject.Type.Spells, Just _) -> additionCheck modifier
        (CostSubject.Type.Activations criteria, Just nth)
          | Just _ <- ActivationCriteria.whichLoyalty criteria -> Left (Text.pack "CostModifier: onlyNth beside whichLoyalty has no printing")
          | TurnOrdinal.Type.ordinal nth /= 1 -> Left (Text.pack "CostModifier: an activation past the first has no printing")
          | otherwise -> additionCheck modifier
      specialActionCheck modifier
        | Maybe.isJust (CostModifier.onlyNth modifier) || Maybe.isJust (CostModifier.whichTargets modifier) || Maybe.isJust (CostModifier.perTarget modifier) = Left (Text.pack "CostModifier: a special action has no targets and no ordinal")
        | otherwise = additionCheck modifier
      keywordCostCheck family modifier
        | Foldable.elem family [KeywordFamily.Blitz, KeywordFamily.Buyback, KeywordFamily.Dash, KeywordFamily.Equip, KeywordFamily.Flashback],
          plainGeneric (CostModifier.change modifier),
          CostModifier.matching modifier == Filter.Type.And [],
          Maybe.isNothing (CostModifier.onlyNth modifier),
          Maybe.isNothing (CostModifier.whichTargets modifier),
          Maybe.isNothing (CostModifier.perTarget modifier) =
            Right modifier
        | otherwise = Left (Text.pack "CostModifier: no card changes a keyword's cost other than by plain generic mana, for every object, reading no target or ordinal")
      plainGeneric change = case change of
        CostChange.Type.Reduce reduction -> Foldable.all isGeneric (ManaCost.unwrap (AppliedReduction.amount reduction)) && AppliedReduction.atLeast reduction == 0 && Maybe.isNothing (AppliedReduction.reducesOnly reduction)
        CostChange.Type.Increase amount -> Foldable.all isGeneric (ManaCost.unwrap amount)
        CostChange.Type.Add _ -> False
        CostChange.Type.AtLeast _ -> False
      isGeneric symbol = case symbol of
        ManaSymbol.Generic _ -> True
        _ -> False
      additionCheck modifier = case (CostModifier.subject modifier, CostModifier.change modifier) of
        (CostSubject.Type.Activations _, CostChange.Type.Add _)
          | Maybe.isJust (CostModifier.whichTargets modifier) || Maybe.isJust (CostModifier.perTarget modifier) -> Left (Text.pack "CostModifier: an addition to an activation cannot read its targets")
        (subject, CostChange.Type.Add addition)
          | Maybe.isJust (CostAddition.optional addition),
            subject /= CostSubject.Type.Spells || Maybe.isJust (CostModifier.whichTargets modifier) || Maybe.isJust (CostModifier.perTarget modifier) || Maybe.isJust (CostModifier.perEach modifier) ->
              Left (Text.pack "CostModifier: an optional addition is offered to a spell at CR 601.2b, counting nothing")
        (subject, CostChange.Type.AtLeast _)
          | subject /= CostSubject.Type.Spells || Maybe.isJust (CostModifier.whichTargets modifier) || Maybe.isJust (CostModifier.onlyNth modifier) || Maybe.isJust (CostModifier.perTarget modifier) || Maybe.isJust (CostModifier.perEach modifier) ->
              Left (Text.pack "CostModifier: a floor is on every spell it matches, counting nothing")
        _ -> Right modifier
   in Fields.objectWith check $
        CostModifier.MkCostModifier
          <$> Fields.required "subject" CostSubject.codec CostModifier.subject
          <*> Fields.required "matching" (Filter.codec Keyword.codec) CostModifier.matching
          <*> Fields.defaulted "whichTargets" Nothing (Common.maybe (Filter.codec Keyword.codec)) CostModifier.whichTargets
          <*> Fields.defaulted "leastTargets" 1 Common.natural CostModifier.leastTargets
          <*> Fields.defaulted "perTarget" Nothing (Common.maybe PerTarget.codec) CostModifier.perTarget
          <*> Fields.defaulted "perEach" Nothing (Common.maybe Quantity.codec) CostModifier.perEach
          <*> Fields.defaulted "countedAgainst" CountedAgainst.Type.ChangeSource CountedAgainst.codec CostModifier.countedAgainst
          <*> Fields.defaulted "onlyNth" Nothing (Common.maybe TurnOrdinal.codec) CostModifier.onlyNth
          <*> Fields.required "change" CostChange.codec CostModifier.change
