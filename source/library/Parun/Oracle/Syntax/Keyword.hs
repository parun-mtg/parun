{-# LANGUAGE Safe #-}

-- Lines of keyword abilities (CR 702.1): "Flying, vigilance", "Cycling {2}".
-- 'Parun.Oracle.Keyword.printed' already spells every keyword, so it does the
-- rendering, and the parser reads its spellings back off the same lists.
module Parun.Oracle.Syntax.Keyword where

import qualified Control.Monad as Monad
import qualified Data.Foldable as Foldable
import qualified Data.List as List
import Data.List.NonEmpty (NonEmpty ((:|)))
import qualified Data.Text as Text
import qualified Numeric.Natural as Natural
import qualified Parun.Extra.Integer as Integer
import qualified Parun.Oracle.Keyword as Keyword
import qualified Parun.Oracle.Syntax.Cost as Cost
import qualified Parun.Oracle.Syntax.Grammar as Grammar
import qualified Parun.Oracle.Syntax.Reference as Reference
import qualified Parun.Types.Color as Color
import qualified Parun.Types.Cost as Cost.Type
import qualified Parun.Types.Equip as Equip
import qualified Parun.Types.EquipTarget as EquipTarget
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.Keyword as Keyword.Type
import qualified Parun.Types.ManaCost as ManaCost
import qualified Parun.Types.ManaSymbol as ManaSymbol
import qualified Parun.Types.Protection as Protection

type Grammar = Reference.Grammar

-- | One line's keywords, in the order printed, which means nothing.
line :: Grammar [Keyword.Type.Keyword]
line = Grammar.chunked (Grammar.choice [Grammar.word ", ", Grammar.word "; "]) (Grammar.choice [protections, alone])

-- | A list of one.
alone :: Grammar [Keyword.Type.Keyword]
alone = Grammar.embed pure (\ks -> case ks of [k] -> Just k; _ -> Nothing) keyword

-- | Keywords as a sentence grants them: "flying and first strike", "haste and
-- protection from black and from red".
several :: String -> Grammar [Keyword.Type.Keyword]
several conjunction =
  let front = Grammar.after (Grammar.separated (Grammar.word ", ") keyword) (" " <> conjunction <> " ")
   in Grammar.choice
        [ Grammar.listed conjunction keyword,
          protections,
          Grammar.partial (Just . uncurry (<>)) (\ks -> let (others, ps) = List.break Keyword.isProtection ks in Just (others, ps)) (Grammar.both front protections)
        ]

-- | "Protection from black and from red", two keywords or more (CR 702.16g).
protections :: Grammar [Keyword.Type.Keyword]
protections =
  let quality = Grammar.partial protecting protected keyword
      protecting k = case k of
        Keyword.Type.Protection _ -> Just k
        _ -> Nothing
      protected = protecting
      -- What follows the first says "from" and not "protection".
      again = Grammar.MkGrammar {Grammar.opens = Grammar.anything, Grammar.parse = \s t -> Grammar.parse quality s (Text.pack "protection " <> t), Grammar.render = \s k -> foldMap (\(t, after) -> foldMap (\rest -> [(rest, after)]) (Text.stripPrefix (Text.pack "protection ") t)) (Grammar.render quality s k)}
   in Grammar.before "protection " (Grammar.partial (Monad.mfilter ((> 1) . Foldable.length) . Just) (Monad.mfilter ((> 1) . Foldable.length) . Just) (Grammar.listed "and" again))

keyword :: Grammar Keyword.Type.Keyword
keyword =
  let every = Grammar.choice ([bare, equipping] <> fmap numbered Keyword.numberedKeywords <> fmap costed Keyword.costedKeywords)
   in every {Grammar.render = \s k -> fmap (\t -> (Text.toLower t, s)) (Keyword.printed (Text.pack Reference.self) k)}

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

-- | "Equip--Pay {3} or discard a card." (CR 602.2b).
equipping :: Grammar Keyword.Type.Keyword
equipping =
  let make options = case options of
        _ :| _ : _ -> Just (Keyword.Type.Equip Equip.MkEquip {Equip.cost = free, Equip.costChoices = [options], Equip.definedX = Nothing, Equip.quality = Nothing, Equip.target = EquipTarget.Creature, Equip.timesEachTurn = Nothing})
        _ -> Nothing
      free = Cost.Type.MkCost {Cost.Type.mana = Just (ManaCost.MkManaCost []), Cost.Type.components = []}
   in Grammar.partial make (const Nothing) (Grammar.before "equip\8212" (Grammar.after (Cost.options Cost.Base) "."))

-- | A keyword quoted as an ability: "\"cumulative upkeep {1}.\"".
quoted :: Grammar [Keyword.Type.Keyword]
quoted =
  let upkeep k = case k of
        Keyword.Type.CumulativeUpkeep _ -> True
        _ -> False
   in Grammar.before "\"" (Grammar.after (Grammar.admitting (const (Foldable.all upkeep)) alone) ".\"")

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
