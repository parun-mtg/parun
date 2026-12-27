{-# LANGUAGE Safe #-}

-- What mana may be spent on (CR 106.6): "Spend this mana only to cast artifact
-- spells or activate abilities of artifacts".
module Parun.Oracle.Syntax.Spending where

import qualified Control.Monad as Monad
import qualified Data.Foldable as Foldable
import qualified Data.Maybe as Maybe
import qualified Data.Set as Set
import qualified Parun.Oracle.Filter as Oracle.Filter
import qualified Parun.Oracle.Syntax.Cost as Cost
import qualified Parun.Oracle.Syntax.Grammar as Grammar
import qualified Parun.Oracle.Syntax.Noun as Noun
import qualified Parun.Oracle.Syntax.Pricing as Pricing
import qualified Parun.Oracle.Syntax.Reference as Reference
import qualified Parun.Types.ControllerRelation as ControllerRelation
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.Holder as Holder
import qualified Parun.Types.KeywordDesignator as KeywordDesignator
import qualified Parun.Types.KeywordFamily as KeywordFamily
import qualified Parun.Types.ManaRestriction as ManaRestriction
import qualified Parun.Types.ManaSymbolKind as ManaSymbolKind
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.Zone as Zone

type Grammar = Reference.Grammar

-- | A restriction on some mana, without the period.
restriction :: Grammar ManaRestriction.ManaRestriction
restriction =
  let only = Grammar.before "Spend this mana only "
      none = ManaRestriction.none
      casts = Grammar.embed ManaRestriction.onlyCasts ManaRestriction.casts
      also (f, more) = more {ManaRestriction.casts = Just f}
      split r = do
        f <- ManaRestriction.casts r
        let more = r {ManaRestriction.casts = Nothing}
        Monad.guard (more /= none) *> Just (f, more)
      cast = Grammar.before "cast " castable
      joint = Grammar.choice (fmap Grammar.word [" or ", " or to ", " and "])
      after_ g h = Grammar.partial (\((a, ()), b) -> Just (a, b)) (\(a, b) -> Just ((a, ()), b)) (Grammar.both (Grammar.both g joint) h)
      flipped = Grammar.partial (\(a, b) -> Just (b, a)) (\(b, a) -> Just (a, b))
   in Grammar.choice
        [ only (Grammar.before "to " (casts cast)),
          only (Grammar.before "to " activated),
          only (Grammar.before "to " (Grammar.embed also split (after_ cast activated))),
          only (Grammar.before "to " (Grammar.embed also split (flipped (after_ activated cast)))),
          -- CR 107.3.
          Grammar.exactly "Spend this mana only on costs that contain {X}" none {ManaRestriction.paysCostsContaining = Set.singleton ManaSymbolKind.VariableSymbol},
          Grammar.embed (\f -> none {ManaRestriction.casts = Just f, ManaRestriction.prohibits = True}) ManaRestriction.casts (Grammar.before "This mana can't be spent to cast " castable)
        ]

-- | Spells, one or any number, and where they are cast from.
castable :: Grammar Noun.Conjunct
castable =
  let plural = Noun.filtered (Noun.phrase Noun.Spell Oracle.Filter.Plural)
      single = Cost.articled Noun.Spell
      yours = Filter.And [Filter.IsCommander, Filter.HeldBy Holder.Owner (ControllerRelation.Related PlayerRelation.You)]
      -- CR 601.2a. Only what mana can't be spent on is said to be cast so.
      places = [Filter.WasCastFrom (Just Zone.Hand), Filter.HeldBy Holder.CastFromPile (ControllerRelation.Related PlayerRelation.You)] : Pricing.origins
      place = Grammar.choice [Grammar.exactly " from your hand" [Filter.WasCastFrom (Just Zone.Hand), Filter.HeldBy Holder.CastFromPile (ControllerRelation.Related PlayerRelation.You)], Pricing.origin]
      -- CR 702.33d.
      kicked = Filter.Paid (KeywordDesignator.OfFamily KeywordFamily.Kicker)
      from g =
        Grammar.partial
          (\(f, cs) -> Just (Noun.conjunction (Noun.conjuncts f <> cs)))
          (\f -> Maybe.listToMaybe (do cs <- places; let { fs = Noun.conjuncts f; rest = filter (\c -> Foldable.notElem c cs) fs }; Monad.guard (Foldable.all (\c -> Foldable.elem c fs) cs); pure (Noun.conjunction rest, cs)))
          (Grammar.both g place)
   in Grammar.choice [single, plural, from single, from plural, Pricing.several Noun.Spell, Grammar.exactly "your commander" yours, Grammar.exactly "kicked spells" kicked, Grammar.exactly "a kicked spell" kicked]

-- | Abilities, one or any number (CR 602.2b), and whose.
activated :: Grammar ManaRestriction.ManaRestriction
activated =
  let none = ManaRestriction.none
      whose = Grammar.embed (\f -> none {ManaRestriction.activations = Just f}) ManaRestriction.activations
      permanents = Pricing.lying Zone.Battlefield
      plural = Noun.phrase Noun.Permanent Oracle.Filter.Plural
      named f = f /= Filter.And []
      equip = none {ManaRestriction.keywordAbilities = Just (KeywordDesignator.OfFamily KeywordFamily.Equip)}
      echoing = none {ManaRestriction.keywordAbilities = Just (KeywordDesignator.OfFamily KeywordFamily.CumulativeUpkeep)}
      -- A source may be in any zone (CR 109.2c).
      sources number words_ = Grammar.admitting (const named) (Grammar.after (Noun.filtered (Noun.phrase Noun.Permanent number)) words_)
   in Grammar.choice
        [ whose (Grammar.exactly "activate abilities" (Filter.And [])),
          whose (Grammar.exactly "activate an ability" (Filter.And [])),
          whose (Grammar.before "activate abilities of " (permanents (Noun.filtered plural))),
          whose (Grammar.before "activate an ability of " (permanents (Cost.articled Noun.Permanent))),
          whose (Grammar.before "activate abilities of " (sources Oracle.Filter.Singular " sources")),
          Grammar.choice (fmap (\a -> whose (Grammar.before ("activate an ability of " <> a <> " ") (sources Oracle.Filter.Singular " source"))) ["an", "a"]),
          Grammar.exactly "activate equip abilities" equip,
          Grammar.exactly "activate an equip ability" equip,
          Grammar.exactly "pay cumulative upkeep costs" echoing
        ]
