{-# LANGUAGE Safe #-}

-- Tokens as the instruction creating them describes them (CR 111.3): "a 1/1
-- white Spirit creature token with flying".
module Parun.Oracle.Syntax.Token where

import qualified Control.Monad as Monad
import qualified Data.Containers.ListUtils as ListUtils
import Data.List.NonEmpty (NonEmpty ((:|)))
import qualified Data.Map.Strict as Map
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified Parun.Oracle.Face as Face
import qualified Parun.Oracle.Filter as Oracle.Filter
import qualified Parun.Oracle.Keyword as Oracle.Keyword
import qualified Parun.Oracle.Predefined as Predefined
import qualified Parun.Oracle.Prose as Prose
import qualified Parun.Oracle.Syntax.Count as Count
import qualified Parun.Oracle.Syntax.Grammar as Grammar
import qualified Parun.Oracle.Syntax.Keyword as Syntax.Keyword
import qualified Parun.Oracle.Syntax.Number as Number
import qualified Parun.Oracle.Syntax.Reference as Reference
import qualified Parun.Types.Card as Card
import qualified Parun.Types.CardName as CardName
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.Color as Color
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.Layout as Layout
import qualified Parun.Types.Power as Power
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.Subtype as Subtype
import qualified Parun.Types.TapState as TapState
import qualified Parun.Types.Toughness as Toughness
import qualified Parun.Types.TypeLine as TypeLine

type Grammar = Reference.Grammar

-- | So many tokens: "a 1/1 white Spirit creature token", "two tapped Treasure
-- tokens", "a 1/1 ... token for each creature you control".
tokens :: Grammar (Quantity.Quantity, (TapState.TapState, Card.Card))
tokens =
  let one =
        Grammar.MkGrammar
          { Grammar.opens = Grammar.starting ["a "],
            Grammar.parse = \s t -> do
              article <- fmap Text.pack ["a ", "an "]
              rest <- foldMap pure (Text.stripPrefix article t)
              (c, after, end) <- Grammar.parse (token Oracle.Filter.Singular) s rest
              pure ((Quantity.Literal 1, c), after, end),
            Grammar.render = \s (n, c) -> do
              Monad.guard (n == Quantity.Literal 1)
              (t, after) <- Grammar.render (token Oracle.Filter.Singular) s c
              pure (Text.unwords [Prose.article t, t], after)
          }
      plain = Grammar.choice [one, Grammar.both (Grammar.after (Grammar.choice [Number.literal Number.several, Number.x]) " ") (token Oracle.Filter.Plural)]
      -- "A number of 1/1 ... tokens equal to the number of ...".
      equal = Grammar.partial (\(c, q) -> Just (q, c)) (\(q, c) -> Monad.guard (computed q) *> Just (c, q)) (Grammar.before "a number of " (Grammar.both (token Oracle.Filter.Plural) (Grammar.before " equal to " Count.amount)))
      computed q = case q of
        Quantity.Literal _ -> False
        Quantity.InSlot _ -> False
        _ -> True
   in Grammar.choice [plain, Count.perEach plain, equal]

-- | One token, and whether it enters tapped (CR 110.5b).
token :: Oracle.Filter.Number -> Grammar (TapState.TapState, Card.Card)
token number =
  Grammar.both
    (Grammar.choice [Grammar.exactly "" TapState.Untapped, Grammar.exactly "tapped " TapState.Tapped])
    (Grammar.choice [predefined number, described number])

-- | "Treasure token" (CR 111.10).
predefined :: Oracle.Filter.Number -> Grammar Card.Card
predefined number =
  let noun = Text.pack $ case number of
        Oracle.Filter.Singular -> " token"
        Oracle.Filter.Plural -> " tokens"
   in Grammar.spelled (fmap (\(name, card) -> (name <> noun, card)) Predefined.tokens)

-- | A token's description. 'Parun.Oracle.Face.token' already words it, so it does
-- the rendering.
described :: Oracle.Filter.Number -> Grammar Card.Card
described number =
  let colors = Grammar.choice [Grammar.exactly "colorless" [], Grammar.listed "and" (Grammar.spelled (fmap (\c -> (Oracle.Filter.color c, c)) [minBound .. maxBound :: Color.Color]))]
      size = Grammar.both (Grammar.after Grammar.digits "/") Grammar.digits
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
      pick (singular, plural) = case number of
        Oracle.Filter.Singular -> singular
        Oracle.Filter.Plural -> plural
   in Grammar.MkGrammar
        { Grammar.opens = Grammar.anything,
          Grammar.parse = Grammar.parse (Grammar.choice [Grammar.partial (Just . make) (const Nothing) whole, Grammar.partial (Just . makeAfter) (const Nothing) after]),
          Grammar.render = \s c -> do
            wording <- Face.token (Oracle.Keyword.keywordWord (Text.pack Reference.self)) c
            [(pick wording, s)]
        }

subtype :: Grammar Subtype.Subtype
subtype = Grammar.spelled (fmap (\s -> (Subtype.subtypeWord s, s)) [minBound .. maxBound])

-- | A token of these characteristics, named for its subtypes (CR 111.4).
created :: (Integer, Integer) -> [Color.Color] -> [Subtype.Subtype] -> [CardType.CardType] -> [Keyword.Keyword] -> Card.Card
created (p, t) colors subtypes types keywords =
  let line = TypeLine.MkTypeLine {TypeLine.supertypes = Set.empty, TypeLine.types = Set.fromList types, TypeLine.subtypes = ListUtils.nubOrd subtypes}
      name = CardName.MkCardName (Text.unwords (fmap Subtype.subtypeWord subtypes <> [Text.pack "Token"]))
      face = Face.bare name Nothing Nothing (Set.fromList colors) line (Just (Power.MkPower (Quantity.Literal p))) (Just (Toughness.MkToughness (Quantity.Literal t))) (Map.fromListWith (+) (fmap (\k -> (k, 1)) keywords))
   in Card.MkCard {Card.synthetic = False, Card.layout = Layout.Normal, Card.faces = face :| []}
