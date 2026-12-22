{-# LANGUAGE Safe #-}

-- Lines of keyword abilities (CR 702.1): "Flying, vigilance", "Cycling {2}".
-- 'Parun.Oracle.Keyword.printed' already spells every keyword, so it does the
-- rendering, and the parser reads its spellings back off the same lists.
module Parun.Oracle.Syntax.Keyword where

import qualified Control.Monad as Monad
import qualified Data.Foldable as Foldable
import qualified Data.Text as Text
import qualified Numeric.Natural as Natural
import qualified Parun.Extra.Integer as Integer
import qualified Parun.Oracle.Keyword as Keyword
import qualified Parun.Oracle.Syntax.Cost as Cost
import qualified Parun.Oracle.Syntax.Grammar as Grammar
import qualified Parun.Oracle.Syntax.Reference as Reference
import qualified Parun.Types.Color as Color
import qualified Parun.Types.Cost as Cost.Type
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.Keyword as Keyword.Type
import qualified Parun.Types.ManaCost as ManaCost
import qualified Parun.Types.ManaSymbol as ManaSymbol
import qualified Parun.Types.Protection as Protection

type Grammar = Reference.Grammar

-- | One line's keywords, in the order printed, which means nothing.
line :: Grammar [Keyword.Type.Keyword]
line = Grammar.separated (Grammar.choice [Grammar.word ", ", Grammar.word "; "]) keyword

keyword :: Grammar Keyword.Type.Keyword
keyword =
  Grammar.MkGrammar
    { Grammar.parse = Grammar.parse (Grammar.choice ([bare] <> fmap numbered Keyword.numberedKeywords <> fmap costed Keyword.costedKeywords)),
      Grammar.render = \s k -> fmap (\t -> (Text.toLower t, s)) (Keyword.printed (Text.pack Reference.self) k)
    }

-- | A keyword with nothing after its name, or with a colour: "protection from
-- red" (CR 702.16b), or "hexproof from activated and triggered abilities".
bare :: Grammar Keyword.Type.Keyword
bare =
  let colors = [minBound .. maxBound :: Color.Color]
      fromColor c = [Keyword.Type.Protection (Protection.MkProtection (Filter.HasColor c) Nothing), Keyword.Type.Hexproof (Just (Filter.HasColor c))]
   in Grammar.spelled
        ( do
            k <- Keyword.standalone <> [Keyword.Type.Hexproof (Just Filter.IsAbility)] <> Keyword.landwalks <> Foldable.concatMap fromColor colors
            t <- Keyword.printed Text.empty k
            pure (t, k)
        )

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
costed make =
  let sample = Cost.Type.MkCost {Cost.Type.mana = Just (ManaCost.MkManaCost [ManaSymbol.Variable]), Cost.Type.components = []}
      simple c = Foldable.null (Cost.Type.components c)
      paid wanted = Grammar.partial (\c -> Monad.guard (simple c == wanted) *> Just (make c)) (const Nothing)
      after literal =
        [ paid True (Grammar.before (literal <> " ") Cost.cost),
          paid False (Grammar.before (literal <> "\8212") (Grammar.after Cost.cost "."))
        ]
   in Grammar.choice (Foldable.concatMap after (name " {X}" (make sample)))
