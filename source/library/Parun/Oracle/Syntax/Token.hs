{-# LANGUAGE Safe #-}

-- Tokens as the instruction creating them describes them (CR 111.3): "a 1/1
-- white Spirit creature token with flying".
module Parun.Oracle.Syntax.Token where

import qualified Control.Monad as Monad
import qualified Data.Containers.ListUtils as ListUtils
import qualified Data.Foldable as Foldable
import qualified Data.List as List
import Data.List.NonEmpty (NonEmpty ((:|)))
import qualified Data.List.NonEmpty as NonEmpty
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified Parun.Oracle.Face as Face
import qualified Parun.Oracle.Filter as Oracle.Filter
import qualified Parun.Oracle.Keyword as Oracle.Keyword
import qualified Parun.Oracle.Predefined as Predefined
import qualified Parun.Oracle.Prose as Prose
import qualified Parun.Oracle.Syntax.Attempt as Attempt
import qualified Parun.Oracle.Syntax.Becoming as Becoming
import qualified Parun.Oracle.Syntax.Count as Count
import qualified Parun.Oracle.Syntax.Grammar as Grammar
import qualified Parun.Oracle.Syntax.Keyword as Syntax.Keyword
import qualified Parun.Oracle.Syntax.Noun as Noun
import qualified Parun.Oracle.Syntax.Number as Number
import qualified Parun.Oracle.Syntax.Reference as Reference
import qualified Parun.Oracle.Syntax.Scope as Scope
import qualified Parun.Oracle.Syntax.Static as Static
import qualified Parun.Types.Card as Card
import qualified Parun.Types.CardName as CardName
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.Color as Color
import qualified Parun.Types.Face as Face.Type
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.GrantedAbility as GrantedAbility
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.Layout as Layout
import qualified Parun.Types.Modification as Modification
import qualified Parun.Types.Power as Power
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.Subtype as Subtype
import qualified Parun.Types.TapState as TapState
import qualified Parun.Types.Toughness as Toughness
import qualified Parun.Types.TypeLine as TypeLine

type Grammar = Reference.Grammar

type Modification = Static.Modification

-- | So many tokens: "a 1/1 white Spirit creature token", "two tapped Treasure
-- tokens", "a 1/1 ... token for each creature you control".
tokens :: Grammar [Modification] -> Grammar (Quantity.Quantity, (TapState.TapState, Card.Card))
tokens quotation =
  let one =
        Grammar.MkGrammar
          { Grammar.opens = Grammar.starting ["a "],
            Grammar.parse = \s t -> do
              rest <- foldMap (\article -> Attempt.strip (Text.pack article) t) ["a ", "an "]
              (c, after, end) <- Grammar.parse (token quotation Oracle.Filter.Singular) s rest
              pure ((Quantity.Literal 1, c), after, end),
            Grammar.render = \s (n, c) -> do
              Monad.guard (n == Quantity.Literal 1)
              (t, after) <- Grammar.render (token quotation Oracle.Filter.Singular) s c
              pure (Text.unwords [Prose.article t, t], after)
          }
      plain = Grammar.choice [one, Grammar.both (Grammar.after (Grammar.choice [Number.manifold, Number.stepped Number.unsaid]) " ") (token quotation Oracle.Filter.Plural)]
      -- "A number of 1/1 ... tokens equal to the number of ...".
      equal = Grammar.partial (\(c, q) -> Just (q, c)) (\(q, c) -> Monad.guard (computed q) *> Just (c, q)) (Grammar.before "a number of " (Grammar.both (token quotation Oracle.Filter.Plural) (Grammar.before " equal to " Count.amount)))
      computed q = case q of
        Quantity.Literal _ -> False
        Quantity.InSlot _ -> False
        _ -> True
      half = Count.halvedOf (Grammar.before "half " (Grammar.both (Grammar.after Number.x " ") (token quotation Oracle.Filter.Plural)))
   in Grammar.choice [plain, Count.perEach plain, equal, half]

-- | One token, and whether it enters tapped (CR 110.5b).
token :: Grammar [Modification] -> Oracle.Filter.Number -> Grammar (TapState.TapState, Card.Card)
token quotation number =
  Grammar.both
    (Grammar.choice [Grammar.exactly "" TapState.Untapped, Grammar.exactly "tapped " TapState.Tapped])
    (Grammar.choice [predefined number, described quotation number])

-- | "Treasure token" (CR 111.10).
predefined :: Oracle.Filter.Number -> Grammar Card.Card
predefined number =
  let noun = Text.pack $ case number of
        Oracle.Filter.Singular -> " token"
        Oracle.Filter.Plural -> " tokens"
   in Grammar.spelled (fmap (\(name, card) -> (name <> noun, card)) Predefined.tokens)

-- | A token's description, given how a quoted ability is read.
-- 'Parun.Oracle.Face.token' already words all but those, so it does the rendering.
described :: Grammar [Modification] -> Oracle.Filter.Number -> Grammar Card.Card
described quotation number =
  let colors = Grammar.choice [Grammar.exactly "colorless" [], Grammar.listed "and" (Grammar.spelled (fmap (\c -> (Oracle.Filter.color c, c)) Color.every))]
      -- "X/X" (CR 107.3).
      size = Grammar.choice [Grammar.partial (\(p, t) -> Just (Quantity.Literal p, Quantity.Literal t)) (const Nothing) (Grammar.both (Grammar.after Grammar.digits "/") Grammar.digits), Grammar.partial (\n -> Just (n, n)) (const Nothing) (Grammar.after Number.x "/X")]
      subtypes = Grammar.choice [Grammar.exactly "" [], Grammar.after (Grammar.separated (Grammar.word " ") subtype) " "]
      types = Grammar.separated (Grammar.word " ") (Grammar.spelled (fmap (\t -> (Oracle.Filter.cardType Oracle.Filter.Singular t, t)) [minBound .. maxBound]))
      noun = case number of
        Oracle.Filter.Singular -> " token"
        Oracle.Filter.Plural -> " tokens"
      keywords = Grammar.choice [Grammar.before " with " (Syntax.Keyword.several "and"), Grammar.exactly "" []]
      whole = Grammar.both (Grammar.both (Grammar.both (Grammar.after size " ") (Grammar.after colors " ")) (Grammar.both subtypes types)) (Grammar.before noun keywords)
      -- "8/8 Beast creature token that's red, green, and white".
      after = Grammar.both (Grammar.both (Grammar.after size " ") (Grammar.both subtypes types)) (Grammar.before (noun <> (case number of Oracle.Filter.Singular -> " that's "; Oracle.Filter.Plural -> " that are ")) colors)
      makeAfter ((pt, (ss, ts)), cs) = created pt cs ss ts []
      make (((pt, cs), (ss, ts)), ks) = created pt cs ss ts ks
      -- "Token named Hornet with flying", "token with flying named Hornet": a name
      -- in place of its subtypes (CR 111.4).
      called = Grammar.before " named " (Grammar.admitting (const (not . Text.isInfixOf (Text.pack ". ") . CardName.unwrap)) Noun.title)
      entitled c name = c {Card.faces = fmap (\f -> f {Face.Type.name = name}) (Card.faces c)}
      first = Grammar.both (Grammar.both (Grammar.both (Grammar.after size " ") (Grammar.after colors " ")) (Grammar.both subtypes types)) (Grammar.both (Grammar.before noun called) keywords)
      titled = Grammar.mentioning " named " (Grammar.choice [Grammar.partial (\(w, name) -> Just (entitled (make w) name)) (const Nothing) (Grammar.both whole called), Grammar.partial (\(d, (name, ks)) -> Monad.guard (not (Foldable.null ks)) *> Just (entitled (make (d, ks)) name)) (const Nothing) first])
      pick (singular, plural) = case number of
        Oracle.Filter.Singular -> singular
        Oracle.Filter.Plural -> plural
      plain =
        Grammar.MkGrammar
          { Grammar.opens = Grammar.anything,
            Grammar.parse = Grammar.parse (Grammar.choice [Grammar.partial (Just . make) (const Nothing) whole, Grammar.partial (Just . makeAfter) (const Nothing) after, titled]),
            Grammar.render = \s c -> do
              let face = NonEmpty.head (Card.faces c)
                  named = Oracle.Keyword.keywordWord (Text.pack Reference.self)
              case fmap Power.unwrap (Face.Type.power face) of
                Just (Quantity.Literal _) -> fmap (\wording -> (pick wording, s)) (Face.token named c)
                Just n -> do
                  (x, after_) <- Grammar.render Number.x s n
                  wording <- Face.tokenSized (\pt -> Monad.guard (pt == (n, n)) *> Just (x <> Text.pack "/" <> x)) named c
                  [(pick wording, after_)]
                Nothing -> []
          }
      -- "With flying and \"This token can't block.\"", or that in a sentence of
      -- its own.
      tail_ = Grammar.choice [Grammar.before " with " given, Grammar.before (pick (". it has ", ". they have ")) given]
      given = anyOrder (Grammar.admitting (const (Foldable.any isAbility)) (Becoming.granted quotation))
      -- A token keeps no order of its keywords, which a text wanted has.
      anyOrder g =
        g
          { Grammar.render = \s ms ->
              let (keyworded, others) = List.partition (not . isAbility) ms
                  orders = if Maybe.isJust (Scope.wanted s) && Foldable.length keyworded <= 4 then List.permutations keyworded else [keyworded]
               in orders >>= \ks -> Grammar.render g s (ks <> others)
          }
   in Grammar.choice
        [ plain,
          Grammar.partial
            (\(c, ms) -> Monad.guard (Foldable.null (snd (endowments c))) *> Foldable.foldlM (flip endow) c ms)
            (Just . endowments)
            (Grammar.both (Reference.noting bearing plain) tail_),
          -- Rules card data holds together, each a quotation of its own.
          Grammar.partial
            (const Nothing)
            (fmap (fmap (Foldable.concatMap apart)) . Monad.mfilter (Foldable.any ((> 1) . Foldable.length . apart) . snd) . Just . endowments)
            (Grammar.both (Reference.noting bearing plain) tail_)
        ]

-- | The scope in which an ability is the token's own.
bearing :: Card.Card -> Scope.Scope -> Scope.Scope
bearing card s =
  let line = Face.Type.typeLine (NonEmpty.head (Card.faces card))
   in s {Scope.bearer = Set.insert Filter.IsToken (Set.map Filter.HasCardType (TypeLine.types line) <> Set.fromList (fmap Filter.HasSubtype (TypeLine.subtypes line)))}

-- | "An emblem with \"Creatures you control get +1/+1.\"" (CR 114.2).
emblem :: Grammar [Modification] -> Grammar Card.Card
emblem quotation =
  let given = Grammar.before "an emblem with " (Grammar.admitting (const (Foldable.all isAbility)) (Becoming.granted quotation))
      bare s = Card.MkCard {Card.synthetic = False, Card.unCard = False, Card.variant = Nothing, Card.layout = Layout.Normal, Card.faces = Face.bare (CardName.MkCardName (Scope.title s <> Text.pack " Emblem")) Nothing Nothing Set.empty (TypeLine.MkTypeLine {TypeLine.supertypes = Set.empty, TypeLine.types = Set.empty, TypeLine.subtypes = []}) Nothing Nothing Map.empty :| []}
      within s = s {Scope.bearer = Set.singleton Filter.IsEmblem}
   in Grammar.MkGrammar
        { Grammar.opens = Grammar.opens given,
          Grammar.parse = \s t -> do
            (ms, after, rest) <- Grammar.parse given (within s) t
            c <- foldMap pure (Foldable.foldlM (flip endow) (bare s) ms)
            pure (c, after, rest),
          Grammar.render = \s c -> do
            let (left, ms) = endowments c
            Monad.guard (left == bare s)
            Grammar.render given (within s) ms
        }

-- | A bundle of rules on permanents as one bundle for each.
apart :: Modification -> [Modification]
apart m = case m of
  Modification.GainAbility (GrantedAbility.Rules r)
    | Just laid <- Static.rulings mempty {Static.rules = r} >>= traverse (\(who, gate, rule) -> Static.ruling who gate rule) -> fmap (Modification.GainAbility . GrantedAbility.Rules . Static.rules) laid
  _ -> [m]

isAbility :: Modification -> Bool
isAbility m = case m of
  Modification.GainAbility _ -> True
  _ -> False

-- | A token with one more keyword or ability.
endow :: Modification -> Card.Card -> Maybe Card.Card
endow m card =
  let added f = case m of
        Modification.GainKeyword k -> Just f {Face.Type.keywords = Map.insertWith (+) k 1 (Face.Type.keywords f)}
        Modification.GainAbility a -> case a of
          GrantedAbility.Activated x -> Just f {Face.Type.activatedAbilities = Face.Type.activatedAbilities f <> [x]}
          GrantedAbility.Triggered x -> Just f {Face.Type.triggeredAbilities = Face.Type.triggeredAbilities f <> [x]}
          GrantedAbility.Static x -> Just f {Face.Type.staticAbilities = Face.Type.staticAbilities f <> [x]}
          GrantedAbility.Rules x -> Just (Face.Type.withRuleAbilities (Face.Type.ruleAbilities f <> x) f)
          GrantedAbility.Replacement x -> Just f {Face.Type.replacementEffects = Face.Type.replacementEffects f <> [x]}
          GrantedAbility.Player x -> Just f {Face.Type.playerAbilities = Face.Type.playerAbilities f <> [x]}
          _ -> Nothing
        _ -> Nothing
   in fmap (\faces -> card {Card.faces = faces}) (traverse added (Card.faces card))

-- | A token without what 'endow' gives, and that, its keywords first; or one with
-- no ability but keywords as it is.
endowments :: Card.Card -> (Card.Card, [Modification])
endowments card =
  let f = NonEmpty.head (Card.faces card)
      rules = Face.Type.ruleAbilities f
      abilities =
        fmap GrantedAbility.Activated (Face.Type.activatedAbilities f)
          <> fmap GrantedAbility.Triggered (Face.Type.triggeredAbilities f)
          <> fmap GrantedAbility.Static (Face.Type.staticAbilities f)
          <> (Monad.guard (rules /= mempty) *> [GrantedAbility.Rules rules])
          <> fmap GrantedAbility.Replacement (Face.Type.replacementEffects f)
          <> fmap GrantedAbility.Player (Face.Type.playerAbilities f)
      left = Face.Type.withRuleAbilities mempty f {Face.Type.keywords = Map.empty, Face.Type.activatedAbilities = [], Face.Type.triggeredAbilities = [], Face.Type.staticAbilities = [], Face.Type.replacementEffects = [], Face.Type.playerAbilities = []}
   in if Foldable.null abilities
        then (card, [])
        else (card {Card.faces = left :| []}, fmap Modification.GainKeyword (Map.keys (Face.Type.keywords f)) <> fmap Modification.GainAbility abilities)

subtype :: Grammar Subtype.Subtype
subtype = Grammar.spelled (fmap (\s -> (Subtype.subtypeWord s, s)) Subtype.everyWorded)

-- | A token of these characteristics, named for its subtypes (CR 111.4).
created :: (Quantity.Quantity, Quantity.Quantity) -> [Color.Color] -> [Subtype.Subtype] -> [CardType.CardType] -> [Keyword.Keyword] -> Card.Card
created (p, t) colors subtypes types keywords =
  let line = TypeLine.MkTypeLine {TypeLine.supertypes = Set.empty, TypeLine.types = Set.fromList types, TypeLine.subtypes = ListUtils.nubOrd subtypes}
      name = CardName.MkCardName (Text.unwords (fmap Subtype.subtypeWord subtypes <> [Text.pack "Token"]))
      face = Face.bare name Nothing Nothing (Set.fromList colors) line (Just (Power.MkPower p)) (Just (Toughness.MkToughness t)) (Map.fromListWith (+) (fmap (\k -> (k, 1)) keywords))
   in Card.MkCard {Card.synthetic = False, Card.unCard = False, Card.variant = Nothing, Card.layout = Layout.Normal, Card.faces = face :| []}
