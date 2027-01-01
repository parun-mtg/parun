{-# LANGUAGE Safe #-}

-- Lines of keyword abilities (CR 702.1): "Flying, vigilance", "Cycling {2}".
-- 'Parun.Oracle.Keyword.printed' already spells every keyword, so it does the
-- rendering, and the parser reads its spellings back off the same lists.
module Parun.Oracle.Syntax.Keyword where

import qualified Control.Monad as Monad
import qualified Data.Foldable as Foldable
import qualified Data.List as List
import Data.List.NonEmpty (NonEmpty ((:|)))
import qualified Data.Map.Strict as Map
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified Numeric.Natural as Natural
import qualified Parun.Extra.Integer as Integer
import qualified Parun.Oracle.Filter as Oracle.Filter
import qualified Parun.Oracle.Keyword as Keyword
import qualified Parun.Oracle.Syntax.Cost as Cost
import qualified Parun.Oracle.Syntax.Count as Count
import qualified Parun.Oracle.Syntax.Grammar as Grammar
import qualified Parun.Oracle.Syntax.Noun as Noun
import qualified Parun.Oracle.Syntax.Number as Number
import qualified Parun.Oracle.Syntax.Reference as Reference
import qualified Parun.Oracle.Syntax.Scope as Scope
import qualified Parun.Types.Aggregation as Aggregation
import qualified Parun.Types.Anchor as Anchor
import qualified Parun.Types.Backup as Backup
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.ChoiceOrdinal as ChoiceOrdinal
import qualified Parun.Types.ChoiceReading as ChoiceReading
import qualified Parun.Types.Color as Color
import qualified Parun.Types.Comparison as Comparison
import qualified Parun.Types.Cost as Cost.Type
import qualified Parun.Types.CostComponent as CostComponent
import qualified Parun.Types.Count as Count.Type
import qualified Parun.Types.CounterKind as CounterKind
import qualified Parun.Types.Craft as Craft
import qualified Parun.Types.Cycling as Cycling
import qualified Parun.Types.Devour as Devour
import qualified Parun.Types.DevourCount as DevourCount
import qualified Parun.Types.Emerge as Emerge
import qualified Parun.Types.Equip as Equip
import qualified Parun.Types.EquipTarget as EquipTarget
import qualified Parun.Types.ExileMaterials as ExileMaterials
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.Hybrid as Hybrid
import qualified Parun.Types.Keyword as Keyword.Type
import qualified Parun.Types.KeywordCount as KeywordCount
import qualified Parun.Types.KeywordTally as KeywordTally
import qualified Parun.Types.ManaCost as ManaCost
import qualified Parun.Types.ManaSymbol as ManaSymbol
import qualified Parun.Types.Measure as Measure
import qualified Parun.Types.Measures as Measures
import qualified Parun.Types.MoveCardsFromGraveyard as MoveCardsFromGraveyard
import qualified Parun.Types.NameChooser as NameChooser
import qualified Parun.Types.Operand as Operand
import qualified Parun.Types.PlayerEffect as PlayerEffect
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.PlayerScope as PlayerScope
import qualified Parun.Types.Protection as Protection
import qualified Parun.Types.Prototype as Prototype
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.Specialize as Specialize
import qualified Parun.Types.SpecializeCondition as SpecializeCondition
import qualified Parun.Types.Splice as Splice
import qualified Parun.Types.Suspend as Suspend
import qualified Parun.Types.SuspendCounters as SuspendCounters
import qualified Parun.Types.Trait as Trait

type Grammar = Reference.Grammar

-- | One line's keywords, in the order printed, which means nothing.
line :: Grammar [Keyword.Type.Keyword]
line = Grammar.chunked (Grammar.choice [Grammar.word ", ", Grammar.word "; "]) (Grammar.choice [protections, alone, kickers, Grammar.only reckoned])

-- | "Kicker {2}{U} and/or {1}{B}": two kicker abilities (CR 702.33b).
kickers :: Grammar [Keyword.Type.Keyword]
kickers =
  let alone_ m = Keyword.Type.Kicker Cost.Type.MkCost {Cost.Type.mana = Just m, Cost.Type.components = []}
      manaOf k = case k of
        Keyword.Type.Kicker c -> Cost.Type.mana c
        _ -> Nothing
   in Grammar.embed
        (\(a, b) -> [alone_ a, alone_ b])
        (\ks -> case ks of [a, b] -> (,) <$> manaOf a <*> manaOf b; _ -> Nothing)
        (Grammar.both (Grammar.before "Kicker " (Grammar.after Cost.mana " and/or ")) Cost.mana)

-- | A list of one.
alone :: Grammar [Keyword.Type.Keyword]
alone = Grammar.embed pure (\ks -> case ks of [k] -> Just k; _ -> Nothing) keyword

-- | Keywords as a sentence grants them: "flying and first strike", "haste and
-- protection from black and from red".
several :: String -> Grammar [Keyword.Type.Keyword]
several conjunction =
  let listing = Grammar.separated (Grammar.word ", ") keyword
      several_ = Grammar.partial (Monad.mfilter ((> 1) . Foldable.length) . Just) (Monad.mfilter ((> 1) . Foldable.length) . Just) listing
      front = Grammar.choice [Grammar.after listing (" " <> conjunction <> " "), Grammar.after several_ (", " <> conjunction <> " ")]
   in Grammar.choice
        [ Grammar.listed conjunction keyword,
          protections,
          Grammar.partial (Just . uncurry (<>)) (Just . List.break (\k -> Keyword.isProtection k || isHexproofFrom k)) (Grammar.both front protections)
        ]

-- | "Protection from black and from red", two keywords or more (CR 702.16g), and
-- hexproof likewise (CR 702.11f).
protections :: Grammar [Keyword.Type.Keyword]
protections =
  let -- What follows the first says "from" and not the keyword.
      again word_ is =
        let whole = Grammar.admitting (const is) keyword
         in Grammar.MkGrammar {Grammar.opens = Grammar.anything, Grammar.parse = \s t -> Grammar.parse whole s (Text.pack word_ <> t), Grammar.render = \s k -> foldMap (\(t, after) -> foldMap (\rest -> [(rest, after)]) (Text.stripPrefix (Text.pack word_) t)) (Grammar.render whole s k)}
      plural ks = Monad.guard (Foldable.length ks > 1) *> Just ks
      from word_ is = Grammar.before word_ (Grammar.partial plural plural (Grammar.listed "and" (again word_ is)))
   in Grammar.choice
        [ -- CR 702.16h.
          -- Sword of Fire and Ice and War and Peace says "from" once.
          Grammar.exactly "protection from white, blue, and red" (fmap (\c -> Keyword.Type.Protection (Protection.MkProtection (Filter.HasColor c) Nothing)) [Color.White, Color.Blue, Color.Red]),
          -- Each opponent's library's (CR 607.2e).
          Grammar.exactly "protection from each of the noted creature types" [Keyword.Type.Protection (Protection.MkProtection (Filter.HasChosenSubtype ChoiceReading.AnyChoice) Nothing)],
          Grammar.exactly "protection from each color" Keyword.fromEachColor,
          from "protection " Keyword.isProtection,
          from "hexproof " isHexproofFrom
        ]

-- | Whether the keyword is hexproof from a quality (CR 702.11d).
isHexproofFrom :: Keyword.Type.Keyword -> Bool
isHexproofFrom k = case k of
  Keyword.Type.Hexproof (Just _) -> True
  _ -> False

-- | Keywords as a player has them (CR 702.11c, CR 702.16b, CR 702.18a).
shielding :: Grammar [PlayerEffect.PlayerEffect]
shielding =
  let make k = case k of
        Keyword.Type.Hexproof f -> Just (PlayerEffect.CantBeTargetedBy (PlayerScope.Related PlayerRelation.Opponent) f Nothing)
        Keyword.Type.Shroud -> Just (PlayerEffect.CantBeTargetedBy (PlayerScope.Related PlayerRelation.AnyPlayer) Nothing Nothing)
        Keyword.Type.Protection (Protection.MkProtection f Nothing) -> Just (PlayerEffect.HasProtectionFrom f)
        _ -> Nothing
   in Grammar.partial (traverse make) borne (several "and")

-- | What a permanent has that a player with these has.
borne :: [PlayerEffect.PlayerEffect] -> Maybe [Keyword.Type.Keyword]
borne =
  traverse
    ( \e -> case e of
        PlayerEffect.CantBeTargetedBy (PlayerScope.Related PlayerRelation.Opponent) f Nothing -> Just (Keyword.Type.Hexproof f)
        PlayerEffect.CantBeTargetedBy (PlayerScope.Related PlayerRelation.AnyPlayer) Nothing Nothing -> Just Keyword.Type.Shroud
        PlayerEffect.HasProtectionFrom f -> Just (Keyword.Type.Protection (Protection.MkProtection f Nothing))
        _ -> Nothing
    )

keyword :: Grammar Keyword.Type.Keyword
keyword =
  let every = Grammar.choice ([bare, partnering, chosenWalk, equipping, reconfiguring, equippingOnly, typecycling, splicing, emerging, devouring, crafting, championing, offering, suspending, prototyping, backing, specializing, upkept] <> qualified <> fmap numbered Keyword.numberedKeywords <> fmap costed Keyword.costedKeywords <> fmap numberedCosted Keyword.numberedCostedKeywords)
   in every
        { Grammar.render = \s k -> case Keyword.printed (Text.pack Reference.self) k of
            [] -> Grammar.render every s k
            ts -> fmap (\t -> (Text.toLower t, s)) ts
        }

-- | A keyword whose number the words after it say: "mobilize X, where X is the
-- number of creature cards in your graveyard" (CR 107.3i).
reckoned :: Grammar Keyword.Type.Keyword
reckoned =
  let make q = case q of
        Quantity.Measure Measure.Power -> Just KeywordCount.Power
        Quantity.Count c | Count.Type.aggregation c == Aggregation.Members -> Just (KeywordCount.Tally KeywordTally.MkKeywordTally {KeywordTally.scope = Count.Type.scope c, KeywordTally.filter = Count.Type.filter c})
        _ -> Nothing
      match n = case n of
        KeywordCount.Power -> Just (Quantity.Measure Measure.Power)
        KeywordCount.Tally c -> Just (Quantity.Count Count.Type.MkCount {Count.Type.scope = KeywordTally.scope c, Count.Type.filter = KeywordTally.filter c, Count.Type.aggregation = Aggregation.Members})
        _ -> Nothing
      said literal wrap unwrap = Grammar.partial (fmap wrap . make) (unwrap Monad.>=> match) (Grammar.before (literal <> " X, where X is ") Count.amount)
   in Grammar.choice
        [ said "bushido" Keyword.Type.Bushido (\k -> case k of Keyword.Type.Bushido n -> Just n; _ -> Nothing),
          said "firebending" Keyword.Type.Firebending (\k -> case k of Keyword.Type.Firebending n -> Just n; _ -> Nothing),
          said "mobilize" Keyword.Type.Mobilize (\k -> case k of Keyword.Type.Mobilize n -> Just n; _ -> Nothing),
          said "soulshift" Keyword.Type.Soulshift (\k -> case k of Keyword.Type.Soulshift n -> Just n; _ -> Nothing)
        ]

-- | A keyword with nothing after its name but words of its own: "gift a card".
bare :: Grammar Keyword.Type.Keyword
bare =
  Grammar.spelled
    ( do
        k <- Keyword.standalone <> Keyword.worded <> Keyword.landwalks
        t <- Keyword.printed Text.empty k
        pure (t, k)
    )

-- | "Landwalk of the chosen type" (CR 702.14a).
chosenWalk :: Grammar Keyword.Type.Keyword
chosenWalk = Grammar.partial (Just . Keyword.Type.Landwalk) (const Nothing) (Grammar.before "landwalk of the " Noun.chosenQuality)

-- | A keyword with a quality after "from" or "for": "protection from red" (CR
-- 702.16b), "hexproof from artifacts", "affinity for Forests" (CR 702.41a).
qualified :: [Grammar Keyword.Type.Keyword]
qualified =
  let parsed literal make = Grammar.partial (Just . make) (const Nothing) (Grammar.before literal (Grammar.admitting (const (not . laden)) quality))
      -- 'Keyword.quality' has no words for counters, for modified creatures, for an
      -- object named before or for a number chosen.
      laden f = case f of
        Filter.HasCounters {} -> True
        Filter.Shares _ (Anchor.Bound _ _) -> True
        Filter.OfBoundPlayer _ -> True
        Filter.Not (Filter.Measures (Measures.MkMeasures _ _ Operand.ChosenNumber)) -> True
        -- CR 700.9.
        Filter.And fs -> Foldable.elem Oracle.Filter.modifiedFilter fs
        _ -> False
   in [ parsed "protection from " (\f -> Keyword.Type.Protection (Protection.MkProtection f Nothing)),
        Grammar.partial (Just . (\f -> Keyword.Type.Protection (Protection.MkProtection f Nothing))) (\k -> case k of Keyword.Type.Protection (Protection.MkProtection f Nothing) | laden f -> Just f; _ -> Nothing) (Grammar.before "protection from " (Grammar.admitting (const laden) quality)),
        parsed "hexproof from " (Keyword.Type.Hexproof . Just),
        parsed "affinity for " Keyword.Type.Affinity
      ]

-- | What 'Keyword.quality' words.
quality :: Grammar Noun.Conjunct
quality =
  let counted comparison = Filter.Measures . Measures.MkMeasures Measure.ColorCount comparison . Operand.Literal
      types = fmap Filter.HasCardType [CardType.Instant, CardType.Sorcery]
      valued f = case f of
        Filter.Measures m -> Measures.measure m == Measure.ManaValue
        _ -> False
      adjectives = fmap Filter.HasColor [minBound .. maxBound] <> [counted Comparison.AtLeast 2, counted Comparison.Exactly 1, Filter.And [], Filter.OfRelatedPlayer PlayerRelation.Opponent, Filter.Shares Trait.Color Anchor.Evaluated, Keyword.amongYours] <> types
   in Grammar.choice
        [ Grammar.spelled (Foldable.concatMap (\f -> fmap (\t -> (t, f)) (take 1 (Keyword.quality Text.empty f))) adjectives),
          Grammar.admitting (const valued) Noun.measured,
          -- CR 702.16k.
          Noun.having (Set.member Scope.Player) (Grammar.exactly "the chosen player" Filter.OfChosenPlayer),
          Grammar.embed Filter.OfBoundPlayer (\f -> case f of Filter.OfBoundPlayer slot -> Just slot; _ -> Nothing) Reference.thatPlayer,
          Noun.having (Set.member Scope.CardName) (Grammar.exactly "the chosen card name" (Filter.HasChosenName NameChooser.AnyChooser)),
          Noun.having (Set.member Scope.CardType) (Grammar.exactly "the chosen card type" (Filter.HasChosenCardType ChoiceOrdinal.First)),
          Grammar.before "the " Noun.chosenQuality,
          Grammar.before "that " Noun.settledQuality,
          Grammar.before "each mana value other than " (Grammar.embed (Filter.Not . Filter.Measures . Measures.MkMeasures Measure.ManaValue Comparison.Exactly) (\f -> case f of Filter.Not (Filter.Measures (Measures.MkMeasures _ _ n)) -> Just n; _ -> Nothing) Noun.theNumber),
          -- CR 702.16i.
          Grammar.before "each of " (Grammar.after (Grammar.embed (Filter.Shares Trait.Color . Anchor.Bound Nothing) (\f -> case f of Filter.Shares Trait.Color (Anchor.Bound Nothing slot) -> Just slot; _ -> Nothing) (Reference.possessed Reference.that)) " colors"),
          Noun.filtered (Noun.phrase Noun.Permanent Oracle.Filter.Plural)
        ]

-- | One object of a description, with no article: "Goblin", "instant or
-- sorcery".
described :: Grammar Noun.Conjunct
described = Noun.filtered (Noun.phrase Noun.Permanent Oracle.Filter.Singular)

-- | "Equip legendary creature {3}" (CR 702.6c). A creature is what it equips
-- anyway.
equippingOnly :: Grammar Keyword.Type.Keyword
equippingOnly =
  let creature = Filter.HasCardType CardType.Creature
      confined f = case filter (/= creature) (Noun.conjuncts f) of
        [] -> Nothing
        -- CR 702.6e's variant, no quality, alone or beside a creature.
        [Filter.HasCardType CardType.Planeswalker] -> Nothing
        [Filter.Or kinds] | List.sort kinds == List.sort [creature, Filter.HasCardType CardType.Planeswalker] -> Nothing
        fs -> Just (Noun.conjunction fs)
      host = Grammar.partial confined Just described
   in priced (Grammar.before "equip " host) (\f c -> Keyword.Type.Equip Equip.MkEquip {Equip.cost = c, Equip.costChoices = [], Equip.definedX = Nothing, Equip.quality = Just f, Equip.target = EquipTarget.Creature, Equip.timesEachTurn = Nothing})

-- | "Basic landcycling {1}" (CR 702.29e).
typecycling :: Grammar Keyword.Type.Keyword
typecycling =
  let names = do
        f <- Keyword.typecyclings
        t <- take 1 (Keyword.singular Text.empty f)
        pure (t <> Text.pack "cycling", f)
   in priced (Grammar.spelled names) (\f c -> Keyword.Type.Cycling Cycling.MkCycling {Cycling.cost = c, Cycling.searchFor = Just f})

-- | "Splice onto Arcane {1}{U}" (CR 702.47a).
splicing :: Grammar Keyword.Type.Keyword
splicing = priced (Grammar.before "splice onto " described) (\f c -> Keyword.Type.Splice Splice.MkSplice {Splice.onto = f, Splice.cost = c})

-- | "Emerge from artifact {5}{B}{B}" (CR 702.119b).
emerging :: Grammar Keyword.Type.Keyword
emerging = priced (Grammar.before "emerge from " described) (\f c -> Keyword.Type.Emerge Emerge.MkEmerge {Emerge.cost = c, Emerge.quality = Just f})

-- | "Devour land 3" (CR 702.82c).
devouring :: Grammar Keyword.Type.Keyword
devouring =
  Grammar.partial
    (\(f, n) -> Just (Keyword.Type.Devour Devour.MkDevour {Devour.quality = Just f, Devour.count = DevourCount.Fixed (Integer.toNaturalSaturating n)}))
    (const Nothing)
    (Grammar.before "devour " (Grammar.both (Grammar.after described " ") Grammar.digits))

-- | "Craft with artifact {1}{U}", "craft with one or more creatures {5}" (CR
-- 702.167a).
crafting :: Grammar Keyword.Type.Keyword
crafting =
  let materials n more f = ExileMaterials.MkExileMaterials {ExileMaterials.count = Integer.toNaturalSaturating n, ExileMaterials.orMore = more, ExileMaterials.whichObjects = f, ExileMaterials.oneEach = [], ExileMaterials.sharing = Nothing}
      objects = Grammar.choice [Grammar.before " " (Noun.filtered (Noun.phrase Noun.Permanent Oracle.Filter.Plural)), Grammar.exactly "" (Filter.And [])]
      number = Grammar.choice [Grammar.exactly "one or more" (True, 1), Grammar.partial (Just . (,) True) (const Nothing) (Grammar.after Number.several " or more"), Grammar.partial (Just . (,) False) (const Nothing) Number.several]
      exiled =
        Grammar.choice
          [ Grammar.partial (Just . materials 1 False) (const Nothing) described,
            Grammar.partial (\((more, n), f) -> Monad.guard (more || f /= Filter.And []) *> Just (materials n more f)) (const Nothing) (Grammar.both number objects)
          ]
   in priced (Grammar.before "craft with " exiled) (\m c -> Keyword.Type.Craft Craft.MkCraft {Craft.cost = c, Craft.materials = m})

-- | "Champion an Elemental" (CR 702.72a).
championing :: Grammar Keyword.Type.Keyword
championing = Grammar.partial (Just . Keyword.Type.Champion) (const Nothing) (Grammar.before "champion " (Cost.single Noun.Permanent))

-- | "Goblin offering" (CR 702.48a).
offering :: Grammar Keyword.Type.Keyword
offering = Grammar.partial (Just . Keyword.Type.Offering) (const Nothing) (Grammar.after described " offering")

-- | "Partner with Chakram Slinger" (CR 702.124j).
partnering :: Grammar Keyword.Type.Keyword
partnering = Grammar.partial (Just . Keyword.Type.PartnerWith) (const Nothing) (Grammar.before "partner with " Noun.title)

-- | "Suspend X--{X}{W}{W}. X can't be 0." (CR 107.3d).
suspending :: Grammar Keyword.Type.Keyword
suspending = Grammar.partial (\c -> Just (Keyword.Type.Suspend (Just Suspend.MkSuspend {Suspend.counters = SuspendCounters.Variable 1, Suspend.cost = c, Suspend.fromCommandZone = False}))) (const Nothing) (Grammar.before "suspend x\8212" (Grammar.after Cost.cost ". x can't be 0."))

-- | "Prototype {2}{B}{B} \8212 3/3" (CR 719.1).
prototyping :: Grammar Keyword.Type.Keyword
prototyping =
  Grammar.partial
    (\(c, (p, t)) -> Just (Keyword.Type.Prototype Prototype.MkPrototype {Prototype.cost = c, Prototype.power = p, Prototype.toughness = t}))
    (const Nothing)
    (Grammar.before "prototype " (Grammar.both (Grammar.after Cost.mana " \8212 ") (Grammar.both (Grammar.after Grammar.digits "/") Grammar.digits)))

-- | "Backup 2", which grants none of the keywords printed above it (CR
-- 702.165a).
backing :: Grammar Keyword.Type.Keyword
backing =
  let number = Grammar.before "backup " Grammar.digits
   in Grammar.MkGrammar
        { Grammar.opens = Grammar.opens number,
          Grammar.parse = \s t -> fmap (\(n, after, rest) -> (Keyword.Type.Backup Backup.MkBackup {Backup.count = Integer.toNaturalSaturating n, Backup.kind = CounterKind.PlusOnePlusOne, Backup.printedAbove = Scope.above s}, after, rest)) (Grammar.parse number s t),
          Grammar.render = \_ _ -> []
        }

-- | "Specialize {2}", whose cards its text does not say, and what may be printed
-- after it: when it may be activated (CR 602.5b), or that a graveyard is another
-- place it may be (CR 113.6b).
specializing :: Grammar Keyword.Type.Keyword
specializing =
  let rider =
        Grammar.choice
          [ Grammar.exactly "" (Nothing, False),
            Grammar.exactly (". You may also activate this ability if " <> Reference.self <> " is in your graveyard.") (Nothing, True),
            only SpecializeCondition.LifeAtMost ". Activate only if a player has " Grammar.digits " or less life.",
            only SpecializeCondition.LandsAtLeast ". Activate only if you control " Number.several " or more lands."
          ]
      only condition opening number ending = Grammar.partial (\n -> Just (Just (condition (Integer.toNaturalSaturating n)), False)) (const Nothing) (Grammar.before opening (Grammar.after number ending))
      whole = Grammar.before "specialize " (Grammar.both Cost.cost rider)
      make s (c, (condition, buried)) = Keyword.Type.Specialize Specialize.MkSpecialize {Specialize.cost = c, Specialize.forms = Scope.forms s, Specialize.condition = condition, Specialize.fromGraveyard = buried}
   in Grammar.MkGrammar
        { Grammar.opens = Grammar.opens whole,
          Grammar.parse = \s t -> if Map.null (Scope.forms s) then Grammar.parse (Grammar.choice []) s t else fmap (\(x, after, rest) -> (make s x, after, rest)) (Grammar.parse whole s t),
          Grammar.render = \_ _ -> []
        }

-- | "Equip--Pay {3} or discard a card." (CR 602.2b).
equipping :: Grammar Keyword.Type.Keyword
equipping =
  let make options = Keyword.Type.Equip Equip.MkEquip {Equip.cost = free, Equip.costChoices = [options], Equip.definedX = Nothing, Equip.quality = Nothing, Equip.target = EquipTarget.Creature, Equip.timesEachTurn = Nothing}
      free = Cost.Type.MkCost {Cost.Type.mana = Just (ManaCost.MkManaCost []), Cost.Type.components = []}
   in choosing "equip" make

-- | "Reconfigure--Pay {2} or {E}{E}{E}." (CR 602.2b).
reconfiguring :: Grammar Keyword.Type.Keyword
reconfiguring = choosing "reconfigure" Keyword.Type.Reconfigure

-- | A keyword whose cost is a printed choice of two.
choosing :: String -> (NonEmpty (Cost.Type.Cost Keyword.Type.Keyword) -> Keyword.Type.Keyword) -> Grammar Keyword.Type.Keyword
choosing named make =
  let plural options = case options of
        _ :| _ : _ -> Just (make options)
        _ -> Nothing
   in Grammar.partial plural (const Nothing) (Grammar.before (named <> "\8212") (Grammar.after (Cost.options Cost.Base) "."))

-- | A keyword quoted as an ability, with its period: "cumulative upkeep {1}.",
-- "ward\8212pay 3 life.".
quoted :: Grammar Keyword.Type.Keyword
quoted =
  let upkeep k = case k of
        Keyword.Type.CumulativeUpkeep _ -> True
        _ -> False
   in Grammar.choice
        [ Grammar.after (Grammar.choice [Grammar.admitting (const upkeep) keyword, banding]) ".",
          -- One with more than mana to pay ends in a period anyway.
          (Grammar.partial (Just . othersAnyway) (const Nothing) keyword) {Grammar.render = \s k -> filter (Text.isSuffixOf (Text.pack ".") . fst) (Grammar.render keyword s k)}
        ]

-- | Escape's "other cards" are other than the card cast with it, which has left
-- the graveyard: nothing more is asked of them (CR 601.2a, CR 702.138a).
othersAnyway :: Keyword.Type.Keyword -> Keyword.Type.Keyword
othersAnyway k =
  let freed c = case c of
        CostComponent.MoveCardsFromGraveyard m -> CostComponent.MoveCardsFromGraveyard m {MoveCardsFromGraveyard.whichCards = Noun.conjunction (List.delete (Filter.Not Filter.IsSource) (Noun.conjuncts (MoveCardsFromGraveyard.whichCards m)))}
        _ -> c
   in case k of
        Keyword.Type.Escape c -> Keyword.Type.Escape c {Cost.Type.components = fmap freed (Cost.Type.components c)}
        _ -> k

-- | Several of them, with their period: "cascade, cascade." (CR 702.85c).
quotedTogether :: Grammar [Keyword.Type.Keyword]
quotedTogether =
  let plural ks = Monad.guard (Foldable.length ks > 1) *> Just ks
   in Scope.rarely (Grammar.after (Grammar.partial plural plural (Grammar.separated (Grammar.word ", ") keyword)) ".")

-- | "Bands with other legendary creatures" (CR 702.22b).
banding :: Grammar Keyword.Type.Keyword
banding =
  let creature = Filter.HasCardType CardType.Creature
      others f = case List.partition (== creature) (Noun.conjuncts f) of
        ([_], fs@(_ : _)) -> Just (Keyword.Type.BandsWithOther (Noun.conjunction fs))
        _ -> Nothing
      described_ k = case k of
        Keyword.Type.BandsWithOther f -> Just (Noun.conjunction (creature : Noun.conjuncts f))
        _ -> Nothing
   in Grammar.partial others described_ (Grammar.before "bands with other " (Noun.filtered (Noun.phrase Noun.Permanent Oracle.Filter.Plural)))

-- | "Cumulative upkeep {R} or {G}", a choice for each age counter (CR 702.24a).
upkept :: Grammar Keyword.Type.Keyword
upkept =
  let either_ a b = case (a, b) of
        (ManaCost.MkManaCost [ManaSymbol.OfType l], ManaCost.MkManaCost [ManaSymbol.OfType r]) -> Just (ManaSymbol.Hybrid (Hybrid.MkHybrid l r))
        _ -> Nothing
      make symbol = Keyword.Type.CumulativeUpkeep Cost.Type.MkCost {Cost.Type.mana = Just (ManaCost.MkManaCost [symbol]), Cost.Type.components = []}
   in Grammar.partial (fmap make . uncurry either_) (const Nothing) (Grammar.before "cumulative upkeep " (Grammar.both (Grammar.after Cost.mana " or ") Cost.mana))

-- | A keyword's name as its spelling of a sample has it, before what follows.
name :: String -> Keyword.Type.Keyword -> [String]
name sample k = do
  t <- take 1 (Keyword.printed Text.empty k)
  foldMap (pure . Text.unpack) (Text.stripSuffix (Text.pack sample) t)

-- | "Crew 3".
numbered :: (Natural.Natural -> Keyword.Type.Keyword) -> Grammar Keyword.Type.Keyword
numbered make =
  let after literal = Grammar.partial (Just . make . Integer.toNaturalSaturating) (const Nothing) (Grammar.before literal Grammar.digits)
   in Grammar.choice (fmap after (name "7" (make 7)))

-- | "Cycling {2}", or "Cycling--Pay 2 life." with more than mana to pay.
costed :: (Cost.Type.Cost Keyword.Type.Keyword -> Keyword.Type.Keyword) -> Grammar Keyword.Type.Keyword
costed make = Grammar.choice (fmap (\literal -> priced (Grammar.word literal) (const make)) (name " {X}" (make variable)))

-- | A keyword's name, and what it costs.
priced :: Grammar a -> (a -> Cost.Type.Cost Keyword.Type.Keyword -> Keyword.Type.Keyword) -> Grammar Keyword.Type.Keyword
priced named make =
  let simple c = Foldable.null (Cost.Type.components c)
      paid wanted = Grammar.partial (\(a, c) -> Monad.guard (simple c == wanted) *> Just (make a c)) (const Nothing)
   in Grammar.choice
        [ paid True (Grammar.both (Grammar.after named " ") Cost.cost),
          paid False (Grammar.both (Grammar.after named "\8212") (Grammar.after Cost.cost "."))
        ]

-- | "Reinforce 1--{1}{W}", its number perhaps an X.
numberedCosted :: (Maybe Natural.Natural -> Cost.Type.Cost Keyword.Type.Keyword -> Maybe Keyword.Type.Keyword) -> Grammar Keyword.Type.Keyword
numberedCosted make =
  let after number sample count = do
        k <- foldMap pure (make number variable)
        literal <- name (sample <> "\8212{X}") k
        pure (Grammar.partial (uncurry make) (const Nothing) (Grammar.before literal (Grammar.both (Grammar.after count "\8212") Cost.cost)))
      counted = Grammar.partial (Just . Just . Integer.toNaturalSaturating) (const Nothing) Grammar.digits
   in Grammar.choice (after (Just 7) "7" counted <> after Nothing "X" (Grammar.exactly "x" Nothing))

-- | A cost no other text of a keyword could be.
variable :: Cost.Type.Cost Keyword.Type.Keyword
variable = Cost.Type.MkCost {Cost.Type.mana = Just (ManaCost.MkManaCost [ManaSymbol.Variable]), Cost.Type.components = []}
