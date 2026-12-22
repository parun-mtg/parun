{-# LANGUAGE Safe #-}

-- Costs of activated abilities (CR 118, CR 602.1a) and the kinds of counter
-- they and instructions name (CR 122.1).
module Parun.Oracle.Syntax.Cost where

import qualified Control.Monad as Monad
import qualified Data.Foldable as Foldable
import Data.List.NonEmpty (NonEmpty ((:|)))
import qualified Data.List.NonEmpty as NonEmpty
import qualified Data.Maybe as Maybe
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified Parun.Extra.Integer as Integer
import qualified Parun.Oracle.Cost as Cost
import qualified Parun.Oracle.Filter as Oracle.Filter
import qualified Parun.Oracle.Keyword as Oracle.Keyword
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
import qualified Parun.Types.CostDestination as CostDestination
import qualified Parun.Types.CounterKind as CounterKind
import qualified Parun.Types.CounterName as CounterName
import qualified Parun.Types.CounterSpread as CounterSpread
import qualified Parun.Types.CountersFromPermanents as CountersFromPermanents
import qualified Parun.Types.CountersOnThis as CountersOnThis
import qualified Parun.Types.DiscardCards as DiscardCards
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.Hybrid as Hybrid
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.ManaCost as ManaCost
import qualified Parun.Types.ManaSymbol as ManaSymbol
import qualified Parun.Types.ManaType as ManaType
import qualified Parun.Types.MoveCardsFromHand as MoveCardsFromHand
import qualified Parun.Types.ObjectCount as ObjectCount
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.Sacrifice as Sacrifice
import qualified Parun.Types.WhichCounters as WhichCounters

type Grammar = Reference.Grammar

type Component = CostComponent.CostComponent Keyword.Keyword

-- | The counters read so far, with every keyword counter (CR 122.1b).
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
    <> fmap (CounterKind.Named . CounterName.UnsafeMkCounterName . Text.pack) ["charge", "oil", "storage", "spore", "quest", "verse", "study", "page", "blood", "ki", "depletion", "plan", "divinity", "ice", "brick", "wish", "omen", "healing"]
    <> fmap CounterKind.Keyword [Keyword.Flying, Keyword.FirstStrike, Keyword.DoubleStrike, Keyword.Deathtouch, Keyword.Decayed, Keyword.Exalted, Keyword.Haste, Keyword.Hexproof Nothing, Keyword.Indestructible, Keyword.Lifelink, Keyword.Menace, Keyword.Reach, Keyword.Shadow, Keyword.Trample, Keyword.Vigilance]
    <> resizing

-- | The word a kind of counter goes by.
counterWord :: CounterKind.CounterKind Keyword.Keyword -> Text.Text
counterWord = Text.toLower . Text.concat . take 1 . Cost.counterWord (Oracle.Keyword.printed Text.empty)

counterKind :: Grammar (CounterKind.CounterKind Keyword.Keyword)
counterKind = Grammar.spelled (fmap (\k -> (counterWord k, k)) counterKinds)

-- | So many counters of one kind: "a +1/+1 counter", "X charge counters" (CR
-- 122.1).
tallied :: Grammar (Quantity.Quantity, CounterKind.CounterKind Keyword.Keyword)
tallied =
  let word = Grammar.after counterKind " counter"
      one =
        Grammar.MkGrammar
          { Grammar.opens = Grammar.starting ["a "],
            Grammar.parse = \s t -> do
              rest <- foldMap (\article -> foldMap pure (Text.stripPrefix (Text.pack article) t)) ["a ", "an "]
              (kind, after, end) <- Grammar.parse word s rest
              pure ((Quantity.Literal 1, kind), after, end),
            Grammar.render = \s (n, kind) -> Monad.guard (n == Quantity.Literal 1) *> fmap (\(t, after) -> (Text.unwords [indefinite t, t], after)) (Grammar.render word s kind)
          }
   in Grammar.choice [one, Grammar.both (Grammar.after (Grammar.choice [Number.literal Number.several, Number.x]) " ") (Grammar.after counterKind " counters")]

-- | The +X/+Y counters (CR 122.1a) but the two with names of their own.
resizing :: [CounterKind.CounterKind Keyword.Keyword]
resizing = do
  sign <- [1, -1]
  p <- [0 .. 2]
  t <- [0 .. 2]
  Monad.guard (Foldable.notElem (p, t) [(0, 0), (1, 1)])
  pure (CounterKind.powerToughness (sign * p) (sign * t))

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

-- | Who pays: "you pay", "that player pays".
data Verb
  = Base
  | -- | "They pay".
    Plural
  | Third
  deriving (Bounded, Enum, Eq, Show)

-- | A cost paid as an ability resolves, or a choice of two: "pay {1} or 1 life".
options :: Verb -> Grammar (NonEmpty (Cost.Type.Cost Keyword.Keyword))
options verb =
  let whole = paying verb
      bare = Grammar.partial (Just . make (ManaCost.MkManaCost []) . pure) (\c -> case Cost.Type.components c of [p@(CostComponent.PayLife _)] | c == make (ManaCost.MkManaCost []) [p] -> Just p; _ -> Nothing) (dropping "Pay " component)
      make m cs = Cost.Type.MkCost {Cost.Type.mana = Just m, Cost.Type.components = cs}
   in Grammar.choice
        [ Grammar.partial (Just . NonEmpty.singleton) (\cs -> case cs of c :| [] -> Just c; _ -> Nothing) whole,
          Grammar.partial (\(a, b) -> Just (a :| [b])) (\cs -> case cs of a :| [b] -> Just (a, b); _ -> Nothing) (Grammar.both (Grammar.after whole " or ") (Grammar.choice [bare, whole]))
        ]

-- | What a grammar opens with, left unsaid.
dropping :: String -> Grammar a -> Grammar a
dropping literal g =
  Grammar.MkGrammar
    { Grammar.opens = Grammar.anything,
      Grammar.parse = \s t -> Grammar.parse g s (Text.toLower (Text.pack literal) <> t),
      Grammar.render = \s a -> foldMap (\(t, after) -> foldMap (\rest -> [(rest, after)]) (Text.stripPrefix (Text.pack literal) t)) (Grammar.render g s a)
    }

-- | 'resolving', its verb agreeing with who pays.
paying :: Verb -> Grammar (Cost.Type.Cost Keyword.Keyword)
paying verb = case verb of
  Base -> resolving
  Plural -> chosenBy resolving
  Third ->
    Grammar.MkGrammar
      { Grammar.opens = Grammar.opens resolving,
        Grammar.parse = \s t ->
          let (word, rest) = Text.span (/= ' ') t
           in foldMap (\base -> Grammar.parse resolving s (base <> rest)) (Text.stripSuffix (Text.pack "s") word),
        Grammar.render = \s c -> fmap (\(t, after) -> let (word, rest) = Text.span (/= ' ') t in (word <> Text.pack "s" <> rest, after)) (Grammar.render (chosenBy resolving) s c)
      }

-- | What another player sacrifices may be said to be of their choice, as it is
-- either way (CR 701.21a).
chosenBy :: Grammar a -> Grammar a
chosenBy g =
  let also (t, after) = (t, after) : (Monad.guard (Text.isPrefixOf (Text.pack "sacrifice a") t) *> [(t <> Text.pack " of their choice", after)])
   in g {Grammar.render = \s a -> Foldable.concatMap also (Grammar.render g s a)}

-- | One part of a cost besides mana (CR 107.5, CR 118.3, CR 701.21a).
component :: Grammar Component
component =
  let fixed :: Integer -> CostAmount.CostAmount
      fixed = CostAmount.Fixed . Integer.toNaturalSaturating
      number a = case a of
        CostAmount.Fixed n -> Just (toInteger n)
        CostAmount.Announced _ -> Nothing
      amount = Grammar.choice [Grammar.embed fixed number Grammar.digits, Grammar.exactly "X" (CostAmount.Announced Target.xSlot)]
      -- CR 107.14.
      energy = Grammar.choice [Grammar.embed fixed number (Number.symbols "{E}"), Grammar.exactly "X {E}" (CostAmount.Announced Target.xSlot)]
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
      discard n = whole (ObjectCount.Exactly n) CardSelection.ByChoice
      whole count selection = CostComponent.DiscardCards DiscardCards.MkDiscardCards {DiscardCards.count = count, DiscardCards.whichCards = Filter.And [], DiscardCards.selection = selection, DiscardCards.sharing = Nothing}
      randomly = whole (ObjectCount.Exactly (CostAmount.Fixed 1)) CardSelection.AtRandom
      everything = whole ObjectCount.Every CardSelection.ByChoice
      discarded c = case c of
        CostComponent.DiscardCards d | ObjectCount.Exactly n <- DiscardCards.count d -> Just n
        _ -> Nothing
      -- An announced X is a RemoveCounters: Cost.componentDemandGrowsWith bounds
      -- that one by the counters there (CR 118.3).
      removing kind n = case n of
        CostAmount.Fixed _ -> CostComponent.RemoveCountersFromThis CountersOnThis.MkCountersOnThis {CountersOnThis.kind = kind, CountersOnThis.count = n, CountersOnThis.holder = Nothing}
        CostAmount.Announced _ -> CostComponent.RemoveCounters CountersFromPermanents.MkCountersFromPermanents {CountersFromPermanents.count = ObjectCount.Exactly n, CountersFromPermanents.kind = WhichCounters.OfKind kind, CountersFromPermanents.whichPermanent = Filter.IsSource, CountersFromPermanents.spread = CounterSpread.FromAmong, CountersFromPermanents.partner = Nothing}
      removal kind =
        let named = Text.unpack (counterWord kind)
         in Grammar.embed
              (removing kind)
              ( \c -> case c of
                  CostComponent.RemoveCountersFromThis r -> Just (CountersOnThis.count r)
                  CostComponent.RemoveCounters r | ObjectCount.Exactly n@(CostAmount.Announced _) <- CountersFromPermanents.count r, removing kind n == c -> Just n
                  _ -> Nothing
              )
              (Grammar.before "Remove " (Grammar.after (quantified (Number.counted (named <> " counter") (named <> " counters"))) (" from " <> Reference.self)))
      -- Braid of Fire's cumulative upkeep.
      types = ManaType.Colorless : fmap ManaType.Colored [minBound .. maxBound :: Color.Color]
      producing, giving :: Grammar Component
      producing = Grammar.embed CostComponent.AddMana (\c -> case c of CostComponent.AddMana t -> Just t; _ -> Nothing) (Grammar.before "Add " (Grammar.spelled (fmap (\t -> (Cost.braced (Cost.manaType t), t)) types)))
      giving = Grammar.embed CostComponent.GainControl (\c -> case c of CostComponent.GainControl f -> Just f; _ -> Nothing) (Grammar.before "Gain control of " (articled Noun.Permanent))
      topping = CostComponent.MoveCardsFromHand MoveCardsFromHand.MkMoveCardsFromHand {MoveCardsFromHand.count = CostAmount.Fixed 1, MoveCardsFromHand.whichCards = Filter.And [], MoveCardsFromHand.destination = CostDestination.LibraryTop}
   in Grammar.choice
        ( [ Grammar.exactly "{T}" CostComponent.TapThis,
            producing,
            giving,
            Grammar.exactly "Put a card from your hand on top of your library" topping,
            Grammar.exactly "{Q}" CostComponent.UntapThis,
            Grammar.exactly ("Sacrifice " <> Reference.self) CostComponent.SacrificeThis,
            Grammar.embed CostComponent.PayLife (\c -> case c of CostComponent.PayLife a -> Just a; _ -> Nothing) (Grammar.before "Pay " (Grammar.after amount " life")),
            Grammar.embed CostComponent.PayEnergy (\c -> case c of CostComponent.PayEnergy a -> Just a; _ -> Nothing) (Grammar.before "Pay " energy),
            Grammar.embed discard discarded (Grammar.before "Discard " (quantified (Number.counted "card" "cards"))),
            Grammar.exactly "Discard a card at random" randomly,
            Grammar.exactly "Discard your hand" everything,
            Grammar.exactly ("Exert " <> Reference.self) CostComponent.ExertThis,
            Grammar.embed sacrifice sacrificed (Grammar.before "Sacrifice " (Grammar.choice [one, many, Grammar.heard (Grammar.after one " of their choice")]))
          ]
            <> fmap removal counterKinds
        )

-- | One object of a description, or of either of two: "another creature or an
-- artifact".
articled :: Noun.Kind -> Grammar Noun.Conjunct
articled kind =
  let either_ =
        Grammar.partial
          (\(a, b) -> Just (Filter.Or [a, b]))
          (\f -> case f of Filter.Or [a, b] -> Just (a, b); _ -> Nothing)
          (Grammar.both (Grammar.after (single kind) " or ") (single kind))
      -- Where each has its article "another" is of the first alone.
      preferred = Reference.preferring either_ (single kind)
   in preferred {Grammar.render = Grammar.render (Grammar.choice [single kind, either_])}

-- | One object of a description after "a", "an" or "another".
single :: Noun.Kind -> Grammar Noun.Conjunct
single kind =
  let phrase = Noun.phrase kind Oracle.Filter.Singular
      -- The article agrees with the sound after it; the text's is not checked.
      article =
        Grammar.MkGrammar
          { Grammar.opens = Grammar.starting ["a "],
            Grammar.parse = \s t -> do
              a <- fmap Text.pack ["an ", "a "]
              rest <- Maybe.maybeToList (Text.stripPrefix a t)
              Grammar.parse phrase s rest,
            Grammar.render = \s fs -> fmap (\(t, after) -> (Text.unwords [indefinite t, t], after)) (Grammar.render phrase s fs)
          }
   in Noun.filtered (Grammar.choice [Grammar.before "another " (Reference.other phrase), article])

-- | "A" or "an", by the letter after it.
indefinite :: Text.Text -> Text.Text
indefinite t = Text.pack (if Foldable.any (\v -> Text.isPrefixOf (Text.pack v) (Text.toLower t)) ["a", "e", "i", "o", "u"] then "an" else "a")
