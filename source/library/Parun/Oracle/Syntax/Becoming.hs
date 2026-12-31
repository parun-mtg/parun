{-# LANGUAGE Safe #-}

-- What an effect makes of an object (CR 613.1): "a 3/3 red Elemental creature
-- with haste that's still a land", "loses all abilities", "base power and
-- toughness 1/1", "the color of your choice". An instruction and a static ability
-- say these after verbs of their own.
module Parun.Oracle.Syntax.Becoming where

import qualified Control.Monad as Monad
import qualified Data.Containers.ListUtils as ListUtils
import qualified Data.Foldable as Foldable
import qualified Data.List as List
import Data.List.NonEmpty (NonEmpty ((:|)))
import qualified Data.Maybe as Maybe
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified Parun.Oracle.Filter as Oracle.Filter
import qualified Parun.Oracle.Prose as Prose
import qualified Parun.Oracle.Syntax.Attempt as Attempt
import qualified Parun.Oracle.Syntax.Grammar as Grammar
import qualified Parun.Oracle.Syntax.Keyword as Syntax.Keyword
import qualified Parun.Oracle.Syntax.Noun as Noun
import qualified Parun.Oracle.Syntax.Number as Number
import qualified Parun.Oracle.Syntax.Reference as Reference
import qualified Parun.Oracle.Syntax.Scope as Scope
import qualified Parun.Types.AbilityKind as AbilityKind
import qualified Parun.Types.AbilityName as AbilityName
import qualified Parun.Types.Affected as Affected
import qualified Parun.Types.Card as Card
import qualified Parun.Types.CardSelection as CardSelection
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.ChangeMode as ChangeMode
import qualified Parun.Types.ChoiceOrdinal as ChoiceOrdinal
import qualified Parun.Types.ChooseBetween as ChooseBetween
import qualified Parun.Types.ChosenQuality as ChosenQuality
import qualified Parun.Types.Color as Color
import qualified Parun.Types.ColorScope as ColorScope
import qualified Parun.Types.ColorlessOption as ColorlessOption
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.GrantedAbility as GrantedAbility
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.KeywordFamily as KeywordFamily
import qualified Parun.Types.Modification as Modification
import qualified Parun.Types.Protection as Protection
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.SetBasePowerToughness as SetBasePowerToughness
import qualified Parun.Types.StaticAbility as StaticAbility
import qualified Parun.Types.Subtype as Subtype
import qualified Parun.Types.SubtypeChoice as SubtypeChoice
import qualified Parun.Types.SubtypeFamily as SubtypeFamily
import qualified Parun.Types.Supertype as Supertype

type Grammar = Reference.Grammar

type Modification = Modification.Modification (GrantedAbility.GrantedAbility Card.Card)

-- | What becomes of the types an object had (CR 205.1a, CR 205.1b).
data Kept
  = -- | Nothing is said of them.
    Unsaid
  | -- | "In addition to its other types".
    Types
  | -- | "In addition to its other colors and types".
    ColorsAndTypes
  | -- | "That's still a land".
    Still CardType.CardType
  deriving (Eq, Show)

-- | "A legendary 3/3 red Elemental creature with haste": what an object becomes.
data Description = MkDescription
  { supertype :: Maybe Supertype.Supertype,
    -- | The base power and toughness said before the rest.
    size :: Maybe (Quantity.Quantity, Quantity.Quantity),
    colors :: Maybe [Color.Color],
    subtypes :: [Subtype.Subtype],
    types :: [CardType.CardType],
    -- | What is said after "with".
    gains :: [Modification],
    kept :: Kept
  }
  deriving (Eq, Show)

-- | The changes a description comes to, in the order 'arranged' puts them, or
-- none where the words leave open what the object still is.
changes :: Description -> Maybe [Modification]
changes d =
  let adding = kept d /= Unsaid
      -- CR 205.1b: an "artifact creature" keeps its other types.
      both = Foldable.all (\t -> Foldable.elem t (types d)) [CardType.Artifact, CardType.Creature]
      typed
        | adding || both = Just (fmap (Modification.CardType ChangeMode.InAddition) (types d))
        | otherwise = case types d of
            [] -> Just []
            [t] -> Just [Modification.CardType ChangeMode.Replace t]
            -- CR 205.1a: an "enchantment creature" is no exception to it.
            [CardType.Enchantment, CardType.Creature] -> Just [Modification.CardType ChangeMode.Replace CardType.Enchantment, Modification.CardType ChangeMode.InAddition CardType.Creature]
            _ -> Nothing
      coloured cs = Modification.Colors ColorScope.AsCharacteristic (if kept d == ColorsAndTypes then ChangeMode.InAddition else ChangeMode.Replace) (Set.fromList cs)
      sized (p, t) = Modification.SetBasePowerToughness SetBasePowerToughness.MkSetBasePowerToughness {SetBasePowerToughness.power = Just p, SetBasePowerToughness.toughness = Just t}
   in do
        Monad.guard (not (Foldable.null (types d) && Foldable.null (subtypes d)))
        -- What it keeps it does not also become.
        Monad.guard (case kept d of Still t -> Foldable.notElem t (types d); ColorsAndTypes -> Maybe.isJust (colors d); _ -> True)
        Monad.guard (Maybe.isNothing (size d) || not (Foldable.any isSize (gains d)))
        ts <- typed
        Just . arranged $
          foldMap (pure . Modification.AddSupertype) (supertype d)
            <> ts
            <> subtyped adding (subtypes d)
            <> foldMap (pure . coloured) (colors d)
            <> foldMap (pure . sized) (size d)
            <> gains d

-- | Subtypes, the first of each set replacing those the object had of it (CR
-- 205.1a) unless it keeps them.
subtyped :: Bool -> [Subtype.Subtype] -> [Modification]
subtyped adding ss =
  let family subtype
        | Maybe.isJust (Subtype.creatureTypeWord subtype) = 0 :: Int
        | isBasic subtype = 1
        | otherwise = 2
      make mode subtype = case family subtype of
        0 -> Modification.CreatureSubtype mode subtype
        1 -> Modification.LandSubtype mode subtype
        _ -> Modification.Subtype mode subtype
      first subtype before = not adding && Foldable.notElem (family subtype) (fmap family before)
   in fmap (\(before, subtype) -> make (if first subtype before then ChangeMode.Replace else ChangeMode.InAddition) subtype) (zip (List.inits ss) ss)

-- | CR 305.6.
isBasic :: Subtype.Subtype -> Bool
isBasic subtype = Foldable.elem subtype [Subtype.Plains, Subtype.Island, Subtype.Swamp, Subtype.Mountain, Subtype.Forest]

isSize :: Modification -> Bool
isSize m = case m of
  Modification.SetBasePowerToughness _ -> True
  _ -> False

-- | Every description that comes to those changes.
descriptions :: [Modification] -> [Description]
descriptions ms =
  let said =
        MkDescription
          { supertype = Maybe.listToMaybe (Maybe.mapMaybe (\m -> case m of Modification.AddSupertype x -> Just x; _ -> Nothing) ms),
            size = Nothing,
            colors = Maybe.listToMaybe (Maybe.mapMaybe (\m -> case m of Modification.Colors ColorScope.AsCharacteristic _ cs -> Just (inOrder (Set.toList cs)); _ -> Nothing) ms),
            subtypes = Maybe.mapMaybe (\m -> case m of Modification.CreatureSubtype _ s -> Just s; Modification.LandSubtype _ s -> Just s; Modification.Subtype _ s -> Just s; _ -> Nothing) ms,
            types = Maybe.mapMaybe (\m -> case m of Modification.CardType _ t -> Just t; _ -> Nothing) ms,
            gains = filter (\m -> isSize m || isGain m) ms,
            kept = Unsaid
          }
      ahead = do
        Modification.SetBasePowerToughness (SetBasePowerToughness.MkSetBasePowerToughness (Just p) (Just t)) <- take 1 (filter isSize ms)
        [said {size = Just (p, t), gains = filter (not . isSize) (gains said)}]
      each d = fmap (\k -> d {kept = k}) ([Unsaid, Types, ColorsAndTypes] <> fmap Still [CardType.Land, CardType.Planeswalker, CardType.Artifact, CardType.Enchantment, CardType.Creature])
      every = Foldable.concatMap each (ahead <> [said])
      adding m = case m of
        Modification.CreatureSubtype _ s -> Modification.CreatureSubtype ChangeMode.InAddition s
        _ -> m
      -- Free, and never read so: Kenku Artificer's ruling of 2022-06-10, by which a
      -- "Homunculus artifact creature" is a Homunculus in addition.
      ruled d = kept d == Unsaid && Foldable.elem CardType.Artifact (types d) && fmap (fmap adding) (changes d) == Just (arranged ms)
   in ListUtils.nubOrdOn show (filter ((== Just (arranged ms)) . changes) every <> filter ruled every)

inOrder :: [Color.Color] -> [Color.Color]
inOrder cs = Maybe.fromMaybe cs (Oracle.Filter.colorOrder cs)

isGain :: Modification -> Bool
isGain m = case m of
  Modification.GainKeyword _ -> True
  Modification.GainAbility _ -> True
  Modification.GainEnchant _ -> True
  Modification.AddEverySubtype _ -> True
  _ -> False

-- | Changes in the order their layers apply (CR 613.1), those of one layer in
-- the order said.
arranged :: [Modification] -> [Modification]
arranged = List.sortOn rank

-- | What loses "all other abilities", or "all abilities", before what is given
-- with it, all else as it was said.
losingFirst :: [Modification] -> [Modification]
losingFirst ms =
  let (lost_, others) = List.partition (\m -> case m of Modification.LoseAllAbilities _ -> True; _ -> False) ms
   in lost_ <> others

rank :: Modification -> Int
rank m = case m of
  Modification.LoseAllAbilities _ -> 0
  Modification.AddSupertype _ -> 1
  Modification.RemoveSupertype _ -> 1
  Modification.CardType _ _ -> 2
  Modification.LoseCardType _ -> 2
  Modification.LoseEverySubtype _ -> 3
  Modification.CreatureSubtype _ _ -> 4
  Modification.LandSubtype _ _ -> 4
  Modification.Subtype _ _ -> 4
  Modification.ChosenSubtype {} -> 4
  Modification.AddEverySubtype _ -> 4
  Modification.Colors {} -> 5
  Modification.ChosenColor _ -> 5
  Modification.SetBasePowerToughness _ -> 6
  Modification.ModifyPowerToughness _ -> 7
  Modification.SwitchPowerToughness -> 8
  _ -> 9

-- | Whether a change before the last may keep the next from taking in the same
-- objects, since each instruction asks again which they are (CR 611.2c): "each
-- noncreature artifact becomes a 4/4 artifact creature".
disturbed :: Noun.Conjunct -> [Modification] -> Bool
disturbed f ms = Foldable.any (disturbs f) (take (Foldable.length ms - 1) ms)

-- | Whether what matched the filter may no longer do so once changed. An unsure
-- answer is that it may.
disturbs :: Noun.Conjunct -> Modification -> Bool
disturbs f m =
  let atoms negated g = case g of
        Filter.And gs -> Foldable.concatMap (atoms negated) gs
        Filter.Or gs -> Foldable.concatMap (atoms negated) gs
        Filter.Not h -> atoms (not negated) h
        _ -> [(negated, g)]
      among asks = Foldable.any asks (atoms False f)
      typing g = case g of
        Filter.HasCardType _ -> True
        Filter.HasSubtype _ -> True
        _ -> False
      hue g = case g of
        Filter.HasColor _ -> True
        Filter.HasChosenColor _ -> True
        Filter.Measures _ -> True
        _ -> False
      ability g = case g of
        Filter.HasKeyword _ -> True
        Filter.HasAbility _ -> True
        _ -> False
      measure g = case g of
        Filter.Measures _ -> True
        _ -> False
      gaining g = among (\(negated, h) -> negated && h == g)
      family s = Maybe.isJust (Subtype.creatureTypeWord s)
   in case m of
        Modification.CardType ChangeMode.InAddition t -> gaining (Filter.HasCardType t)
        Modification.CardType ChangeMode.Replace t -> gaining (Filter.HasCardType t) || among (\(_, g) -> typing g && g /= Filter.HasCardType t)
        Modification.CreatureSubtype ChangeMode.InAddition s -> gaining (Filter.HasSubtype s)
        Modification.LandSubtype ChangeMode.InAddition s -> gaining (Filter.HasSubtype s)
        Modification.Subtype ChangeMode.InAddition s -> gaining (Filter.HasSubtype s)
        Modification.CreatureSubtype ChangeMode.Replace s -> gaining (Filter.HasSubtype s) || among (\(negated, g) -> case g of Filter.HasSubtype x -> not negated && x /= s && family x; _ -> False)
        Modification.LandSubtype ChangeMode.Replace s -> gaining (Filter.HasSubtype s) || among (\(negated, g) -> case g of Filter.HasSubtype x -> not negated && x /= s && not (family x); _ -> False)
        Modification.Subtype ChangeMode.Replace s -> gaining (Filter.HasSubtype s) || among (\(negated, g) -> case g of Filter.HasSubtype x -> not negated && x /= s && not (family x); _ -> False)
        Modification.Colors {} -> among (hue . snd)
        Modification.ChosenColor _ -> among (hue . snd)
        Modification.SetBasePowerToughness _ -> among (measure . snd)
        Modification.ModifyPowerToughness _ -> among (measure . snd)
        Modification.GainKeyword _ -> among (ability . snd)
        Modification.GainAbility _ -> among (ability . snd)
        Modification.LoseKeyword _ -> among (ability . snd)
        Modification.LoseKeywordFamily _ -> among (ability . snd)
        Modification.LoseAllAbilities _ -> among (ability . snd)
        Modification.LoseEverySubtype _ -> among (\(_, g) -> case g of Filter.HasSubtype _ -> True; _ -> False)
        _ -> among (\(_, g) -> typing g || hue g || ability g)

-- | Several things said of one subject, read however they are joined and written
-- as a list, fewer items first: "gets +1/+1, becomes black, and gains haste". Not
-- every wording is written, since they double with each item; nor is one item cut
-- between two neighbours that may not be apart.
joined :: (a -> a -> Bool) -> Grammar [a] -> Grammar [a]
joined may g =
  let joint = Grammar.choice (fmap Grammar.word [" and ", ", and ", ", "])
      chunks n as = case as of
        [] -> Monad.guard (n == 0) *> [[]]
        _ | n < (1 :: Int) -> []
        _ -> do
          k <- [1 .. Foldable.length as - n + 1]
          let (chunk, rest) = splitAt k as
          Monad.guard (Foldable.and (zipWith may (drop (k - 1) as) (take 1 rest)))
          fmap (chunk :) (chunks (n - 1) rest)
      written s cs = case cs of
        [] -> [([], s)]
        c : rest -> do
          (t, after) <- take 3 (Grammar.render (Reference.wanting g) s c)
          (ts, end) <- written after rest
          pure (t : ts, end)
   in (Grammar.chunked joint g)
        { Grammar.render = \s as -> take 12 $ do
            n <- [1 .. Foldable.length as]
            cs <- chunks n as
            (ts, after) <- written s cs
            pure (Prose.listing "and" ts, after)
        }

-- | A quoted ability saying what the power and toughness of what has it are,
-- which defines no characteristic unless a copy effect grants it (CR 604.3a).
measuring :: (Maybe Quantity.Quantity, Maybe Quantity.Quantity) -> StaticAbility.StaticAbility (GrantedAbility.GrantedAbility Card.Card)
measuring (p, t) = StaticAbility.MkStaticAbility {StaticAbility.affected = Affected.Matching Filter.IsSource, StaticAbility.condition = Nothing, StaticAbility.functionsFrom = Set.empty, StaticAbility.lingers = Nothing, StaticAbility.name = Nothing, StaticAbility.characteristicDefining = False, StaticAbility.modifications = Modification.SetBasePowerToughness SetBasePowerToughness.MkSetBasePowerToughness {SetBasePowerToughness.power = p, SetBasePowerToughness.toughness = t} :| []}

measured :: StaticAbility.StaticAbility (GrantedAbility.GrantedAbility Card.Card) -> Maybe (Maybe Quantity.Quantity, Maybe Quantity.Quantity)
measured a = case StaticAbility.modifications a of
  Modification.SetBasePowerToughness b :| [] -> Monad.mfilter ((== a) . measuring) (Just (SetBasePowerToughness.power b, SetBasePowerToughness.toughness b))
  _ -> Nothing

-- | A description after a verb, with its article: "a 3/3 Elemental creature with
-- haste that's still a land", "artifact creatures". Given how a quoted ability is
-- read, and what "its mana value" and the like are.
described :: Grammar [Modification] -> Grammar Quantity.Quantity -> Oracle.Filter.Number -> Grammar [Modification]
described quotation amount number =
  let optional :: Grammar a -> Grammar (Maybe a)
      optional g = Grammar.choice [Grammar.partial (Just . Just) id g, absent]
      sizes = optional (Grammar.after halves " ")
      halves = Grammar.both (Grammar.after Number.amount "/") Number.amount
      hues = optional (Grammar.after hued " ")
      -- What the object is by then is what a quoted ability of its own calls it.
      kinds = Reference.noting (\(ss, ts) s -> s {Scope.bearer = Scope.bearer s <> Set.fromList (fmap Filter.HasSubtype ss <> fmap Filter.HasCardType ts)}) (nouns number)
      with = Grammar.choice [Grammar.before " with " (given quotation amount), Grammar.exactly "" []]
      make ((((l, z), cs), (ss, ts)), (gs, k)) = MkDescription {supertype = l, size = z, colors = cs, subtypes = ss, types = ts, gains = gs, kept = k}
      match d = ((((supertype d, size d), colors d), (subtypes d, types d)), (gains d, kept d))
      whole =
        Grammar.partial (Just . make) (Just . match) $
          Grammar.both
            (Grammar.both (Grammar.both (Grammar.both (Grammar.choice [Grammar.exactly "" Nothing, Grammar.exactly "legendary " (Just Supertype.Legendary), Grammar.exactly "basic " (Just Supertype.Basic)]) sizes) hues) kinds)
            (Grammar.both with (keeping number))
      articled = case number of
        Oracle.Filter.Singular -> article whole
        Oracle.Filter.Plural -> whole
   in Reference.wanting
        Grammar.MkGrammar
          { Grammar.opens = Grammar.opens articled,
            Grammar.parse = Grammar.parse (Grammar.partial changes (const Nothing) articled),
            Grammar.render = \s ms -> Foldable.concatMap (Grammar.render articled s) (descriptions ms)
          }

-- | No words, for nothing.
absent :: Grammar (Maybe a)
absent = Grammar.partial (const (Just Nothing)) (maybe (Just ()) (const Nothing)) (Grammar.word "")

-- | "A" or "an", as what follows takes it.
article :: Grammar a -> Grammar a
article g =
  Grammar.MkGrammar
    { Grammar.opens = Grammar.starting ["a "],
      Grammar.parse = \s t -> foldMap (\a -> Attempt.strip (Text.pack a) t >>= Grammar.parse g s) ["a ", "an "],
      Grammar.render = \s a -> fmap (\(t, after) -> (Prose.article t <> Text.pack " " <> t, after)) (Grammar.render g s a)
    }

-- | One color or more, or none (CR 105.2).
hued :: Grammar [Color.Color]
hued = Grammar.choice [Grammar.exactly "colorless" [], Grammar.listed "and" (Grammar.spelled (fmap (\c -> (Oracle.Filter.color c, c)) [minBound .. maxBound]))]

-- | Subtypes, then card types, only the last word in the plural.
nouns :: Oracle.Filter.Number -> Grammar ([Subtype.Subtype], [CardType.CardType])
nouns number =
  let nothing :: Grammar [Noun.Conjunct]
      nothing = Grammar.exactly "" []
      leading = Grammar.choice [Grammar.after (Grammar.separated (Grammar.word " ") Noun.singularWord) " ", nothing]
      run = Grammar.partial (Just . uncurry (<>)) (fmap (fmap pure) . List.unsnoc) (Grammar.both leading (Grammar.only (Noun.nounWord number)))
      subtypeOf f = case f of
        Filter.HasSubtype s -> Just s
        _ -> Nothing
      typeOf f = case f of
        Filter.HasCardType t -> Just t
        _ -> Nothing
      split fs =
        let (ss, ts) = List.break (Maybe.isJust . typeOf) fs
         in (,) <$> traverse subtypeOf ss <*> traverse typeOf ts
   in Grammar.partial split (\(ss, ts) -> Just (fmap Filter.HasSubtype ss <> List.sortOn Noun.nounRank (fmap Filter.HasCardType ts))) run

-- | What is said of the types and colors the object had.
keeping :: Oracle.Filter.Number -> Grammar Kept
keeping number =
  let (its, still) = case number of
        Oracle.Filter.Singular -> ("its", " that's still ")
        Oracle.Filter.Plural -> ("their", " that are still ")
   in Grammar.choice
        [ Grammar.exactly "" Unsaid,
          Grammar.exactly (" in addition to " <> its <> " other types") Types,
          Scope.rarely (Grammar.exactly (" in addition to " <> its <> " other creature types") Types),
          Scope.rarely (Grammar.exactly (" in addition to " <> its <> " other land types") Types),
          Grammar.exactly (" in addition to " <> its <> " other colors and types") ColorsAndTypes,
          Grammar.before still (stillA number)
        ]

-- | "A land", "lands": what an object said to be still that is (CR 205.1b).
stillA :: Oracle.Filter.Number -> Grammar Kept
stillA number =
  let one t = case number of
        Oracle.Filter.Singular -> let word = Oracle.Filter.cardType number t in Prose.article word <> Text.pack " " <> word
        Oracle.Filter.Plural -> Oracle.Filter.cardType number t
      -- Only what it is known to be is written, unless a text wanted says it.
      known s k = case k of
        Still t -> Set.member (Filter.HasCardType t) (Scope.bearer s)
        _ -> False
      every = Grammar.embed Still (\k -> case k of Still t -> Just t; _ -> Nothing) (Grammar.spelled (fmap (\t -> (one t, t)) [CardType.Land, CardType.Planeswalker, CardType.Artifact, CardType.Enchantment, CardType.Creature]))
   in every {Grammar.render = \s k -> filter (\(t, _) -> known s k || maybe False (Text.isInfixOf (Text.pack " still " <> t)) (Scope.wanted s)) (Grammar.render every s k)}

-- | "It's still a land." after what a sentence says it becomes, as part of that
-- (CR 205.1b): nothing where there is no such sentence.
stillAfter :: Oracle.Filter.Number -> Grammar (Maybe Kept)
stillAfter number =
  let opening = case number of
        Oracle.Filter.Singular -> ". It's still "
        Oracle.Filter.Plural -> ". They're still "
   in Grammar.choice [absent, Grammar.partial (Just . Just) id (Grammar.before opening (stillA number))]

-- | Changes that replace an object's types as they are where it keeps them, if
-- that says anything of it.
retained :: [Modification] -> Maybe [Modification]
retained ms =
  let kept_ m = case m of
        Modification.CardType _ t -> Modification.CardType ChangeMode.InAddition t
        Modification.CreatureSubtype _ s -> Modification.CreatureSubtype ChangeMode.InAddition s
        Modification.LandSubtype _ s -> Modification.LandSubtype ChangeMode.InAddition s
        Modification.Subtype _ s -> Modification.Subtype ChangeMode.InAddition s
        _ -> m
   in Monad.guard (Foldable.any isTyping ms) *> Just (fmap kept_ ms)

-- | What an object given those changes may be said to be still: no type it is
-- given.
stillTypes :: [Modification] -> [CardType.CardType]
stillTypes ms = filter (\t -> Foldable.notElem (Modification.CardType ChangeMode.InAddition t) ms) [minBound .. maxBound]

isTyping :: Modification -> Bool
isTyping m = case m of
  Modification.CardType _ _ -> True
  _ -> False

-- | What 'retained' may have been given.
unretained :: [Modification] -> [[Modification]]
unretained ms =
  let ts = Maybe.mapMaybe (\m -> case m of Modification.CardType _ t -> Just t; _ -> Nothing) ms
      ss = Maybe.mapMaybe (\m -> case m of Modification.CreatureSubtype _ s -> Just s; Modification.LandSubtype _ s -> Just s; Modification.Subtype _ s -> Just s; _ -> Nothing) ms
      others = filter (\m -> rank m /= 4 && not (isTyping m) || isEvery m) ms
      isEvery m = case m of
        Modification.AddEverySubtype _ -> True
        _ -> False
   in do
        plain <- foldMap pure (changes MkDescription {supertype = Nothing, size = Nothing, colors = Nothing, subtypes = ss, types = ts, gains = [], kept = Unsaid})
        let before = arranged (plain <> others)
        Monad.guard (fmap arranged (retained before) == Just (arranged ms))
        [before]

-- | What follows "with": "flying and haste", "base power and toughness 4/4,
-- flying, and trample".
given :: Grammar [Modification] -> Grammar Quantity.Quantity -> Grammar [Modification]
given quotation amount =
  let one = Grammar.partial (\ms -> case ms of [m] -> Just m; _ -> Nothing) (Just . pure) quotation
      item =
        Grammar.choice
          [ based amount,
            Grammar.exactly "all creature types" (Modification.AddEverySubtype SubtypeFamily.CreatureType),
            Grammar.partial (Just . Modification.GainEnchant) (\m -> case m of Modification.GainEnchant t -> Just t; _ -> Nothing) (Grammar.before "enchant " Reference.enchantable),
            Grammar.embed Modification.GainKeyword keywordOf Syntax.Keyword.keyword,
            one
          ]
      guarded = Grammar.partial (Just . fmap Modification.GainKeyword) (traverse keywordOf) (Grammar.admitting (const (Foldable.any protecting)) (Syntax.Keyword.several "and"))
   in Grammar.distinct (Grammar.choice [Grammar.listed "and" item, guarded])

-- | What something is said to have or gain, a quoted ability among it: "trample
-- and \"{T}: Add {G}.\"".
granted :: Grammar [Modification] -> Grammar [Modification]
granted quotation =
  let quoted m = case m of
        Modification.GainAbility _ -> True
        _ -> False
      one = Grammar.partial (\ms -> case ms of [m] -> Just m; _ -> Nothing) (Just . pure) quotation
      item = Grammar.choice [Grammar.embed Modification.GainKeyword keywordOf Syntax.Keyword.keyword, one]
      -- A text whose every quotation is joined to what is before it has none that
      -- comes first, which is not worded to find so.
      leading g = g {Grammar.render = \s ms -> Monad.guard (Scope.quoted s || not (Foldable.any quoted (take 1 ms)) || Foldable.all opens (Reference.sought s)) *> Grammar.render g s ms}
      opens text = Foldable.any (not . Text.isSuffixOf (Text.pack "and ")) (before (Text.splitOn (Text.pack "\"") text))
      before pieces = case pieces of
        outside : _ : rest -> outside : before rest
        _ -> []
   in leading . Grammar.choice $
        [ Grammar.partial (Just . fmap Modification.GainKeyword) (traverse keywordOf) (Syntax.Keyword.several "and"),
          -- The keywords alone are read above.
          Grammar.admitting (const (Foldable.any quoted)) (Grammar.listed "and" item),
          -- Two quotations, a comma after the first (Sarkhan, Wanderer to Shiv).
          Scope.rarely (Grammar.partial (\(a, b) -> Just [a, b]) (\ms -> case ms of [a, b] | quoted a && quoted b -> Just (a, b); _ -> Nothing) (Grammar.both (Grammar.after one ", and ") one)),
          -- One sentence may be two abilities as card data writes them.
          Grammar.admitting (const (\ms -> Foldable.length ms > 1 || not (Foldable.any quoted ms))) quotation
        ]

keywordOf :: Modification -> Maybe Keyword.Keyword
keywordOf m = case m of
  Modification.GainKeyword k -> Just k
  _ -> Nothing

protecting :: Keyword.Keyword -> Bool
protecting k = case k of
  Keyword.Protection _ -> True
  _ -> False

-- | "Base power and toughness 1/1", "base power 3", "power and toughness each
-- equal to its mana value" (CR 613.4b).
based :: Grammar Quantity.Quantity -> Grammar Modification
based amount =
  let setting p t = Modification.SetBasePowerToughness (SetBasePowerToughness.MkSetBasePowerToughness p t)
      found m = case m of
        Modification.SetBasePowerToughness (SetBasePowerToughness.MkSetBasePowerToughness p t) -> Just (p, t)
        _ -> Nothing
      halves literal = Grammar.embed (\(p, t) -> setting (Just p) (Just t)) (found Monad.>=> \(p, t) -> (,) <$> p <*> t) (Grammar.before literal (Grammar.both (Grammar.after Number.amount "/") Number.amount))
      equal literal = Grammar.partial (\q -> Just (setting (Just q) (Just q))) (found Monad.>=> \(p, t) -> Monad.guard (p == t) *> Monad.mfilter computed p) (Grammar.before literal amount)
      computed q = case q of
        Quantity.Literal _ -> False
        Quantity.InSlot _ -> False
        _ -> True
      alone literal make match = Grammar.embed make match (Grammar.before literal Number.amount)
   in Grammar.choice
        [ halves "base power and toughness ",
          equal "base power and toughness each equal to ",
          equal "power and toughness each equal to ",
          Scope.rarely (equal "base power and base toughness each equal to "),
          alone "base power " (\q -> setting (Just q) Nothing) (found Monad.>=> \(p, t) -> maybe p (const Nothing) t),
          alone "base toughness " (setting Nothing . Just) (found Monad.>=> \(p, t) -> maybe t (const Nothing) p)
        ]

-- | The name of an ability whose words say its source loses it ("loses this
-- ability"), which the data needs to say so and the text has none for.
losingItself :: AbilityName.AbilityName
losingItself = AbilityName.MkAbilityName (Text.pack "animate")

-- | What an object is said to lose (CR 613.1f, CR 205.1a): "all abilities",
-- "flying", "all creature types".
losing :: Grammar [Modification]
losing =
  Grammar.choice
    [ Grammar.exactly "all abilities" [Modification.LoseAllAbilities Nothing],
      Grammar.exactly "all other abilities" [Modification.LoseAllAbilities Nothing],
      Grammar.exactly "all abilities except mana abilities" [Modification.LoseAllAbilities (Just AbilityKind.NonManaAbility)],
      Grammar.exactly "this ability" [Modification.LoseNamedAbility losingItself],
      Grammar.exactly "all creature types" [Modification.LoseEverySubtype CardType.Creature],
      Grammar.exactly "all \"bands with other\" abilities" [Modification.LoseKeywordFamily KeywordFamily.BandsWithOther],
      Grammar.exactly "banding and all \"bands with other\" abilities" [Modification.LoseKeyword Keyword.Banding, Modification.LoseKeywordFamily KeywordFamily.BandsWithOther],
      Grammar.partial (Just . fmap lost) (traverse losable) (Syntax.Keyword.several "and")
    ]

-- | What losing a keyword is: losing hexproof loses "hexproof from [quality]"
-- too (CR 702.11d).
lost :: Keyword.Keyword -> Modification
lost k = case k of
  Keyword.Hexproof Nothing -> Modification.LoseKeywordFamily KeywordFamily.Hexproof
  _ -> Modification.LoseKeyword k

losable :: Modification -> Maybe Keyword.Keyword
losable m = case m of
  Modification.LoseKeyword k -> Just k
  Modification.LoseKeywordFamily KeywordFamily.Hexproof -> Just (Keyword.Hexproof Nothing)
  _ -> Nothing

-- | The colors an object is said to be, by themselves (CR 105.3): "red", "all
-- colors", "blue in addition to its other colors".
coloring :: Oracle.Filter.Number -> Grammar Modification
coloring number =
  let every :: [Color.Color]
      every = [minBound .. maxBound]
      which = Grammar.choice [hued, Grammar.exactly "all colors" every]
      mode = inAdditionTo number "colors"
   in Grammar.partial
        (\(cs, how) -> Just (Modification.Colors ColorScope.AsCharacteristic how (Set.fromList cs)))
        (\m -> case m of Modification.Colors ColorScope.AsCharacteristic how cs -> Just (if Set.toList cs == every then every else inOrder (Set.toList cs), how); _ -> Nothing)
        (Grammar.both which mode)

-- | Whether what an object becomes joins what it was.
inAdditionTo :: Oracle.Filter.Number -> String -> Grammar ChangeMode.ChangeMode
inAdditionTo number noun =
  let their = case number of
        Oracle.Filter.Singular -> "its"
        Oracle.Filter.Plural -> "their"
   in Grammar.choice [Grammar.exactly "" ChangeMode.Replace, Grammar.exactly (" in addition to " <> their <> " other " <> noun) ChangeMode.InAddition]

-- | Something of an object as an effect that resolves makes it: a change, or a
-- choice the change after it reads (CR 608.2d).
data Step
  = Choose (ChosenQuality.ChosenQuality Keyword.Keyword)
  | Change Modification
  deriving (Eq, Show)

-- | Changes with the choice each reads before it.
steps :: Maybe (ChosenQuality.ChosenQuality Keyword.Keyword) -> [Modification] -> [Step]
steps quality = Foldable.concatMap (\m -> foldMap (\q -> Monad.guard (reads_ m) *> [Choose q]) quality <> [Change m])

-- | The choice and the changes of some steps, where they make one choice at most.
taken :: [Step] -> Maybe (Maybe (ChosenQuality.ChosenQuality Keyword.Keyword), [Modification])
taken ss =
  let qualities = ListUtils.nubOrd (Maybe.mapMaybe (\s -> case s of Choose q -> Just q; Change _ -> Nothing) ss)
      ms = Maybe.mapMaybe (\s -> case s of Change m -> Just m; Choose _ -> Nothing) ss
   in case qualities of
        [] -> Just (Nothing, losingFirst ms)
        [q] -> Just (Just q, losingFirst ms)
        _ -> Nothing

-- | Whether a change reads a quality chosen for the source.
reads_ :: Modification -> Bool
reads_ m = case m of
  Modification.ChosenColor _ -> True
  Modification.ChosenSubtype {} -> True
  Modification.GainKeyword (Keyword.Protection p) -> Protection.quality p == Filter.HasChosenColor Nothing
  _ -> False

-- | "The color of your choice", "the basic land type of your choice in addition
-- to its other types": chosen as the effect resolves (CR 608.2d).
electing :: Oracle.Filter.Number -> Grammar [Step]
electing number =
  let hue least most = ChosenQuality.Colors (ChooseBetween.MkChooseBetween least most) ColorlessOption.ColorsOnly Nothing CardSelection.ByChoice
      colored literal quality =
        Grammar.embed
          (\how -> [Choose quality, Change (Modification.ChosenColor how)])
          (\ss -> case ss of [_, Change (Modification.ChosenColor how)] -> Just how; _ -> Nothing)
          (Grammar.before literal (inAdditionTo number "colors"))
      typed literal family =
        Grammar.embed
          (\how -> [Choose (ChosenQuality.Subtype (SubtypeChoice.plain family)), Change (Modification.ChosenSubtype ChoiceOrdinal.First how family)])
          (\ss -> case ss of [_, Change (Modification.ChosenSubtype _ how _)] -> Just how; _ -> Nothing)
          (Grammar.before literal (inAdditionTo number "types"))
   in Grammar.choice
        [ colored "the color of your choice" (hue 1 1),
          colored "the color or colors of your choice" (hue 1 5),
          typed "the creature type of your choice" SubtypeFamily.CreatureType,
          typed "the basic land type of your choice" SubtypeFamily.BasicLandType
        ]

-- | "Protection from the color of your choice".
shielding :: Grammar [Step]
shielding =
  let protection = Modification.GainKeyword (Keyword.Protection (Protection.MkProtection (Filter.HasChosenColor Nothing) Nothing))
   in Grammar.exactly "protection from the color of your choice" [Choose colorChosen, Change protection]

-- | One color.
colorChosen :: ChosenQuality.ChosenQuality Keyword.Keyword
colorChosen = ChosenQuality.Colors (ChooseBetween.MkChooseBetween 1 1) ColorlessOption.ColorsOnly Nothing CardSelection.ByChoice

-- | Whether two changes in a row may be said apart, which the types one
-- description gives an object may not.
separate :: Modification -> Modification -> Bool
separate a b =
  let describing m = rank m == 1 || rank m == 2 || (rank m == 4 && not (every m))
      every m = case m of
        Modification.AddEverySubtype _ -> True
        _ -> False
   in not (describing a && describing b)

-- | Whether these words have any for a change of the kind.
isSayable :: Modification -> Bool
isSayable m = case m of
  Modification.GainKeyword _ -> True
  Modification.GainAbility _ -> True
  Modification.GainEnchant _ -> True
  Modification.LoseAllAbilities Nothing -> True
  Modification.LoseAllAbilities (Just AbilityKind.NonManaAbility) -> True
  Modification.LoseKeyword _ -> True
  Modification.LoseKeywordFamily KeywordFamily.Hexproof -> True
  Modification.LoseKeywordFamily KeywordFamily.BandsWithOther -> True
  Modification.LoseEverySubtype CardType.Creature -> True
  Modification.AddSupertype _ -> True
  Modification.CardType _ _ -> True
  Modification.CreatureSubtype _ _ -> True
  Modification.LandSubtype _ _ -> True
  Modification.Subtype _ _ -> True
  Modification.ChosenSubtype {} -> True
  Modification.AddEverySubtype SubtypeFamily.CreatureType -> True
  Modification.Colors ColorScope.AsCharacteristic _ _ -> True
  Modification.ChosenColor _ -> True
  Modification.SetBasePowerToughness _ -> True
  Modification.ModifyPowerToughness _ -> True
  _ -> False

-- | Whether a change is one these words are for, and not only a change of power
-- and toughness or an ability given.
isMaking :: Modification -> Bool
isMaking m = case m of
  Modification.GainKeyword _ -> reads_ m
  Modification.GainAbility _ -> False
  Modification.ModifyPowerToughness _ -> False
  _ -> True
