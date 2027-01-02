{-# LANGUAGE Safe #-}

-- Costs of activated abilities (CR 118, CR 602.1a), additional costs of spells
-- (CR 118.8).
module Parun.Oracle.Syntax.Cost where

import qualified Control.Monad as Monad
import qualified Data.Bifunctor as Bifunctor
import qualified Data.Containers.ListUtils as ListUtils
import qualified Data.Foldable as Foldable
import qualified Data.List as List
import Data.List.NonEmpty (NonEmpty ((:|)))
import qualified Data.List.NonEmpty as NonEmpty
import qualified Data.Maybe as Maybe
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified Numeric.Natural as Natural
import qualified Parun.Extra.Integer as Integer
import qualified Parun.Oracle.Cost as Cost
import qualified Parun.Oracle.Filter as Oracle.Filter
import qualified Parun.Oracle.Syntax.Attempt as Attempt
import qualified Parun.Oracle.Syntax.CounterWord as CounterWord
import qualified Parun.Oracle.Syntax.Exiled as Exiled
import qualified Parun.Oracle.Syntax.Grammar as Grammar
import qualified Parun.Oracle.Syntax.Noun as Noun
import qualified Parun.Oracle.Syntax.Number as Number
import qualified Parun.Oracle.Syntax.Reference as Reference
import qualified Parun.Oracle.Syntax.Scope as Scope
import qualified Parun.Oracle.Target as Target
import qualified Parun.Types.Behold as Behold
import qualified Parun.Types.BlightCost as BlightCost
import qualified Parun.Types.CardSelection as CardSelection
import qualified Parun.Types.CardTally as CardTally
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.CardsFromHand as CardsFromHand
import qualified Parun.Types.ChosenCounters as ChosenCounters
import qualified Parun.Types.Color as Color
import qualified Parun.Types.Comparison as Comparison
import qualified Parun.Types.ComputedLife as ComputedLife
import qualified Parun.Types.ControllerRelation as ControllerRelation
import qualified Parun.Types.Cost as Cost.Type
import qualified Parun.Types.CostAmount as CostAmount
import qualified Parun.Types.CostChoice as CostChoice
import qualified Parun.Types.CostComponent as CostComponent
import qualified Parun.Types.CostDestination as CostDestination
import qualified Parun.Types.CostRole as CostRole
import qualified Parun.Types.CounterKind as CounterKind
import qualified Parun.Types.CounterSpread as CounterSpread
import qualified Parun.Types.CountersFromPermanents as CountersFromPermanents
import qualified Parun.Types.CountersOnThis as CountersOnThis
import qualified Parun.Types.DifferentIn as DifferentIn
import qualified Parun.Types.DiscardCards as DiscardCards
import qualified Parun.Types.DiscardCause as DiscardCause
import qualified Parun.Types.ExileCardsTotalling as ExileCardsTotalling
import qualified Parun.Types.ExilePermanents as ExilePermanents
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.Holder as Holder
import qualified Parun.Types.Hybrid as Hybrid
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.ManaCost as ManaCost
import qualified Parun.Types.ManaSymbol as ManaSymbol
import qualified Parun.Types.ManaType as ManaType
import qualified Parun.Types.Measures as Measures
import qualified Parun.Types.MoveCardsFromGraveyard as MoveCardsFromGraveyard
import qualified Parun.Types.MoveCardsFromHand as MoveCardsFromHand
import qualified Parun.Types.MoveThisFrom as MoveThisFrom
import qualified Parun.Types.MoveTopOfLibrary as MoveTopOfLibrary
import qualified Parun.Types.ObjectCount as ObjectCount
import qualified Parun.Types.ObjectRef as ObjectRef
import qualified Parun.Types.Operand as Operand
import qualified Parun.Types.OptionalCost as OptionalCost
import qualified Parun.Types.PermanentPartner as PermanentPartner
import qualified Parun.Types.PlayerCounterKind as PlayerCounterKind
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.PlayerScope as PlayerScope
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.ReturnPermanents as ReturnPermanents
import qualified Parun.Types.Rounding as Rounding
import qualified Parun.Types.Sacrifice as Sacrifice
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.Subtype as Subtype
import qualified Parun.Types.TapPermanents as TapPermanents
import qualified Parun.Types.TapState as TapState
import qualified Parun.Types.Trait as Trait
import qualified Parun.Types.WhichCounters as WhichCounters
import qualified Parun.Types.Zone as Zone

type Grammar = Reference.Grammar

type Component = CostComponent.CostComponent Keyword.Keyword

-- | So many counters of one kind: "a +1/+1 counter", "X charge counters" (CR
-- 122.1).
tallied :: Grammar (Quantity.Quantity, CounterKind.CounterKind Keyword.Keyword)
tallied =
  let word = Grammar.after CounterWord.counterKind " counter"
      one =
        Grammar.MkGrammar
          { Grammar.opens = Grammar.starting ["a "],
            Grammar.parse = \s t -> do
              rest <- foldMap (\article -> Attempt.strip (Text.pack article) t) ["a ", "an "]
              (kind, after, end) <- Grammar.parse word s rest
              pure ((Quantity.Literal 1, kind), after, end),
            Grammar.render = \s (n, kind) -> Monad.guard (n == Quantity.Literal 1) *> fmap (\(t, after) -> (Text.unwords [indefinite t, t], after)) (Grammar.render word s kind)
          }
   in Grammar.choice [one, Grammar.both (Grammar.after Number.manifold " ") (Grammar.after CounterWord.counterKind " counters")]

-- | "An additional +1/+1 counter", besides those it enters with anyway.
further :: Grammar (Quantity.Quantity, CounterKind.CounterKind Keyword.Keyword)
further =
  let several = Grammar.after CounterWord.counterKind " counters"
   in Grammar.choice
        [ Grammar.partial (\kind -> Just (Quantity.Literal 1, kind)) (\(n, kind) -> Monad.guard (n == Quantity.Literal 1) *> Just kind) (Grammar.before "an additional " (Grammar.after CounterWord.counterKind " counter")),
          Grammar.both (Grammar.after Number.manifold " additional ") several,
          Scope.rarely (Grammar.before "an additional " (Grammar.both (Grammar.after Number.manifold " ") several))
        ]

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
      known = [ManaSymbol.Variable] <> fmap ManaSymbol.FromSource [minBound .. maxBound] <> fmap ManaSymbol.OfType types <> fmap ManaSymbol.Phyrexian types <> fmap ManaSymbol.MonocoloredHybrid colours <> hybrids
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
  let listed = Grammar.chunkedAt (\cs -> [1 .. min 2 (Foldable.length cs)]) (Grammar.word ", ") (Grammar.choice [Grammar.only component, some_])
      -- "Sacrifice one or more artifacts", which announces X (CR 601.2b) as "any
      -- number of" them does, and that it is no 0.
      some_ =
        Grammar.embed
          (\c -> [c, CostComponent.VariableAtLeast 1])
          (\cs -> case cs of [c, CostComponent.VariableAtLeast 1] -> Just c; _ -> Nothing)
          (Grammar.choice (fmap (\verb -> Grammar.admitting (const (announcing . pure)) (Grammar.before (verb <> " one or more ") (dropping (verb <> " any number of ") component))) ["Sacrifice", "Exile"]))
      components = Grammar.choice [listed, ending (Grammar.word " and sacrifice it") fromThis, Scope.rarely (ending (Grammar.word (" and sacrifice " <> Reference.self)) (not . fromThis))]
      -- "Remove three quest counters from ~ and sacrifice it".
      ending said allowed =
        Grammar.partial
          (\(cs, ()) -> Monad.guard (Foldable.any (\c -> removes c && allowed c) (fmap snd (List.unsnoc cs))) *> Just (cs <> [CostComponent.SacrificeThis]))
          (List.unsnoc Monad.>=> \(before, c) -> Monad.guard (c == CostComponent.SacrificeThis && Foldable.any (\b -> removes b && allowed b) (fmap snd (List.unsnoc before))) *> Just (before, ()))
          (Grammar.both listed said)
      removes c = case c of
        CostComponent.RemoveCounters _ -> True
        _ -> fromThis c
      fromThis c = case c of
        CostComponent.RemoveCountersFromThis _ -> True
        CostComponent.RemoveCounters r -> CountersFromPermanents.whichPermanent r == Filter.IsSource
        _ -> False
      make m cs = Cost.Type.MkCost {Cost.Type.mana = Just m, Cost.Type.components = cs}
      -- A cost with parts prints no {0} before them.
      free = ManaCost.MkManaCost []
   in Grammar.choice
        [ Grammar.partial
            (\(m, cs) -> if m == free then Nothing else Just (make m cs))
            (\c -> do m <- Cost.Type.mana c; Monad.guard (m /= free && not (Foldable.null (Cost.Type.components c))); Just (m, Cost.Type.components c))
            (Grammar.both (Grammar.after mana ", ") components),
          Grammar.embed (\m -> make m []) Cost.Type.mana mana,
          Grammar.embed (make free) (Just . Cost.Type.components) components,
          waterbending,
          -- "Waterbend {3}, {T}".
          Grammar.embed
            (\(c, cs) -> c {Cost.Type.components = Cost.Type.components c <> cs})
            (\c -> case Cost.Type.components c of w : cs@(_ : _) -> Just (c {Cost.Type.components = [w]}, cs); _ -> Nothing)
            (Grammar.both (Grammar.after waterbending ", ") components),
          Grammar.embed (make free . pure) (Maybe.listToMaybe . Cost.Type.components) loyalty
        ]

-- | A loyalty symbol (CR 606.4): "[+1]", "[0]", "[\8722X]".
loyalty :: Grammar Component
loyalty =
  let added n = CostComponent.AddLoyaltyToThis (Integer.toNaturalSaturating n)
      removed n = CostComponent.RemoveLoyaltyFromThis (CostAmount.Fixed (Integer.toNaturalSaturating n))
      some = Grammar.admitting (const (> 0)) Grammar.digits
   in Grammar.before "[" . (\g -> Grammar.after g "]") $
        Grammar.choice
          [ Grammar.exactly "0" (added 0),
            Grammar.embed added (\c -> case c of CostComponent.AddLoyaltyToThis n -> Just (toInteger n); _ -> Nothing) (Grammar.before "+" some),
            Grammar.embed removed (\c -> case c of CostComponent.RemoveLoyaltyFromThis (CostAmount.Fixed n) -> Just (toInteger n); _ -> Nothing) (Grammar.before "\8722" some),
            Grammar.exactly "\8722X" (CostComponent.RemoveLoyaltyFromThis (CostAmount.Announced Target.xSlot))
          ]

-- | Whether a cost is a loyalty symbol's (CR 606.4).
isLoyalty :: Component -> Bool
isLoyalty c = case c of
  CostComponent.AddLoyaltyToThis _ -> True
  CostComponent.RemoveLoyaltyFromThis _ -> True
  _ -> False

-- | A cost's words partway through a sentence.
lowered :: Grammar a -> Grammar a
lowered g = g {Grammar.render = \s c -> fmap (\(t, after) -> (Text.toLower (Text.take 1 t) <> Text.drop 1 t, after)) (Grammar.render g s c)}

-- | What casting a spell costs besides its mana cost (CR 118.8).
data Additional
  = -- | Every one of these.
    Paid [Component]
  | -- | One of these (CR 601.2b).
    OneOf CostChoice.CostChoice
  | -- | This, as often as it allows or not at all (CR 118.8b).
    Optional OptionalCost.OptionalCost
  deriving (Eq, Ord, Show)

-- | What it costs where that may be declined, card data having either form.
waivable :: Additional -> Maybe (Cost.Type.Cost Keyword.Keyword)
waivable a = case a of
  Optional c -> Just (OptionalCost.cost c)
  OneOf c -> case List.partition (== nothing) (NonEmpty.toList (CostChoice.unwrap c)) of
    ([_], [x]) -> Just x
    _ -> Nothing
  _ -> Nothing

-- | Nothing to pay.
nothing :: Cost.Type.Cost Keyword.Keyword
nothing = Cost.Type.MkCost {Cost.Type.mana = Just (ManaCost.MkManaCost []), Cost.Type.components = []}

-- | "As an additional cost to cast ~, sacrifice a creature or pay {2}", without
-- its period.
additional :: Grammar Additional
additional =
  let payable = resolving
      oneOf = Grammar.embed (OneOf . CostChoice.MkCostChoice) (\a -> case a of OneOf c -> Just (CostChoice.unwrap c); _ -> Nothing)
      several cs = Monad.guard (Foldable.length cs > 1 && Foldable.notElem nothing cs) *> NonEmpty.nonEmpty cs
      -- A choice of it or nothing.
      declinable :: Grammar (Cost.Type.Cost Keyword.Keyword) -> Grammar (NonEmpty (Cost.Type.Cost Keyword.Keyword))
      declinable = Grammar.embed (:| [nothing]) (\cs -> case cs of c :| [_] -> Just c; _ -> Nothing)
      refusable :: Grammar (Cost.Type.Cost Keyword.Keyword) -> Grammar (NonEmpty (Cost.Type.Cost Keyword.Keyword))
      refusable = Grammar.embed (\c -> nothing :| [c]) (\cs -> case cs of _ :| [c] -> Just c; _ -> Nothing)
      optional limit = Grammar.embed (\c -> Optional OptionalCost.MkOptionalCost {OptionalCost.cost = c, OptionalCost.limit = limit}) (\a -> case a of Optional c -> Just (OptionalCost.cost c); _ -> Nothing)
      -- Card data writes "you may" as a choice of the cost or nothing, or as a
      -- count of at most one, which mana always is.
      bare = Grammar.admitting (\_ c -> Foldable.null (Cost.Type.components c)) payable
      acted = Grammar.admitting (\_ c -> not (Foldable.null (Cost.Type.components c)) && not (Foldable.any (\part -> numbers part || Maybe.isJust (announced part)) (Cost.Type.components c))) payable
      -- How many counters are removed is settled before what the spell costs is
      -- (CR 601.2b, CR 601.2f).
      announced c = case c of
        CostComponent.RemoveCounters r | (CountersFromPermanents.count r, CountersFromPermanents.spread r) == anyNumber -> Just (CostComponent.RemoveCounters r {CountersFromPermanents.count = ObjectCount.Exactly (CostAmount.Announced Target.xSlot), CountersFromPermanents.spread = CounterSpread.FromAmong})
        _ -> Nothing
      unannounced c = case c of
        CostComponent.RemoveCounters r -> Just (CostComponent.RemoveCounters r {CountersFromPermanents.count = fst anyNumber, CountersFromPermanents.spread = snd anyNumber})
        _ -> Nothing
      anyNumber = (ObjectCount.Exactly (CostAmount.Fixed 0), CounterSpread.FromAmongAtLeast)
   in Grammar.before ("As an additional cost to cast " <> Reference.self <> ", ") $
        Grammar.choice
          [ Grammar.embed Paid (\a -> case a of Paid cs -> Just cs; _ -> Nothing) (Grammar.listed "and" (lowered component)),
            oneOf (Grammar.embed NonEmpty.singleton (Just . NonEmpty.head) (lowered waterbending)),
            oneOf (Grammar.partial several (several . NonEmpty.toList Monad.>=> Just . NonEmpty.toList) (Grammar.listed "or" payable)),
            Grammar.before "you may " $
              Grammar.choice
                [ -- None is a number too.
                  Grammar.embed (Paid . pure) (\a -> case a of Paid [c] -> Just c; _ -> Nothing) (Grammar.admitting (const numbers) (lowered component)),
                  Grammar.partial (fmap (Paid . pure) . announced) (\a -> case a of Paid [c] -> Monad.mfilter ((== Just c) . announced) (unannounced c); _ -> Nothing) (lowered component),
                  optional (Just 1) bare,
                  optional Nothing (Grammar.after payable " any number of times"),
                  oneOf (declinable acted),
                  Reference.laxly (oneOf (refusable acted)),
                  Reference.laxly (optional (Just 1) acted)
                ]
          ]

-- | "Waterbend {5}": mana the payer may tap artifacts and creatures for (CR
-- 701.67a).
waterbending :: Grammar (Cost.Type.Cost Keyword.Keyword)
waterbending =
  let make sort amount = Cost.Type.MkCost {Cost.Type.mana = Just (ManaCost.MkManaCost [sort]), Cost.Type.components = [CostComponent.Waterbend amount]}
      fixed n = make (ManaSymbol.Generic (Integer.toNaturalSaturating n)) (CostAmount.Fixed (Integer.toNaturalSaturating n))
   in Grammar.before "Waterbend {" . (\g -> Grammar.after g "}") $
        Grammar.choice
          [ Grammar.exactly "X" (make ManaSymbol.Variable (CostAmount.Announced Target.xSlot)),
            Grammar.embed fixed (\c -> case Cost.Type.components c of [CostComponent.Waterbend (CostAmount.Fixed n)] -> Just (toInteger n); _ -> Nothing) Grammar.digits
          ]

-- | Whether paying one of these announces X (CR 601.2b).
announcing :: [Component] -> Bool
announcing =
  let varying a = case a of
        CostAmount.Announced slot -> slot == Target.xSlot
        CostAmount.Fixed _ -> False
        CostAmount.PlayerCount _ -> False
      several n = case n of
        ObjectCount.Exactly a -> varying a
        ObjectCount.Every -> False
      -- "An artifact with mana value X".
      asks f = Foldable.any (\g -> case g of Filter.Measures m -> Measures.operand m == Operand.AmountInSlot Target.xSlot; _ -> False) (Noun.conjuncts f)
      -- Every component 'component' reads an X in.
      announces c = case c of
        CostComponent.PayLife a -> varying a
        CostComponent.PayPlayerCounters _ a -> varying a
        CostComponent.Sacrifice s -> several (Sacrifice.count s) || asks (Sacrifice.whichPermanents s)
        CostComponent.DiscardCards d -> several (DiscardCards.count d) || asks (DiscardCards.whichCards d)
        CostComponent.MoveCardsFromGraveyard m -> several (MoveCardsFromGraveyard.count m)
        CostComponent.MoveCardsFromHand m -> varying (MoveCardsFromHand.count m)
        CostComponent.RevealCardsFromHand r -> several (CardsFromHand.count r)
        CostComponent.ReturnPermanents r -> varying (ReturnPermanents.count r)
        CostComponent.TapPermanents t -> varying (TapPermanents.count t)
        CostComponent.RemoveCounters r -> several (CountersFromPermanents.count r)
        CostComponent.Blight b -> varying (BlightCost.amount b)
        CostComponent.CollectEvidence _ a -> varying a
        CostComponent.PutCountersOnThis p -> varying (CountersOnThis.count p)
        CostComponent.RemoveLoyaltyFromThis a -> varying a
        CostComponent.ExileCardsTotalling e -> varying (ExileCardsTotalling.threshold e)
        _ -> False
   in Foldable.any announces

-- | What the words after a cost may ask the number of: "each storage counter
-- removed this way".
removals :: [Component] -> Scope.Scope -> Scope.Scope
removals cs s =
  let slot = Quantity.InSlot Target.removedCountersSlot
      variable r = CountersFromPermanents.count r == ObjectCount.Every || CountersFromPermanents.spread r == CounterSpread.FromAmongAtLeast
      told kind q after = let word = Text.unpack (CounterWord.counterWord kind) in Scope.tallying True (word <> " counter removed", word <> " counters removed") q (Scope.tallying False ("counter removed", "counters removed") q after)
      noted c after = case c of
        CostComponent.RemoveCounters r
          | WhichCounters.OfKind kind <- CountersFromPermanents.kind r, variable r -> told kind slot after
          | WhichCounters.OfKind kind <- CountersFromPermanents.kind r, ObjectCount.Exactly (CostAmount.Announced x) <- CountersFromPermanents.count r -> (told kind (Quantity.InSlot x) after) {Scope.much = Scope.much after}
        _ -> after
   in Foldable.foldr noted s cs

-- | What the number of things a component takes is called, where the words say
-- "any number".
sacrificeCount, exiledCount, tappedCount :: SlotName.SlotName
sacrificeCount = SlotName.MkSlotName (Text.pack "sacrificeCount")
exiledCount = SlotName.MkSlotName (Text.pack "exiledCount")
tappedCount = SlotName.MkSlotName (Text.pack "tappedCount")

-- | That number, with what was done to how many of what.
numbering :: Component -> [(SlotName.SlotName, (String, Filter.Filter Keyword.Keyword))]
numbering c =
  let counted slot verb f n = case n of
        CostAmount.Announced s | Foldable.elem s [slot, Target.xSlot] -> [(s, (verb, f))]
        _ -> []
   in case c of
        CostComponent.Sacrifice s | ObjectCount.Exactly n <- Sacrifice.count s -> counted sacrificeCount "sacrificed" (Sacrifice.whichPermanents s) n
        CostComponent.TapPermanents t -> counted tappedCount "tapped" (TapPermanents.whichPermanents t) (TapPermanents.count t)
        CostComponent.MoveCardsFromHand m -> counted exiledCount "exiled" Filter.IsCard (MoveCardsFromHand.count m)
        CostComponent.MoveCardsFromGraveyard m | ObjectCount.Exactly n <- MoveCardsFromGraveyard.count m -> counted exiledCount "exiled" Filter.IsCard n
        _ -> []

-- | Whether a component says any number of things, and not X of them.
numbers :: Component -> Bool
numbers = Foldable.any ((/= Target.xSlot) . fst) . numbering

-- | What the words after such costs may ask the number of: "each creature
-- sacrificed this way".
numbered_ :: [Component] -> Scope.Scope -> Scope.Scope
numbered_ cs s =
  let worded number f = case f of
        Filter.IsCard -> [case number of Oracle.Filter.Singular -> "card"; Oracle.Filter.Plural -> "cards"]
        _ -> fmap (Text.unpack . fst) (Foldable.concatMap (Grammar.render (Noun.nounWord number) s) (Noun.conjuncts f)) <> [case number of Oracle.Filter.Singular -> "permanent"; Oracle.Filter.Plural -> "permanents"]
      tallied_ (slot, (verb, f)) after = Foldable.foldr (\(one, many) -> Scope.tallying False (one <> " " <> verb, many <> " " <> verb) (Quantity.InSlot slot)) after (zip (worded Oracle.Filter.Singular f) (worded Oracle.Filter.Plural f))
   in Foldable.foldr tallied_ s {Scope.yielded = yielding cs} (foldMap numbering cs)

-- | What a cost is paid with, by the words after for it.
yielding :: [Component] -> [(Text.Text, SlotName.SlotName)]
yielding =
  let slot = SlotName.MkSlotName . Text.pack
      -- Several are named in the plural.
      worded alone noun held = [(Text.pack ("the " <> noun <> if alone then "" else "s"), held)]
      lone n = n == ObjectCount.Exactly (CostAmount.Fixed 1)
      one c = case c of
        CostComponent.RevealCardsFromHand r -> worded (lone (CardsFromHand.count r)) "revealed card" (slot "thatRevealedCard")
        CostComponent.MoveCardsFromGraveyard m | MoveCardsFromGraveyard.destination m == CostDestination.Exile -> worded (lone (MoveCardsFromGraveyard.count m)) "exiled card" Target.exiledSlot
        CostComponent.ExileCardsTotalling _ -> worded False "exiled card" (slot "thoseExiledCards")
        CostComponent.MoveCardsFromHand m | MoveCardsFromHand.destination m == CostDestination.Exile -> worded (MoveCardsFromHand.count m == CostAmount.Fixed 1) "exiled card" Target.exiledSlot
        CostComponent.MoveTopOfLibrary m -> worded (MoveTopOfLibrary.count m == 1) "exiled card" Target.exiledSlot
        CostComponent.DiscardCards d -> worded (lone (DiscardCards.count d)) "discarded card" Target.discardedSlot
        CostComponent.TapPermanents t -> worded (TapPermanents.count t == CostAmount.Fixed 1) "tapped creature" (slot "thatTappedPermanent")
        CostComponent.ExilePermanents e -> worded (ExilePermanents.count e == 1) "exiled creature" (slot "thatExiledPermanent")
        CostComponent.Sacrifice v -> worded (lone (Sacrifice.count v)) "sacrificed creature" Target.sacrificedSlot
        _ -> []
   in foldMap one

-- | The slot paying a component leaves its proof in, for those another sentence
-- asks about.
binding :: Component -> [SlotName.SlotName]
binding c =
  let slot = SlotName.MkSlotName . Text.pack
   in case c of
        CostComponent.Sacrifice _ -> [Target.sacrificedSlot]
        CostComponent.Blight _ -> [slot "thatBlightCost"]
        CostComponent.Waterbend _ -> [slot "thatWaterbendCost"]
        _ -> []

-- | What the one permanent these sacrifice may be called afterward: "the
-- sacrificed creature" (CR 608.2h).
victims :: [Component] -> [Text.Text]
victims cs =
  let typed f = case f of
        Filter.And fs -> foldMap typed fs
        Filter.Or fs -> foldMap typed fs
        Filter.HasCardType t -> [t]
        Filter.HasSubtype s | Maybe.isJust (Subtype.creatureTypeWord s) -> [CardType.Creature]
        _ -> []
      nouns ts = case fmap (Oracle.Filter.cardType Oracle.Filter.Singular) (ListUtils.nubOrd ts) of
        [t] -> [t, Text.pack "permanent"]
        types -> Text.pack "permanent" : types
   in case Maybe.mapMaybe (\c -> case c of CostComponent.Sacrifice s -> Just s; _ -> Nothing) cs of
        [s]
          | Sacrifice.whichPermanents s == Filter.HasAttached Filter.IsSource -> fmap Text.pack ["creature", "permanent"]
          | Sacrifice.count s == ObjectCount.Exactly (CostAmount.Fixed 1) -> nouns (typed (Sacrifice.whichPermanents s))
        _ -> []

-- | Whether these discard one card, known afterward.
discards :: [Component] -> Bool
discards cs = case Maybe.mapMaybe (\c -> case c of CostComponent.DiscardCards d -> Just (DiscardCards.count d); _ -> Nothing) cs of
  [ObjectCount.Exactly (CostAmount.Fixed 1)] -> True
  _ -> False

-- | Whether these exile a card from a hand, a graveyard or a library, the source
-- among them.
banishes :: [Component] -> Bool
banishes = Foldable.any $ \c -> case c of
  CostComponent.MoveCardsFromGraveyard m -> MoveCardsFromGraveyard.destination m == CostDestination.Exile
  CostComponent.MoveCardsFromHand m -> MoveCardsFromHand.destination m == CostDestination.Exile
  CostComponent.MoveTopOfLibrary _ -> True
  CostComponent.MoveThisFrom m -> MoveThisFrom.destination m == CostDestination.Exile
  _ -> False

-- | What a cost naming the object that grants its ability leaves "it" to name:
-- "Unattach Shuriken", or "Sacrifice Ninja's Kunai", known after as it last
-- existed (CR 608.2h).
granterNamed :: [Component] -> Maybe SlotName.SlotName
granterNamed cs =
  let named c = case c of
        CostComponent.Sacrifice s | Filter.IsBound _ <- Sacrifice.whichPermanents s -> Just Target.sacrificedSlot
        CostComponent.Unattach (Filter.IsBound slot) -> Just slot
        _ -> Nothing
   in Maybe.listToMaybe (Maybe.mapMaybe named cs)

-- | A cost paid as an ability resolves: "pay {2}", "discard a card".
resolving :: Grammar (Cost.Type.Cost Keyword.Keyword)
resolving =
  let make m cs = Cost.Type.MkCost {Cost.Type.mana = Just m, Cost.Type.components = cs}
      it :: Grammar Component
      it =
        let verbed verb part =
              Grammar.partial
                (\slot -> Monad.guard (slot == Target.selfSlot) *> Just part)
                (\c -> Monad.guard (c == part) *> Just Target.selfSlot)
                (Grammar.before verb (Grammar.choice [Reference.pronoun "it", Grammar.admitting (\s _ -> Scope.permanent s && Foldable.null (Scope.antecedent s)) (Grammar.exactly "it" Target.selfSlot)]))
         in Grammar.choice [verbed "sacrifice " CostComponent.SacrificeThis, verbed "tap " CostComponent.TapThis]
   in Grammar.choice
        [ Grammar.embed (\m -> make m []) Cost.Type.mana (Grammar.before "pay " mana),
          Grammar.embed (make (ManaCost.MkManaCost []) . pure) (Maybe.listToMaybe . Cost.Type.components) (Grammar.choice [lowered component, it]),
          lowered waterbending
        ]

-- | "Tap an untapped Bird you control and sacrifice an artifact", both or neither.
jointly :: Grammar (Cost.Type.Cost Keyword.Keyword)
jointly =
  let make (a, b) = Cost.Type.MkCost {Cost.Type.mana = Just (ManaCost.MkManaCost []), Cost.Type.components = [a, b]}
      match c = case Cost.Type.components c of
        [a, b] | make (a, b) == c -> Just (a, b)
        _ -> Nothing
   in Grammar.mentioning " and " (Grammar.embed make match (Grammar.both (Grammar.after (lowered component) " and ") (lowered component)))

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
  Base -> Grammar.choice [resolving, jointly]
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
        CostAmount.PlayerCount _ -> Nothing
      amount = Grammar.choice [Grammar.embed fixed number Grammar.digits, variable]
      -- CR 107.14.
      energy = Grammar.choice [Grammar.embed fixed number (Number.symbols "{E}"), Grammar.exactly "X {E}" (CostAmount.Announced Target.xSlot)]
      quantified = Grammar.partial toAmount toQuantity
      toAmount q = case q of
        Quantity.Literal n -> Just (fixed n)
        Quantity.InSlot s | s == Target.xSlot -> Just (CostAmount.Announced s)
        _ -> Nothing
      toQuantity a = case a of
        CostAmount.Fixed n -> Just (Quantity.Literal (toInteger n))
        CostAmount.Announced s | s == Target.xSlot -> Just (Quantity.InSlot s)
        _ -> Nothing
      sacrifice (n, f) = CostComponent.Sacrifice Sacrifice.MkSacrifice {Sacrifice.count = ObjectCount.Exactly n, Sacrifice.whichPermanents = f, Sacrifice.differentIn = Set.empty}
      -- Only its controller sacrifices a permanent (CR 701.21a), which card data
      -- may say and the words do not.
      sacrificed c = case c of
        CostComponent.Sacrifice s | ObjectCount.Exactly n <- Sacrifice.count s, sacrifice (n, Sacrifice.whichPermanents s) == c -> Just (n, Noun.conjunction (filter (/= Filter.HeldBy Holder.Controller (ControllerRelation.Related PlayerRelation.You)) (Noun.conjuncts (Sacrifice.whichPermanents s))))
        _ -> Nothing
      sacrificedOwn c = case c of
        CostComponent.Sacrifice s
          | ObjectCount.Exactly n <- Sacrifice.count s,
            sacrifice (n, Sacrifice.whichPermanents s) == c,
            Foldable.elem (Filter.HeldBy Holder.Controller (ControllerRelation.Related PlayerRelation.You)) (Noun.conjuncts (Sacrifice.whichPermanents s)) ->
              Just (n, Noun.conjunction (Noun.conjuncts (Sacrifice.whichPermanents s)))
        _ -> Nothing
      one :: Grammar (CostAmount.CostAmount, Noun.Conjunct)
      one = lone Noun.Permanent ""
      -- One object of a description or several, with the words after each.
      lone, many :: Noun.Kind -> String -> Grammar (CostAmount.CostAmount, Noun.Conjunct)
      lone kind end = Grammar.partial (\f -> Just (CostAmount.Fixed 1, f)) (\(n, f) -> Monad.guard (n == CostAmount.Fixed 1) *> Just f) (Grammar.after (articled kind) end)
      many kind end = Grammar.both (Grammar.after several " ") (Grammar.after (Noun.filtered (others (Noun.phrase kind Oracle.Filter.Plural))) end)
      several = Grammar.choice [Grammar.embed fixed number Number.several, variable]
      variable = Grammar.exactly "X" (CostAmount.Announced Target.xSlot)
      numbered kind end = Grammar.choice [lone kind end, many kind end]
      -- As many as the player announces (CR 601.2b), which is no X of a spell's.
      announces slot =
        Grammar.choice
          [ Grammar.admitting (\s _ -> Scope.activating s) (Grammar.exactly "any number of " (CostAmount.Announced Target.xSlot)),
            Grammar.admitting (\s _ -> not (Scope.activating s)) (Grammar.exactly "any number of " (CostAmount.Announced slot))
          ]
      whichever slot kind end = Grammar.both (announces slot) (Grammar.after (Noun.filtered (others (Noun.phrase kind Oracle.Filter.Plural))) end)
      -- For the components that hold a number and no X.
      certain :: Grammar (CostAmount.CostAmount, a) -> Grammar (Natural.Natural, a)
      certain = Grammar.partial (\(n, a) -> fmap (\k -> (k, a)) (known n)) (\(n, a) -> Just (CostAmount.Fixed n, a))
      known a = case a of
        CostAmount.Fixed n -> Just n
        CostAmount.Announced _ -> Nothing
        CostAmount.PlayerCount _ -> Nothing
      -- "Other" of a card in a graveyard is not than what was targeted (Calim, Djinn
      -- Emperor).
      targeted f = case f of
        Filter.Not (Filter.IsBound slot) -> Text.isPrefixOf (Text.pack "target") (SlotName.unwrap slot)
        _ -> False
      others g = Grammar.choice [Grammar.before "other " (Reference.other g), g]
      discarding how (n, f) = CostComponent.DiscardCards DiscardCards.MkDiscardCards {DiscardCards.count = ObjectCount.Exactly n, DiscardCards.whichCards = f, DiscardCards.selection = how, DiscardCards.sharing = Nothing, DiscardCards.differentIn = Set.empty}
      discards_ make = Grammar.embed make (\c -> Monad.mfilter ((== c) . make) (discarded c))
      apart c = case c of
        CostComponent.DiscardCards d -> CostComponent.DiscardCards d {DiscardCards.differentIn = Set.singleton DifferentIn.Names}
        _ -> c
      discarded c = case c of
        CostComponent.DiscardCards d | ObjectCount.Exactly n <- DiscardCards.count d -> Just (n, DiscardCards.whichCards d)
        _ -> Nothing
      everything = CostComponent.DiscardCards DiscardCards.MkDiscardCards {DiscardCards.count = ObjectCount.Every, DiscardCards.whichCards = Filter.And [], DiscardCards.selection = CardSelection.ByChoice, DiscardCards.sharing = Nothing, DiscardCards.differentIn = Set.empty}
      exhuming players sharing (n, f) = CostComponent.MoveCardsFromGraveyard MoveCardsFromGraveyard.MkMoveCardsFromGraveyard {MoveCardsFromGraveyard.count = ObjectCount.Exactly n, MoveCardsFromGraveyard.whichCards = f, MoveCardsFromGraveyard.destination = CostDestination.Exile, MoveCardsFromGraveyard.players = PlayerScope.Related players, MoveCardsFromGraveyard.sharing = sharing}
      burying x = case exhuming PlayerRelation.You Nothing x of
        CostComponent.MoveCardsFromGraveyard m -> CostComponent.MoveCardsFromGraveyard m {MoveCardsFromGraveyard.destination = CostDestination.LibraryBottom}
        c -> c
      exhumed c = case c of
        CostComponent.MoveCardsFromGraveyard m | ObjectCount.Exactly n <- MoveCardsFromGraveyard.count m -> Just (n, MoveCardsFromGraveyard.whichCards m)
        _ -> Nothing
      fromHand (n, f) = CostComponent.MoveCardsFromHand MoveCardsFromHand.MkMoveCardsFromHand {MoveCardsFromHand.count = n, MoveCardsFromHand.whichCards = f, MoveCardsFromHand.destination = CostDestination.Exile}
      exiling (n, f) = CostComponent.ExilePermanents ExilePermanents.MkExilePermanents {ExilePermanents.count = n, ExilePermanents.whichPermanents = f, ExilePermanents.zone = Zone.Battlefield}
      revealing = revealingAlike . flip (,) Nothing
      revealingAlike ((n, f), alike) = CostComponent.RevealCardsFromHand CardsFromHand.MkCardsFromHand {CardsFromHand.count = ObjectCount.Exactly n, CardsFromHand.whichCards = f, CardsFromHand.sharing = alike}
      returning (n, f) = CostComponent.ReturnPermanents ReturnPermanents.MkReturnPermanents {ReturnPermanents.count = n, ReturnPermanents.whichPermanents = f, ReturnPermanents.into = Zone.Hand}
      tapping = tappingAlike . flip (,) Nothing
      tappingAlike ((n, f), alike) = CostComponent.TapPermanents TapPermanents.MkTapPermanents {TapPermanents.count = n, TapPermanents.whichPermanents = f, TapPermanents.sharing = alike, TapPermanents.becoming = TapState.Tapped}
      -- Several "that share a color" (CR 105.2).
      alikeIn kind end = Grammar.both (many kind end) (Grammar.before " that share " (Grammar.partial (Just . Just) id (Grammar.spelled (fmap (Bifunctor.first Text.pack) Noun.traits))))
      beholding (n, f) = CostComponent.Behold Behold.MkBehold {Behold.count = n, Behold.whichObjects = f, Behold.chosenType = Nothing, Behold.cardZone = Zone.Hand}
      blighting n = CostComponent.Blight BlightCost.MkBlightCost {BlightCost.amount = n, BlightCost.plain = Nothing}
      placing ((n, kind), f) = CostComponent.Blight BlightCost.MkBlightCost {BlightCost.amount = n, BlightCost.plain = Just ChosenCounters.MkChosenCounters {ChosenCounters.kind = kind, ChosenCounters.whichPermanent = f}}
      gaining (n, kind) = CostComponent.PutCountersOnThis CountersOnThis.MkCountersOnThis {CountersOnThis.kind = kind, CountersOnThis.count = n, CountersOnThis.holder = Nothing}
      milling zone n = CostComponent.MoveTopOfLibrary MoveTopOfLibrary.MkMoveTopOfLibrary {MoveTopOfLibrary.count = n, MoveTopOfLibrary.destination = zone}
      milled c = case c of
        CostComponent.MoveTopOfLibrary m -> Just (MoveTopOfLibrary.count m)
        _ -> Nothing
      leaving zone = CostComponent.MoveThisFrom MoveThisFrom.MkMoveThisFrom {MoveThisFrom.zone = zone, MoveThisFrom.destination = CostDestination.Exile}
      tallies = Grammar.partial (\(q, kind) -> fmap (\n -> (n, kind)) (toAmount q)) (\(n, kind) -> fmap (\q -> (q, kind)) (toQuantity n)) tallied
      count g = Grammar.partial known (Just . CostAmount.Fixed) (quantified g)
      -- An announced X is a RemoveCounters: Cost.componentDemandGrowsWith bounds
      -- that one by the counters there (CR 118.3).
      removing kind n = case n of
        CostAmount.Announced _ -> CostComponent.RemoveCounters CountersFromPermanents.MkCountersFromPermanents {CountersFromPermanents.count = ObjectCount.Exactly n, CountersFromPermanents.kind = WhichCounters.OfKind kind, CountersFromPermanents.whichPermanent = Filter.IsSource, CountersFromPermanents.spread = CounterSpread.FromAmong, CountersFromPermanents.partner = Nothing}
        _ -> CostComponent.RemoveCountersFromThis CountersOnThis.MkCountersOnThis {CountersOnThis.kind = kind, CountersOnThis.count = n, CountersOnThis.holder = Nothing}
      counted_ named = quantified (Number.counted (named <> " counter") (named <> " counters"))
      removal kind =
        let named = Text.unpack (CounterWord.counterWord kind)
         in Grammar.embed
              (removing kind)
              ( \c -> case c of
                  CostComponent.RemoveCountersFromThis r -> Just (CountersOnThis.count r)
                  CostComponent.RemoveCounters r | ObjectCount.Exactly n@(CostAmount.Announced _) <- CountersFromPermanents.count r, removing kind n == c -> Just n
                  _ -> Nothing
              )
              (Grammar.before "Remove " (Grammar.choice [Grammar.after (counted_ named) (" from " <> Reference.self), Grammar.admitting (\s _ -> Scope.antecedent s == [Target.selfSlot]) (Grammar.after (counted_ named) " from it")]))
      -- "Remove a counter from ~", of whatever kind.
      unkinded :: Grammar Component
      unkinded =
        Grammar.partial
          (Just . shedding)
          (\c -> case c of CostComponent.RemoveCounters r | ObjectCount.Exactly n <- CountersFromPermanents.count r, shedding n == c -> Just n; _ -> Nothing)
          (Grammar.before "Remove " (Grammar.after (quantified (Number.counted "counter" "counters")) (" from " <> Reference.self)))
      shedding n = CostComponent.RemoveCounters CountersFromPermanents.MkCountersFromPermanents {CountersFromPermanents.count = ObjectCount.Exactly n, CountersFromPermanents.kind = WhichCounters.OfAnyKind, CountersFromPermanents.whichPermanent = Filter.IsSource, CountersFromPermanents.spread = CounterSpread.FromOne, CountersFromPermanents.partner = Nothing}
      -- "Remove any number of storage counters from ~", "remove all +1/+1 counters
      -- from ~".
      emptying (kind, (held, spread)) = CostComponent.RemoveCounters CountersFromPermanents.MkCountersFromPermanents {CountersFromPermanents.count = held, CountersFromPermanents.kind = WhichCounters.OfKind kind, CountersFromPermanents.whichPermanent = Filter.IsSource, CountersFromPermanents.spread = spread, CountersFromPermanents.partner = Nothing}
      emptied c = case c of
        CostComponent.RemoveCounters r | WhichCounters.OfKind kind <- CountersFromPermanents.kind r, CountersFromPermanents.whichPermanent r == Filter.IsSource -> Just (kind, (CountersFromPermanents.count r, CountersFromPermanents.spread r))
        _ -> Nothing
      many_ = Grammar.choice [Grammar.exactly "any number of " (ObjectCount.Exactly (CostAmount.Fixed 0), CounterSpread.FromAmongAtLeast), Grammar.exactly "one or more " (ObjectCount.Exactly (CostAmount.Fixed 1), CounterSpread.FromAmongAtLeast), Grammar.exactly "all " (ObjectCount.Every, CounterSpread.FromAmong)]
      -- "Remove two +1/+1 counters from among creatures you control".
      spread_ :: Grammar Component
      spread_ =
        Grammar.partial
          (\((kind, (held, spread)), f) -> Just (CostComponent.RemoveCounters CountersFromPermanents.MkCountersFromPermanents {CountersFromPermanents.count = held, CountersFromPermanents.kind = kind, CountersFromPermanents.whichPermanent = f, CountersFromPermanents.spread = spread, CountersFromPermanents.partner = Nothing}))
          ( \c -> case c of
              CostComponent.RemoveCounters r | Maybe.isNothing (CountersFromPermanents.partner r), CountersFromPermanents.whichPermanent r /= Filter.IsSource -> Just ((CountersFromPermanents.kind r, (CountersFromPermanents.count r, CountersFromPermanents.spread r)), CountersFromPermanents.whichPermanent r)
              _ -> Nothing
          )
          (Grammar.before "Remove " (Grammar.both spreading (Grammar.before " from among " (Noun.filtered (others (Noun.phrase Noun.Permanent Oracle.Filter.Plural))))))
      -- "Remove a +1/+1 counter from a creature you control", "remove a counter from
      -- another permanent you control".
      alone_ :: Grammar Component
      alone_ =
        Grammar.embed
          (\((kind, n), f) -> CostComponent.RemoveCounters CountersFromPermanents.MkCountersFromPermanents {CountersFromPermanents.count = ObjectCount.Exactly n, CountersFromPermanents.kind = kind, CountersFromPermanents.whichPermanent = f, CountersFromPermanents.spread = CounterSpread.FromOne, CountersFromPermanents.partner = Nothing})
          (\c -> case c of CostComponent.RemoveCounters r | ObjectCount.Exactly n <- CountersFromPermanents.count r, CountersFromPermanents.whichPermanent r /= Filter.IsSource -> Just ((CountersFromPermanents.kind r, n), CountersFromPermanents.whichPermanent r); _ -> Nothing)
          (Grammar.before "Remove " (Grammar.both (Grammar.after lone_ " from ") (articled Noun.Permanent)))
      -- CR 702.62b.
      timing :: Grammar Component
      timing =
        let either_ = Filter.Or [Filter.And [Filter.IsInZone Zone.Battlefield, Filter.HeldBy Holder.Controller (ControllerRelation.Related PlayerRelation.You)], Reference.suspendedOfYours]
         in Grammar.exactly "Remove a time counter from a permanent you control or suspended card you own" (CostComponent.RemoveCounters CountersFromPermanents.MkCountersFromPermanents {CountersFromPermanents.count = ObjectCount.Exactly (CostAmount.Fixed 1), CountersFromPermanents.kind = WhichCounters.OfKind CounterKind.Time, CountersFromPermanents.whichPermanent = either_, CountersFromPermanents.spread = CounterSpread.FromOne, CountersFromPermanents.partner = Just PermanentPartner.ExiledCards})
      lone_ =
        Grammar.choice
          [ Grammar.partial (\(n, kind) -> Just (WhichCounters.OfKind kind, n)) (\(which, n) -> case which of WhichCounters.OfKind kind -> Just (n, kind); WhichCounters.OfAnyKind -> Nothing) tallies,
            Grammar.partial (Just . (,) WhichCounters.OfAnyKind) (\(which, n) -> Monad.guard (which == WhichCounters.OfAnyKind) *> Just n) (quantified (Number.counted "counter" "counters"))
          ]
      exactly n = (ObjectCount.Exactly n, CounterSpread.FromAmong)
      exact (held, spread) = case held of
        ObjectCount.Exactly n | spread == CounterSpread.FromAmong -> Just n
        _ -> Nothing
      spreading =
        Grammar.choice
          [ Grammar.partial (\(n, kind) -> Just (WhichCounters.OfKind kind, exactly n)) (\(which, h) -> case which of WhichCounters.OfKind kind -> fmap (flip (,) kind) (exact h); _ -> Nothing) tallies,
            Grammar.partial (\n -> Just (WhichCounters.OfAnyKind, exactly n)) (\(which, h) -> case which of WhichCounters.OfAnyKind -> exact h; _ -> Nothing) (quantified (Number.counted "counter" "counters")),
            Grammar.partial (\(h, kind) -> Just (WhichCounters.OfKind kind, h)) (\(which, h) -> case which of WhichCounters.OfKind kind -> Just (h, kind); _ -> Nothing) (Grammar.both many_ (Grammar.after CounterWord.counterKind " counters"))
          ]
      granted slot = CostComponent.Sacrifice Sacrifice.MkSacrifice {Sacrifice.count = ObjectCount.Exactly (CostAmount.Fixed 1), Sacrifice.whichPermanents = Filter.IsBound slot, Sacrifice.differentIn = Set.empty}
      -- "Enchanted creature".
      lodging :: Grammar Noun.Conjunct
      lodging = Grammar.partial (const (Just attached)) (\f -> Monad.guard (f == attached) *> Just (ObjectRef.EachMatching Filter.IsHostOfSource)) Reference.host
      attached = Filter.HasAttached Filter.IsSource
      -- Braid of Fire's cumulative upkeep.
      types = ManaType.Colorless : fmap ManaType.Colored [minBound .. maxBound :: Color.Color]
      producing, giving :: Grammar Component
      producing = Grammar.embed CostComponent.AddMana (\c -> case c of CostComponent.AddMana t -> Just t; _ -> Nothing) (Grammar.before "Add " (Grammar.spelled (fmap (\t -> (Cost.braced (Cost.manaType t), t)) types)))
      giving = Grammar.embed CostComponent.GainControl (\c -> case c of CostComponent.GainControl f -> Just f; _ -> Nothing) (Grammar.before "Gain control of " (articled Noun.Permanent))
      -- "Exile any number of historic cards from your graveyard with total mana
      -- value 30 or greater".
      totalling :: Grammar Component
      totalling =
        Grammar.embed
          (\(f, (tally, n)) -> CostComponent.ExileCardsTotalling ExileCardsTotalling.MkExileCardsTotalling {ExileCardsTotalling.threshold = CostAmount.Fixed (Integer.toNaturalSaturating n), ExileCardsTotalling.comparison = Comparison.AtLeast, ExileCardsTotalling.fewest = 0, ExileCardsTotalling.tally = tally, ExileCardsTotalling.whichCards = f, ExileCardsTotalling.zone = Zone.Graveyard})
          (\c -> case c of CostComponent.ExileCardsTotalling x | CostAmount.Fixed n <- ExileCardsTotalling.threshold x -> Just (ExileCardsTotalling.whichCards x, (ExileCardsTotalling.tally x, toInteger n)); _ -> Nothing)
          (Grammar.before "Exile any number of " (Grammar.both (Noun.filtered (Noun.phrase Noun.Card Oracle.Filter.Plural)) (Grammar.before " from your graveyard with " amounting)))
      -- "Exile one or more other artifacts you control with total mana value X".
      reaching :: Grammar Component
      reaching =
        Grammar.embed
          (\f -> CostComponent.ExileCardsTotalling ExileCardsTotalling.MkExileCardsTotalling {ExileCardsTotalling.threshold = CostAmount.Announced Target.xSlot, ExileCardsTotalling.comparison = Comparison.Exactly, ExileCardsTotalling.fewest = 1, ExileCardsTotalling.tally = CardTally.ManaValue, ExileCardsTotalling.whichCards = f, ExileCardsTotalling.zone = Zone.Battlefield})
          (\c -> case c of CostComponent.ExileCardsTotalling x -> Just (ExileCardsTotalling.whichCards x); _ -> Nothing)
          (Grammar.before "Exile one or more " (Grammar.closed (Noun.filtered (others (Noun.phrase Noun.Permanent Oracle.Filter.Plural))) " with total mana value X"))
      amounting =
        Grammar.choice
          [ Grammar.partial (Just . (,) CardTally.ManaValue) (\(tally, n) -> Monad.guard (tally == CardTally.ManaValue) *> Just n) (Grammar.before "total mana value " (Grammar.after Grammar.digits " or greater")),
            Grammar.partial (\(n, color) -> Just (CardTally.ManaSymbolsOf color, n)) (\(tally, n) -> case tally of CardTally.ManaSymbolsOf color -> Just (n, color); _ -> Nothing) (Grammar.both (Grammar.after Number.several " or more ") (Grammar.after (Grammar.spelled (fmap (\c -> (Oracle.Filter.color c, c)) [minBound .. maxBound])) " mana symbols among their mana costs"))
          ]
      topping = CostComponent.MoveCardsFromHand MoveCardsFromHand.MkMoveCardsFromHand {MoveCardsFromHand.count = CostAmount.Fixed 1, MoveCardsFromHand.whichCards = Filter.And [], MoveCardsFromHand.destination = CostDestination.LibraryTop}
   in Grammar.choice
        ( [ Grammar.exactly "{T}" CostComponent.TapThis,
            producing,
            giving,
            timing,
            Grammar.exactly "Put a card from your hand on top of your library" topping,
            totalling,
            reaching,
            Grammar.exactly "{Q}" CostComponent.UntapThis,
            Grammar.exactly ("Sacrifice " <> Reference.self) CostComponent.SacrificeThis,
            Grammar.embed emptying emptied (Grammar.before "Remove " (Grammar.partial (\(n, kind) -> Just (kind, n)) (\(kind, n) -> Just (n, kind)) (Grammar.both many_ (Grammar.after CounterWord.counterKind (" counters from " <> Reference.self))))),
            spread_,
            alone_,
            Grammar.before "Sacrifice " (Grammar.embed granted (\c -> case c of CostComponent.Sacrifice s | Filter.IsBound slot <- Sacrifice.whichPermanents s -> Just slot; _ -> Nothing) Reference.granting),
            Grammar.before "Unattach " (Grammar.embed (CostComponent.Unattach . Filter.IsBound) (\c -> case c of CostComponent.Unattach (Filter.IsBound slot) -> Just slot; _ -> Nothing) Reference.granting),
            Grammar.embed CostComponent.PayLife (\c -> case c of CostComponent.PayLife a -> Just a; _ -> Nothing) (Grammar.before "Pay " (Grammar.after amount " life")),
            -- CR 903.4.
            Grammar.choice (fmap (\(words_, rounding) -> Grammar.exactly ("Pay half your life, rounded " <> words_) (CostComponent.PayComputedLife (ComputedLife.HalfLife rounding))) [("up", Rounding.Up), ("down", Rounding.Down)]),
            -- Of whoever may pay it.
            Scope.rarely (Grammar.exactly "Pay half their life, rounded up" (CostComponent.PayComputedLife (ComputedLife.HalfLife Rounding.Up))),
            Grammar.exactly "Pay life equal to the number of colors in your commanders' color identity" (CostComponent.PayComputedLife ComputedLife.CommanderColorCount),
            Grammar.embed (CostComponent.PayPlayerCounters PlayerCounterKind.Energy) (\c -> case c of CostComponent.PayPlayerCounters PlayerCounterKind.Energy a -> Just a; _ -> Nothing) (Grammar.before "Pay " energy),
            discards_ (discarding CardSelection.ByChoice) (Grammar.before "Discard " (numbered Noun.Card "")),
            -- Of whoever has discarded one.
            Scope.rarely (Grammar.exactly "Discard an additional card" (discarding CardSelection.ByChoice (CostAmount.Fixed 1, Filter.And []))),
            -- CR 201.2b.
            discards_ (apart . discarding CardSelection.ByChoice) (Grammar.before "Discard " (numbered Noun.Card " with different names")),
            discards_ (discarding CardSelection.AtRandom) (Grammar.before "Discard " (numbered Noun.Card " at random")),
            Grammar.exactly ("Discard " <> Reference.self) (CostComponent.DiscardThis DiscardCause.Ordinary),
            Grammar.exactly ("Reveal " <> Reference.self <> " from your hand") CostComponent.RevealThis,
            Grammar.exactly "Discard your hand" everything,
            Grammar.exactly ("Exert " <> Reference.self) CostComponent.ExertThis,
            Grammar.embed (sacrifice . (,) (CostAmount.Fixed 1)) (\c -> case c of CostComponent.Sacrifice s -> Just (Sacrifice.whichPermanents s); _ -> Nothing) (Grammar.before "Sacrifice " lodging),
            Grammar.embed (tapping . (,) (CostAmount.Fixed 1)) (\c -> case c of CostComponent.TapPermanents p -> Just (TapPermanents.whichPermanents p); _ -> Nothing) (Grammar.before "Tap " lodging),
            Grammar.partial (Just . sacrifice) sacrificed (Grammar.before "Sacrifice " (Grammar.choice [numbered Noun.Permanent "", whichever sacrificeCount Noun.Permanent "", Scope.rarely (Grammar.after one " of their choice")])),
            -- Written only, for a description whose "you control" was printed
            -- (Ruthless Technomancer).
            Grammar.partial (const Nothing) sacrificedOwn (Grammar.before "Sacrifice " (numbered Noun.Permanent "")),
            Grammar.exactly ("Exile " <> Reference.self) (leaving Zone.Battlefield),
            Grammar.exactly ("Exile " <> Reference.self <> " from your graveyard") (leaving Zone.Graveyard),
            Grammar.exactly ("Exile " <> Reference.self <> " from your hand") (leaving Zone.Hand),
            Grammar.exactly ("Return " <> Reference.self <> " to its owner's hand") CostComponent.ReturnThis,
            Grammar.embed (exhuming PlayerRelation.You Nothing) exhumed (Grammar.admitting (const (not . Foldable.any targeted . Noun.conjuncts . snd)) (Grammar.before "Exile " (Grammar.choice [numbered Noun.Card " from your graveyard", whichever exiledCount Noun.Card " from your graveyard"]))),
            -- Of a card that leaves the graveyard to be cast, as escape's do.
            Grammar.embed (exhuming PlayerRelation.You Nothing) exhumed (Grammar.admitting (\s _ -> not (Scope.permanent s)) (Grammar.before "Exile " (Grammar.both (Grammar.after several " other ") (Grammar.after (Noun.filtered (Noun.phrase Noun.Card Oracle.Filter.Plural)) " from your graveyard")))),
            Grammar.embed burying exhumed (Grammar.before "Put " (many Noun.Card " from your graveyard on the bottom of your library")),
            Grammar.embed (exhuming PlayerRelation.AnyPlayer Nothing) exhumed (Grammar.before "Exile " (lone Noun.Card " from a graveyard")),
            Grammar.embed (exhuming PlayerRelation.AnyPlayer (Just Trait.Owner)) exhumed (Grammar.before "Exile " (many Noun.Card " from a single graveyard")),
            Grammar.embed fromHand (\c -> case c of CostComponent.MoveCardsFromHand m -> Just (MoveCardsFromHand.count m, MoveCardsFromHand.whichCards m); _ -> Nothing) (Grammar.before "Exile " (Grammar.choice [numbered Noun.Card " from your hand", whichever exiledCount Noun.Card " from your hand"])),
            Grammar.embed CostComponent.PutExiledIntoGraveyard (\c -> case c of CostComponent.PutExiledIntoGraveyard f -> Just f; _ -> Nothing) (Grammar.before "Put a " (Grammar.after (Exiled.described Oracle.Filter.Singular) " into its owner's graveyard")),
            Grammar.embed exiling (\c -> case c of CostComponent.ExilePermanents e -> Just (ExilePermanents.count e, ExilePermanents.whichPermanents e); _ -> Nothing) (Grammar.before "Exile " (certain (numbered Noun.Permanent ""))),
            Grammar.embed revealing (\c -> case c of CostComponent.RevealCardsFromHand h | ObjectCount.Exactly n <- CardsFromHand.count h -> Just (n, CardsFromHand.whichCards h); _ -> Nothing) (Grammar.before "Reveal " (Grammar.choice [numbered Noun.Card " from your hand", Scope.rarely (numbered Noun.Card " in your hand")])),
            Grammar.embed revealingAlike (\c -> case c of CostComponent.RevealCardsFromHand h | ObjectCount.Exactly n <- CardsFromHand.count h -> Just ((n, CardsFromHand.whichCards h), CardsFromHand.sharing h); _ -> Nothing) (Grammar.before "Reveal " (alikeIn Noun.Card " from your hand")),
            Grammar.embed returning (\c -> case c of CostComponent.ReturnPermanents p | ReturnPermanents.into p == Zone.Hand -> Just (ReturnPermanents.count p, ReturnPermanents.whichPermanents p); _ -> Nothing) (Grammar.before "Return " (Grammar.choice [lone Noun.Permanent " to its owner's hand", many Noun.Permanent " to their owner's hand"])),
            Grammar.embed tapping (\c -> case c of CostComponent.TapPermanents p -> Just (TapPermanents.count p, TapPermanents.whichPermanents p); _ -> Nothing) (Grammar.before "Tap " (Grammar.choice [numbered Noun.Permanent "", whichever tappedCount Noun.Permanent ""])),
            Grammar.embed tappingAlike (\c -> case c of CostComponent.TapPermanents p -> Just ((TapPermanents.count p, TapPermanents.whichPermanents p), TapPermanents.sharing p); _ -> Nothing) (Grammar.before "Tap " (alikeIn Noun.Permanent "")),
            Grammar.embed beholding (\c -> case c of CostComponent.Behold b -> Just (Behold.count b, Behold.whichObjects b); _ -> Nothing) (Grammar.before "Behold " (certain (numbered Noun.Permanent ""))),
            Grammar.embed CostComponent.BeholdAndExile (\c -> case c of CostComponent.BeholdAndExile f -> Just f; _ -> Nothing) (Grammar.before "Behold " (Grammar.after (articled Noun.Permanent) " and exile it")),
            Grammar.embed blighting (\c -> case c of CostComponent.Blight b -> Just (BlightCost.amount b); _ -> Nothing) (Grammar.before "Blight " amount),
            Grammar.embed placing (\c -> case c of CostComponent.Blight b -> fmap (\p -> ((BlightCost.amount b, ChosenCounters.kind p), ChosenCounters.whichPermanent p)) (BlightCost.plain b); _ -> Nothing) (Grammar.before "Put " (Grammar.both (Grammar.after tallies " on ") (articled Noun.Permanent))),
            Grammar.embed gaining (\c -> case c of CostComponent.PutCountersOnThis p -> Just (CountersOnThis.count p, CountersOnThis.kind p); _ -> Nothing) (Grammar.before "Put " (Grammar.after tallies (" on " <> Reference.self))),
            Grammar.embed (CostComponent.CollectEvidence CostRole.Additional) (\c -> case c of CostComponent.CollectEvidence _ n -> Just n; _ -> Nothing) (Grammar.before "Collect evidence " amount),
            Grammar.exactly "Forage" (CostComponent.Forage (Filter.And [])),
            Grammar.embed (milling Zone.Graveyard) milled (Grammar.before "Mill " (count (Number.counted "card" "cards"))),
            Grammar.exactly "Exile the top card of your library" (milling Zone.Exile 1),
            Grammar.embed (milling Zone.Exile) milled (Grammar.before "Exile the top " (Grammar.after (Grammar.partial known (Just . CostAmount.Fixed) several) " cards of your library"))
          ]
            <> [unkinded]
            <> fmap removal CounterWord.counterKinds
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
              rest <- foldMap (\a -> Attempt.strip (Text.pack a) t) ["an ", "a "]
              Grammar.parse phrase s rest,
            Grammar.render = \s fs -> fmap (\(t, after) -> (Text.unwords [indefinite t, t], after)) (Grammar.render phrase s fs)
          }
   in Noun.filtered (Grammar.choice [Grammar.before "another " (Reference.other phrase), article])

-- | "A" or "an", by the letter after it.
indefinite :: Text.Text -> Text.Text
indefinite t = Text.pack (if Foldable.any (\v -> Text.isPrefixOf (Text.pack v) (Text.toLower t)) ["a", "e", "i", "o", "u"] then "an" else "a")
