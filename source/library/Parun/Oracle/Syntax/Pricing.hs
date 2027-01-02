{-# LANGUAGE Safe #-}

-- What a spell or an ability costs more or less for, as the total cost is worked
-- out (CR 601.2f, CR 602.2b): "~ costs {2} less to cast if you control a Wizard",
-- "Creature spells you cast cost {1} less to cast".
module Parun.Oracle.Syntax.Pricing where

import qualified Control.Monad as Monad
import qualified Data.Bifunctor as Bifunctor
import qualified Data.Foldable as Foldable
import qualified Data.List as List
import qualified Data.Maybe as Maybe
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified Numeric.Natural as Natural
import qualified Parun.Extra.Integer as Integer
import qualified Parun.Oracle.Filter as Oracle.Filter
import qualified Parun.Oracle.Prose as Prose
import qualified Parun.Oracle.Syntax.Attempt as Attempt
import qualified Parun.Oracle.Syntax.Comparing as Comparing
import qualified Parun.Oracle.Syntax.Condition as Condition
import qualified Parun.Oracle.Syntax.Cost as Cost
import qualified Parun.Oracle.Syntax.Count as Count
import qualified Parun.Oracle.Syntax.Exiled as Exiled
import qualified Parun.Oracle.Syntax.Grammar as Grammar
import qualified Parun.Oracle.Syntax.Noun as Noun
import qualified Parun.Oracle.Syntax.Reference as Reference
import qualified Parun.Oracle.Syntax.Scope as Scope
import qualified Parun.Oracle.Target as Target
import qualified Parun.Types.AbilityKind as AbilityKind
import qualified Parun.Types.AbilityName as AbilityName
import qualified Parun.Types.ActivationCriteria as ActivationCriteria
import qualified Parun.Types.Aggregation as Aggregation
import qualified Parun.Types.Anchor as Anchor
import qualified Parun.Types.AppliedReduction as AppliedReduction
import qualified Parun.Types.Arithmetic as Arithmetic
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.Comparison as Comparison
import qualified Parun.Types.Condition as Condition.Type
import qualified Parun.Types.ControllerRelation as ControllerRelation
import qualified Parun.Types.CostChange as CostChange
import qualified Parun.Types.CostDirection as CostDirection
import qualified Parun.Types.CostModifier as CostModifier
import qualified Parun.Types.CostReduction as CostReduction
import qualified Parun.Types.CostSubject as CostSubject
import qualified Parun.Types.Count as Count.Type
import qualified Parun.Types.CountedAgainst as CountedAgainst
import qualified Parun.Types.DistinctOf as DistinctOf
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.Holder as Holder
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.KeywordDesignator as KeywordDesignator
import qualified Parun.Types.KeywordFamily as KeywordFamily
import qualified Parun.Types.ManaCost as ManaCost
import qualified Parun.Types.ManaFilter as ManaFilter
import qualified Parun.Types.ManaSymbol as ManaSymbol
import qualified Parun.Types.ManaType as ManaType
import qualified Parun.Types.ObjectRef as ObjectRef
import qualified Parun.Types.PlayerEffect as PlayerEffect
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.PlayerScope as PlayerScope
import qualified Parun.Types.PlayerStaticAbility as PlayerStaticAbility
import qualified Parun.Types.Plus as Plus
import qualified Parun.Types.ProhibitedCost as ProhibitedCost
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.SourcePlayer as SourcePlayer
import qualified Parun.Types.Trait as Trait
import qualified Parun.Types.TurnOrdinal as TurnOrdinal
import qualified Parun.Types.TurnScope as TurnScope
import qualified Parun.Types.Zone as Zone

type Grammar = Reference.Grammar

-- | Mana a cost changes by. Any other symbol is announced as the cost is (CR
-- 601.2b).
amount :: Grammar ManaCost.ManaCost
amount =
  let fixed s = case s of
        ManaSymbol.Generic _ -> True
        ManaSymbol.OfType _ -> True
        _ -> False
   in Grammar.admitting (const (\k -> not (Foldable.null (ManaCost.unwrap k)) && Foldable.all fixed (ManaCost.unwrap k))) Cost.mana

direction :: Grammar CostDirection.CostDirection
direction = Grammar.choice [Grammar.exactly " less" CostDirection.Less, Grammar.exactly " more" CostDirection.More]

-- | "{1} less to cast for each artifact you control", or "{X} less to cast, where
-- X is its power", the change once for each of so many; and with nothing after
-- it, once.
repeated :: String -> Grammar ((ManaCost.ManaCost, CostDirection.CostDirection), Maybe Quantity.Quantity)
repeated act =
  let one = ManaCost.MkManaCost [ManaSymbol.Generic 1]
      changed = Grammar.both amount (Grammar.after direction act)
      -- What counts things, not what measures one.
      tallied = Count.counting Oracle.Filter.Singular
      -- Another X in a sentence after is that one (CR 107.3i).
      telling = Reference.noting (\(_, q) s -> s {Scope.variable = Just q})
   in Grammar.choice
        [ Grammar.partial (\c -> Just (c, Nothing)) (\(c, q) -> Monad.guard (Maybe.isNothing q) *> Just c) changed,
          -- The X announced (CR 107.3a), where the words give no other.
          Grammar.admitting (\s _ -> Scope.announced s) $
            Grammar.partial
              (\d -> Just ((one, d), Just (Quantity.InSlot Target.xSlot)))
              (\((k, d), q) -> Monad.guard (k == one && q == Just (Quantity.InSlot Target.xSlot)) *> Just d)
              (Grammar.before "{X}" (Grammar.after direction act)),
          Grammar.partial (Just . fmap Just) sequenceA (Grammar.both changed (Grammar.before " for each " tallied)),
          Grammar.partial
            (\(d, q) -> Just ((one, d), Just q))
            (\((k, d), q) -> Monad.guard (k == one) *> fmap ((,) d) q)
            (telling (Grammar.both (Grammar.before "{X}" (Grammar.after direction act)) (Grammar.before ", where X is " Count.amount)))
        ]

-- | When a change applies: a turn, or anything a static ability may ask.
turns :: Grammar Condition.Type.Condition
turns = Grammar.choice [Grammar.exactly "during your turn" Condition.yourTurn, Grammar.exactly "during turns other than yours" (Comparing.compares (Quantity.IsActivePlayer Reference.you) Comparison.Exactly 0)]

-- | When a spell's own cost changes, besides how often.
data Gate
  = Always
  | -- | While this holds.
    While Condition.Type.Condition
  | -- | Where one of its targets is one of these (CR 601.2c).
    Targeting Noun.Conjunct
  deriving (Eq, Show)

-- | What a spell's own text says of its cost: "~ costs {1}{W} more to cast for
-- each target beyond the first".
own :: Grammar CostReduction.CostReduction
own =
  let make gate ((k, d), q) =
        CostReduction.MkCostReduction
          { CostReduction.amount = k,
            CostReduction.components = [],
            CostReduction.perEach = Maybe.fromMaybe (Quantity.Literal 1) q,
            CostReduction.condition = case gate of While c -> Just c; _ -> Nothing,
            CostReduction.whichTargets = case gate of Targeting f -> Just f; _ -> Nothing,
            CostReduction.noneTargeted = False,
            CostReduction.direction = d
          }
      match r =
        let gate = case (CostReduction.condition r, CostReduction.whichTargets r) of
              (Just c, _) -> While c
              (_, Just f) -> Targeting f
              _ -> Always
            q = CostReduction.perEach r
         in Just (gate, ((CostReduction.amount r, CostReduction.direction r), Monad.guard (q /= Quantity.Literal 1) *> Just q))
      -- A change that is always the same would be in the mana cost.
      varying (gate, (_, q)) = gate /= Always || Maybe.isJust q
      while = Grammar.embed While (\g -> case g of While c -> Just c; _ -> Nothing)
      swapped = Grammar.partial (\(a, b) -> Just (b, a)) (\(b, a) -> Just (a, b))
      costs = Grammar.before (Reference.self <> " costs ") (repeated " to cast")
      each = Grammar.before (Reference.self <> " costs ") (Grammar.partial (Just . fmap Just) sequenceA (Grammar.both (Grammar.both amount (Grammar.after direction " to cast")) (Grammar.before " for each " pastFirst)))
      closing =
        Grammar.choice
          [ Grammar.exactly "" Always,
            while (Grammar.before " " turns),
            while (Grammar.before " if " Condition.casting),
            while (Grammar.before " as long as " Condition.casting),
            Grammar.embed Targeting (\g -> case g of Targeting f -> Just f; _ -> Nothing) (Grammar.before " if it targets " target)
          ]
      opening = while (Grammar.after (Grammar.choice [turns, Grammar.before "if " Condition.casting]) ", ")
   in Grammar.embed (uncurry make) match . Grammar.admitting (const varying) $
        Grammar.choice
          [ swapped (Grammar.both costs closing),
            Grammar.both opening costs,
            swapped (Grammar.both each (Grammar.exactly "" Always))
          ]

-- | "~ costs {1} less to cast", always, as only an ability given to a card is said.
flat :: Grammar CostReduction.CostReduction
flat =
  let make (k, d) =
        CostReduction.MkCostReduction
          { CostReduction.amount = k,
            CostReduction.components = [],
            CostReduction.perEach = Quantity.Literal 1,
            CostReduction.condition = Nothing,
            CostReduction.whichTargets = Nothing,
            CostReduction.noneTargeted = False,
            CostReduction.direction = d
          }
   in Grammar.embed make (\r -> Just (CostReduction.amount r, CostReduction.direction r)) (Grammar.before (Reference.self <> " costs ") (Grammar.both amount (Grammar.after direction " to cast")))

-- | The ability of that name.
named :: AbilityName.AbilityName -> ActivationCriteria.ActivationCriteria Keyword.Keyword
named name = anything {ActivationCriteria.whichAbility = Just name}

-- | The ability that keyword gives the source (CR 702.6a).
given :: Keyword.Keyword -> ActivationCriteria.ActivationCriteria Keyword.Keyword
given k = anything {ActivationCriteria.grantedBy = Just (KeywordDesignator.OfKeyword k), ActivationCriteria.thisAbility = True}

-- | Any ability.
anything :: ActivationCriteria.ActivationCriteria Keyword.Keyword
anything = ActivationCriteria.MkActivationCriteria {ActivationCriteria.grantedBy = Nothing, ActivationCriteria.whichKind = Nothing, ActivationCriteria.whichLoyalty = Nothing, ActivationCriteria.whichAbility = Nothing, ActivationCriteria.whichCost = ProhibitedCost.EveryCost, ActivationCriteria.thisAbility = False}

-- | " This ability costs {1} less to activate for each artifact you control.",
-- said of the abilities these criteria take in (CR 602.2b).
activation :: ActivationCriteria.ActivationCriteria Keyword.Keyword -> Grammar PlayerStaticAbility.PlayerStaticAbility
activation criteria =
  let make (((k, d), q), gate) =
        PlayerStaticAbility.MkPlayerStaticAbility
          { PlayerStaticAbility.scope = PlayerScope.Related PlayerRelation.You,
            PlayerStaticAbility.condition = case gate of While c -> Just c; _ -> Nothing,
            PlayerStaticAbility.functionsFrom = Set.empty,
            PlayerStaticAbility.name = Nothing,
            PlayerStaticAbility.effect =
              PlayerEffect.ModifyCost
                CostModifier.MkCostModifier
                  { CostModifier.subject = CostSubject.Activations criteria,
                    CostModifier.matching = Filter.IsSource,
                    CostModifier.whichTargets = case gate of Targeting f -> Just f; _ -> Nothing,
                    CostModifier.leastTargets = 1,
                    CostModifier.perTarget = Nothing,
                    CostModifier.perEach = q,
                    CostModifier.countedAgainst = CountedAgainst.ChangeSource,
                    CostModifier.onlyNth = Nothing,
                    CostModifier.change = case d of
                      CostDirection.Less -> CostChange.Reduce AppliedReduction.MkAppliedReduction {AppliedReduction.amount = k, AppliedReduction.atLeast = 0, AppliedReduction.reducesOnly = Nothing, AppliedReduction.orElse = []}
                      CostDirection.More -> CostChange.Increase k
                      -- 'direction' reads no words as this.
                      CostDirection.InsteadOfTax -> CostChange.Increase k
                  }
          }
      match a = case PlayerStaticAbility.effect a of
        PlayerEffect.ModifyCost m ->
          let changed = case CostModifier.change m of
                CostChange.Reduce r | Foldable.null (AppliedReduction.orElse r) -> Just (AppliedReduction.amount r, CostDirection.Less)
                CostChange.Increase k -> Just (k, CostDirection.More)
                _ -> Nothing
              gate = case (PlayerStaticAbility.condition a, CostModifier.whichTargets m) of
                (Just c, _) -> While c
                (_, Just f) -> Targeting f
                _ -> Always
           in fmap (\x -> ((x, CostModifier.perEach m), gate)) changed
        _ -> Nothing
      while = Grammar.embed While (\g -> case g of While c -> Just c; _ -> Nothing)
      gated =
        Grammar.choice
          [ Grammar.exactly "" Always,
            while (Grammar.before " " turns),
            while (Grammar.before " if " Condition.condition),
            Grammar.embed Targeting (\g -> case g of Targeting f -> Just f; _ -> Nothing) (Grammar.before " if it targets " (Cost.articled Noun.Permanent))
          ]
      varying ((_, q), gate) = gate /= Always || Maybe.isJust q
   in Grammar.embed make match (Grammar.before " This ability costs " (Grammar.after (Grammar.admitting (const varying) (Grammar.both (repeated " to activate") gated)) "."))

-- | "Target beyond the first": how many the spell has in its one slot, less one.
-- A slot's name is card data's own, and the next to be given is the one its
-- instructions take.
pastFirst :: Grammar Quantity.Quantity
pastFirst =
  let less slot = Quantity.Arithmetic (Arithmetic.Plus (Plus.MkPlus (Quantity.BoundCount slot) (Quantity.Literal (-1))))
      said = Grammar.word "target beyond the first"
   in Grammar.MkGrammar
        { Grammar.opens = Grammar.opens said,
          Grammar.parse = \s t -> do
            ((), after, rest) <- Grammar.parse said s t
            slot <- Attempt.each (take 1 (Scope.supply s))
            pure (less slot, after, rest),
          Grammar.render = \s q -> case q of
            Quantity.Arithmetic (Arithmetic.Plus (Plus.MkPlus (Quantity.BoundCount slot) _)) | q == less slot -> Grammar.render said s ()
            _ -> []
        }

-- | The slot whose targets a spell's own cost counts.
counted :: CostReduction.CostReduction -> Maybe SlotName.SlotName
counted r = case CostReduction.perEach r of
  Quantity.Arithmetic (Arithmetic.Plus (Plus.MkPlus (Quantity.BoundCount slot) _)) -> Just slot
  _ -> Nothing

-- | What a spell targets, said after "targets": a permanent, or a spell, which is
-- on the stack (CR 109.2).
target :: Grammar Noun.Conjunct
target = Grammar.choice [Cost.articled Noun.Permanent, lying Zone.Stack (Cost.articled Noun.Spell)]

-- | Objects in that zone, which no word of the description says.
lying :: Zone.Zone -> Grammar Noun.Conjunct -> Grammar Noun.Conjunct
lying zone =
  let there = Filter.IsInZone zone
   in Grammar.partial
        (\f -> Just (Noun.conjunction (Noun.conjuncts f <> [there])))
        (\f -> let fs = Noun.conjuncts f in Monad.guard (Foldable.elem there fs) *> Just (Noun.conjunction (List.delete there fs)))

-- | What a permanent's text says others' costs come to: which spells or
-- abilities, and whose.
data Priced = MkPriced
  { subject :: CostSubject.CostSubject,
    matching :: Noun.Conjunct,
    payer :: PlayerRelation.PlayerRelation,
    targets :: Maybe Noun.Conjunct,
    nth :: Maybe TurnOrdinal.TurnOrdinal
  }
  deriving (Eq, Show)

-- | Spells or abilities that cost more, or less.
governing :: Grammar PlayerStaticAbility.PlayerStaticAbility
governing =
  let make (c, (p, x)) =
        PlayerStaticAbility.MkPlayerStaticAbility
          { PlayerStaticAbility.scope = PlayerScope.Related (payer p),
            PlayerStaticAbility.condition = c,
            PlayerStaticAbility.functionsFrom = Set.empty,
            PlayerStaticAbility.name = Nothing,
            PlayerStaticAbility.effect = modifying (p, x)
          }
      match a = case PlayerStaticAbility.scope a of
        PlayerScope.Related relation -> fmap ((,) (PlayerStaticAbility.condition a)) (modified relation (PlayerStaticAbility.effect a))
        _ -> Nothing
      body =
        Grammar.choice
          [ Grammar.both spells (Grammar.before " cost " (change " to cast")),
            Grammar.both ordinalSpell (Grammar.before " costs " (change " to cast")),
            abilities
          ]
      gate :: Grammar Condition.Type.Condition -> Grammar (Maybe Condition.Type.Condition)
      gate = Grammar.embed Just id
      -- "Your opponents cast during your turn".
      within = Grammar.partial (\((p, c), x) -> Just (Just c, (p, x))) (\(c, (p, x)) -> fmap (\c1 -> ((p, c1), x)) c) (Grammar.both (Grammar.both spells (Grammar.before " " turns)) (Grammar.before " cost " (change " to cast")))
      -- "For each card with the same name as that spell in your graveyard", worked
      -- out for each spell.
      each =
        Grammar.whereSaid [" as that spell in your graveyard", " they share with "] $
          Grammar.embed
            (\((k, p), q) -> counting CountedAgainst.PaidFor (make (Nothing, (p, (CostChange.Reduce AppliedReduction.MkAppliedReduction {AppliedReduction.amount = k, AppliedReduction.atLeast = 0, AppliedReduction.reducesOnly = Nothing, AppliedReduction.orElse = []}, Just q)))))
            (\a -> case match (counting CountedAgainst.ChangeSource a) of Just (_, (p, (CostChange.Reduce r, Just q))) | Foldable.null (AppliedReduction.orElse r) -> Just ((AppliedReduction.amount r, p), q); _ -> Nothing)
            (Grammar.partial (\(p, (k, q)) -> Just ((k, p), q)) (\((k, p), q) -> Just (p, (k, q))) (Grammar.both spells (Grammar.before " cost " (Grammar.both (Grammar.after amount " less to cast for each ") ofEach))))
      counting whom a = case PlayerStaticAbility.effect a of
        PlayerEffect.ModifyCost m -> a {PlayerStaticAbility.effect = PlayerEffect.ModifyCost m {CostModifier.countedAgainst = whom}}
        _ -> a
   in Grammar.choice . (: [each]) . Grammar.embed make match $
        Grammar.choice
          [ Grammar.both (Grammar.exactly "" Nothing) body,
            Grammar.both (gate (Grammar.after (Grammar.choice [turns, Grammar.before "as long as " Condition.condition]) ", ")) body,
            Grammar.partial (\(x, c) -> Just (c, x)) (\(c, x) -> Just (x, c)) (Grammar.both body (gate (Grammar.before " as long as " Condition.condition))),
            within
          ]

-- | What there may be of a spell being cast besides it: cards that share its name
-- or, exiled with the source, a card type (CR 201.2, CR 205.2a).
ofEach :: Grammar Quantity.Quantity
ofEach =
  Grammar.choice
    [ Grammar.exactly "card with the same name as that spell in your graveyard" (Quantity.Count (Count.members Zone.Graveyard Reference.you (Filter.Shares Trait.Name Anchor.Evaluated))),
      Grammar.exactly ("card type they share with cards exiled with " <> Reference.self) (Quantity.Count (Count.members Zone.Exile Count.anyone Exiled.linked) {Count.Type.aggregation = Aggregation.Distinct DistinctOf.CardTypesShared})
    ]

-- | That the spells or abilities described cost so much more or less (CR 601.2f).
modifying :: (Priced, (CostChange.CostChange, Maybe Quantity.Quantity)) -> PlayerEffect.PlayerEffect
modifying (p, (x, q)) =
  PlayerEffect.ModifyCost
    CostModifier.MkCostModifier
      { CostModifier.subject = subject p,
        CostModifier.matching = matching p,
        CostModifier.whichTargets = targets p,
        CostModifier.leastTargets = 1,
        CostModifier.perTarget = Nothing,
        CostModifier.perEach = q,
        CostModifier.countedAgainst = CountedAgainst.ChangeSource,
        CostModifier.onlyNth = nth p,
        CostModifier.change = x
      }

-- | What 'modifying' made the rule of, given who pays.
modified :: PlayerRelation.PlayerRelation -> PlayerEffect.PlayerEffect -> Maybe (Priced, (CostChange.CostChange, Maybe Quantity.Quantity))
modified relation e = case e of
  PlayerEffect.ModifyCost m -> Just (MkPriced {subject = CostModifier.subject m, matching = CostModifier.matching m, payer = relation, targets = CostModifier.whichTargets m, nth = CostModifier.onlyNth m}, (CostModifier.change m, CostModifier.perEach m))
  _ -> Nothing

-- | A change, and the sentence that may limit a reduction.
change :: String -> Grammar (CostChange.CostChange, Maybe Quantity.Quantity)
change act =
  let make (((k, d), q), (least, only)) = case d of
        CostDirection.Less -> Just (CostChange.Reduce AppliedReduction.MkAppliedReduction {AppliedReduction.amount = k, AppliedReduction.atLeast = least, AppliedReduction.reducesOnly = only, AppliedReduction.orElse = []}, q)
        CostDirection.More | least == 0 && Maybe.isNothing only -> Just (CostChange.Increase k, q)
        _ -> Nothing
      match (c, q) = case c of
        CostChange.Increase k -> Just (((k, CostDirection.More), q), (0, Nothing))
        CostChange.Reduce r | Foldable.null (AppliedReduction.orElse r) -> Just (((AppliedReduction.amount r, CostDirection.Less), q), (AppliedReduction.atLeast r, AppliedReduction.reducesOnly r))
        _ -> Nothing
      limit :: Grammar (Natural.Natural, Maybe ManaFilter.ManaFilter)
      limit =
        Grammar.choice
          [ Grammar.exactly "" (0, Nothing),
            Grammar.exactly ". This effect can't reduce the mana in that cost to less than one mana" (1, Nothing),
            Scope.rarely (Grammar.exactly ". This effect can't reduce the mana in that ability's activation cost to less than one mana" (1, Nothing)),
            Grammar.exactly ". This effect reduces only the amount of colored mana you pay" (0, Just (ManaFilter.NotOfType ManaType.Colorless))
          ]
   in Grammar.partial make match (Grammar.both (repeated act) limit)

plainly :: CostSubject.CostSubject -> Priced
plainly s = MkPriced {subject = s, matching = Filter.And [], payer = PlayerRelation.AnyPlayer, targets = Nothing, nth = Nothing}

-- | "Creature spells you cast with power 4 or greater", "spells your opponents
-- cast that target ~".
spells :: Grammar Priced
spells =
  let casters = Grammar.choice [Grammar.exactly " you cast" PlayerRelation.You, Grammar.exactly " your opponents cast" PlayerRelation.Opponent]
      whoever = Grammar.choice [casters, Grammar.exactly "" PlayerRelation.AnyPlayer]
      described =
        Grammar.choice
          [ narrowed Oracle.Filter.Plural casters,
            Grammar.both (Noun.filtered (Noun.phrase Noun.Spell Oracle.Filter.Plural)) whoever,
            -- "Playtest cards you cast".
            Grammar.both (Grammar.admitting (const Noun.ofCard) (Noun.filtered (Noun.phrase Noun.Card Oracle.Filter.Plural))) casters,
            Grammar.both (several Noun.Spell) whoever
          ]
      make ((f, who), ts) = (plainly CostSubject.Spells) {matching = f, payer = who, targets = ts}
      match p = Just ((matching p, payer p), targets p)
   in Grammar.embed make match (Grammar.both described targeting)

-- | A spell of a description, and who casts it: "Sliver spell you cast", "spells
-- you cast from your hand with mana value 7 or greater".
casting :: Oracle.Filter.Number -> Grammar a -> Grammar (Noun.Conjunct, a)
casting number who = Grammar.choice [narrowed number who, Grammar.both (Noun.filtered (Noun.phrase Noun.Spell number)) who]

-- | 'casting', of what a spell is besides its name, which follows who casts it.
narrowed :: Oracle.Filter.Number -> Grammar a -> Grammar (Noun.Conjunct, a)
narrowed number who =
  let late f = Foldable.elem f (Foldable.concat origins) || (Noun.isQualifier f && Maybe.isNothing (Noun.rank f))
      qualified = Noun.qualifiers Noun.Spell number
      placed =
        Grammar.partial
          (Just . uncurry (<>))
          (\qs -> let (from, others) = List.partition (\f -> Foldable.elem f (Foldable.concat origins)) qs in Monad.guard (not (Foldable.null from)) *> Just (from, others))
          (Grammar.both origin qualified)
      apart after readable =
        Grammar.partial
          (\((fs, by), qs) -> Monad.guard (readable && not (Foldable.null qs)) *> Just (Noun.conjunction (fs <> qs), by))
          (\(f, by) -> let (qs, fs) = List.partition after (Noun.conjuncts f) in Monad.guard (not (Foldable.null qs)) *> Just ((fs, by), qs))
          (Grammar.both (Grammar.both (Noun.phrase Noun.Spell number) who) (Grammar.choice [qualified, placed]))
   in -- "Spells you cast that are black and/or red", which are read as the others are.
      Grammar.choice [apart late True, Scope.rarely (apart (\f -> late f || Noun.hues f) False)]

-- | "Kithkin spells and Soldier spells", "red creature spells and green creature
-- spells": either description will do.
several :: Noun.Kind -> Grammar Noun.Conjunct
several kind =
  let make fs = Monad.guard (Foldable.length fs > 1) *> Just (Filter.Or fs)
      -- What they share is said of each.
      match f = case List.partition Oracle.Filter.isDisjunction (Noun.conjuncts f) of
        ([Filter.Or fs], shared) | Foldable.length fs > 1 -> Just (fmap (\g -> Noun.conjunction (shared <> Noun.conjuncts g)) fs)
        _ -> Nothing
   in Grammar.partial make match (Grammar.listed "and" (Noun.filtered (Noun.phrase kind Oracle.Filter.Plural)))

-- | Where a spell was cast from (CR 601.2a).
origin :: Grammar [Noun.Conjunct]
origin = Grammar.choice (zipWith Grammar.exactly [" from your graveyard", " from your hand", " from exile", " from anywhere other than your hand"] origins)

origins :: [[Noun.Conjunct]]
origins =
  let yours zone = [Filter.WasCastFrom (Just zone), Filter.HeldBy Holder.CastFromPile (ControllerRelation.Related PlayerRelation.You)]
   in [yours Zone.Graveyard, yours Zone.Hand, [Filter.WasCastFrom (Just Zone.Exile)], [Filter.Not (Filter.And (yours Zone.Hand))]]

-- | "The first creature spell you cast each turn".
ordinalSpell :: Grammar Priced
ordinalSpell =
  let numbered :: Grammar Natural.Natural
      numbered = Grammar.partial (Just . Integer.toNaturalSaturating) (Just . toInteger) (Grammar.spelled (Foldable.concatMap (\n -> fmap (\w -> (w, n)) (Prose.ordinal n)) [1 .. 10]))
      during = TurnScope.PlayersTurn . PlayerRef.Relative
      -- "The first spell you cast from exile each turn".
      afar =
        Grammar.partial
          (\((fs, from), when_) -> Just (Noun.conjunction (fs <> from), when_))
          (\(f, when_) -> let (from, fs) = List.partition (\g -> Foldable.elem g (Foldable.concat origins)) (Noun.conjuncts f) in Monad.guard (not (Foldable.null from)) *> Just ((fs, from), when_))
          (Grammar.both (Grammar.both (Noun.phrase Noun.Spell Oracle.Filter.Singular) (Grammar.before " you cast" origin)) (Grammar.exactly " each turn" (PlayerRelation.You, during PlayerRelation.AnyPlayer)))
      when =
        Grammar.choice
          [ Grammar.exactly " you cast each turn" (PlayerRelation.You, during PlayerRelation.AnyPlayer),
            Grammar.exactly " you cast during each of your turns" (PlayerRelation.You, during PlayerRelation.You),
            Grammar.exactly " each opponent casts each turn" (PlayerRelation.Opponent, during PlayerRelation.AnyPlayer)
          ]
      make ((n, (f, (who, whose))), ts) = (plainly CostSubject.Spells) {matching = f, payer = who, targets = ts, nth = Just TurnOrdinal.MkTurnOrdinal {TurnOrdinal.scope = whose, TurnOrdinal.ordinal = n}}
      match p = fmap (\o -> ((TurnOrdinal.ordinal o, (matching p, (payer p, TurnOrdinal.scope o))), targets p)) (nth p)
      -- One spell targets, several target.
      targeted = Grammar.choice [Grammar.exactly "" Nothing, Grammar.embed Just id (Grammar.before " that targets " targetable)]
   in Grammar.embed make match (Grammar.both (Grammar.both (Grammar.before "the " (Grammar.after numbered " ")) (Grammar.choice [casting Oracle.Filter.Singular when, afar])) targeted)

targeting :: Grammar (Maybe Noun.Conjunct)
targeting = Grammar.choice [Grammar.exactly "" Nothing, Grammar.embed Just id (Grammar.before " that target " targetable)]

-- | The source, or a permanent, which a card elsewhere is not (CR 109.2).
targetable :: Grammar Noun.Conjunct
targetable = Grammar.choice [Grammar.exactly Reference.self Filter.IsSource, Grammar.admitting (\s _ -> Foldable.elem (Text.pack "enchanted creature") (Scope.host s)) (Grammar.exactly "enchanted creature" (Filter.And [Filter.HasCardType CardType.Creature, Filter.HasAttached Filter.IsSource])), Grammar.exactly "enchanted player" (Filter.IsPlayer (ControllerRelation.NamedBySource SourcePlayer.Enchanted)), lying Zone.Battlefield (Grammar.choice [Cost.articled Noun.Permanent, Grammar.before "one or more " (Noun.filtered (Noun.phrase Noun.Permanent Oracle.Filter.Plural))])]

-- | Abilities, which cost what they do to activate (CR 602.2b): "equip abilities
-- you activate that target ~", "activated abilities of creatures you control".
abilities :: Grammar (Priced, (CostChange.CostChange, Maybe Quantity.Quantity))
abilities =
  let every = plainly (CostSubject.Activations anything)
      nonmana = anything {ActivationCriteria.whichKind = Just AbilityKind.NonManaAbility}
      families = [("equip", KeywordFamily.Equip), ("cycling", KeywordFamily.Cycling), ("ninjutsu", KeywordFamily.Ninjutsu)]
      ofFamily k = every {subject = CostSubject.Activations anything {ActivationCriteria.grantedBy = Just (KeywordDesignator.OfFamily k)}, payer = PlayerRelation.You}
      keyworded =
        Grammar.embed
          (\(k, ts) -> (ofFamily k) {targets = ts})
          ( \p -> case subject p of
              CostSubject.Activations c | Just (KeywordDesignator.OfFamily k) <- ActivationCriteria.grantedBy c -> Just (k, targets p)
              _ -> Nothing
          )
          (Grammar.both (Grammar.after (Grammar.spelled (fmap (Bifunctor.first Text.pack) families)) " abilities you activate") targeting)
      ofThose = Grammar.embed (\f -> every {matching = f}) (Just . matching) . Grammar.before "activated abilities of "
      -- "Creature cards in your graveyard".
      yours = [Filter.IsInZone Zone.Graveyard, Filter.HeldBy Holder.Owner (ControllerRelation.Related PlayerRelation.You)]
      interred =
        Grammar.partial
          (\fs -> Just (Noun.conjunction (fs <> yours)))
          (\f -> let fs = Noun.conjuncts f in Monad.guard (Foldable.all (\g -> Foldable.elem g fs) yours) *> Just (filter (\g -> Foldable.notElem g yours) fs))
          (Grammar.after (Noun.phrase Noun.Card Oracle.Filter.Plural) " in your graveyard")
      -- A mana ability would cost more too, unless the sentence says otherwise.
      described =
        Grammar.choice
          [ ofThose (Grammar.choice [lying Zone.Battlefield (Noun.filtered (Noun.phrase Noun.Permanent Oracle.Filter.Plural)), interred, Grammar.before "sources with the " Noun.chosenName]),
            Grammar.embed (const every {matching = Filter.IsHostOfSource}) (\p -> if matching p == Filter.IsHostOfSource then Just (ObjectRef.EachMatching Filter.IsHostOfSource) else Nothing) (Grammar.choice [Grammar.before "activated abilities of " Reference.hosting, Scope.rarely (Grammar.after (Reference.possessed Reference.hosting) " activated abilities")]),
            Grammar.exactly "activated abilities" every
          ]
      sparing (p, x) = Monad.guard (subject p == subject every) *> Just (p {subject = CostSubject.Activations nonmana}, x)
      spared (p, x) = Monad.guard (subject p == CostSubject.Activations nonmana) *> Just (p {subject = subject every}, x)
      priced g = Grammar.both g (Grammar.before " cost " (change " to activate"))
   in Grammar.choice
        [ priced keyworded,
          priced (Grammar.exactly "abilities you activate that aren't mana abilities" every {subject = CostSubject.Activations nonmana, payer = PlayerRelation.You}),
          priced described,
          Grammar.partial sparing spared (Grammar.after (priced described) " unless they're mana abilities")
        ]
