{-# LANGUAGE Safe #-}

-- Descriptions of objects as noun phrases: "nonblack creature you control",
-- "artifacts and enchantments" (CR 109). A phrase is read as the conjuncts of a
-- 'Filter.Filter' in the order the words give them.
module Parun.Oracle.Syntax.Noun where

import qualified Control.Monad as Monad
import qualified Data.Containers.ListUtils as ListUtils
import qualified Data.Foldable as Foldable
import qualified Data.List as List
import qualified Data.Maybe as Maybe
import qualified Data.Text as Text
import qualified Parun.Oracle.Filter as Oracle.Filter
import qualified Parun.Oracle.Keyword as Oracle.Keyword
import qualified Parun.Oracle.Syntax.Grammar as Grammar
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.Comparison as Comparison
import qualified Parun.Types.ControllerRelation as ControllerRelation
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.Holder as Holder
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.Measure as Measure
import qualified Parun.Types.Measures as Measures
import qualified Parun.Types.Operand as Operand
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.Subtype as Subtype

type Conjunct = Filter.Filter Keyword.Keyword

-- | What kind of object a phrase is about, which gives the noun that adds no
-- conjunct of its own: "permanent", "spell" (CR 109.2).
data Kind
  = Permanent
  | Spell
  | Card
  deriving (Bounded, Enum, Eq, Show)

-- | A filter's conjuncts, and the filter of some conjuncts.
conjuncts :: Conjunct -> [Conjunct]
conjuncts f = case f of
  Filter.And fs -> fs
  _ -> [f]

conjunction :: [Conjunct] -> Conjunct
conjunction fs = case fs of
  [f] -> f
  _ -> Filter.And fs

-- | A phrase as one filter.
filtered :: Grammar.Grammar s [Conjunct] -> Grammar.Grammar s Conjunct
filtered = Grammar.partial (Just . conjunction) (Just . conjuncts)

-- | The whole phrase after any determiner. "Other" is the caller's, since a
-- determiner may swallow it ("another"). The conjuncts are rendered whatever
-- order they are held in, and refused if any has no words.
phrase :: Kind -> Oracle.Filter.Number -> Grammar.Grammar s [Conjunct]
phrase kind number =
  let phrasings = Grammar.both (Grammar.both adjectives (nouns kind number)) (qualifiers kind number)
      sorted as ns = (List.sortOn rank as, List.sortOn nounRank ns)
      split fs =
        let (as, others) = List.partition (Maybe.isJust . rank) fs
            (qs, ns) = List.partition isQualifier others
            (held, rest) = List.partition isHeld qs
         in Monad.guard (coherent as ns qs) *> fmap (\ordered -> (sorted as ns, ordered)) (ListUtils.nubOrd [qs, held <> rest, rest <> held])
      -- Whatever order the text has, so that the same words come of either.
      whole ((as, ns), qs) = Monad.guard (coherent as ns qs) *> Just (uncurry (<>) (sorted as ns) <> qs)
   in Grammar.MkGrammar
        { Grammar.parse = Grammar.parse (Grammar.partial whole (const Nothing) phrasings),
          Grammar.render = \s fs -> Foldable.concatMap (Grammar.render phrasings s) (split fs)
        }

-- | A word qualifying a list of nouns may qualify all of them or the nearest
-- one ("artifact or creature with flying"), so a list takes only those every
-- noun in it shares. Two measures are joined in ways not read yet.
coherent :: [Conjunct] -> [Conjunct] -> [Conjunct] -> Bool
coherent as ns qs =
  let shared f = case f of
        Filter.HeldBy _ _ -> True
        Filter.Not (Filter.HeldBy _ _) -> True
        Filter.Measures m -> Measures.measure m == Measure.ManaValue
        _ -> False
      measures f = case f of
        Filter.Measures _ -> True
        _ -> False
   in Foldable.length (filter measures qs) < 2 && not (Foldable.any Oracle.Filter.isDisjunction ns) || (Foldable.null as && Foldable.all shared qs)

-- | Where an adjective stands among others, or nothing for a conjunct that is no
-- adjective: "tapped", then colours, then the "non-" ones, colours last.
rank :: Conjunct -> Maybe Int
rank f = List.elemIndex f (fmap snd adjectiveWords)

adjectiveWords :: [(Text.Text, Conjunct)]
adjectiveWords =
  let non = (Text.pack "non" <>)
   in [ (Text.pack "attacking or blocking", Filter.Or [Filter.IsAttacking Nothing, Filter.IsBlocking Nothing]),
        (Text.pack "attacking", Filter.IsAttacking Nothing),
        (Text.pack "blocking", Filter.IsBlocking Nothing),
        (Text.pack "untapped", Filter.Not Filter.IsTapped),
        (Text.pack "tapped", Filter.IsTapped)
      ]
        <> fmap (\s -> (Oracle.Filter.supertype s, Filter.HasSupertype s)) [minBound .. maxBound]
        <> fmap (\s -> (non (Oracle.Filter.supertype s), Filter.Not (Filter.HasSupertype s))) [minBound .. maxBound]
        <> fmap (\c -> (Oracle.Filter.color c, Filter.HasColor c)) [minBound .. maxBound]
        <> fmap (\t -> (non (Oracle.Filter.cardType Oracle.Filter.Singular t), Filter.Not (Filter.HasCardType t))) [minBound .. maxBound]
        <> [(Text.pack "nontoken", Filter.Not Filter.IsToken)]
        <> fmap (\s -> (Text.pack "non-" <> Subtype.subtypeWord s, Filter.Not (Filter.HasSubtype s))) [minBound .. maxBound]
        <> fmap (\c -> (non (Oracle.Filter.color c), Filter.Not (Filter.HasColor c))) [minBound .. maxBound]

-- | Adjectives, each with the space after it, two "non-" ones in a row with a
-- comma between: "nonartifact, nonblack ".
adjectives :: Grammar.Grammar s [Conjunct]
adjectives =
  let one = Grammar.spelled adjectiveWords
      negative f = case f of
        Filter.Not (Filter.HasColor _) -> True
        Filter.Not (Filter.HasCardType _) -> True
        Filter.Not (Filter.HasSubtype _) -> True
        Filter.Not (Filter.HasSupertype _) -> True
        Filter.Not Filter.IsToken -> True
        _ -> False
      gap a rest = if negative a && Foldable.any negative (take 1 rest) then ", " else " "
      cons = Grammar.partial (Just . uncurry (:)) List.uncons
      step literal = cons (Grammar.both (Grammar.after one literal) adjectives)
      spaced literal =
        Grammar.partial
          (Monad.mfilter (maybe False (\(a, rest) -> gap a rest == literal) . List.uncons) . Just)
          (Monad.mfilter (maybe False (\(a, rest) -> gap a rest == literal) . List.uncons) . Just)
          (step literal)
   in Grammar.choice [spaced " ", spaced ", ", Grammar.partial (const (Just [])) (\as -> if Foldable.null as then Just () else Nothing) (Grammar.word "")]

-- | Where a noun stands among others: subtypes, then card types, "token" last.
nounRank :: Conjunct -> Int
nounRank f = case f of
  Filter.HasSubtype _ -> 0
  Filter.HasCardType CardType.Creature -> 2
  Filter.IsToken -> 3
  _ -> 1

-- | A noun that adds a conjunct, in the number given.
nounWord :: Oracle.Filter.Number -> Grammar.Grammar s Conjunct
nounWord number =
  let inflected t = case number of
        Oracle.Filter.Singular -> t
        Oracle.Filter.Plural -> Oracle.Filter.pluralOf t
   in Grammar.spelled
        ( fmap (\t -> (Oracle.Filter.cardType number t, Filter.HasCardType t)) [minBound .. maxBound]
            <> fmap (\s -> (inflected (Subtype.subtypeWord s), Filter.HasSubtype s)) [minBound .. maxBound]
            <> [(inflected (Text.pack "token"), Filter.IsToken)]
        )

-- | The nouns, of which only the last is plural: "Goblin creatures", "artifacts
-- and enchantments", "instant or sorcery cards".
nouns :: Kind -> Oracle.Filter.Number -> Grammar.Grammar s [Conjunct]
nouns kind number =
  let plain = Text.unpack counted
      counted = kindWord kind number
      -- A card that could be a permanent (CR 110.4a).
      permanentCard = [Filter.Or (fmap Filter.HasCardType [CardType.Artifact, CardType.Battle, CardType.Creature, CardType.Enchantment, CardType.Land, CardType.Planeswalker])]
      singular = nounWord Oracle.Filter.Singular
      disjunction =
        Grammar.partial
          (\fs -> if Foldable.length fs > 1 then Just [Filter.Or fs] else Nothing)
          (\ns -> case ns of [Filter.Or fs] | Foldable.length fs > 1 -> Just fs; _ -> Nothing)
      run final =
        Grammar.partial
          (Just . uncurry (<>))
          (fmap (\(front, end) -> (front, [end])) . List.unsnoc)
          (Grammar.both leading (Grammar.partial (Just . pure) Maybe.listToMaybe final))
      leading = Grammar.choice [Grammar.after (Grammar.separated (Grammar.word " ") singular) " ", nothing]
      nothing = Grammar.partial (const (Just [])) (\ns -> if Foldable.null ns then Just () else Nothing) (Grammar.word "")
      joined = case number of
        Oracle.Filter.Singular -> [Grammar.listed "or" singular]
        Oracle.Filter.Plural -> [Grammar.listed "and" (nounWord number), Grammar.listed "and/or" (nounWord number), Grammar.listed "or" (nounWord number)]
   in case kind of
        Permanent ->
          Grammar.choice
            ( [run (nounWord number)]
                <> fmap disjunction joined
                <> [Grammar.partial (const (Just [])) (\ns -> if Foldable.null ns then Just () else Nothing) (Grammar.word plain)]
            )
        _ ->
          Grammar.choice
            [ Grammar.exactly (Text.unpack (Text.pack "permanent " <> counted)) permanentCard,
              Grammar.after (disjunction (Grammar.listed "or" singular)) (" " <> plain),
              Grammar.after leading plain
            ]

kindWord :: Kind -> Oracle.Filter.Number -> Text.Text
kindWord kind number = Text.pack $ case (kind, number) of
  (Permanent, Oracle.Filter.Singular) -> "permanent"
  (Permanent, Oracle.Filter.Plural) -> "permanents"
  (Spell, Oracle.Filter.Singular) -> "spell"
  (Spell, Oracle.Filter.Plural) -> "spells"
  (Card, Oracle.Filter.Singular) -> "card"
  (Card, Oracle.Filter.Plural) -> "cards"

isHeld :: Conjunct -> Bool
isHeld f = case f of
  Filter.HeldBy _ _ -> True
  Filter.Not (Filter.HeldBy _ _) -> True
  _ -> False

isQualifier :: Conjunct -> Bool
isQualifier f = case f of
  _ | isHeld f -> True
  Filter.HasKeyword _ -> True
  Filter.Not (Filter.HasKeyword _) -> True
  Filter.Measures _ -> True
  _ -> False

-- | What follows the nouns: "you control", "with flying", "with power 2 or
-- less". Permanents alone are controlled in these words (CR 109.4).
qualifiers :: Kind -> Oracle.Filter.Number -> Grammar.Grammar s [Conjunct]
qualifiers kind number =
  let holder = Filter.HeldBy Holder.Controller . ControllerRelation.Related
      opponents = case number of
        Oracle.Filter.Singular -> [" an opponent controls", " your opponents control"]
        Oracle.Filter.Plural -> [" your opponents control", " an opponent controls"]
      held :: [Grammar.Grammar s Conjunct]
      held = case kind of
        Permanent ->
          Grammar.exactly " you control" (holder PlayerRelation.You)
            : Grammar.exactly " you don't control" (Filter.Not (holder PlayerRelation.You))
            : fmap (\o -> Grammar.exactly o (holder PlayerRelation.Opponent)) opponents
        _ -> []
      described =
        [ Grammar.before " with " (Grammar.embed Filter.HasKeyword (\f -> case f of Filter.HasKeyword k -> Just k; _ -> Nothing) keyword),
          Grammar.before " without " (Grammar.embed (Filter.Not . Filter.HasKeyword) (\f -> case f of Filter.Not (Filter.HasKeyword k) -> Just k; _ -> Nothing) keyword),
          Grammar.before " with " measured
        ]
      more = Grammar.choice (held <> described)
      cons = Grammar.partial (Just . uncurry (:)) List.uncons
   in Grammar.choice
        [ cons (Grammar.both more (qualifiers kind number)),
          Grammar.partial (const (Just [])) (\qs -> if Foldable.null qs then Just () else Nothing) (Grammar.word "")
        ]

-- | A keyword with nothing after its name, as it reads in a sentence: "first
-- strike" (CR 702).
keyword :: Grammar.Grammar s Keyword.Keyword
keyword =
  Grammar.spelled
    ( do
        k <- Oracle.Keyword.standalone <> Oracle.Keyword.landwalks
        t <- take 1 (Oracle.Keyword.printed Text.empty k)
        pure (Text.toLower t, k)
    )

-- | "power 4 or greater", "mana value 3" (CR 208.1, CR 202.3).
measured :: Grammar.Grammar s Conjunct
measured =
  let compared comparison suffix =
        Grammar.embed
          (\(m, n) -> Filter.Measures (Measures.MkMeasures m comparison (Operand.Literal n)))
          (\f -> case f of Filter.Measures (Measures.MkMeasures m _ (Operand.Literal n)) -> Just (m, n); _ -> Nothing)
          (Grammar.after (Grammar.both (Grammar.after characteristic " ") Grammar.digits) suffix)
      characteristic =
        Grammar.spelled
          [ (Text.pack "power", Measure.Power),
            (Text.pack "toughness", Measure.Toughness),
            (Text.pack "mana value", Measure.ManaValue)
          ]
   in Grammar.choice [compared Comparison.AtLeast " or greater", compared Comparison.AtMost " or less", compared Comparison.Exactly ""]
