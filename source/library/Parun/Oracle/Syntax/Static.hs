{-# LANGUAGE Safe #-}

-- Static abilities (CR 113.3d): "Creatures you control get +1/+1.",
-- "Enchanted creature can't block.", "~ enters tapped.", "You have no maximum
-- hand size."
module Parun.Oracle.Syntax.Static where

import qualified Control.Monad as Monad
import qualified Data.Bifunctor as Bifunctor
import qualified Data.Either as Either
import qualified Data.Foldable as Foldable
import qualified Data.List as List
import qualified Data.List.NonEmpty as NonEmpty
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified Parun.Oracle.Filter as Oracle.Filter
import qualified Parun.Oracle.Syntax.Condition as Condition
import qualified Parun.Oracle.Syntax.Cost as Syntax.Cost
import qualified Parun.Oracle.Syntax.Count as Count
import qualified Parun.Oracle.Syntax.Effect as Effect
import qualified Parun.Oracle.Syntax.Grammar as Grammar
import qualified Parun.Oracle.Syntax.Keyword as Syntax.Keyword
import qualified Parun.Oracle.Syntax.Noun as Noun
import qualified Parun.Oracle.Syntax.Number as Number
import qualified Parun.Oracle.Syntax.Reference as Reference
import qualified Parun.Oracle.Syntax.Scope as Scope
import qualified Parun.Oracle.Target as Target
import qualified Parun.Types.Affected as Affected
import qualified Parun.Types.AffectedUnless as AffectedUnless
import qualified Parun.Types.AttackRequirement as AttackRequirement
import qualified Parun.Types.Audience as Audience
import qualified Parun.Types.CandidateScope as CandidateScope
import qualified Parun.Types.CantBeBlockedBy as CantBeBlockedBy
import qualified Parun.Types.Card as Card
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.ChoiceDistinct as ChoiceDistinct
import qualified Parun.Types.ChoiceOrdinal as ChoiceOrdinal
import qualified Parun.Types.ChooseBetween as ChooseBetween
import qualified Parun.Types.ChosenQuality as ChosenQuality
import qualified Parun.Types.ColorlessOption as ColorlessOption
import qualified Parun.Types.CombatRestriction as CombatRestriction
import qualified Parun.Types.Condition as Condition.Type
import qualified Parun.Types.ControllerRelation as ControllerRelation
import qualified Parun.Types.CostChange as CostChange
import qualified Parun.Types.CostModifier as CostModifier
import qualified Parun.Types.CostSubject as CostSubject
import qualified Parun.Types.CountedAgainst as CountedAgainst
import qualified Parun.Types.EntryR as EntryR
import qualified Parun.Types.EntryRewrite as EntryRewrite
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.Holder as Holder
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.LandAllowance as LandAllowance
import qualified Parun.Types.ManaCost as ManaCost
import qualified Parun.Types.ManaSpent as ManaSpent
import qualified Parun.Types.ManaSymbol as ManaSymbol
import qualified Parun.Types.Modification as Modification
import qualified Parun.Types.ModifyPowerToughness as ModifyPowerToughness
import qualified Parun.Types.ObjectRef as ObjectRef
import qualified Parun.Types.PairwiseFrame as PairwiseFrame
import qualified Parun.Types.PlayerEffect as PlayerEffect
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.PlayerScope as PlayerScope
import qualified Parun.Types.PlayerStaticAbility as PlayerStaticAbility
import qualified Parun.Types.PrintedReplacement as PrintedReplacement
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.ReplacementEffect as ReplacementEffect
import qualified Parun.Types.RequirementArity as RequirementArity
import qualified Parun.Types.ShownCards as ShownCards
import qualified Parun.Types.Shows as Shows
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.StaticAbility as StaticAbility
import qualified Parun.Types.SubtypeFamily as SubtypeFamily
import qualified Parun.Types.TapState as TapState
import qualified Parun.Types.UntapHold as UntapHold
import qualified Parun.Types.UntapRestriction as UntapRestriction
import qualified Parun.Types.WithCounters as WithCounters

type Grammar = Reference.Grammar

type Modification = Modification.Modification Effect.Ability

type Replacement = PrintedReplacement.PrintedReplacement Card.Card Effect.Ability Effect.Effect

-- | What one sentence says of the permanents it is about: how they change, and
-- how they may attack and block.
data Statics = MkStatics
  { changes :: [StaticAbility.StaticAbility Effect.Ability],
    restrictions :: [CombatRestriction.CombatRestriction],
    requirements :: [AttackRequirement.AttackRequirement],
    untapping :: [UntapRestriction.UntapRestriction]
  }
  deriving (Eq, Ord, Show)

instance Semigroup Statics where
  a <> b = MkStatics {changes = changes a <> changes b, restrictions = restrictions a <> restrictions b, requirements = requirements a <> requirements b, untapping = untapping a <> untapping b}

instance Monoid Statics where
  mempty = MkStatics {changes = [], restrictions = [], requirements = [], untapping = []}

-- | A rule on attacking, blocking or untapping, before the permanents it binds
-- (CR 508.1c, CR 508.1d, CR 509.1b, CR 502.3).
data Rule
  = CantAttack
  | CantBlock
  | -- | The creatures that can't block it, every one for no conjuncts.
    CantBeBlocked Noun.Conjunct
  | -- | It attacks each combat if able.
    MustAttack
  | -- | It doesn't untap during its controller's untap step.
    StaysTapped Stepping
  deriving (Eq, Show)

-- | Whose untap step the words say it is.
data Stepping
  = -- | "Your untap step", of what you control.
    Yours
  | -- | "Its controller's untap step".
    Controllers
  deriving (Eq, Show)

-- | A rule on those permanents while the condition holds, which one on what
-- can't attack or block has no place for.
ruling :: Affected.Affected -> Maybe Condition.Type.Condition -> Rule -> Maybe Statics
ruling who gate rule =
  let bound = AffectedUnless.MkAffectedUnless {AffectedUnless.affected = who, AffectedUnless.unless = Nothing, AffectedUnless.name = Nothing, AffectedUnless.amount = Nothing}
      forbidding r = Monad.guard (Maybe.isNothing gate) *> Just mempty {restrictions = [r]}
   in case rule of
        CantAttack -> forbidding (CombatRestriction.CantAttack bound)
        CantBlock -> forbidding (CombatRestriction.CantBlock bound)
        MustAttack -> Just mempty {requirements = [AttackRequirement.MkAttackRequirement {AttackRequirement.subject = who, AttackRequirement.object = Nothing, AttackRequirement.while = gate, AttackRequirement.ifAttacking = Nothing, AttackRequirement.ifAttackingAmong = CandidateScope.SameController, AttackRequirement.arity = RequirementArity.EachSubject}]}
        StaysTapped stepping -> Monad.guard (stepping == Controllers || yours who) *> Just mempty {untapping = [UntapRestriction.MkUntapRestriction {UntapRestriction.affected = who, UntapRestriction.hold = UntapHold.Forbidden, UntapRestriction.while = gate}]}
        CantBeBlocked f -> forbidding $ CombatRestriction.CantBeBlockedBy CantBeBlockedBy.MkCantBeBlockedBy {CantBeBlockedBy.affected = who, CantBeBlockedBy.blockers = f, CantBeBlockedBy.frame = PairwiseFrame.Counterpart, CantBeBlockedBy.unless = Nothing, CantBeBlockedBy.name = Nothing, CantBeBlockedBy.amount = Nothing}

-- | Whether you control all of those permanents.
yours :: Affected.Affected -> Bool
yours who = case who of
  Affected.Matching f -> Foldable.any (\g -> Foldable.elem g [Filter.IsSource, Filter.HeldBy Holder.Controller (ControllerRelation.Related PlayerRelation.You)]) (Noun.conjuncts f)
  _ -> False

-- | The rules a sentence lays down, each with whom it binds and while what.
rulings :: Statics -> Maybe [(Affected.Affected, Maybe Condition.Type.Condition, Rule)]
rulings s =
  let required r = (AttackRequirement.subject r, AttackRequirement.while r, MustAttack)
      held u = (UntapRestriction.affected u, UntapRestriction.while u, StaysTapped (if yours (UntapRestriction.affected u) then Yours else Controllers))
   in fmap (\rs -> fmap (\(who, rule) -> (who, Nothing, rule)) rs <> fmap required (requirements s) <> fmap held (untapping s)) (traverse ruled (restrictions s))

ruled :: CombatRestriction.CombatRestriction -> Maybe (Affected.Affected, Rule)
ruled r = case r of
  CombatRestriction.CantAttack a -> Just (AffectedUnless.affected a, CantAttack)
  CombatRestriction.CantBlock a -> Just (AffectedUnless.affected a, CantBlock)
  CombatRestriction.CantBeBlockedBy b -> Just (CantBeBlockedBy.affected b, CantBeBlocked (CantBeBlockedBy.blockers b))
  _ -> Nothing

-- | One sentence, without its period.
statics :: Grammar Statics
statics =
  let make ((who, parts), gate) =
        let (ms, rules) = Either.partitionEithers parts
            changed = mempty {changes = fmap (while who gate) (foldMap pure (NonEmpty.nonEmpty ms))}
            -- Flash matters where the source is no permanent yet (CR 702.8a).
            flashing = who == Affected.Matching Filter.IsSource && Foldable.elem (Modification.GainKeyword Keyword.Flash) ms
         in Monad.guard (not flashing) *> fmap (mappend changed . Foldable.fold) (traverse (ruling who gate) rules)
      match flipped s = do
        rules <- rulings s
        (who, ms, gate) <- case (changes s, rules) of
          ([a], _) -> Just (StaticAbility.affected a, Foldable.toList (StaticAbility.modifications a), StaticAbility.condition a)
          ([], (who, gate, _) : _) -> Just (who, [], gate)
          _ -> Nothing
        Monad.guard (not flipped || (not (Foldable.null ms) && not (Foldable.null rules)))
        let (one, other) = (fmap Left ms, fmap (\(_, _, rule) -> Right rule) rules)
        Just ((who, if flipped then other <> one else one <> other), gate)
      said number = Grammar.both (Grammar.after (subject number) " ") (Grammar.chunked joint (part number))
      joint = Grammar.choice (fmap Grammar.word [" and ", ", and ", ", "])
      plain = Grammar.choice [said Oracle.Filter.Singular, said Oracle.Filter.Plural]
      gated :: Grammar (a, Condition.Type.Condition) -> Grammar (a, Maybe Condition.Type.Condition)
      gated = Grammar.partial (\(a, c) -> Just (a, Just c)) (\(a, c) -> fmap ((,) a) c)
      swapped = Grammar.partial (\(c, a) -> Just (a, c)) (\(a, c) -> Just (c, a))
      opening = Grammar.choice [Grammar.exactly "During your turn, " Condition.yourTurn, Grammar.before "As long as " (Grammar.after Condition.condition ", ")]
      whole =
        Grammar.choice
          [ Grammar.partial (\a -> Just (a, Nothing)) (\(a, c) -> maybe (Just a) (const Nothing) c) plain,
            gated (swapped (Grammar.both opening plain)),
            gated (Grammar.both plain (Grammar.before " as long as " Condition.condition))
          ]
      read_ flipped = Grammar.partial make (\s -> Monad.mfilter ((== Just s) . make) (match flipped s)) whole
   in Grammar.choice [read_ False, Grammar.partial (const Nothing) Just (read_ True), chained, animated, elective]

-- | "~ gets +0/+2 as long as you control a Plains, has flying as long as you
-- control an Island, and ...": several abilities, each while its own condition
-- holds.
chained :: Grammar Statics
chained =
  let one = Grammar.both (part Oracle.Filter.Singular) (Grammar.before " as long as " Condition.condition)
      make (who, tiers) = do
        Monad.guard (Foldable.length tiers > 1)
        as <- traverse (\(said, gate) -> traverse (either Just (const Nothing)) said >>= NonEmpty.nonEmpty >>= Just . while who (Just gate)) tiers
        Just mempty {changes = as}
      match s = do
        Monad.guard (Foldable.length (changes s) > 1 && s {changes = []} == mempty)
        who <- fmap StaticAbility.affected (Maybe.listToMaybe (changes s))
        tiers <- traverse (\a -> fmap ((,) (fmap Left (Foldable.toList (StaticAbility.modifications a)))) (StaticAbility.condition a)) (changes s)
        Just (who, tiers)
   in Grammar.partial make (\s -> Monad.mfilter ((== Just s) . make) (match s)) (Grammar.both (Grammar.after (subject Oracle.Filter.Singular) " ") (Grammar.listed "and" one))

-- | "Each land gets +2/+2 as long as it's a creature."
animated :: Grammar Statics
animated =
  let creature = Filter.HasCardType CardType.Creature
      make (who, said) = do
        f <- matched who
        Monad.guard (Foldable.notElem creature (Noun.conjuncts f))
        ms <- traverse (either Just (const Nothing)) said >>= NonEmpty.nonEmpty
        let (nouns, qualifiers) = List.break Noun.isQualifier (Noun.conjuncts f)
        Just mempty {changes = [while (Affected.Matching (Noun.conjunction (nouns <> [creature] <> qualifiers))) Nothing ms]}
      matched a = case a of
        Affected.Matching f -> Just f
        _ -> Nothing
   in Grammar.partial make (const Nothing) (Grammar.after (Grammar.both (Grammar.after (subject Oracle.Filter.Singular) " ") (part Oracle.Filter.Singular)) " as long as it's a creature")

-- | "You may choose not to untap ~ during your untap step" (CR 502.3).
elective :: Grammar Statics
elective =
  Grammar.exactly
    ("You may choose not to untap " <> Reference.self <> " during your untap step")
    mempty {untapping = [UntapRestriction.MkUntapRestriction {UntapRestriction.affected = Affected.Matching Filter.IsSource, UntapRestriction.hold = UntapHold.Elective, UntapRestriction.while = Nothing}]}

-- | A static ability changing those permanents while the condition holds.
while :: Affected.Affected -> Maybe Condition.Type.Condition -> NonEmpty.NonEmpty Modification -> StaticAbility.StaticAbility Effect.Ability
while who gate ms =
  StaticAbility.MkStaticAbility
    { StaticAbility.affected = who,
      StaticAbility.condition = gate,
      StaticAbility.functionsFrom = Set.empty,
      StaticAbility.lingers = Nothing,
      StaticAbility.name = Nothing,
      StaticAbility.characteristicDefining = False,
      StaticAbility.modifications = ms
    }

-- | One thing said of the subject.
part :: Oracle.Filter.Number -> Grammar [Either Modification Rule]
part number =
  let (gets, more, has) = case number of
        Oracle.Filter.Singular -> ("gets ", ["gets an additional ", "also gets "], "has ")
        Oracle.Filter.Plural -> ("get ", ["get an additional ", "also get "], "have ")
      (attacks, stays, their) = case number of
        Oracle.Filter.Singular -> ("attacks", "doesn't", "its controller's untap step")
        Oracle.Filter.Plural -> ("attack", "don't", "their controllers' untap steps")
      change :: Grammar Modification -> Grammar (Either Modification Rule)
      change = Grammar.embed Left (either Just (const Nothing))
      rule :: Grammar Rule -> Grammar (Either Modification Rule)
      rule = Grammar.embed Right (either (const Nothing) Just)
      resized :: Grammar Modification
      resized =
        Grammar.embed
          (\(p, t) -> Modification.ModifyPowerToughness (ModifyPowerToughness.MkModifyPowerToughness p t))
          (\m -> case m of Modification.ModifyPowerToughness c -> Just (ModifyPowerToughness.power c, ModifyPowerToughness.toughness c); _ -> Nothing)
          Number.change
      keywords = Grammar.partial (Just . fmap (Left . Modification.GainKeyword)) (traverse (\m -> case m of Left (Modification.GainKeyword k) -> Just k; _ -> Nothing)) (Grammar.choice [Syntax.Keyword.several "and", Syntax.Keyword.quoted])
   in Grammar.choice
        [ Effect.only (Grammar.choice (Grammar.before gets (change resized) : fmap (\literal -> Grammar.heard (Grammar.before literal (change resized))) more)),
          Grammar.before has keywords,
          Grammar.exactly "can't attack or block" [Right CantAttack, Right CantBlock],
          Effect.only (rule (Grammar.choice [Grammar.exactly "can't attack" CantAttack, Grammar.exactly "can't block" CantBlock])),
          Effect.only (rule (Grammar.embed CantBeBlocked (\r -> case r of CantBeBlocked f -> Just f; _ -> Nothing) (Grammar.before "can't be blocked" Effect.blockers))),
          Effect.only (rule (Grammar.exactly (attacks <> " each combat if able") MustAttack)),
          Effect.only (rule (Grammar.before (stays <> " untap during ") (Grammar.choice [Grammar.exactly "your untap step" (StaysTapped Yours), Grammar.exactly their (StaysTapped Controllers)])))
        ]

-- | The permanents a sentence is about (CR 611.3a).
subject :: Oracle.Filter.Number -> Grammar Affected.Affected
subject number =
  let matching = Grammar.embed Affected.Matching (\a -> case a of Affected.Matching f -> Just f; _ -> Nothing)
      itself :: Grammar SlotName.SlotName -> Grammar Noun.Conjunct
      itself = Grammar.partial (\slot -> Monad.guard (slot == Target.selfSlot) *> Just Filter.IsSource) (\f -> Monad.guard (f == Filter.IsSource) *> Just Target.selfSlot)
      each :: Grammar ObjectRef.ObjectRef -> Grammar Noun.Conjunct
      each = Grammar.partial (\r -> case r of ObjectRef.EachMatching f -> Just f; _ -> Nothing) (Just . ObjectRef.EachMatching)
   in matching . Grammar.choice $ case number of
        Oracle.Filter.Singular -> [itself Reference.source, itself (Reference.pronoun "it"), host, each (Reference.every "each " number)]
        Oracle.Filter.Plural -> [each (Reference.every "" number), each (Reference.every "all " number)]

-- | "Enchanted creature": what the source is attached to, while it is that (CR
-- 303.4m).
host :: Grammar Noun.Conjunct
host =
  let attached = Filter.HasAttached Filter.IsSource
      described =
        Grammar.partial
          (\fs -> Just (Noun.conjunction (fs <> [attached])))
          (\f -> let fs = Noun.conjuncts f in Monad.guard (Foldable.elem attached fs) *> Just (filter (/= attached) fs))
          (Noun.phrase Noun.Permanent Oracle.Filter.Singular)
      openings = fmap Text.pack ["enchanted ", "equipped ", "fortified "]
   in Grammar.MkGrammar
        { Grammar.opens = Grammar.starting (fmap Text.unpack openings),
          Grammar.parse = \s t -> do
            rest <- foldMap (\w -> foldMap pure (Text.stripPrefix w t)) openings
            Grammar.parse described s rest,
          Grammar.render = \s f -> do
            opening <- take 1 (filter (\w -> Foldable.any (Text.isPrefixOf w) (Scope.host s)) openings)
            fmap (Bifunctor.first (opening <>)) (Grammar.render described s f)
        }

-- | The source's own entering, changed (CR 614.1d, CR 723.3a).
entering :: Grammar Replacement
entering =
  let make (rewrite, gate) =
        PrintedReplacement.MkPrintedReplacement
          { PrintedReplacement.condition = gate,
            PrintedReplacement.effect = ReplacementEffect.EntryR EntryR.MkEntryR {EntryR.matching = Filter.IsSource, EntryR.rewrite = rewrite},
            PrintedReplacement.functionsFrom = Set.empty,
            PrintedReplacement.name = Nothing
          }
      match r = case PrintedReplacement.effect r of
        ReplacementEffect.EntryR e -> Just (EntryR.rewrite e, PrintedReplacement.condition r)
        _ -> Nothing
      tapped = EntryRewrite.EntersTapState TapState.Tapped
      always :: Grammar a -> Grammar (a, Maybe Condition.Type.Condition)
      always = Grammar.partial (\r -> Just (r, Nothing)) (\(r, c) -> maybe (Just r) (const Nothing) c)
      failing :: Grammar Condition.Type.Condition -> Grammar (EntryRewrite.EntryRewrite Effect.Ability Effect.Effect, Maybe Condition.Type.Condition)
      failing = Grammar.partial (\c -> Just (tapped, Just c)) (\(r, c) -> Monad.guard (r == tapped) *> c)
      holding :: Grammar a -> Grammar (a, Maybe Condition.Type.Condition)
      holding g = Grammar.partial (\(r, c) -> Just (r, Just c)) (\(r, c) -> fmap ((,) r) c) (Grammar.both g (Grammar.before " if " Condition.condition))
      with = Grammar.before "with " (Count.defining laden)
   in Grammar.embed make match $
        Grammar.choice
          [ Grammar.before (Reference.self <> " enters ") $
              Grammar.choice
                [ always (Grammar.exactly "tapped" tapped),
                  always (Grammar.exactly "prepared" EntryRewrite.Prepared),
                  failing (Grammar.before "tapped" Condition.unless),
                  always with,
                  holding with
                ],
            always (Grammar.before ("As " <> Reference.self <> " enters, choose ") chosen)
          ]

-- | The counters something enters with (CR 614.1c): "two +1/+1 counters on it",
-- "a +1/+1 counter on it for each creature you control", "a number of +1/+1
-- counters on it equal to the amount of mana spent to cast it".
laden :: Grammar (EntryRewrite.EntryRewrite Effect.Ability Effect.Effect)
laden =
  let several =
        Grammar.partial
          (\ks -> let held = Map.fromList (fmap (\(n, kind) -> (kind, n)) ks) in Monad.guard (Map.size held == Foldable.length ks) *> Just held)
          (Just . fmap (\(kind, n) -> (n, kind)) . Map.toList)
          (Grammar.listed "and" Syntax.Cost.tallied)
      single = Grammar.partial (\(n, kind) -> Just (Map.singleton kind n)) (\held -> case Map.toList held of [(kind, n)] -> Just (n, kind); _ -> Nothing)
      one = Grammar.after Syntax.Cost.tallied " on it"
      -- CR 106.1a.
      colorful =
        Grammar.partial
          (\(n, kind) -> Monad.guard (n == Quantity.Literal 1) *> Just (Quantity.ManaSpent ManaSpent.Colors, kind))
          (\(n, kind) -> Monad.guard (n == Quantity.ManaSpent ManaSpent.Colors) *> Just (Quantity.Literal 1, kind))
          (Grammar.after one " for each color of mana spent to cast it")
      amount = Grammar.choice [Grammar.exactly "the amount of mana spent to cast it" (Quantity.ManaSpent ManaSpent.Total), Count.amount]
      equal = Grammar.partial (\(kind, n) -> Just (n, kind)) (\(n, kind) -> Just (kind, n)) (Grammar.before "a number of " (Grammar.both (Grammar.after Syntax.Cost.counterKind " counters on it equal to ") amount))
   in Grammar.embed
        (EntryRewrite.WithCounters . WithCounters.MkWithCounters)
        (\r -> case r of EntryRewrite.WithCounters c -> Just (WithCounters.counters c); _ -> Nothing)
        (Grammar.choice (Grammar.after several " on it" : fmap single [Count.perEach one, colorful, equal]))

-- | What is chosen as something enters (CR 614.1c, CR 607.2d).
chosen :: Grammar (EntryRewrite.EntryRewrite Effect.Ability Effect.Effect)
chosen =
  let quality literal = Grammar.exactly literal . EntryRewrite.ChooseQuality PlayerRelation.You
      subtype family = ChosenQuality.Subtype ChoiceOrdinal.First ChoiceDistinct.MayRepeat family [] Nothing
      colors n = ChosenQuality.Colors (ChooseBetween.MkChooseBetween n n) ColorlessOption.ColorsOnly Nothing
   in Grammar.choice
        [ quality "a color" (colors 1),
          quality "two colors" (colors 2),
          quality "a creature type" (subtype SubtypeFamily.CreatureType),
          quality "a basic land type" (subtype SubtypeFamily.BasicLandType),
          quality "a land type" (subtype SubtypeFamily.LandType),
          quality "a card name" (ChosenQuality.CardName (Filter.And [])),
          quality "a nonland card name" (ChosenQuality.CardName (Filter.Not (Filter.HasCardType CardType.Land))),
          quality "odd or even" ChosenQuality.Parity,
          Grammar.exactly "an opponent" (EntryRewrite.ChoosePlayer PlayerRelation.Opponent),
          Grammar.exactly "a player" (EntryRewrite.ChoosePlayer PlayerRelation.AnyPlayer)
        ]

-- | A power, a toughness or both said to be a number (CR 604.3).
characteristic :: Grammar (Maybe Quantity.Quantity, Maybe Quantity.Quantity)
characteristic =
  let said literal make match = Grammar.partial (Just . make) match (Grammar.before (Reference.self <> "'s " <> literal <> " equal to ") Count.amount)
   in Grammar.choice
        [ said "power and toughness are each" (\q -> (Just q, Just q)) (\(p, t) -> Monad.guard (p == t) *> p),
          said "power is" (\q -> (Just q, Nothing)) (\(p, t) -> maybe p (const Nothing) t),
          said "toughness is" (\q -> (Nothing, Just q)) (\(p, t) -> maybe t (const Nothing) p)
        ]

-- | A rule for the players so related to you.
binding :: PlayerRelation.PlayerRelation -> PlayerEffect.PlayerEffect -> PlayerStaticAbility.PlayerStaticAbility
binding relation effect =
  PlayerStaticAbility.MkPlayerStaticAbility
    { PlayerStaticAbility.scope = PlayerScope.Related relation,
      PlayerStaticAbility.condition = Nothing,
      PlayerStaticAbility.functionsFrom = Set.empty,
      PlayerStaticAbility.name = Nothing,
      PlayerStaticAbility.effect = effect
    }

-- | A rule for players (CR 604.1).
governing :: Grammar PlayerStaticAbility.PlayerStaticAbility
governing =
  let own literal = Grammar.exactly literal . binding PlayerRelation.You
      lands = PlayerEffect.PlayAdditionalLands . LandAllowance.Additional . Quantity.Literal
      top audience = PlayerEffect.Shows Shows.MkShows {Shows.cards = ShownCards.TopOfLibrary, Shows.to = audience, Shows.matching = Nothing}
   in Grammar.choice
        [ own "you have no maximum hand size" PlayerEffect.NoMaximumHandSize,
          own "you may play an additional land on each of your turns" (lands 1),
          own "you may play two additional lands on each of your turns" (lands 2),
          own "you may look at the top card of your library any time" (top Audience.ThatPlayer),
          own "play with the top card of your library revealed" (top Audience.Everyone),
          dearer
        ]

-- | Spells that cost more to cast (CR 601.2f): "Red spells you cast cost {2}
-- more to cast."
dearer :: Grammar PlayerStaticAbility.PlayerStaticAbility
dearer =
  let make ((f, relation), k) =
        binding relation $
          PlayerEffect.ModifyCost CostModifier.MkCostModifier {CostModifier.subject = CostSubject.Spells, CostModifier.matching = f, CostModifier.whichTargets = Nothing, CostModifier.perTarget = Nothing, CostModifier.perEach = Nothing, CostModifier.countedAgainst = CountedAgainst.ChangeSource, CostModifier.onlyNth = Nothing, CostModifier.change = CostChange.Increase k}
      match a = case (PlayerStaticAbility.scope a, PlayerStaticAbility.effect a) of
        (PlayerScope.Related relation, PlayerEffect.ModifyCost m) | CostChange.Increase k <- CostModifier.change m -> Just ((CostModifier.matching m, relation), k)
        _ -> Nothing
      -- Any other symbol in an increase is announced as the cost is (CR 601.2b).
      plain k = not (Foldable.null (ManaCost.unwrap k)) && Foldable.all (\s -> case s of ManaSymbol.Generic _ -> True; ManaSymbol.OfType _ -> True; _ -> False) (ManaCost.unwrap k)
      casters = Grammar.choice [Grammar.exactly "" PlayerRelation.AnyPlayer, Grammar.exactly " you cast" PlayerRelation.You, Grammar.exactly " your opponents cast" PlayerRelation.Opponent]
   in Grammar.embed make match (Grammar.both (Grammar.both (Noun.filtered (Noun.phrase Noun.Spell Oracle.Filter.Plural)) casters) (Grammar.before " cost " (Grammar.after (Grammar.admitting (const plain) Syntax.Cost.mana) " more to cast")))
