{-# LANGUAGE Safe #-}

-- Costs of activated abilities (CR 118, CR 602.1a) and the kinds of counter
-- they and instructions name (CR 122.1).
module Parun.Oracle.Syntax.Cost where

import qualified Control.Monad as Monad
import qualified Data.Foldable as Foldable
import qualified Data.Maybe as Maybe
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified Parun.Extra.Integer as Integer
import qualified Parun.Oracle.Cost as Cost
import qualified Parun.Oracle.Filter as Oracle.Filter
import qualified Parun.Oracle.Syntax.Grammar as Grammar
import qualified Parun.Oracle.Syntax.Noun as Noun
import qualified Parun.Oracle.Syntax.Number as Number
import qualified Parun.Oracle.Syntax.Reference as Reference
import qualified Parun.Oracle.Target as Target
import qualified Parun.Types.CardSelection as CardSelection
import qualified Parun.Types.Color as Color
import qualified Parun.Types.Cost as Cost.Type
import qualified Parun.Types.CostAmount as CostAmount
import qualified Parun.Types.CostComponent as CostComponent
import qualified Parun.Types.CounterKind as CounterKind
import qualified Parun.Types.CounterName as CounterName
import qualified Parun.Types.CountersOnThis as CountersOnThis
import qualified Parun.Types.DiscardCards as DiscardCards
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.Hybrid as Hybrid
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.ManaCost as ManaCost
import qualified Parun.Types.ManaSymbol as ManaSymbol
import qualified Parun.Types.ManaType as ManaType
import qualified Parun.Types.ObjectCount as ObjectCount
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.Sacrifice as Sacrifice

type Grammar = Reference.Grammar

type Component = CostComponent.CostComponent Keyword.Keyword

-- | The counters read so far.
counterKinds :: [CounterKind.CounterKind Keyword.Keyword]
counterKinds =
  [ CounterKind.PlusOnePlusOne,
    CounterKind.MinusOneMinusOne,
    CounterKind.Time,
    CounterKind.Fade,
    CounterKind.Stun,
    CounterKind.Shield,
    CounterKind.Lore,
    CounterKind.Loyalty,
    CounterKind.Finality
  ]
    <> fmap (CounterKind.Named . CounterName.UnsafeMkCounterName . Text.pack) ["charge", "oil", "storage", "spore", "quest", "verse", "study", "page", "blood"]

-- | A mana symbol in braces (CR 107.4).
symbol :: Grammar.Grammar s ManaSymbol.ManaSymbol
symbol =
  let types = ManaType.Colorless : colours
      colours = fmap ManaType.Colored [minBound .. maxBound :: Color.Color]
      hybrids = do
        a <- types
        b <- colours
        Monad.guard (a /= b)
        pure (ManaSymbol.Hybrid Hybrid.MkHybrid {Hybrid.left = a, Hybrid.right = b})
      known = [ManaSymbol.Variable, ManaSymbol.Snow] <> fmap ManaSymbol.OfType types <> fmap ManaSymbol.Phyrexian [minBound .. maxBound] <> fmap ManaSymbol.MonocoloredHybrid colours <> hybrids
      generic =
        Grammar.embed
          (ManaSymbol.Generic . Integer.toNaturalSaturating)
          (\s -> case s of ManaSymbol.Generic n -> Just (toInteger n); _ -> Nothing)
          (Grammar.before "{" (Grammar.after Grammar.digits "}"))
   in Grammar.choice [Grammar.spelled (fmap (\s -> (Cost.symbol s, s)) known), generic]

-- | Mana (CR 202.1). The pool writes {0} as a cost of no symbols (CR 118.5).
mana :: Grammar.Grammar s ManaCost.ManaCost
mana =
  let zero = ManaSymbol.Generic 0
   in Grammar.partial
        (\ss -> if ss == [zero] then Just (ManaCost.MkManaCost []) else if Foldable.elem zero ss then Nothing else Just (ManaCost.MkManaCost ss))
        (\m -> Just (if Foldable.null (ManaCost.unwrap m) then [zero] else ManaCost.unwrap m))
        (Grammar.separated (Grammar.word "") symbol)

-- | A cost to activate: its mana, then each other part, with commas between.
cost :: Grammar (Cost.Type.Cost Keyword.Keyword)
cost =
  let components = Grammar.separated (Grammar.word ", ") component
      make m cs = Cost.Type.MkCost {Cost.Type.mana = Just m, Cost.Type.components = cs}
      -- A cost with parts prints no {0} before them.
      free = ManaCost.MkManaCost []
   in Grammar.choice
        [ Grammar.partial
            (\(m, cs) -> if m == free then Nothing else Just (make m cs))
            (\c -> do m <- Cost.Type.mana c; Monad.guard (m /= free && not (Foldable.null (Cost.Type.components c))); Just (m, Cost.Type.components c))
            (Grammar.both (Grammar.after mana ", ") components),
          Grammar.embed (\m -> make m []) Cost.Type.mana mana,
          Grammar.embed (make free) (Just . Cost.Type.components) components
        ]

-- | A cost paid as an ability resolves: "pay {2}", "discard a card".
resolving :: Grammar (Cost.Type.Cost Keyword.Keyword)
resolving =
  let make m cs = Cost.Type.MkCost {Cost.Type.mana = Just m, Cost.Type.components = cs}
      lowered g = g {Grammar.render = \s c -> fmap (\(t, after) -> (Text.toLower (Text.take 1 t) <> Text.drop 1 t, after)) (Grammar.render g s c)}
      it :: Grammar Component
      it =
        Grammar.partial
          (\slot -> Monad.guard (slot == Target.selfSlot) *> Just CostComponent.SacrificeThis)
          (\c -> Monad.guard (c == CostComponent.SacrificeThis) *> Just Target.selfSlot)
          (Grammar.before "sacrifice " (Reference.pronoun "it"))
   in Grammar.choice
        [ Grammar.embed (\m -> make m []) Cost.Type.mana (Grammar.before "pay " mana),
          Grammar.embed (make (ManaCost.MkManaCost []) . pure) (Maybe.listToMaybe . Cost.Type.components) (Grammar.choice [lowered component, it])
        ]

-- | One part of a cost besides mana (CR 107.5, CR 118.3, CR 701.21a).
component :: Grammar Component
component =
  let fixed :: Integer -> CostAmount.CostAmount
      fixed = CostAmount.Fixed . Integer.toNaturalSaturating
      number a = case a of
        CostAmount.Fixed n -> Just (toInteger n)
        CostAmount.Announced _ -> Nothing
      amount = Grammar.choice [Grammar.embed fixed number Grammar.digits, Grammar.exactly "X" (CostAmount.Announced Target.xSlot)]
      quantified =
        Grammar.partial
          (\q -> case q of Quantity.Literal n -> Just (fixed n); Quantity.InSlot s | s == Target.xSlot -> Just (CostAmount.Announced s); _ -> Nothing)
          (\a -> case a of CostAmount.Fixed n -> Just (Quantity.Literal (toInteger n)); CostAmount.Announced s | s == Target.xSlot -> Just (Quantity.InSlot s); _ -> Nothing)
      sacrifice (n, f) = CostComponent.Sacrifice Sacrifice.MkSacrifice {Sacrifice.count = ObjectCount.Exactly (fixed n), Sacrifice.whichPermanents = f, Sacrifice.differentIn = Set.empty}
      sacrificed c = case c of
        CostComponent.Sacrifice s | ObjectCount.Exactly a <- Sacrifice.count s -> fmap (\n -> (n, Sacrifice.whichPermanents s)) (number a)
        _ -> Nothing
      one :: Grammar (Integer, Noun.Conjunct)
      one = Grammar.partial (\f -> Just (1, f)) (\(n, f) -> if n == 1 then Just f else Nothing) (articled Noun.Permanent)
      many = Grammar.both (Grammar.after Number.several " ") (Noun.filtered (others (Noun.phrase Noun.Permanent Oracle.Filter.Plural)))
      others g = Grammar.choice [Grammar.before "other " (Reference.other g), g]
      discard n = CostComponent.DiscardCards DiscardCards.MkDiscardCards {DiscardCards.count = ObjectCount.Exactly n, DiscardCards.whichCards = Filter.And [], DiscardCards.selection = CardSelection.ByChoice, DiscardCards.sharing = Nothing}
      discarded c = case c of
        CostComponent.DiscardCards d | ObjectCount.Exactly n <- DiscardCards.count d -> Just n
        _ -> Nothing
      removal kind =
        let named = Text.unpack (Text.concat (take 1 (Cost.counterWord (const []) kind)))
         in Grammar.embed
              (\n -> CostComponent.RemoveCountersFromThis CountersOnThis.MkCountersOnThis {CountersOnThis.kind = kind, CountersOnThis.count = n, CountersOnThis.holder = Nothing})
              (\c -> case c of CostComponent.RemoveCountersFromThis r -> Just (CountersOnThis.count r); _ -> Nothing)
              (Grammar.before "Remove " (Grammar.after (quantified (Number.counted (named <> " counter") (named <> " counters"))) (" from " <> Reference.self)))
   in Grammar.choice
        ( [ Grammar.exactly "{T}" CostComponent.TapThis,
            Grammar.exactly "{Q}" CostComponent.UntapThis,
            Grammar.exactly ("Sacrifice " <> Reference.self) CostComponent.SacrificeThis,
            Grammar.embed CostComponent.PayLife (\c -> case c of CostComponent.PayLife a -> Just a; _ -> Nothing) (Grammar.before "Pay " (Grammar.after amount " life")),
            Grammar.embed discard discarded (Grammar.before "Discard " (quantified (Number.counted "card" "cards"))),
            Grammar.embed sacrifice sacrificed (Grammar.before "Sacrifice " (Grammar.choice [one, many]))
          ]
            <> fmap removal counterKinds
        )

-- | One object of a description after "a", "an" or "another".
articled :: Noun.Kind -> Grammar Noun.Conjunct
articled kind =
  let phrase = Noun.phrase kind Oracle.Filter.Singular
      -- The article agrees with the sound after it; the text's is not checked.
      article =
        Grammar.MkGrammar
          { Grammar.parse = \s t -> do
              a <- fmap Text.pack ["an ", "a "]
              rest <- Maybe.maybeToList (Text.stripPrefix a t)
              Grammar.parse phrase s rest,
            Grammar.render = \s fs -> fmap (\(t, after) -> (Text.unwords [indefinite t, t], after)) (Grammar.render phrase s fs)
          }
   in Noun.filtered (Grammar.choice [Grammar.before "another " (Reference.other phrase), article])

-- | "A" or "an", by the letter after it.
indefinite :: Text.Text -> Text.Text
indefinite t = Text.pack (if Foldable.any (\v -> Text.isPrefixOf (Text.pack v) (Text.toLower t)) ["a", "e", "i", "o", "u"] then "an" else "a")
