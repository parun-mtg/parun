{-# LANGUAGE Safe #-}

-- Descriptions of objects as noun phrases: "nonblack creature you control",
-- "artifacts and enchantments" (CR 109). A phrase is read as the conjuncts of a
-- 'Filter.Filter' in the order the words give them.
module Parun.Oracle.Syntax.Noun where

import qualified Control.Monad as Monad
import qualified Data.Char as Char
import qualified Data.Containers.ListUtils as ListUtils
import qualified Data.Foldable as Foldable
import qualified Data.List as List
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified Parun.Oracle.Filter as Oracle.Filter
import qualified Parun.Oracle.Keyword as Oracle.Keyword
import qualified Parun.Oracle.Prose as Prose
import qualified Parun.Oracle.Syntax.Attempt as Attempt
import qualified Parun.Oracle.Syntax.CounterWord as CounterWord
import qualified Parun.Oracle.Syntax.Engaged as Engaged
import qualified Parun.Oracle.Syntax.Grammar as Grammar
import qualified Parun.Oracle.Syntax.Number as Number
import qualified Parun.Oracle.Syntax.Past as Past
import qualified Parun.Oracle.Syntax.PhraseBook as PhraseBook
import qualified Parun.Oracle.Syntax.Scope as Scope
import qualified Parun.Oracle.Target as Target
import qualified Parun.Oracle.Trigger as Trigger
import qualified Parun.Types.AbilityTrait as AbilityTrait
import qualified Parun.Types.AgainstSlot as AgainstSlot
import qualified Parun.Types.Aggregation as Aggregation
import qualified Parun.Types.Anchor as Anchor
import qualified Parun.Types.AnchorPool as AnchorPool
import qualified Parun.Types.AttackWindow as AttackWindow
import qualified Parun.Types.BlockRoads as BlockRoads
import qualified Parun.Types.BlockStatus as BlockStatus
import qualified Parun.Types.BoundMeasure as BoundMeasure
import qualified Parun.Types.BoundReading as BoundReading
import qualified Parun.Types.CandidateScope as CandidateScope
import qualified Parun.Types.CardName as CardName
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.ChoiceOrdinal as ChoiceOrdinal
import qualified Parun.Types.ChoiceReading as ChoiceReading
import qualified Parun.Types.Color as Color
import qualified Parun.Types.Comparison as Comparison
import qualified Parun.Types.ControllerRelation as ControllerRelation
import qualified Parun.Types.Count as Count
import qualified Parun.Types.CounterKind as CounterKind
import qualified Parun.Types.Crown as Crown
import qualified Parun.Types.DeclaredRole as DeclaredRole
import qualified Parun.Types.Designation as Designation
import qualified Parun.Types.EnteredZone as EnteredZone
import qualified Parun.Types.EntryWindow as EntryWindow
import qualified Parun.Types.ExiledPile as ExiledPile
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.FilterPerspective as FilterPerspective
import qualified Parun.Types.GroupQuantifier as GroupQuantifier
import qualified Parun.Types.Holder as Holder
import qualified Parun.Types.Hop as Hop
import qualified Parun.Types.InZone as InZone
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.KeywordFamily as KeywordFamily
import qualified Parun.Types.Layout as Layout
import qualified Parun.Types.LetterPlace as LetterPlace
import qualified Parun.Types.ListedSubtype as ListedSubtype
import qualified Parun.Types.ListedSupertype as ListedSupertype
import qualified Parun.Types.ManaSymbolKind as ManaSymbolKind
import qualified Parun.Types.Measure as Measure
import qualified Parun.Types.Measures as Measures
import qualified Parun.Types.NameChooser as NameChooser
import qualified Parun.Types.Neighbor as Neighbor
import qualified Parun.Types.Operand as Operand
import qualified Parun.Types.OtherCandidates as OtherCandidates
import qualified Parun.Types.Parity as Parity
import qualified Parun.Types.ParityOperand as ParityOperand
import qualified Parun.Types.PlayerCounterTally as PlayerCounterTally
import qualified Parun.Types.PlayerMeasure as PlayerMeasure
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.PlayerRole as PlayerRole
import qualified Parun.Types.PrintedFact as PrintedFact
import qualified Parun.Types.PrintingBorder as PrintingBorder
import qualified Parun.Types.PrintingMark as PrintingMark
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.Scope as Scope.Type
import qualified Parun.Types.SeatSide as SeatSide
import qualified Parun.Types.SelfInclusion as SelfInclusion
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.SoleDesignation as SoleDesignation
import qualified Parun.Types.SourcePlayer as SourcePlayer
import qualified Parun.Types.StickerKind as StickerKind
import qualified Parun.Types.Subtype as Subtype
import qualified Parun.Types.SubtypeFamily as SubtypeFamily
import qualified Parun.Types.Supertype as Supertype
import qualified Parun.Types.Ties as Ties
import qualified Parun.Types.Trait as Trait
import qualified Parun.Types.Zone as Zone

type Conjunct = Filter.Filter Keyword.Keyword

-- | What kind of object a phrase is about, which gives the noun that adds no
-- conjunct of its own: "permanent", "spell" (CR 109.2).
data Kind
  = Permanent
  | Spell
  | Card
  | -- | What deals damage (CR 120.1), in any zone.
    Source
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

-- | A description that measures nothing against the source.
workedOut :: Grammar.Grammar s Conjunct -> Grammar.Grammar s Conjunct
workedOut =
  let asks f = case f of
        Filter.Measures (Measures.MkMeasures _ _ (Operand.OfSource _)) -> True
        _ -> False
   in Grammar.admitting (const (not . Foldable.any asks . conjuncts))

-- | A phrase as one filter.
filtered :: Grammar.Grammar s [Conjunct] -> Grammar.Grammar s Conjunct
filtered = Grammar.partial (Just . conjunction) (Just . conjuncts)

-- | The whole phrase after any determiner. "Other" is the caller's, since a
-- determiner may swallow it ("another"). The conjuncts are rendered whatever
-- order they are held in, and refused if any has no words.
phrase :: Kind -> Oracle.Filter.Number -> Grammar.Grammar Scope.Scope [Conjunct]
phrase kind number =
  let phrasings = Grammar.both (Grammar.both adjectives (nouns kind number)) (qualifiers kind number)
      sorted as ns = (List.sortOn rank as, List.sortOn nounRank ns)
      -- Oracle text also has "nonwhite attacking" and "nontoken legendary".
      arranged rare (as, ns) = fmap (\each -> (each, ns)) (ListUtils.nubOrd (as : (Monad.guard rare *> [reverse as])))
      split s fs =
        let -- A list of nouns takes its colours after it.
            after f = kind == Permanent && hues f && Foldable.any Oracle.Filter.isDisjunction (filter (not . hues) (filter (Maybe.isNothing . rank) fs))
            (as, others) = List.partition (\f -> Maybe.isJust (rank f) && not (after f)) fs
            (qs, ns) = List.partition isQualifier others
            orders bs ms rs =
              let (held, rest) = List.partition isHeld rs
               in Monad.guard (coherent kind bs ms rs) *> ((,) <$> arranged rare (sorted bs ms) <*> ListUtils.nubOrd [rs, held <> rest, rest <> held])
            -- "Creature that's a Wolf or a Werewolf", past another noun.
            (choices, plainly) = List.partition Oracle.Filter.isDisjunction ns
            -- "Red creature that's attacking or blocking", "spell that's white or blue".
            rare = Maybe.isJust (Scope.wanted s)
            (following, leading) = List.partition Oracle.Filter.isDisjunction as
         in orders as ns qs
              <> (Monad.guard (not (Foldable.null choices)) *> orders as plainly (choices <> qs))
              <> (Monad.guard rare *> following >>= \f -> orders (List.delete f following <> leading) ns (f : qs))
              -- "Creatures you control that are enchanted".
              <> (Monad.guard (rare && Foldable.elem enchanted as) *> orders (List.delete enchanted as) ns (enchanted : qs))
              -- "All creatures except for commanders".
              <> (Monad.guard (Foldable.any Oracle.Filter.isDisjunction ns || Foldable.any (Text.isInfixOf (Text.pack " except for ")) (Scope.wanted s)) *> filter isExcepted as >>= \f -> orders (List.delete f as) ns (qs <> [f]))
      -- Whatever order the text has, so that the same words come of either.
      whole ((as, ns), qs) =
        let moved = if Foldable.any Oracle.Filter.isDisjunction ns then [] else filter (Maybe.isJust . rank) qs
            others = filter (\q -> Foldable.notElem q moved) qs
            -- "Permanents that are creatures and/or Vehicles".
            (choices, plainly) = if Foldable.null ns then List.partition Oracle.Filter.isDisjunction others else ([], others)
            -- "A creature other than ~" is "another creature".
            (itself, final) = List.partition (== Filter.Not Filter.IsSource) plainly
         in Monad.guard (coherent kind as ns qs) *> Just (itself <> uncurry (<>) (sorted (as <> moved) (ns <> choices)) <> final)
      plain =
        Grammar.MkGrammar
          { Grammar.opens = Grammar.opens phrasings,
            Grammar.parse = Grammar.parse (Grammar.partial whole (const Nothing) phrasings),
            Grammar.render = \s fs -> Foldable.concatMap (Grammar.render phrasings s) (split s fs)
          }
   in Grammar.choice [plain, union kind number, mixed kind number, foremost kind plain, sized plain]

-- | "1/1 creature", of both its power and its toughness (CR 208.1).
sized :: Grammar.Grammar Scope.Scope [Conjunct] -> Grammar.Grammar Scope.Scope [Conjunct]
sized plain =
  let is m = Filter.Measures . Measures.MkMeasures m Comparison.Exactly . Operand.Literal
      sides (p, t) = [is Measure.Power p, is Measure.Toughness t]
      measuring m f = case f of
        Filter.Measures (Measures.MkMeasures n Comparison.Exactly (Operand.Literal k)) | m == n -> Just k
        _ -> Nothing
      match fs = do
        p <- Maybe.listToMaybe (Maybe.mapMaybe (measuring Measure.Power) fs)
        t <- Maybe.listToMaybe (Maybe.mapMaybe (measuring Measure.Toughness) fs)
        Just ((p, t), fs List.\\ sides (p, t))
   in Grammar.partial (\(size, fs) -> Just (fs <> sides size)) match (Grammar.both (Grammar.both Grammar.digits (Grammar.before "/" (Grammar.after Grammar.digits " "))) plain)

-- | "Tapped artifact, creature, and land you control", "instant and sorcery card",
-- as only a count of each puts it.
together :: Kind -> Grammar.Grammar Scope.Scope [Conjunct]
together kind =
  let make ((as, ns), qs) = Monad.guard (Foldable.length ns > 1 && coherent kind as [Filter.Or ns] qs) *> Just (as <> [Filter.Or ns] <> qs)
      match fs = case List.partition (Maybe.isJust . rank) fs of
        (as, Filter.Or ns : qs) | Foldable.length ns > 1 -> Just ((as, ns), qs)
        _ -> Nothing
      noun = if kind == Permanent then "" else " " <> Text.unpack (kindWord kind Oracle.Filter.Singular)
   in Grammar.partial make match (Grammar.both (Grammar.both adjectives (Grammar.after (Grammar.listed "and" singularWord) noun)) (qualifiers kind Oracle.Filter.Singular))

-- | Descriptions any of which will do: "land or nonblack creature", "basic land
-- card or Gate card", with whose they are said once. What only a creature can
-- have is of the last alone: "artifact, enchantment, or creature with flying".
union :: Kind -> Oracle.Filter.Number -> Grammar.Grammar Scope.Scope [Conjunct]
union kind number =
  let -- "Nontoken artifact creature or Vehicle" is a nontoken either way.
      nontoken = Filter.Not Filter.IsToken
      part =
        Grammar.partial
          (\(as, ns) -> Monad.guard (not (Foldable.null ns) && coherent kind as ns []) *> Just (conjunction (List.sortOn rank as <> List.sortOn nounRank ns)))
          (\f -> let (as, ns) = List.partition (Maybe.isJust . rank) (conjuncts f) in Just (List.sortOn rank as, List.sortOn nounRank ns))
          (Grammar.both adjectives (nouns kind number))
      described f = kind == Permanent && Foldable.any (Maybe.isJust . rank) (conjuncts f)
      -- An adjective before the first alone may be meant of them all, but not
      -- where each has its own "card".
      sound fs = Foldable.length fs > 1 && not (trailing fs) && Foldable.any ((> 1) . Foldable.length . conjuncts) fs && (Foldable.all described fs || not (Foldable.any described (take 1 fs)) || repeated fs)
      -- "Enchanted creature or enchantment creature", which would otherwise be a
      -- creature twice over.
      repeated fs = case fs of
        [a, b] -> Foldable.elem enchanted (conjuncts a) && Foldable.length (conjuncts b) == 2 && Foldable.all (\f -> Foldable.elem f (conjuncts b)) (List.delete enchanted (conjuncts a))
        _ -> False
      -- "Elf or Soldier creature" is a creature either way.
      trailing fs = case List.unsnoc fs of
        Just (front, Filter.And gs) -> kind == Permanent && not (Foldable.any isBodily gs) && Foldable.all (\f -> case f of Filter.HasSubtype _ -> True; _ -> False) front
        _ -> False
      conjunctions = case number of
        Oracle.Filter.Singular -> ["or", "or a", "or an"]
        Oracle.Filter.Plural -> ["and", "or"]
      -- "Walls and/or creatures with flying".
      either_ = Monad.guard (number == Oracle.Filter.Plural) *> ["and/or"]
      creature = Filter.HasCardType CardType.Creature
      -- Whether these are the last one's, a creature where no other is.
      lone gs = case List.unsnoc gs of
        Just (front, final) -> kind == Permanent && Foldable.elem creature (conjuncts final) && not (Foldable.any (Foldable.elem creature . conjuncts) front)
        Nothing -> False
      onLast own gs = case List.unsnoc gs of
        Just (front, final) -> front <> [conjunction (conjuncts final <> own)]
        Nothing -> gs
      whole (gs, rs) =
        let shared = Monad.guard (Foldable.elem nontoken (foldMap conjuncts (take 1 gs))) *> [nontoken]
            (own, qs) = List.partition isBodily rs
            fs = onLast own (fmap (conjunction . filter (\f -> Foldable.notElem f shared) . conjuncts) gs)
         in Monad.guard (Foldable.length gs > 1 && sound fs && Foldable.all isHeld qs && (Foldable.null own || lone gs)) *> Just (shared <> [Filter.Or fs] <> qs)
      match cs = case List.partition Oracle.Filter.isDisjunction cs of
        ([Filter.Or (f : fs)], others)
          | (shared, qs) <- List.partition (== nontoken) others,
            sound (f : fs),
            Foldable.all isHeld qs,
            own <- foldMap (filter isBodily . conjuncts . snd) (List.unsnoc fs),
            gs <- fmap (\g -> if Foldable.null own then g else conjunction (filter (not . isBodily) (conjuncts g))) fs,
            Foldable.null own || lone (f : gs) ->
              Just (conjunction (shared <> conjuncts f) : gs, own <> qs)
        _ -> Nothing
      owning :: [Conjunct] -> Bool
      owning = Foldable.any (\f -> case f of Filter.Or gs -> Foldable.any (Foldable.any isBodily . conjuncts) gs; _ -> False)
      joined joints = Grammar.partial whole match (Grammar.both (Grammar.listedBy joints part) (qualifiers kind number))
   in Grammar.choice
        [ Grammar.whereSaid (fmap (\w -> " " <> w <> " ") conjunctions) (joined conjunctions),
          Grammar.whereSaid [" and/or "] (Grammar.admitting (const owning) (joined either_)),
          -- "Basic land cards and/or Gate cards", "each artifact creature and/or
          -- Vehicle".
          Scope.rarely (Grammar.admitting (\_ _ -> kind == Card || number == Oracle.Filter.Singular) (Grammar.whereSaid [" and/or "] (joined ["and/or"])))
        ]

-- | Whether only a creature is said to be so: "with flying", "with power 4 or
-- greater".
isBodily :: Conjunct -> Bool
isBodily f = case f of
  Filter.HasKeyword _ -> True
  Filter.Not (Filter.HasKeyword _) -> True
  Filter.Measures m -> Foldable.elem (Measures.measure m) [Measure.Power, Measure.Toughness]
  _ -> False

-- | One of several qualities, some said by an adjective, of the noun after them:
-- "blue or artifact card", "basic, Sphere, or Locus land card", "artifact or
-- non-Aura enchantment card". An adjective before a noun in the list is of that
-- noun alone, and only where no adjective stands bare or it would open the list.
mixed :: Kind -> Oracle.Filter.Number -> Grammar.Grammar Scope.Scope [Conjunct]
mixed kind number =
  let joints = case number of
        Oracle.Filter.Singular -> ["or", "and/or"]
        Oracle.Filter.Plural -> ["and", "and/or", "or"]
      isBare = Maybe.isJust . rank
      described = Grammar.partial (\(as, n) -> Just (conjunction (List.sortOn rank as <> [n]))) (\f -> case List.partition isBare (conjuncts f) of (as, [n]) -> Just (List.sortOn rank as, n); _ -> Nothing) (Grammar.both adjectives singularWord)
      items = Grammar.listedBy joints (Grammar.choice [adjective, described])
      sound fs = case fs of
        f : _ : _
          | Foldable.any compound fs -> kind /= Permanent && not (compound f) && not (Foldable.any isBare fs)
          | otherwise -> Foldable.any isBare fs && Maybe.isNothing (rank (Filter.Or fs))
        _ -> False
      compound f = Foldable.length (conjuncts f) > 1
      -- "Legendary or artifact creature card": a noun they share besides, where an
      -- adjective opens the list and so has no other.
      -- "Merfolk and playtest creature": each is a creature either way.
      telling fs ns = Foldable.null ns || Foldable.all isBare (take 1 fs) || (ns == [Filter.HasCardType CardType.Creature] && Foldable.elem playtest fs)
      final = case kind of
        Permanent -> Grammar.before " " (Grammar.only (nounWord number))
        _ -> Grammar.choice [Grammar.exactly (" " <> word_) [], Grammar.before " " (Grammar.after (Grammar.only singularWord) (" " <> word_))]
      word_ = Text.unpack (kindWord kind number)
      make ((fs, ns), qs) = Monad.guard (sound fs && telling fs ns && coherent kind [] [Filter.Or fs] qs) *> Just (Filter.Or fs : ns <> qs)
      match cs = case List.partition (\f -> case f of Filter.Or fs -> sound fs; _ -> False) cs of
        ([Filter.Or fs], others) | (qs, ns) <- List.partition isQualifier others -> Just ((fs, ns), qs)
        _ -> Nothing
   in Grammar.whereSaid (fmap (\w -> " " <> w <> " ") joints) (Grammar.partial make (Monad.mfilter (Maybe.isJust . make) . match) (Grammar.both (Grammar.both items final) (qualifiers kind number)))

-- | A word qualifying a list of nouns may qualify all of them or the nearest
-- one ("artifact or creature with flying"), so a list takes only those every
-- noun in it shares. Two measures are joined in ways not read yet.
coherent :: Kind -> [Conjunct] -> [Conjunct] -> [Conjunct] -> Bool
coherent kind as ns qs =
  let -- "Tapped artifacts, creatures, and lands" are all tapped, and "a basic
      -- Island or Swamp card" is basic either way. "Nontoken artifact or creature"
      -- is no token either way.
      kindred = Foldable.all (\n -> case n of Filter.Or fs -> Foldable.all (\f -> case f of Filter.HasSubtype _ -> True; _ -> False) fs; _ -> True) ns
      -- "White instant or sorcery spell": the noun they share follows them.
      distributed f = kindred || kind /= Permanent || Foldable.elem f [Filter.IsTapped, Filter.Not Filter.IsTapped, Filter.Not Filter.IsToken]
      shared f = case f of
        _ | isHeld f -> True
        Filter.Not Filter.IsSource -> True
        Filter.Not (Filter.HasAttached Filter.IsSource) -> True
        Filter.HeldByBound Holder.Controller _ -> True
        Filter.Measures m -> Measures.measure m == Measure.ManaValue
        Filter.PaidWithManaFromSource -> True
        -- "A creature or planeswalker an opponent controls with a bounty counter on
        -- it": what follows whose they are is of both.
        Filter.HasCounters {} -> Foldable.any isHeld (takeWhile (/= f) qs)
        Filter.Or _ -> hues f || Maybe.isJust (eitherHeld f)
        -- "Artifact and creature spells of the chosen color", as above.
        _ | isChosen f -> kind /= Permanent
        -- "Aura and Equipment attached to it", of kinds that both are.
        _ | isAttached f -> kindred
        _ | Past.isPast f || isExcepted f -> True
        -- "An instant or sorcery card with the same name as ...": the noun
        -- they share follows them.
        _ | Maybe.isJust (nameless f) -> kind /= Permanent
        _ -> f == Filter.Or [Filter.IsAttacking Nothing, Filter.IsBlocking Nothing]
      measures f = case f of
        -- How many colors is no measure of the other's, and a base toughness is
        -- said with its power alone.
        Filter.Measures m -> Foldable.notElem (Measures.measure m) [Measure.ColorCount, Measure.BaseToughness]
        _ -> False
   in Foldable.length (filter measures qs) < 2 && not (Foldable.any Oracle.Filter.isDisjunction ns) || (Foldable.all distributed as && Foldable.all shared qs)

-- | Where an adjective stands among others, or nothing for a conjunct that is no
-- adjective: "tapped", then colours, then the "non-" ones, colours last.
rank :: Conjunct -> Maybe Int
rank f
  | hues f = Just (Foldable.length adjectiveWords)
  | otherwise = Map.lookup f adjectiveRanks

adjectiveRanks :: Map.Map Conjunct Int
adjectiveRanks = Map.fromListWith min (zip (fmap snd adjectiveWords) [0 ..])

-- | Whether a conjunct is one colour or another.
hues :: Conjunct -> Bool
hues f = case f of
  Filter.Or fs -> Foldable.length fs > 1 && Foldable.all (\g -> case g of Filter.HasColor _ -> True; _ -> False) fs
  _ -> False

hue :: Grammar.Grammar s Conjunct
hue = Grammar.spelled (fmap (\c -> (Oracle.Filter.color c, Filter.HasColor c)) Color.five)

-- | "White or blue", "white and/or blue".
colored :: Grammar.Grammar s Conjunct
colored =
  let several joints = Grammar.partial (\fs -> if Foldable.length fs > 1 then Just (Filter.Or fs) else Nothing) (\f -> case f of Filter.Or fs | hues f -> Just fs; _ -> Nothing) (Grammar.listedBy joints hue)
   in several ["or", "and/or"]

adjectiveWords :: [(Text.Text, Conjunct)]
adjectiveWords =
  let non = (Text.pack "non" <>)
   in [ (Text.pack "attacking or blocking", Filter.Or [Filter.IsAttacking Nothing, Filter.IsBlocking Nothing]),
        (Text.pack "attacking", Filter.IsAttacking Nothing),
        (Text.pack "nonattacking", Filter.Not (Filter.IsAttacking Nothing)),
        (Text.pack "blocking", Filter.IsBlocking Nothing),
        -- CR 509.1h.
        (Text.pack "unblocked", Filter.HasBlockStatus BlockStatus.Unblocked),
        (Text.pack "blocked", Filter.HasBlockStatus BlockStatus.Blocked),
        (Text.pack "untapped", Filter.Not Filter.IsTapped),
        (Text.pack "tapped", Filter.IsTapped),
        -- CR 701.15b.
        (Text.pack "goaded", Filter.IsGoaded),
        -- CR 701.60a.
        (Text.pack "suspected", Filter.HasDesignation Designation.Suspected),
        -- CR 702.112b.
        (Text.pack "renowned", Filter.HasDesignation Designation.Renowned),
        -- CR 700.6.
        (Text.pack "historic", Oracle.Filter.historicFilter),
        (Text.pack "party", Oracle.Filter.partyFilter),
        -- CR 708.2.
        (Text.pack "face-down", Filter.IsFaceDown),
        -- CR 123.4.
        (Text.pack "stickered", Filter.Stickered),
        -- Treacherous Trapezist's reminder text.
        (Text.pack "alliterative", Filter.NameAlliterates),
        (Text.pack "silver-bordered or acorn", Filter.Or [bordered PrintingBorder.MkSilver, Filter.Printed (PrintedFact.Marked PrintingMark.Acorn)]),
        (Text.pack "silver-bordered", bordered PrintingBorder.MkSilver),
        (Text.pack "black-bordered", bordered PrintingBorder.MkBlack),
        (Text.pack "white-bordered", bordered PrintingBorder.MkWhite)
      ]
        <> fmap (\s -> (Oracle.Filter.supertype s, Filter.HasSupertype s)) Supertype.every
        <> fmap (\s -> (non (Oracle.Filter.supertype s), Filter.Not (Filter.HasSupertype s))) Supertype.every
        <> [(Text.pack "playtest", playtest)]
        <> [(Text.pack "nontoken", Filter.Not Filter.IsToken), (Text.pack "noncommander", Filter.Not Filter.IsCommander), (Text.pack "non-outlaw", Filter.Not Oracle.Filter.outlawFilter)]
        <> fmap (\c -> (Oracle.Filter.color c, Filter.HasColor c)) Color.five
        -- CR 105.2.
        <> [(Text.pack "colorless", colorCount Comparison.Exactly 0), (Text.pack "monocolored", colorCount Comparison.Exactly 1), (Text.pack "multicolored", colorCount Comparison.AtLeast 2)]
        <> fmap (\t -> (non (Oracle.Filter.cardType Oracle.Filter.Singular t), Filter.Not (Filter.HasCardType t))) [minBound .. maxBound]
        -- CR 301.5a, CR 303.4b, CR 700.9.
        <> [(Text.pack "enchanted", enchanted), (Text.pack "equipped", Filter.HasAttached (Filter.HasSubtype (Subtype.Listed ListedSubtype.Equipment))), (Text.pack "modified", Oracle.Filter.modifiedFilter), (Text.pack "transformed", Filter.Transformed)]
        <> fmap (\s -> (Text.pack "non-" <> Subtype.subtypeWord s, Filter.Not (Filter.HasSubtype s))) Subtype.everyWorded
        <> fmap (\c -> (non (Oracle.Filter.color c), Filter.Not (Filter.HasColor c))) Color.five

-- | Whether its printing has this border.
bordered :: PrintingBorder.PrintingBorder -> Conjunct
bordered = Filter.Printed . PrintedFact.Bordered

-- | Whether its printing is a playtest card.
playtest :: Conjunct
playtest = Filter.Printed (PrintedFact.Marked PrintingMark.Playtest)

-- | Whether it is said of the card a spell is cast from, and not of the spell:
-- "whenever you cast a playtest card".
ofCard :: Conjunct -> Bool
ofCard = Foldable.elem playtest . conjuncts

-- | CR 207.2: "reminder text", "flavor text", its printing's own.
written :: Grammar.Grammar s Conjunct
written = Grammar.choice (fmap (\(w, mark) -> Grammar.exactly w (Filter.Printed (PrintedFact.Marked mark))) [("flavor text", PrintingMark.FlavorText), ("reminder text", PrintingMark.ReminderText)])

-- | Whether an Aura is attached (CR 303.4b).
enchanted :: Conjunct
enchanted = Filter.HasAttached (Filter.HasSubtype (Subtype.Listed ListedSubtype.Aura))

-- | So many colors (CR 105.2).
colorCount :: Comparison.Comparison -> Integer -> Conjunct
colorCount comparison = Filter.Measures . Measures.MkMeasures Measure.ColorCount comparison . Operand.Literal

adjective :: Grammar.Grammar s Conjunct
adjective = Grammar.spelled adjectiveWords

-- | Adjectives, each with the space after it, two "non-" ones in a row with a
-- comma between: "nonartifact, nonblack ".
adjectives :: Grammar.Grammar s [Conjunct]
adjectives =
  let one = Grammar.choice [adjective, colored]
      negative f = case f of
        Filter.Not (Filter.HasColor _) -> True
        Filter.Not (Filter.HasCardType _) -> True
        Filter.Not (Filter.HasSubtype _) -> True
        Filter.Not (Filter.HasSupertype _) -> True
        Filter.Not Filter.IsToken -> True
        _ -> False
      gap a rest = if negative a && Foldable.any negative (take 1 rest) then ", " else " "
      -- The adjective is read once, whichever follows it.
      gaps = Grammar.choice [Grammar.exactly " " " ", Grammar.exactly ", " ", "]
      cons = Grammar.partial (\((a, literal), rest) -> Monad.guard (gap a rest == literal) *> Just (a : rest)) (fmap (\(a, rest) -> ((a, gap a rest), rest)) . List.uncons)
   in Grammar.choice [cons (Grammar.both (Grammar.both one gaps) adjectives), Grammar.partial (const (Just [])) (\as -> if Foldable.null as then Just () else Nothing) (Grammar.word "")]

-- | Where a noun stands among others: subtypes, then card types, "token" last.
nounRank :: Conjunct -> Int
nounRank f = case f of
  Filter.HasSubtype _ -> 0
  Filter.HasCardType CardType.Creature -> 2
  Filter.IsToken -> 3
  _ -> 1

-- | A noun that adds a conjunct, in the number given.
nounWord :: Oracle.Filter.Number -> Grammar.Grammar s Conjunct
nounWord number = case number of
  Oracle.Filter.Singular -> singularWord
  Oracle.Filter.Plural -> pluralWord

-- The two tables are constants, so that each is built once.
singularWord :: Grammar.Grammar s Conjunct
singularWord = nounsSpelled Oracle.Filter.Singular

pluralWord :: Grammar.Grammar s Conjunct
pluralWord = nounsSpelled Oracle.Filter.Plural

nounsSpelled :: Oracle.Filter.Number -> Grammar.Grammar s Conjunct
nounsSpelled number =
  let inflected t = case number of
        Oracle.Filter.Singular -> t
        Oracle.Filter.Plural -> Oracle.Filter.pluralOf t
   in Grammar.spelled
        ( fmap (\t -> (Oracle.Filter.cardType number t, Filter.HasCardType t)) [minBound .. maxBound]
            <> fmap (\s -> (inflected (Subtype.subtypeWord s), Filter.HasSubtype s)) Subtype.everyWorded
            <> [(inflected (Text.pack "token"), Filter.IsToken), (inflected (Text.pack "commander"), Filter.IsCommander), (inflected (Text.pack "outlaw"), Oracle.Filter.outlawFilter)]
        )

-- | A noun that is a subtype.
subtyped :: Oracle.Filter.Number -> Grammar.Grammar s Conjunct
subtyped number =
  let named f = case f of
        Filter.HasSubtype _ -> True
        _ -> False
   in Grammar.admitting (const named) (nounWord number)

-- | The words after an article: "a Wolf", "an artifact".
articled :: Grammar.Grammar s a -> Grammar.Grammar s a
articled g =
  Grammar.MkGrammar
    { Grammar.opens = Grammar.starting ["a "],
      Grammar.parse = \s t -> foldMap (\a -> Attempt.strip (Text.pack a) t >>= Grammar.parse g s) ["a ", "an "],
      Grammar.render = \s f -> fmap (\(t, after) -> (Prose.article t <> Text.pack " " <> t, after)) (Grammar.render g s f)
    }

-- | "Blocked or was blocked by a Zombie this turn", a creature put onto the
-- battlefield blocking being what one was blocked by (CR 509.3d).
fought :: Oracle.Filter.Number -> Grammar.Grammar Scope.Scope Conjunct
fought number =
  let was = case number of
        Oracle.Filter.Singular -> "was"
        Oracle.Filter.Plural -> "were"
      declared = Filter.DeclaredThisTurn AttackWindow.ThisTurn
      make f = Filter.Or [declared (DeclaredRole.Blocked (Just f)), declared (DeclaredRole.BlockedBy (Just (BlockRoads.AnyRoad, f)))]
      match g = case g of
        Filter.Or (Filter.DeclaredThisTurn _ (DeclaredRole.Blocked (Just f)) : _) -> Just f
        _ -> Nothing
   in Grammar.embed make match (Grammar.before ("blocked or " <> was <> " blocked by ") (Grammar.after (articled (filtered (phrase Permanent Oracle.Filter.Singular))) " this turn"))

-- | "A Wolf or a Werewolf", "an artifact, creature, or enchantment", "attacking
-- or blocking": one of several, after "that's".
eitherOf :: Oracle.Filter.Number -> Grammar.Grammar Scope.Scope Conjunct
eitherOf number =
  let several = Grammar.partial (\fs -> Monad.guard (Foldable.length fs > 1) *> Just (Filter.Or fs)) (\f -> case f of Filter.Or fs | Foldable.length fs > 1, Foldable.all simple fs, not (isPermanent fs) -> Just fs; _ -> Nothing)
      simple f = case f of
        Filter.HasSubtype _ -> True
        Filter.HasCardType _ -> True
        -- "Zombies and/or tokens" (On Wings of Gold).
        Filter.IsToken -> True
        _ -> False
      -- Five card types or more are "permanent" said at length (CR 110.4a).
      isPermanent fs = Foldable.length (filter (\f -> case f of Filter.HasCardType _ -> True; _ -> False) fs) > 4
      word = nounWord number
      fighting :: Grammar.Grammar s Conjunct
      fighting = Grammar.exactly "attacking or blocking" (Filter.Or [Filter.IsAttacking Nothing, Filter.IsBlocking Nothing])
   in Grammar.choice $ case number of
        Oracle.Filter.Singular -> [several (Grammar.listed "or" (articled word)), Scope.rarely (articled (several (Grammar.listedBy ["or", "and/or"] word))), fighting]
        Oracle.Filter.Plural -> [several (Grammar.listed "and/or" word), Scope.rarely (several (Grammar.listed "or" word)), fighting]

-- | The nouns, of which only the last is plural: "Goblin creatures", "artifacts
-- and enchantments", "instant or sorcery cards".
nouns :: Kind -> Oracle.Filter.Number -> Grammar.Grammar s [Conjunct]
nouns kind number =
  let plain = Text.unpack counted
      counted = kindWord kind number
      -- A card that could be a permanent (CR 110.4a).
      permanentSpell = [Filter.Or (fmap Filter.HasCardType [CardType.Artifact, CardType.Battle, CardType.Creature, CardType.Enchantment, CardType.Planeswalker])]
      permanentCard = [Filter.Or (fmap Filter.HasCardType [CardType.Artifact, CardType.Battle, CardType.Creature, CardType.Enchantment, CardType.Land, CardType.Planeswalker])]
      permanents = if kind == Spell then permanentSpell else permanentCard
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
        Oracle.Filter.Singular -> [Grammar.listedBy ["or", "and/or"] singular]
        Oracle.Filter.Plural -> [Grammar.listedBy ["and", "and/or", "or"] (nounWord number)]
      -- Each way below opens with one of these words, looked for once.
      opening = Grammar.choice [Grammar.partial (const (Just ())) (const Nothing) (nounWord number), Grammar.partial (const (Just ())) (const Nothing) singular, Grammar.word plain, Grammar.word "permanent"]
      guarded g = g {Grammar.parse = \s t -> if Foldable.null (Attempt.readings (Grammar.parse opening s t)) then Attempt.at t [] else Grammar.parse g s t}
   in guarded $ case kind of
        Permanent ->
          Grammar.choice
            ( [ run (nounWord number),
                -- "Elf or Soldier creature", "Ninja and Rogue creatures".
                Grammar.partial
                  (\(fs, n) -> Monad.guard (Foldable.length fs > 1) *> Just [Filter.Or fs, n])
                  (\ns -> case ns of [Filter.Or fs, n] | Foldable.length fs > 1 -> Just (fs, n); _ -> Nothing)
                  (Grammar.both (Grammar.after (Grammar.listedBy (case number of Oracle.Filter.Singular -> ["or"]; Oracle.Filter.Plural -> ["or", "and"]) (subtyped Oracle.Filter.Singular)) " ") (nounWord number))
              ]
                <> fmap disjunction joined
                <> [Grammar.partial (const (Just [])) (\ns -> if Foldable.null ns then Just () else Nothing) (Grammar.word plain)]
            )
        _ ->
          Grammar.choice
            [ Grammar.admitting (const (const (kind /= Source))) (Grammar.exactly (Text.unpack (Text.pack "permanent " <> counted)) permanents),
              -- Spells a rule is about are "artifact and enchantment spells"
              -- (Aura of Silence).
              Grammar.after (disjunction (Grammar.listedBy (case (kind, number) of (Spell, Oracle.Filter.Plural) -> ["and", "or", "and/or"]; (_, Oracle.Filter.Singular) -> ["or", "and/or"]; _ -> ["or", "and", "and/or"]) singular)) (" " <> plain),
              -- "Goblin permanent card", "Elemental permanent spells".
              Grammar.partial
                (\ns -> Monad.guard (kind /= Source && not (Foldable.null ns)) *> Just (ns <> permanents))
                (\ns -> case List.unsnoc ns of Just (front@(_ : _), final) | kind /= Source, [final] == permanents -> Just front; _ -> Nothing)
                (Grammar.after leading ("permanent " <> plain)),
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
  (Source, Oracle.Filter.Singular) -> "source"
  (Source, Oracle.Filter.Plural) -> "sources"

isHeld :: Conjunct -> Bool
isHeld f = case f of
  Filter.HeldBy _ _ -> True
  Filter.ControlledByRole (PlayerRole.Holding _) -> True
  Filter.ControlledByRole PlayerRole.Defending -> True
  Filter.Not (Filter.HeldBy _ _) -> True
  _ -> False

-- | Whether that is what " except for " may leave out.
isExcepted :: Conjunct -> Bool
isExcepted f = case f of
  Filter.Not g -> case g of
    Filter.HasCardType _ -> True
    Filter.HasSubtype _ -> True
    Filter.IsToken -> True
    Filter.IsCommander -> True
    Filter.Or fs -> not (Foldable.null fs) && Foldable.all (isExcepted . Filter.Not) fs
    Filter.And fs -> Foldable.any (isExcepted . Filter.Not) fs
    _ -> False
  _ -> False

isQualifier :: Conjunct -> Bool
isQualifier f = case f of
  _ | isHeld f || hues f || Maybe.isJust (eitherHeld f) -> True
  Filter.HasKeyword _ -> True
  Filter.Not (Filter.HasKeyword _) -> True
  Filter.HasKeywordFamily _ -> True
  Filter.Not (Filter.HasKeywordFamily _) -> True
  Filter.Printed (PrintedFact.Marked _) -> True
  Filter.Not (Filter.Printed (PrintedFact.Marked _)) -> True
  Filter.TagWasSpent _ -> True
  Filter.Not (Filter.Or fs) -> Oracle.Filter.historic fs || isExcepted f || Past.isPast f || Foldable.all (Maybe.isJust . likenessOf) fs
  Filter.Measures _ -> True
  Filter.HeldByBound Holder.Controller _ -> True
  Filter.HasCounters {} -> True
  Filter.Not Filter.HasCounters {} -> True
  Filter.Not Filter.HasCountersOfAnyKind -> True
  Filter.HasCountersOfAnyKind -> True
  Filter.HasInsetFrame _ -> True
  Filter.ManaCostHasSymbol ManaSymbolKind.VariableSymbol -> True
  Filter.Or fs | Foldable.any (\g -> case g of Filter.HasInsetFrame _ -> True; _ -> False) fs -> True
  Filter.MeasureParity _ _ -> True
  Filter.PaidWithManaFromSource -> True
  Filter.WasCastFrom (Just Zone.Graveyard) -> True
  Filter.BeforeMove _ -> True
  Filter.Not (Filter.MeasureParity _ _) -> True
  _ | f == uncast -> True
  _ | isAttached f || Past.isPast f || Engaged.isEngaged f || Maybe.isJust (likenessOf f) -> True
  Filter.HasName _ -> True
  Filter.NameHasChosenLetter _ -> True
  Filter.HasSticker _ -> True
  Filter.Not (Filter.HasName _) -> True
  Filter.Not (Filter.HasAbility Nothing) -> True
  Filter.HasAbility (Just AbilityTrait.IsManaAbility) -> True
  -- "Other than ~".
  Filter.Not Filter.IsSource -> True
  Filter.HasAttached g | g /= Filter.IsSource -> True
  Filter.Not (Filter.HasAttached _) -> True
  Filter.Not (Filter.And [Filter.HasSupertype _, Filter.HasCardType _]) -> True
  Filter.Not (Filter.And _) -> isExcepted f
  Filter.FromPerspective (FilterPerspective.NamedBySource _) _ -> True
  Filter.Not g | isChosen g -> True
  _ -> isChosen f

-- | "A spell that isn't from your starting deck" (CR 103.2a).
undecked :: Conjunct
undecked = Filter.Not (Filter.HeldBy Holder.StartingDeck (ControllerRelation.Related PlayerRelation.You))

-- | What wasn't cast from your hand (CR 400.7d).
uncast :: Conjunct
uncast = Filter.Not (Filter.And [Filter.WasCastFrom (Just Zone.Hand), Filter.HeldBy Holder.CastFromPile (ControllerRelation.Related PlayerRelation.You)])

-- | What follows the nouns: "you control", "with flying", "with power 2 or
-- less". Permanents alone are controlled in these words (CR 109.4).
qualifiers :: Kind -> Oracle.Filter.Number -> Grammar.Grammar Scope.Scope [Conjunct]
qualifiers kind number =
  let holder = Filter.HeldBy Holder.Controller . ControllerRelation.Related
      opponents = case number of
        Oracle.Filter.Singular -> [" an opponent controls", " your opponents control"]
        Oracle.Filter.Plural -> [" your opponents control", " an opponent controls"]
      held :: [Grammar.Grammar Scope.Scope Conjunct]
      held = case kind of
        Spell -> []
        Card -> []
        _ ->
          Grammar.exactly " you control" (holder PlayerRelation.You)
            -- CR 614.12.
            : Scope.rarely (Grammar.exactly " you already control" (holder PlayerRelation.You))
            : Grammar.exactly " you don't control" (Filter.Not (holder PlayerRelation.You))
            : thatPlayers
            : defenders
            : thatEither
            : Grammar.exactly " you don't own" (Filter.Not (Filter.HeldBy Holder.Owner (ControllerRelation.Related PlayerRelation.You)))
            : Grammar.exactly " you own" (Filter.HeldBy Holder.Owner (ControllerRelation.Related PlayerRelation.You))
            : Grammar.exactly " your team controls" (holder PlayerRelation.YourTeam)
            : having (Set.member Scope.Player) (Grammar.exactly " the chosen player controls" (Filter.HeldBy Holder.Controller (ControllerRelation.NamedBySource SourcePlayer.Chosen)))
            : Grammar.exactly " enchanted player controls" (Filter.HeldBy Holder.Controller (ControllerRelation.NamedBySource SourcePlayer.Enchanted))
            : Grammar.exactly " the monarch controls" (Filter.ControlledByRole (PlayerRole.Holding (SoleDesignation.Crown Crown.Monarch)))
            : fmap (\o -> Grammar.exactly o (holder PlayerRelation.Opponent)) opponents
              <> [Scope.rarely (Grammar.exactly " each opponent controls" (holder PlayerRelation.Opponent))]
      countered = case number of
        Oracle.Filter.Singular -> " with a counter on it"
        Oracle.Filter.Plural -> " with counters on them"
      described =
        [ Grammar.before " with " (CounterWord.borne number),
          Grammar.before " without " (Grammar.embed Filter.Not (\f -> case f of Filter.Not g@Filter.HasCounters {} -> Just g; _ -> Nothing) (CounterWord.borne number)),
          Scope.rarely (Grammar.before (case number of Oracle.Filter.Singular -> " that has "; Oracle.Filter.Plural -> " that have ") (CounterWord.borne number)),
          Scope.rarely (Grammar.before (case number of Oracle.Filter.Singular -> " that doesn't have "; Oracle.Filter.Plural -> " that don't have ") (Grammar.embed Filter.Not (\f -> case f of Filter.Not g@Filter.HasCounters {} -> Just g; _ -> Nothing) (CounterWord.borne number))),
          Grammar.exactly countered Filter.HasCountersOfAnyKind,
          Scope.rarely (Grammar.exactly (" with one or more counters on " <> (case number of Oracle.Filter.Singular -> "it"; Oracle.Filter.Plural -> "them")) Filter.HasCountersOfAnyKind),
          Scope.rarely (Grammar.exactly " with counters on it" Filter.HasCountersOfAnyKind),
          Grammar.before " with power or toughness " eitherMeasure,
          Grammar.before " with base power or toughness " (Grammar.embed (\n -> Filter.Or (fmap (\m -> Filter.Measures (Measures.MkMeasures m Comparison.Exactly (Operand.Literal n))) [Measure.BasePower, Measure.BaseToughness])) (\f -> case f of Filter.Or [Filter.Measures (Measures.MkMeasures _ _ (Operand.Literal n)), _] -> Just n; _ -> Nothing) Grammar.digits),
          Grammar.exactly (" with no counters on " <> (case number of Oracle.Filter.Singular -> "it"; Oracle.Filter.Plural -> "them")) (Filter.Not Filter.HasCountersOfAnyKind),
          Grammar.before " with " (Grammar.embed Filter.HasKeyword (\f -> case f of Filter.HasKeyword k -> Just k; _ -> Nothing) keyword),
          Grammar.before " without " (Grammar.embed (Filter.Not . Filter.HasKeyword) (\f -> case f of Filter.Not (Filter.HasKeyword k) -> Just k; _ -> Nothing) keyword),
          Grammar.before " with " keywordFamily,
          Grammar.before " without " (Grammar.embed Filter.Not (\f -> case f of Filter.Not g@(Filter.HasKeywordFamily _) -> Just g; _ -> Nothing) keywordFamily),
          Grammar.before " with " written,
          Grammar.before " without " (Grammar.embed Filter.Not (\f -> case f of Filter.Not g@(Filter.Printed _) -> Just g; _ -> Nothing) written),
          -- CR 107.3. Of one spell it is said by what it is asked of, whose X it names.
          case (kind, number) of
            (Spell, Oracle.Filter.Singular) -> Grammar.choice []
            (_, Oracle.Filter.Singular) -> Grammar.exactly " with {X} in its mana cost" (Filter.ManaCostHasSymbol ManaSymbolKind.VariableSymbol)
            (_, Oracle.Filter.Plural) -> Grammar.exactly " with {X} in their mana costs" (Filter.ManaCostHasSymbol ManaSymbolKind.VariableSymbol),
          -- CR 702.29e.
          Grammar.exactly " with a cycling ability" (Filter.HasKeywordFamily KeywordFamily.Cycling),
          -- CR 305.6.
          Grammar.exactly (case number of Oracle.Filter.Singular -> " with a basic land type"; Oracle.Filter.Plural -> " with basic land types") (Filter.Or (fmap (Filter.HasSubtype . Subtype.Listed) [ListedSubtype.Plains, ListedSubtype.Island, ListedSubtype.Swamp, ListedSubtype.Mountain, ListedSubtype.Forest])),
          -- CR 702.177a.
          Grammar.exactly (case number of Oracle.Filter.Singular -> " with an exhaust ability"; Oracle.Filter.Plural -> " with exhaust abilities") (Filter.HasKeyword Keyword.Exhaust),
          Grammar.before " with " measured,
          Grammar.before " with " (compared variable),
          Grammar.before " with " outnumbered,
          Grammar.before " with lesser " lesser,
          Grammar.before " with " (outgrown " " (case number of Oracle.Filter.Singular -> "its"; Oracle.Filter.Plural -> "their")),
          Scope.rarely (Grammar.before " that each have " (outgrown " " "their")),
          Grammar.before " with an " parity,
          having (Set.member Scope.Letter) (Grammar.exactly (case number of Oracle.Filter.Singular -> " whose name begins with the chosen letter"; Oracle.Filter.Plural -> " whose names begin with the chosen letter") (Filter.NameHasChosenLetter LetterPlace.AtStart)),
          Grammar.before " with " alike_,
          Grammar.before " without " (Grammar.embed Filter.Not (\f -> case f of Filter.Not g -> Just g; _ -> Nothing) alike_),
          -- CR 702.33a, CR 702.37a, CR 702.29a.
          Grammar.choice (fmap (\(w, k) -> Grammar.exactly (" with a " <> w <> " ability") (Filter.HasKeywordFamily k)) [("kicker", KeywordFamily.Kicker), ("morph", KeywordFamily.Morph)]),
          Scope.rarely (Grammar.exactly (case number of Oracle.Filter.Singular -> " that has a cycling ability"; Oracle.Filter.Plural -> " that have a cycling ability") (Filter.HasKeywordFamily KeywordFamily.Cycling)),
          Grammar.exactly " with no abilities" (Filter.Not (Filter.HasAbility Nothing)),
          Grammar.exactly (case number of Oracle.Filter.Singular -> " with a mana ability"; Oracle.Filter.Plural -> " with mana abilities") (Filter.HasAbility (Just AbilityTrait.IsManaAbility)),
          Grammar.exactly (case number of Oracle.Filter.Singular -> " that's not historic"; Oracle.Filter.Plural -> " that aren't historic") (Filter.Not Oracle.Filter.historicFilter),
          Scope.rarely (Grammar.exactly (case number of Oracle.Filter.Singular -> " that's not a commander"; Oracle.Filter.Plural -> " that aren't commanders") (Filter.Not Filter.IsCommander)),
          Grammar.before (case number of Oracle.Filter.Singular -> " that's "; Oracle.Filter.Plural -> " that are ") colored,
          Grammar.before (case number of Oracle.Filter.Singular -> " that's "; Oracle.Filter.Plural -> " that are ") (eitherOf number),
          Grammar.before (case number of Oracle.Filter.Singular -> " that's "; Oracle.Filter.Plural -> " that are ") worn,
          Grammar.exactly (case number of Oracle.Filter.Singular -> " that isn't enchanted"; Oracle.Filter.Plural -> " that aren't enchanted") (Filter.Not enchanted),
          -- CR 105.2.
          Grammar.exactly (case number of Oracle.Filter.Singular -> " that's one or more colors"; Oracle.Filter.Plural -> " that are one or more colors") (colorCount Comparison.AtLeast 1),
          Grammar.before (case number of Oracle.Filter.Singular -> " that's exactly "; Oracle.Filter.Plural -> " that are exactly ") (Grammar.partial (Just . colorCount Comparison.Exactly) (\f -> case f of Filter.Measures (Measures.MkMeasures Measure.ColorCount Comparison.Exactly (Operand.Literal n)) | n > 1 -> Just n; _ -> Nothing) (Grammar.after Number.several " colors")),
          Grammar.admitting (\_ _ -> kind == Spell) (Grammar.exactly (case number of Oracle.Filter.Singular -> " that isn't from your starting deck"; Oracle.Filter.Plural -> " that aren't from your starting deck") undecked),
          -- A spell's place among the turn's casts.
          Grammar.before " that's the " (Grammar.after (Grammar.embed (Filter.Measures . Measures.MkMeasures Measure.CastOrdinal Comparison.Exactly . Operand.Literal) (\f -> case f of Filter.Measures (Measures.MkMeasures _ _ (Operand.Literal n)) -> Just n; _ -> Nothing) (Grammar.spelled (Foldable.concatMap (\n -> fmap (\w -> (w, n)) (Prose.ordinal n)) [1 .. 10]))) " spell cast this turn")
        ]
      -- CR 607.2d.
      alike_ = having (Set.member Scope.Parity) (Grammar.choice (fmap (\(w, m) -> Grammar.exactly (w <> " of the chosen quality") (Filter.MeasureParity m ParityOperand.ChosenParity)) [("mana value", Measure.ManaValue), ("power", Measure.Power)]))
      alike_, parity, adventurous, storied :: Grammar.Grammar Scope.Scope Conjunct
      parity = Grammar.choice (fmap (\(w, p) -> Grammar.exactly (w <> " mana value") (Filter.MeasureParity Measure.ManaValue (ParityOperand.Printed p))) [("odd", Parity.Odd), ("even", Parity.Even)] <> fmap (\(w, p) -> Grammar.exactly (w <> " number of words in its name") (Filter.MeasureParity Measure.NameWords (ParityOperand.Printed p))) [("odd", Parity.Odd), ("even", Parity.Even)])
      -- What is attached to it.
      worn =
        let aura = Filter.HasSubtype (Subtype.Listed ListedSubtype.Aura)
            yours = Filter.HasAttached (Filter.And [aura, holder PlayerRelation.You])
            (first, second) = case number of
              Oracle.Filter.Singular -> ("enchanted by an Aura you control", "enchanted by Auras you control")
              Oracle.Filter.Plural -> ("enchanted by Auras you control", "enchanted by an Aura you control")
         in Grammar.choice
              [ Scope.rarely (Grammar.exactly "enchanted" enchanted),
                Grammar.exactly "enchanted or equipped" (Filter.HasAttached (Filter.Or [aura, Filter.HasSubtype (Subtype.Listed ListedSubtype.Equipment)])),
                Grammar.exactly first yours,
                Scope.rarely (Grammar.exactly second yours)
              ]
      -- What it is none of: "a creature other than ~". "Another creature" says the
      -- same, and of a card "a nonbasic" is no land's alone.
      others, other :: Grammar.Grammar Scope.Scope Conjunct
      others = Grammar.before " other than " (Grammar.embed Filter.Not (\f -> case f of Filter.Not g -> Just g; _ -> Nothing) other)
      other =
        Grammar.choice $
          [ Grammar.exactly "~" Filter.IsSource,
            Grammar.admitting (\s _ -> Foldable.elem (Text.pack "enchanted creature") (Scope.host s)) (Grammar.exactly "enchanted creature" (Filter.HasAttached Filter.IsSource))
          ]
            <> case (kind, number) of
              (Card, Oracle.Filter.Singular) -> [Grammar.exactly "a basic land card" basicLand]
              (Card, Oracle.Filter.Plural) -> [Grammar.exactly "basic land cards" basicLand]
              (Permanent, Oracle.Filter.Singular) -> [Grammar.exactly "a basic land" basicLand]
              _ -> []
      basicLand = Filter.And [Filter.HasSupertype (Supertype.Listed ListedSupertype.Basic), Filter.HasCardType CardType.Land]
      -- CR 716.2, CR 400.7d.
      native = case number of
        Oracle.Filter.Singular -> [wearing, Grammar.exactly " that wasn't cast from your hand" uncast]
        Oracle.Filter.Plural -> [Grammar.exactly " that weren't cast from your hand" uncast]
      adventurous = Grammar.exactly (case number of Oracle.Filter.Singular -> " that has an Adventure"; Oracle.Filter.Plural -> " that have an Adventure") (Filter.HasInsetFrame Layout.Adventure)
      -- CR 716.2.
      storied =
        let whole = Filter.Or [Filter.HasCardType CardType.Instant, Filter.HasCardType CardType.Sorcery, Filter.HasInsetFrame Layout.Adventure]
         in Grammar.admitting (\_ _ -> number == Oracle.Filter.Plural) (Grammar.choice [Grammar.exactly " that are instant cards, sorcery cards, and/or have an Adventure" whole, Scope.rarely (Grammar.exactly " that are instant cards, are sorcery cards, and/or have an Adventure" whole)])
      -- CR 106.3.
      produced :: [Grammar.Grammar Scope.Scope Conjunct]
      produced = Monad.guard (kind == Spell) *> [Grammar.exactly " using mana produced by ~" Filter.PaidWithManaFromSource, Grammar.exactly " cast from a graveyard" (Filter.WasCastFrom (Just Zone.Graveyard))]
      more = flip Grammar.rather (Grammar.before " " PhraseBook.descriptions) $ Grammar.choice (held <> described <> produced <> [others, adventurous, storied, chosen, unchosen number, namesake, prevalent, equalled, decorated, sharing kind, titularly kind number, akin number] <> (Monad.guard (kind /= Spell && kind /= Card) *> [attached]) <> (Monad.guard (kind == Permanent) *> ([Past.clause number, Grammar.before " that " (fought number), Engaged.clause number, titled number, excepting] <> native)))
      -- CR 123.9.
      decorated :: Grammar.Grammar Scope.Scope Conjunct
      decorated = Grammar.exactly " with an art sticker" (Filter.HasSticker StickerKind.Art)
      -- "With the same mana value as that spell", as it last was on the stack (CR
      -- 202.3e, CR 608.2h).
      equalled =
        let worth a = case a of
              Anchor.Bound Nothing slot -> Filter.Measures (Measures.MkMeasures Measure.ManaValue Comparison.Exactly (Operand.OfBound (BoundMeasure.MkBoundMeasure slot Measure.ManaValue)))
              _ -> Filter.Shares Trait.ManaValue a
            bound f = case f of
              Filter.Measures (Measures.MkMeasures Measure.ManaValue Comparison.Exactly (Operand.OfBound (BoundMeasure.MkBoundMeasure slot Measure.ManaValue))) -> Just (Anchor.Bound Nothing slot)
              _ -> Nothing
         in likened " with the same mana value as " worth bound (const (Grammar.choice []))
      prevalent :: Grammar.Grammar Scope.Scope Conjunct
      prevalent = Grammar.exactly " of the most prevalent creature type in your library" (Filter.Shares Trait.CreatureType (Anchor.AnyObject (GroupQuantifier.MostCommon Ties.TiesIncluded) AnchorPool.LibraryCards SelfInclusion.IncludesCandidate (Filter.HeldBy Holder.Owner (ControllerRelation.Related PlayerRelation.You))))
      cons = Grammar.partial (Just . uncurry (:)) List.uncons
      -- "Without flying or islandwalk", neither of them.
      lacking =
        Grammar.partial
          (\ks -> Monad.guard (Foldable.length ks > 1) *> Just (fmap (Filter.Not . Filter.HasKeyword) ks))
          (\fs -> Monad.guard (Foldable.length fs > 1) *> traverse (\f -> case f of Filter.Not (Filter.HasKeyword k) -> Just k; _ -> Nothing) fs)
          (Grammar.before " without " (Grammar.listed "or" keyword))
      -- "That shares a creature type with it and has mana value equal to ...".
      besides =
        Grammar.partial
          (\((a, b), fs) -> Just (a : b : fs))
          (\fs -> case fs of a : b : rest | Maybe.isJust (likenessOf a) -> Just ((a, b), rest); _ -> Nothing)
          (Grammar.both (Grammar.both akinTo (Grammar.before " and has " outnumbered)) (qualifiers kind number))
      -- Which "that creature" then is.
      liked f s = case likenessOf f of
        Just (Anchor.Bound Nothing slot) -> s {Scope.antecedent = [slot], Scope.called = [], Scope.gathered = Nothing, Scope.plural = False}
        _ -> s
      akinTo = let g = akin number in g {Grammar.parse = \s t -> fmap (\(f, after, rest) -> (f, liked f after, rest)) (Grammar.parse g s t), Grammar.render = \s f -> fmap (fmap (liked f)) (Grammar.render g s f)}
      -- "You control but don't own".
      borrowed = [holder PlayerRelation.You, Filter.Not (Filter.HeldBy Holder.Owner (ControllerRelation.Related PlayerRelation.You))]
      -- "With base power and toughness 1/1" (CR 208.4b).
      squarely :: Grammar.Grammar Scope.Scope [Conjunct]
      squarely =
        let based m = Filter.Measures . Measures.MkMeasures m Comparison.Exactly . Operand.Literal
            sides fs = case fs of
              [Filter.Measures (Measures.MkMeasures Measure.BasePower _ (Operand.Literal p)), Filter.Measures (Measures.MkMeasures Measure.BaseToughness _ (Operand.Literal n))] -> Just (p, n)
              _ -> Nothing
         in Grammar.embed (\(p, n) -> [based Measure.BasePower p, based Measure.BaseToughness n]) sides (Grammar.before " with base power and toughness " (Grammar.both Grammar.digits (Grammar.before "/" Grammar.digits)))
   in Grammar.choice
        [ lacking,
          squarely,
          Grammar.admitting (\_ _ -> Foldable.notElem kind [Spell, Card]) (Grammar.partial (Just . (borrowed <>)) (List.stripPrefix borrowed) (Grammar.before " you control but don't own" (qualifiers kind number))),
          besides,
          cons (Grammar.both more (qualifiers kind number)),
          Grammar.partial (const (Just [])) (\qs -> if Foldable.null qs then Just () else Nothing) (Grammar.word "")
        ]

-- | "Your commander" (CR 903.3).
commander :: Conjunct
commander = Filter.And [Filter.IsCommander, Filter.HeldBy Holder.Owner (ControllerRelation.Related PlayerRelation.You)]

-- | Whether a description says what its objects are attached to, so where they
-- are.
isAttached :: Conjunct -> Bool
isAttached f = case f of
  Filter.IsAttachedTo _ -> True
  Filter.AttachedTo _ -> True
  _ -> False

-- | " attached to it": what an Aura or an Equipment enchants or equips (CR
-- 303.4b, CR 301.5a). "It" is the source or the object named last, or else what
-- a static ability changes.
attached :: Grammar.Grammar Scope.Scope Conjunct
attached =
  let last_ s = Foldable.find (/= Target.selfSlot) (Scope.antecedent s <> Scope.befallen s)
      bound = Filter.IsAttachedTo . Anchor.Bound Nothing
      it s = case Scope.antecedent s of
        [] -> [Filter.IsAttachedTo Anchor.Evaluated]
        slot : _ | slot == Target.selfSlot -> [Filter.IsAttachedTo Anchor.Source]
        slot : _ -> [bound slot]
      named s =
        Grammar.choice $
          fmap (Grammar.exactly " attached to it") (Monad.guard (not (Scope.plural s)) *> it s)
            <> [Grammar.exactly " attached to ~" (Filter.IsAttachedTo Anchor.Source), Grammar.exactly " attached to you" (bound Target.youSlot)]
            <> foldMap (\slot -> [Grammar.exactly " attached to that creature" (bound slot)]) (last_ s)
            <> foldMap (\slot -> [Grammar.exactly " attached to that player" (bound slot), Grammar.exactly " attached to them" (bound slot)]) (Scope.person s)
            <> foldMap (\slot -> [Grammar.exactly " attached to them" (bound slot)]) (Monad.guard (Scope.plural s) *> take 1 (Scope.antecedent s))
            <> (hosts_ >>= \(w, typed) -> let on = Filter.AttachedTo . conjunction in [unheld (Grammar.exactly (" attached to " <> w) (on typed)), Scope.rarely (unheld (Grammar.exactly (" that's attached to " <> w) (on typed))), Grammar.exactly (" attached to " <> w <> " you control") (on (typed <> [Filter.HeldBy Holder.Controller (ControllerRelation.Related PlayerRelation.You)]))])
      hosts_ = [("a creature", creature), ("creatures", creature), ("a land", [Filter.HasCardType CardType.Land]), ("a permanent", []), ("permanents", [])]
      creature = [Filter.HasCardType CardType.Creature]
      -- "You control" is of the host: "target Aura attached to a creature you
      -- control" (Miracle Worker).
      unheld g = g {Grammar.parse = \s -> Attempt.among (filter (\(_, _, rest) -> not (Text.isPrefixOf (Text.pack " you control") rest))) . Grammar.parse g s}
   in Grammar.MkGrammar {Grammar.opens = Grammar.starting [" attached to ", " that's attached to "], Grammar.parse = \s t -> Grammar.parse (named s) s t, Grammar.render = \s f -> Grammar.render (named s) s f}

-- | " named Festering Newt" (CR 201.2). Of several things "X and Y" may be two
-- names, so no such name is read of them.
titled :: Oracle.Filter.Number -> Grammar.Grammar Scope.Scope Conjunct
titled number =
  let two name = number == Oracle.Filter.Plural && Text.isInfixOf (Text.pack " and ") (Text.toLower (CardName.unwrap name))
      other s name = CardName.unwrap name /= Scope.title s && not (two name)
   in Grammar.before " named " (Grammar.embed Filter.HasName (\f -> case f of Filter.HasName n -> Just n; _ -> Nothing) (Grammar.admitting other title))

-- | " with a legendary Equipment attached to it" (CR 301.5a, CR 303.4b).
wearing :: Grammar.Grammar Scope.Scope Conjunct
wearing =
  let plain :: [Conjunct] -> Bool
      plain = Foldable.all (\f -> Maybe.isJust (rank f) || (not (isQualifier f) && not (Oracle.Filter.isDisjunction f)))
      worn = Grammar.admitting (const (\fs -> not (Foldable.null fs) && plain fs)) (Grammar.partial (\(as, ns) -> Just (as <> ns)) (Just . List.partition (Maybe.isJust . rank)) (Grammar.both adjectives (nouns Permanent Oracle.Filter.Singular)))
      host = " attached to it"
   in Grammar.mentioning host (Grammar.before " with " (Grammar.embed (Filter.HasAttached . conjunction) (\f -> case f of Filter.HasAttached g -> Just (conjuncts g); _ -> Nothing) (Grammar.after (articled worn) host)))

-- | " except for artifacts and lands", " except for tokens you control".
excepting :: Grammar.Grammar Scope.Scope Conjunct
excepting =
  let words_ = " except for "
      -- "You control with flying" is of those left out.
      whole g = g {Grammar.parse = \s -> Attempt.among (filter (\(_, _, rest) -> not (Foldable.any (\w -> Text.isPrefixOf (Text.pack w) rest) [" you control", " with "]))) . Grammar.parse g s}
      left = whole (Grammar.admitting (const (isExcepted . Filter.Not)) (filtered (phrase Permanent Oracle.Filter.Plural)))
   in Grammar.whereSaid [words_] (Grammar.before words_ (Grammar.embed Filter.Not (\f -> case f of Filter.Not g -> Just g; _ -> Nothing) left))

-- | " named ~", by the source's own name, which in a quoted ability is that of
-- what grants it (CR 201.5a).
namesake :: Grammar.Grammar Scope.Scope Conjunct
namesake =
  let words_ s = "named " <> (if Scope.quoted s then "^" else "~")
      own s = let f = Filter.HasName (CardName.MkCardName (Scope.title s)) in Grammar.choice [Grammar.exactly (" " <> words_ s) f, Grammar.exactly (" not " <> words_ s) (Filter.Not f)]
   in Grammar.expecting (Grammar.verbatim "named ") Grammar.MkGrammar {Grammar.opens = Grammar.starting [" "], Grammar.parse = \s t -> Grammar.parse (own s) s t, Grammar.render = \s f -> Grammar.render (own s) s f}

-- | " with the same name as that creature" (CR 201.2).
sharing :: Kind -> Grammar.Grammar Scope.Scope Conjunct
sharing = namedAs " with the same name as "

-- | "That has the same name as", "that doesn't have the same name as".
titularly :: Kind -> Oracle.Filter.Number -> Grammar.Grammar Scope.Scope Conjunct
titularly kind number = case number of
  Oracle.Filter.Singular -> Grammar.choice [Scope.rarely (namedAs " that has the same name as " kind), unlikeAs " that doesn't have the same name as " kind]
  Oracle.Filter.Plural -> Grammar.choice [Scope.rarely (namedAs " that have the same name as " kind), unlikeAs " that don't have the same name as " kind]

-- | Such words for not sharing a name.
unlikeAs :: String -> Kind -> Grammar.Grammar Scope.Scope Conjunct
unlikeAs words_ kind = likened words_ (Filter.Not . Filter.Shares Trait.Name) (\f -> case f of Filter.Not g -> namesakeOf g; _ -> Nothing) (const (another kind))

-- | "Another creature you control": other than what is described, or where that is
-- no permanent, than the source.
another :: Kind -> Grammar.Grammar Scope.Scope (Anchor.Anchor Conjunct)
another kind =
  let -- "You control" is of the one named last.
      nearest g = g {Grammar.parse = \before -> Attempt.among (filter (\(_, _, rest) -> not (Text.isPrefixOf (Text.pack " you control") rest))) . Grammar.parse g before}
      described = nearest (Grammar.before "another " (Grammar.admitting (const (\fs -> not (Foldable.null fs) && Foldable.all (Maybe.isNothing . likenessOf) fs)) (phrase Permanent Oracle.Filter.Singular)))
      group inclusion = Anchor.AnyObject GroupQuantifier.AnyMember AnchorPool.Permanents inclusion . conjunction
      itself = Filter.Not Filter.IsSource
   in if kind == Permanent
        then Grammar.embed (group SelfInclusion.ExcludesCandidate) (\a -> case a of Anchor.AnyObject _ _ _ f -> Just (conjuncts f); _ -> Nothing) described
        else Grammar.admitting (\s _ -> Scope.permanent s) (Grammar.embed (group SelfInclusion.IncludesCandidate . (<> [itself])) (\a -> case a of Anchor.AnyObject _ _ _ f -> Just (List.delete itself (conjuncts f)); _ -> Nothing) described)

-- | 'sharing', in the words given.
namedAs :: String -> Kind -> Grammar.Grammar Scope.Scope Conjunct
namedAs words_ kind = likened words_ (Filter.Shares Trait.Name) namesakeOf (\s -> Grammar.choice . (: [another kind]) $ Scope.rarely (Grammar.admitting (const (const (Foldable.all (== Target.selfSlot) (Scope.antecedent s)))) (Grammar.exactly "it" Anchor.Source)))

-- | " that shares a color with it", " that share a creature type with that
-- creature" (CR 105.2, CR 205.2a, CR 205.3m).
akin :: Oracle.Filter.Number -> Grammar.Grammar Scope.Scope Conjunct
akin number = case number of
  Oracle.Filter.Singular -> akinAs " that shares " " that doesn't share "
  Oracle.Filter.Plural -> akinAs " that share " " that don't share "

-- | 'akin', given the words for sharing something and for not.
akinAs :: String -> String -> Grammar.Grammar Scope.Scope Conjunct
akinAs shares lacks =
  let sharer trait f = case f of
        Filter.Shares t a | t == trait -> Just a
        _ -> Nothing
      stranger trait f = case f of
        Filter.Not g -> sharer trait g
        _ -> Nothing
      saying (words_, trait) =
        [ likened (shares <> words_ <> " with ") (Filter.Shares trait) (sharer trait) akins,
          likened (lacks <> words_ <> " with ") (Filter.Not . Filter.Shares trait) (stranger trait) akins
        ]
      least = Scope.rarely (likened (shares <> "at least one creature type with ") (Filter.Shares Trait.CreatureType) (sharer Trait.CreatureType) akins)
   in Grammar.choice (foldMap saying traits <> [least])

-- | What left is as it last existed (CR 603.10a).
asItWas :: Scope.Scope -> SlotName.SlotName -> SlotName.SlotName
asItWas s slot = if Foldable.elem slot [Target.becameSlot, Trigger.departedCard] then Maybe.fromMaybe slot (Scope.departed s) else slot

-- | What more an object may be like: "it", which is the source, the object named
-- last, or what a static ability changes.
akins :: Scope.Scope -> Grammar.Grammar Scope.Scope (Anchor.Anchor Conjunct)
akins s =
  let it = case Scope.antecedent s of
        slot : _ -> Monad.guard (not (Scope.plural s)) *> [Anchor.Bound Nothing (asItWas s slot)]
        [] -> [maybe Anchor.Evaluated (Anchor.Bound Nothing . asItWas s) (Maybe.listToMaybe (Scope.befallen s))]
      spent :: [Grammar.Grammar Scope.Scope (Anchor.Anchor Conjunct)]
      spent = fmap (\noun -> Grammar.exactly ("the sacrificed " <> Text.unpack noun) (Anchor.Bound Nothing Target.sacrificedSlot)) (Scope.victim s)
   in Grammar.choice (fmap (Grammar.exactly "it") it <> spent <> [Grammar.exactly "your commander" Anchor.YourCommander, Grammar.exactly "the most common color among all permanents or a color tied for most common" (Anchor.AnyObject (GroupQuantifier.MostCommon Ties.TiesIncluded) AnchorPool.Permanents SelfInclusion.IncludesCandidate (Filter.And []))])

-- | What objects may be said to share.
traits :: [(String, Trait.Trait)]
traits =
  [ ("a color", Trait.Color),
    ("a card type", Trait.CardType Nothing),
    ("a permanent type", Trait.CardType (Just (Set.fromList [CardType.Artifact, CardType.Battle, CardType.Creature, CardType.Enchantment, CardType.Land, CardType.Planeswalker]))),
    ("a creature type", Trait.CreatureType),
    ("a land type", Trait.LandType)
  ]

-- | Such words, and what the description's objects are like, which more words
-- than these may name.
likened :: String -> (Anchor.Anchor Conjunct -> Conjunct) -> (Conjunct -> Maybe (Anchor.Anchor Conjunct)) -> (Scope.Scope -> Grammar.Grammar Scope.Scope (Anchor.Anchor Conjunct)) -> Grammar.Grammar Scope.Scope Conjunct
likened words_ make match more =
  let slots s = fmap (asItWas s) (ListUtils.nubOrd (filter (/= Target.selfSlot) ((if Scope.plural s then [] else take 1 (Scope.antecedent s)) <> Scope.befallen s)))
      subjects = ["creature", "permanent", "card", "land", "artifact", "enchantment", "planeswalker"]
      called s slot
        | slot == Trigger.castSpell || Foldable.elem slot (Scope.spells s) = ["spell"]
        | otherwise = let first = filter (\noun -> Foldable.elem (Text.pack noun) (Scope.called s)) subjects in first <> filter (\noun -> Foldable.notElem noun first) subjects
      objects s = foldMap (\slot -> fmap (\noun -> Grammar.exactly ("that " <> noun) (Anchor.Bound Nothing slot)) (called s slot) <> (Monad.guard (slot == Trigger.castSpell) *> [Scope.rarely (Grammar.exactly "the spell" (Anchor.Bound Nothing slot))])) (slots s)
      exiled = Anchor.AnyObject GroupQuantifier.AnyMember AnchorPool.ExiledCards SelfInclusion.IncludesCandidate (Filter.IsExiledWithSource ExiledPile.OwnAbilities)
      paid = Anchor.Bound Nothing Target.exiledSlot
      permanent :: SelfInclusion.SelfInclusion -> Conjunct -> Anchor.Anchor Conjunct
      permanent = Anchor.AnyObject GroupQuantifier.AnyMember AnchorPool.Permanents
      -- A slot's object has been spoken of.
      heard = speaking (maybe id (Set.delete . fst) . Scope.exiled)
      hearing slot = speaking (const (Set.delete slot))
      speaking of_ g =
        let spoken s = s {Scope.unread = of_ s (Scope.unread s)}
         in g {Grammar.parse = \s t -> fmap (\(a, after, rest) -> (a, spoken after, rest)) (Grammar.parse g s t), Grammar.render = \s a -> fmap (fmap spoken) (Grammar.render g s a)}
      -- "A card in your graveyard", "in your library".
      yours = Filter.HeldBy Holder.Owner (ControllerRelation.Related PlayerRelation.You)
      buried = owned AnchorPool.GraveyardCards " in your graveyard"
      shelved = owned AnchorPool.LibraryCards " in your library"
      owned pool place =
        Grammar.embed
          (Anchor.AnyObject GroupQuantifier.AnyMember pool SelfInclusion.IncludesCandidate . conjunction . (<> [yours]))
          (\a -> case a of Anchor.AnyObject GroupQuantifier.AnyMember p SelfInclusion.IncludesCandidate f | p == pool, Just (fs, final) <- List.unsnoc (conjuncts f), final == yours -> Just fs; _ -> Nothing)
          (Grammar.after (Grammar.choice (fmap (\article -> Grammar.before article (Grammar.admitting (const (Foldable.all (Maybe.isNothing . likenessOf))) (phrase Card Oracle.Filter.Singular))) ["a ", "an "])) place)
      -- "Another card in their hand", of a hand just revealed.
      shown h = Anchor.AnyObject GroupQuantifier.AnyMember (AnchorPool.BoundAt (Scope.shownIn h)) SelfInclusion.ExcludesCandidate (Filter.And [])
      one =
        Grammar.embed
          (permanent SelfInclusion.IncludesCandidate . conjunction)
          (\a -> case a of Anchor.AnyObject GroupQuantifier.AnyMember AnchorPool.Permanents SelfInclusion.IncludesCandidate f -> Just (conjuncts f); _ -> Nothing)
          (nearest (Grammar.choice [Grammar.before "a " (plainly Oracle.Filter.Singular), Grammar.before "an " (plainly Oracle.Filter.Singular)]))
      -- "You control" is of the one named last.
      nearest g = g {Grammar.parse = \before -> Attempt.among (filter (\(_, _, rest) -> not (Text.isPrefixOf (Text.pack " you control") rest))) . Grammar.parse g before}
      -- What is shared with a permanent that shares another's is nobody's text.
      plainly number = Grammar.admitting (const (Foldable.all (Maybe.isNothing . likenessOf))) (phrase Permanent number)
      anchored s =
        Grammar.choice $
          [ Grammar.exactly "~" Anchor.Source,
            -- What was just exiled, or as a cost (CR 400.7j), or what the source's own
            -- abilities have; a spell's own that is out of reach is none of these.
            Grammar.admitting (const (const (Scope.permanent s || Scope.banishing s || Maybe.isJust (Scope.exiled s)))) (heard (Grammar.exactly "the exiled card" (maybe (if Scope.banishing s then paid else exiled) (Anchor.Bound Nothing . fst) (Scope.exiled s)))),
            Grammar.admitting (const (const (Scope.banishing s))) (Grammar.exactly "the card exiled this way" paid),
            Grammar.exactly "a card exiled with ~" exiled,
            nearest (Grammar.exactly "another permanent" (permanent SelfInclusion.ExcludesCandidate (Filter.And []))),
            buried,
            shelved,
            one
          ]
            <> foldMap (\h -> [Grammar.exactly "another card in their hand" (shown h)]) (Scope.hand s)
            -- "Equipped creature" (CR 301.5a).
            <> (Monad.guard (Scope.permanent s) *> fmap (\w -> Grammar.exactly (Text.unpack w) (permanent SelfInclusion.IncludesCandidate Filter.IsHostOfSource)) (filter (not . Text.isPrefixOf (Text.pack "that ")) (Scope.host s)))
            <> objects s
            -- "That permanent", "the chosen spell", once chosen.
            <> foldMap (\(ws, slot) -> fmap (\w -> hearing slot (Grammar.exactly (Text.unpack w) (Anchor.Bound Nothing slot))) (filter (\w -> Foldable.elem w (fmap Text.pack ["that permanent", "the chosen spell"])) ws)) (Scope.worded s)
            <> [more s]
      whole s = Grammar.before words_ (Grammar.embed make match (anchored s))
   in Grammar.MkGrammar {Grammar.opens = Grammar.starting [words_], Grammar.parse = \s t -> Grammar.parse (whole s) s t, Grammar.render = \s f -> Grammar.render (whole s) s f}

-- | What a description's objects share a name with.
namesakeOf :: Conjunct -> Maybe (Anchor.Anchor Conjunct)
namesakeOf f = case f of
  Filter.Shares Trait.Name a -> Just a
  _ -> Nothing

-- | 'namesakeOf', or whose name they lack.
nameless :: Conjunct -> Maybe (Anchor.Anchor Conjunct)
nameless f = case f of
  Filter.Not g -> namesakeOf g
  _ -> namesakeOf f

-- | The object a slot holds that a description leaves out.
boundIn :: Conjunct -> Maybe SlotName.SlotName
boundIn f = Maybe.listToMaybe (Maybe.mapMaybe (\g -> case g of Filter.Not (Filter.IsBound slot) -> Just slot; _ -> Nothing) (conjuncts f))

-- | What a description's objects share anything with, or share nothing with.
likenessOf :: Conjunct -> Maybe (Anchor.Anchor Conjunct)
likenessOf f = case f of
  Filter.Shares _ a -> Just a
  Filter.Not (Filter.Shares _ a) -> Just a
  _ -> Nothing

-- | Since when a card has been in the graveyard its description names, which is
-- said after it: " that was put there from the battlefield this turn".
putThere :: Oracle.Filter.Number -> Grammar.Grammar s (Maybe Conjunct)
putThere number =
  let put = case number of
        Oracle.Filter.Singular -> " that was put there "
        Oracle.Filter.Plural -> " that were put there "
      verb = put <> "from "
      entered from = Just (Filter.EnteredThisTurn EnteredZone.MkEnteredZone {EnteredZone.from = from, EnteredZone.to = Zone.Graveyard, EnteredZone.window = EntryWindow.ThisTurn, EnteredZone.under = Nothing, EnteredZone.discarded = False})
   in Grammar.choice
        [ Grammar.exactly "" Nothing,
          Grammar.exactly (verb <> "the battlefield this turn") (entered (Set.singleton Zone.Battlefield)),
          Grammar.exactly (verb <> "anywhere this turn") (entered Set.empty),
          Grammar.exactly (put <> "this turn") (entered Set.empty),
          Grammar.exactly (verb <> "your library this turn") (entered (Set.singleton Zone.Library)),
          Grammar.exactly (case number of Oracle.Filter.Singular -> " that wasn't put there this combat"; Oracle.Filter.Plural -> " that weren't put there this combat") (Just (Filter.Not (Filter.EnteredThisTurn EnteredZone.MkEnteredZone {EnteredZone.from = Set.empty, EnteredZone.to = Zone.Graveyard, EnteredZone.window = EntryWindow.ThisCombat, EnteredZone.under = Nothing, EnteredZone.discarded = False})))
        ]

-- | Conjuncts with 'putThere' as the last, and apart from it.
arriving :: [Conjunct] -> Maybe Conjunct -> Maybe [Conjunct]
arriving fs f = let gs = fs <> foldMap pure f in Monad.guard (not (Foldable.null gs)) *> Just gs

arrived :: [Conjunct] -> Maybe ([Conjunct], Maybe Conjunct)
arrived fs =
  let isArrival f = case f of
        Filter.EnteredThisTurn _ -> True
        Filter.Not (Filter.EnteredThisTurn _) -> True
        _ -> False
   in case List.partition isArrival fs of
        ([], _) -> Just (fs, Nothing)
        ([f], others) -> Just (others, Just f)
        _ -> Nothing

-- | " that player controls", of the player named last, or " they control", of one
-- who chooses among them.
thatPlayers :: Grammar.Grammar Scope.Scope Conjunct
thatPlayers =
  let named s = Grammar.choice (foldMap (\slot -> [Grammar.exactly " they control" (Filter.HeldByBound Holder.Controller slot), Grammar.exactly " controlled by the player to their left" (leftward slot)]) (Scope.chooser s) <> foldMap (\slot -> [Grammar.exactly " that player controls" (held s slot), Scope.rarely (Grammar.exactly " that opponent controls" (held s slot))]) (Scope.person s))
      -- CR 103.1.
      leftward slot = Filter.HeldBy Holder.Controller (ControllerRelation.Neighbor (Neighbor.MkNeighbor (Just SeatSide.Leftward) PlayerRelation.AnyPlayer) (Just slot))
      -- Of another target it is asked together with that one (CR 601.2c).
      held s slot = if Maybe.isJust (Scope.limit s) && Foldable.elem slot (Scope.targeted s) then heldByEither slot else Filter.HeldByBound Holder.Controller slot
   in Grammar.MkGrammar {Grammar.opens = Grammar.starting [" that player controls", " that opponent controls", " they control", " controlled by the player to their left"], Grammar.parse = \s t -> Grammar.parse (named s) s t, Grammar.render = \s f -> Grammar.render (named s) s f}

-- | A card's name after "named", cased as the source's text has it: up to any
-- mark or space, what comes after telling which.
title :: Grammar.Grammar Scope.Scope CardName.CardName
title =
  let shared whole t = Foldable.length (takeWhile (uncurry (==)) (Text.zip (Text.toLower whole) t))
      ended rest = maybe True (\(c, _) -> Foldable.elem c (",. " :: String)) (Text.uncons rest)
      -- Every word of a name is capitalized but for these, none of them the last.
      minor = fmap Text.pack ["a", "an", "and", "at", "by", "for", "from", "in", "of", "on", "the", "to", "with"]
      -- "L'Cie" is one in "Fang, Fearless l'Cie".
      capital w = maybe False (not . Char.isLower . fst) (Text.uncons w) || Text.any Char.isUpper w
      sound name = case List.unsnoc (Text.words name) of
        Just (front, final) -> capital final && maybe False (Char.isAlphaNum . snd) (Text.unsnoc final) && Foldable.all (\w -> capital w || Foldable.elem w minor) front
        Nothing -> False
   in Grammar.MkGrammar
        { Grammar.opens = Grammar.anything,
          Grammar.parse = \s t -> do
            (whole, n) <- Attempt.each (ListUtils.nubOrd (do whole <- Scope.cited s; n <- reverse [1 .. shared whole t]; Monad.guard (ended (Text.drop n t) && sound (Text.take n whole)); pure (Text.take n whole, n)))
            pure (CardName.MkCardName whole, s, Text.drop n t),
          Grammar.render = \s name -> [(CardName.unwrap name, s)]
        }

-- | " defending player controls": whom the source attacks, or any other of
-- several (CR 508.5, CR 802.2a), but whom an event's own attacker does.
defenders :: Grammar.Grammar Scope.Scope Conjunct
defenders =
  let bound s = foldMap (pure . Filter.HeldByBound Holder.Controller) (Scope.defending s)
      role = [Filter.ControlledByRole PlayerRole.Defending]
      meant s
        | Scope.lax s = role <> bound s
        | Foldable.elem Trigger.attackingCreature (Scope.befallen s) = bound s
        | otherwise = role
      named s = Grammar.choice (fmap (Grammar.exactly " defending player controls") (meant s))
   in Grammar.MkGrammar {Grammar.opens = Grammar.starting [" defending player controls"], Grammar.parse = \s t -> Grammar.parse (named s) s t, Grammar.render = \s f -> Grammar.render (named s) s f}

-- | " that player or that planeswalker's controller controls", of the player or
-- planeswalker targeted last.
thatEither :: Grammar.Grammar Scope.Scope Conjunct
thatEither =
  let words_ = " that player or that planeswalker's controller controls"
      named s = Grammar.choice (foldMap (\slot -> [Grammar.exactly words_ (heldByEither slot)]) (Scope.struck s))
   in Grammar.MkGrammar {Grammar.opens = Grammar.starting [words_], Grammar.parse = \s t -> Grammar.parse (named s) s t, Grammar.render = \s f -> Grammar.render (named s) s f}

-- | Controlled by the player the slot holds, or by the controller of the
-- planeswalker it does.
heldByEither :: SlotName.SlotName -> Conjunct
heldByEither slot = Filter.Or [Filter.HeldByBound Holder.Controller slot, Filter.ControllerRelatesToBound PlayerRelation.You Hop.Itself slot]

eitherHeld :: Conjunct -> Maybe SlotName.SlotName
eitherHeld f = case f of
  Filter.Or [Filter.HeldByBound Holder.Controller slot, _] | f == heldByEither slot -> Just slot
  _ -> Nothing

-- | Whether a conjunct asks for a quality the source chose (CR 607.2d).
isChosen :: Conjunct -> Bool
isChosen f = case f of
  Filter.HasChosenColor Nothing -> True
  Filter.HasChosenSubtype _ -> True
  Filter.HasChosenCardType _ -> True
  Filter.HasChosenPrinted _ -> True
  Filter.HasChosenName _ -> True
  _ -> False

-- | "Of the chosen color", said of a source that chose one as it entered (CR
-- 607.2d), or "of that color", of an ability that has had one chosen (CR
-- 608.2d).
chosen :: Grammar.Grammar Scope.Scope Conjunct
chosen = Grammar.choice [Grammar.before " of the " chosenQuality, Grammar.before " of the first " (Grammar.admitting (const isChosen) (Scope.rarely chosenQuality)), Grammar.before " with the " chosenName, Grammar.before " of that " settledQuality, Grammar.before " with that " settledName, Grammar.before " of a " chosenBySome, demanding]

-- | "Of the creature type of your choice", which the sentence is then to have
-- chosen (CR 608.2d).
demanding :: Grammar.Grammar Scope.Scope Conjunct
demanding =
  let demand choice literal f =
        let g = Grammar.exactly literal f
         in g
              { Grammar.parse = \s t -> Monad.guard (Maybe.isNothing (Scope.demanded s) && not (Foldable.any (alike choice) (Scope.choices s))) *> Grammar.parse g s {Scope.demanded = Just choice} t,
                Grammar.render = \s a -> Monad.guard (Scope.demanded s == Just choice) *> Grammar.render g s {Scope.demanded = Nothing} a
              }
   in Grammar.choice
        [ demand Scope.Color " of the color of your choice" (Filter.HasChosenColor Nothing),
          demand (Scope.Subtype SubtypeFamily.CreatureType) " of the creature type of your choice" (Filter.HasChosenSubtype (ChoiceReading.At ChoiceOrdinal.First))
        ]

-- | Whether two choices go by the same words.
alike :: Scope.Choice -> Scope.Choice -> Bool
alike a b = a == b || (isSubtype a && isSubtype b)

-- | "That aren't of the chosen type".
unchosen :: Oracle.Filter.Number -> Grammar.Grammar Scope.Scope Conjunct
unchosen number =
  let verb = case number of
        Oracle.Filter.Singular -> " that isn't"
        Oracle.Filter.Plural -> " that aren't"
   in Grammar.before verb (Grammar.embed Filter.Not (\f -> case f of Filter.Not g -> Just g; _ -> Nothing) (Grammar.admitting (const isChosen) (Grammar.choice [Grammar.before " of the " chosenQuality, Grammar.before " of that " settledQuality, Grammar.before " of a " chosenBySome])))

-- | "Type chosen this way", of those each player chose (CR 608.2d).
chosenBySome :: Grammar.Grammar Scope.Scope Conjunct
chosenBySome = settling (Set.member (Scope.Every SubtypeFamily.CreatureType)) (Grammar.exactly "type chosen this way" (Filter.HasChosenSubtype ChoiceReading.AnyChoice))

-- | "Color" after "that": the quality of an object this ability has had chosen.
settledQuality :: Grammar.Grammar Scope.Scope Conjunct
settledQuality =
  Grammar.choice
    [ settling (Set.member Scope.Color) (Grammar.exactly "color" (Filter.HasChosenColor Nothing)),
      settling (Foldable.any isSubtype) (Grammar.exactly "type" (Filter.HasChosenSubtype (ChoiceReading.At ChoiceOrdinal.First))),
      settling (Set.member Scope.CardType) (Grammar.exactly "type" (Filter.HasChosenCardType ChoiceOrdinal.First))
    ]

settledName :: Grammar.Grammar Scope.Scope Conjunct
settledName = settling (Set.member Scope.CardName) (Grammar.exactly "name" (Filter.HasChosenName NameChooser.AnyChooser))

-- | A grammar for an ability that has had these chosen.
settling :: (Set.Set Scope.Choice -> Bool) -> Grammar.Grammar Scope.Scope a -> Grammar.Grammar Scope.Scope a
settling held = Grammar.admitting (\s _ -> held (Scope.settled s))

-- | "Chosen type": the quality of an object the source chose.
chosenQuality :: Grammar.Grammar Scope.Scope Conjunct
chosenQuality =
  Grammar.choice
    [ having (Set.member Scope.Color) (Grammar.exactly "chosen color" (Filter.HasChosenColor Nothing)),
      having (Foldable.any isSubtype) (Grammar.exactly "chosen type" (Filter.HasChosenSubtype (ChoiceReading.At ChoiceOrdinal.First))),
      having (Set.member Scope.CardType) (Grammar.exactly "chosen type" (Filter.HasChosenCardType ChoiceOrdinal.First))
    ]

-- | "The chosen creature", which the source chose as it entered (CR 607.2d).
chosenObject :: Grammar.Grammar Scope.Scope Conjunct
chosenObject = having (Set.member Scope.Object) (Grammar.exactly "the chosen creature" Filter.IsChosenObject)

chosenName :: Grammar.Grammar Scope.Scope Conjunct
chosenName = having (Set.member Scope.CardName) (Grammar.exactly "chosen name" (Filter.HasChosenName NameChooser.AnyChooser))

isSubtype :: Scope.Choice -> Bool
isSubtype c = case c of
  Scope.Subtype _ -> True
  _ -> False

-- | A grammar for a source whose choices are these.
having :: (Set.Set Scope.Choice -> Bool) -> Grammar.Grammar Scope.Scope a -> Grammar.Grammar Scope.Scope a
having held = Grammar.admitting (\s _ -> held (Scope.choices s))

-- | A keyword with nothing after its name, as it reads in a sentence: "first
-- strike" (CR 702).
-- | Any keyword of a family whose own word says no whole one: "toxic", "mutate".
keywordFamily :: Grammar.Grammar s Conjunct
keywordFamily =
  let whole = Set.fromList (fmap Text.toLower (Foldable.concatMap (take 1 . Oracle.Keyword.printed Text.empty) (Oracle.Keyword.standalone <> Oracle.Keyword.landwalks)))
   in Grammar.spelled (Foldable.concatMap (\k -> fmap (\w -> (w, Filter.HasKeywordFamily k)) (filter (\w -> Set.notMember w whole && Text.all Char.isAlpha w) (Oracle.Keyword.family k))) [minBound .. maxBound])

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
measured = numbered " "

-- | 'measured', with the words given before the number: "power is 4 or greater".
measuredBy :: String -> Grammar.Grammar s Conjunct
measuredBy joint = Grammar.choice [numbered joint, outgrown joint "its"]

numbered :: String -> Grammar.Grammar s Conjunct
numbered joint = comparedBy joint (Grammar.embed Operand.Literal (\o -> case o of Operand.Literal n -> Just n; _ -> Nothing) Grammar.digits)

-- | "Power or toughness 1 or less": either of them.
eitherMeasure :: Grammar.Grammar s Conjunct
eitherMeasure =
  let either_ comparison n = Filter.Or (fmap (\m -> Filter.Measures (Measures.MkMeasures m comparison (Operand.Literal n))) [Measure.Power, Measure.Toughness])
      how comparison suffix = Grammar.embed (either_ comparison) (\f -> case f of Filter.Or [Filter.Measures (Measures.MkMeasures _ _ (Operand.Literal n)), _] -> Just n; _ -> Nothing) (Grammar.after Grammar.digits suffix)
   in Grammar.choice [how Comparison.AtLeast " or greater", how Comparison.AtMost " or less", how Comparison.Exactly ""]

-- | A measure of something against another of its own, the pronoun given: "power
-- greater than its toughness".
outgrown :: String -> String -> Grammar.Grammar s Conjunct
outgrown joint whose =
  let own (comparison, words_) =
        [ sides words_ "power" "toughness" (Filter.Measures (Measures.MkMeasures Measure.Power comparison (Operand.Own Measure.Toughness))),
          sides words_ "toughness" "power" (Filter.Measures (Measures.MkMeasures Measure.Toughness comparison (Operand.Own Measure.Power)))
        ]
      sides words_ a c = Grammar.exactly (a <> joint <> words_ <> whose <> " " <> c)
   in Grammar.choice (Foldable.concatMap own [(Comparison.GreaterThan, "greater than "), (Comparison.Exactly, "equal to ")] <> [Grammar.exactly ("power" <> joint <> "greater than " <> whose <> " base power") (Filter.Measures (Measures.MkMeasures Measure.Power Comparison.GreaterThan (Operand.Own Measure.BasePower)))])

-- | A measure against the number given: "power X or less".
compared :: Grammar.Grammar s Operand.Operand -> Grammar.Grammar s Conjunct
compared = comparedBy " "

comparedBy :: String -> Grammar.Grammar s Operand.Operand -> Grammar.Grammar s Conjunct
comparedBy joint number =
  let how comparison suffix =
        Grammar.embed
          (\(m, n) -> Filter.Measures (Measures.MkMeasures m comparison n))
          (\f -> case f of Filter.Measures (Measures.MkMeasures m _ n) -> Just (m, n); _ -> Nothing)
          (Grammar.after (Grammar.both (Grammar.after characteristic joint) number) suffix)
   in Grammar.choice [how Comparison.AtLeast " or greater", how Comparison.AtMost " or less", how Comparison.Exactly ""]

characteristic :: Grammar.Grammar s Measure.Measure
characteristic =
  Grammar.spelled
    [ (Text.pack "power", Measure.Power),
      (Text.pack "toughness", Measure.Toughness),
      (Text.pack "base power", Measure.BasePower),
      (Text.pack "mana value", Measure.ManaValue)
    ]

-- | X in a description (CR 107.3): of a target, the number its slot holds, and of
-- anything else the one announced.
variable :: Grammar.Grammar Scope.Scope Operand.Operand
variable =
  let announced = Quantity.InSlot Target.xSlot
      direct = Operand.AmountInSlot Target.xSlot
   in Grammar.MkGrammar
        { Grammar.opens = Grammar.opens Number.x,
          Grammar.parse = \s t -> do
            (q, after, rest) <- Grammar.parse Number.x s t
            Monad.guard (q /= announced || Scope.known s >= (if Maybe.isJust (Scope.limit s) then Scope.Announced else Scope.Paid))
            o <- Attempt.each $ case Scope.limit s of
              Just _ -> Operand.EnclosingAmount : (Monad.guard (Scope.lax s) *> (Monad.guard (q == announced) *> [direct]) <> (case q of Quantity.Measure m -> [Operand.OfSource m]; _ -> []))
              Nothing -> Monad.guard (q == announced) *> [direct]
            pure (o, after, rest),
          Grammar.render = \s o -> case o of
            -- As card data may write a number that is the source's own.
            Operand.OfSource m | Maybe.isJust (Scope.limit s) -> Grammar.render Number.x s (Quantity.Measure m)
            Operand.EnclosingAmount -> foldMap (Grammar.render Number.x s) (Monad.join (Scope.limit s))
            _ -> Monad.guard (o == direct) *> Grammar.render Number.x s announced
        }

-- | The slot the next number worked out goes in.
nextReckoned :: Scope.Scope -> SlotName.SlotName
nextReckoned s = SlotName.MkSlotName (Text.pack ("amount" <> (if Foldable.null (Scope.reckoned s) then "" else show (Foldable.length (Scope.reckoned s) + 1))))

-- | "Lesser mana value", said of a target: than what left, as it last existed (CR
-- 603.10a), or than the source; or, of no target, than the spell cast.
lesser :: Grammar.Grammar Scope.Scope Conjunct
lesser =
  let -- What left was either of two events' (CR 603.10a), so its slot's number is
      -- worked out as the target is chosen.
      whichever m = Quantity.Count Count.MkCount {Count.scope = Scope.Type.OverBound BoundReading.BeforeMove Target.becameSlot, Count.filter = Filter.And [], Count.aggregation = Aggregation.Greatest (Quantity.Measure m)}
      either_ s = Scope.departed s == Just Target.becameSlot
      -- The number the target's slot is to hold.
      holding s m after = if either_ s then after {Scope.limit = Just (Just (whichever m))} else after
      against s m = case Scope.departed s of
        Just _ | either_ s -> Just Operand.EnclosingAmount
        Just slot -> Just (Operand.OfBound (BoundMeasure.MkBoundMeasure slot m))
        Nothing | cast s -> Just (Operand.OfBound (BoundMeasure.MkBoundMeasure Trigger.castSpell m))
        Nothing -> Monad.guard (Scope.antecedent s == [Target.selfSlot]) *> Just (Operand.OfSource m)
      -- "Seek a creature card with lesser mana value" than the spell just cast,
      -- of no target.
      cast s = Maybe.isNothing (Scope.limit s) && Scope.befallen s == [Trigger.castSpell]
      gauged f = case f of
        Filter.Measures (Measures.MkMeasures m _ _) -> Just m
        _ -> Nothing
      measuring s =
        Grammar.partial
          (\m -> Monad.guard (Maybe.isJust (Scope.limit s) || cast s) *> fmap (Filter.Measures . Measures.MkMeasures m Comparison.LessThan) (against s m))
          (\f -> case f of Filter.Measures (Measures.MkMeasures m Comparison.LessThan _) -> Just m; _ -> Nothing)
          characteristic
   in Grammar.MkGrammar
        { Grammar.opens = Grammar.opens characteristic,
          Grammar.parse = \s t -> fmap (\(f, after, rest) -> (f, Foldable.foldr (holding s) after (gauged f), rest)) (Grammar.parse (measuring s) s t),
          Grammar.render = \s f -> do
            Monad.guard (not (either_ s) || Foldable.all (\m -> Scope.limit s == Just (Just (whichever m))) (gauged f))
            Monad.guard (Foldable.any (\m -> (against s m >>= \o -> Just (Filter.Measures (Measures.MkMeasures m Comparison.LessThan o))) == Just f) [Measure.Power, Measure.Toughness, Measure.ManaValue])
            Grammar.render (measuring s) s f
        }

-- | "Mana value less than or equal to ~'s power", "power greater than the number
-- of cards in your hand".
outnumbered :: Grammar.Grammar Scope.Scope Conjunct
outnumbered = surpassed " "

-- | 'outnumbered', with the words given before the comparison: "mana value is
-- less than the number of Mountains you control", "less than X".
surpassed :: String -> Grammar.Grammar Scope.Scope Conjunct
surpassed verb =
  let against (comparison, joint) =
        Grammar.embed
          (\(m, n) -> Filter.Measures (Measures.MkMeasures m comparison n))
          (\f -> case f of Filter.Measures (Measures.MkMeasures m c n) | c == comparison -> Just (m, n); _ -> Nothing)
          (Grammar.both (Grammar.after characteristic (verb <> joint)) (Grammar.choice [standard, variable]))
      -- "Mana value, power, or toughness equal to the chosen number".
      several =
        Grammar.partial
          (\(ms, n) -> Monad.guard (Foldable.length ms > 1) *> Just (Filter.Or (fmap (\m -> Filter.Measures (Measures.MkMeasures m Comparison.Exactly n)) ms)))
          ( \f -> do
              Filter.Or fs@(Filter.Measures (Measures.MkMeasures _ _ n) : _ : _) <- Just f
              ms <- traverse (\g -> case g of Filter.Measures (Measures.MkMeasures m Comparison.Exactly o) | o == n -> Just m; _ -> Nothing) fs
              Just (ms, n)
          )
          (Grammar.both (Grammar.after (Grammar.listed "or" characteristic) (verb <> "equal to ")) theNumber)
   in Grammar.choice
        ( several
            : fmap against [(Comparison.AtMost, "less than or equal to "), (Comparison.LessThan, "less than "), (Comparison.GreaterThan, "greater than "), (Comparison.Exactly, "equal to "), (Comparison.AtLeast, "greater than or equal to ")]
              <> fmap (Scope.rarely . against) [(Comparison.AtMost, "equal to or less than "), (Comparison.AtLeast, "equal to or greater than ")]
        )

-- | "The chosen number", which the source chose as it entered (CR 607.2d).
theNumber :: Grammar.Grammar Scope.Scope Operand.Operand
theNumber = having (Set.member Scope.Number) (Grammar.exactly "the chosen number" Operand.ChosenNumber)

-- | The number a description is measured against. A target's slot holds it (CR
-- 601.2c); an instruction works it out first, its source perhaps sacrificed; and
-- anywhere else it is what the source or you have.
standard :: Grammar.Grammar Scope.Scope Operand.Operand
standard =
  let amount s = case Scope.amounts s of Scope.MkAmounts g -> g
      bound q = case q of
        Quantity.AgainstSlot (AgainstSlot.MkAgainstSlot slot (Quantity.Measure m)) -> Just (Operand.OfBound (BoundMeasure.MkBoundMeasure slot m))
        _ -> Nothing
      -- What a slot holds already.
      held q = case q of
        Quantity.InSlot slot -> Just (Operand.AmountInSlot slot)
        _ -> bound q
      own q = case q of
        Quantity.Measure m -> Just (Operand.OfSource m)
        _ -> bound q
      still q = case q of
        Quantity.ObjectCounters (CounterKind.Named k) -> Just (Operand.OfSourceCounters k)
        Quantity.PlayerCounters (PlayerCounterTally.MkPlayerCounterTally (PlayerRef.Relative PlayerRelation.You) (Just k)) -> Just (Operand.Yours (PlayerMeasure.CountersOf k))
        Quantity.LifeTotal (PlayerRef.Relative PlayerRelation.You) -> Just (Operand.Yours PlayerMeasure.LifeTotal)
        Quantity.ChosenNumber ChoiceOrdinal.Latest Nothing -> Just Operand.ChosenNumber
        _ -> own q
      stands o = case o of
        Operand.OfSource m -> Just (Quantity.Measure m)
        Operand.OfBound (BoundMeasure.MkBoundMeasure slot m) -> Just (Quantity.AgainstSlot (AgainstSlot.MkAgainstSlot slot (Quantity.Measure m)))
        Operand.OfSourceCounters k -> Just (Quantity.ObjectCounters (CounterKind.Named k))
        Operand.Yours (PlayerMeasure.CountersOf k) -> Just (Quantity.PlayerCounters (PlayerCounterTally.MkPlayerCounterTally (PlayerRef.Relative PlayerRelation.You) (Just k)))
        Operand.Yours PlayerMeasure.LifeTotal -> Just (Quantity.LifeTotal (PlayerRef.Relative PlayerRelation.You))
        Operand.ChosenNumber -> Just (Quantity.ChosenNumber ChoiceOrdinal.Latest Nothing)
        _ -> Nothing
      picked = theNumber
      kept s after = after {Scope.antecedent = Scope.antecedent s, Scope.plural = Scope.plural s, Scope.limit = Scope.limit s, Scope.reckoning = Scope.reckoning s}
      inner s = s {Scope.limit = Nothing, Scope.reckoning = False}
      -- "That damage", which its slot holds already.
      befell = Grammar.partial (\q -> case q of Quantity.InSlot slot -> Just (Operand.AmountInSlot slot); _ -> Nothing) (\o -> case o of Operand.AmountInSlot slot -> Just (Quantity.InSlot slot); _ -> Nothing) (Number.thatMuch "that damage")
      -- What is asked of each that may be the target, whose controller "its" is.
      reckonedOf s = if Maybe.isJust (Scope.limit s) then Grammar.choice [ofCandidate, amount s] else amount s
      ofCandidate = Grammar.exactly "the number of cards in its controller's graveyard" (Quantity.Count (Count.MkCount (Scope.Type.InZone (InZone.MkInZone Zone.Graveyard PlayerRef.Candidate)) (Filter.And []) Aggregation.Members))
      counted =
        Grammar.MkGrammar
          { Grammar.opens = Grammar.anything,
            Grammar.parse = \s t -> do
              -- Its own is 'outgrown'.
              Monad.guard (not (Foldable.any (\w -> Text.isPrefixOf (Text.pack w) t) ["its ", "their "]))
              (q, after, rest) <- Grammar.parse (reckonedOf s) (inner s) t
              let sound = kept s after
              case Scope.limit s of
                Just _ -> case own q of
                  Just o -> pure (o, sound, rest)
                  -- Targets are chosen before a cost is paid (CR 601.2c, CR 601.2h).
                  Nothing | q == Quantity.InSlot Target.removedCountersSlot -> Monad.mzero
                  Nothing -> pure (Operand.EnclosingAmount, sound {Scope.limit = Just (Just q)}, rest)
                Nothing
                  | Scope.reckoning s -> case held q of
                      Just o -> pure (o, sound, rest)
                      Nothing -> pure (Operand.AmountInSlot (nextReckoned s), sound {Scope.reckoned = (nextReckoned s, q) : Scope.reckoned s}, rest)
                  | otherwise -> foldMap (\o -> pure (o, sound, rest)) (still q),
            Grammar.render = \s o ->
              let q = case o of
                    Operand.EnclosingAmount -> Monad.join (Scope.limit s)
                    Operand.AmountInSlot slot -> Just (Maybe.fromMaybe (Quantity.InSlot slot) (lookup slot (Scope.reckoned s)))
                    _ -> stands o
               in foldMap (fmap (fmap (kept s)) . Grammar.render (reckonedOf s) (inner s)) q
          }
   in Grammar.choice [befell, picked, counted]

-- | No other a player may take, of those given, has more.
most :: CandidateScope.CandidateScope -> Measure.Measure -> Conjunct
most scope m = Filter.Measures (Measures.MkMeasures m Comparison.AtLeast (Operand.OfEachOtherCandidate (OtherCandidates.MkOtherCandidates m scope)))

-- | "Creature with the greatest power among creatures on the battlefield": no
-- other a player may take has more.
foremost :: Kind -> Grammar.Grammar Scope.Scope [Conjunct] -> Grammar.Grammar Scope.Scope [Conjunct]
foremost kind plain =
  let mostOf f = case f of
        Filter.Measures (Measures.MkMeasures m Comparison.AtLeast (Operand.OfEachOtherCandidate (OtherCandidates.MkOtherCandidates _ scope))) | f == most scope m -> Just (scope, m)
        _ -> Nothing
      theirs = Filter.HeldBy Holder.Controller (ControllerRelation.Related PlayerRelation.Opponent)
      nouns_ = filter (\f -> not (isHeld f) && Maybe.isNothing (rank f))
      -- Whether it says who else is measured, and of whom.
      among = ranked chosen_ most mostOf
      ranked said_ top topOf scope beside literal =
        Grammar.partial
          (\((fs, m), gs) -> Monad.guard (List.sort (nouns_ fs) == List.sort gs) *> Just (fs <> beside <> [top scope m]))
          (\fs -> case List.partition (Maybe.isJust . topOf) fs of ([f], others) | Just (held, m) <- topOf f, held == scope, Foldable.all (\b -> Foldable.elem b others) beside -> let rest = filter (\g -> Foldable.notElem g beside) others in Just ((rest, m), nouns_ rest); _ -> Nothing)
          (Grammar.both said_ (Grammar.before " among " (Grammar.after (nouns kind Oracle.Filter.Plural) literal)))
      chosen_ = Grammar.both plain (Grammar.before " with the greatest " characteristic)
      -- The least of them, of permanents you don't control.
      fewest scope m = Filter.Measures (Measures.MkMeasures m Comparison.AtMost (Operand.OfEachOtherCandidate (OtherCandidates.MkOtherCandidates m scope)))
      fewestOf f = case f of
        Filter.Measures (Measures.MkMeasures m Comparison.AtMost (Operand.OfEachOtherCandidate (OtherCandidates.MkOtherCandidates _ scope))) | f == fewest scope m -> Just (scope, m)
        _ -> Nothing
      unheldLeast = ranked (Grammar.both plain (Grammar.before " with the lowest " characteristic)) fewest fewestOf CandidateScope.EveryCandidate [] " you don't control"
      alone =
        Grammar.partial
          (\(fs, m) -> Monad.guard (Foldable.any isHeld fs) *> Just (fs <> [most CandidateScope.SameController m]))
          (\fs -> case List.partition (Maybe.isJust . mostOf) fs of ([f], others) | Just (CandidateScope.SameController, m) <- mostOf f, Foldable.any isHeld others -> Just (others, m); _ -> Nothing)
          chosen_
      -- Of a player choosing among them, whose they are is said nowhere else.
      theirOwn =
        let named s = among CandidateScope.SameController (foldMap (pure . Filter.HeldByBound Holder.Controller) (Scope.chooser s)) " they control"
         in Grammar.MkGrammar {Grammar.opens = Grammar.opens (named Scope.empty), Grammar.parse = \s t -> Grammar.parse (named s) s t, Grammar.render = \s fs -> Grammar.render (named s) s fs}
      -- "Creature they control with the greatest power", said before what is
      -- measured, if that is said.
      heldFirst =
        let whose :: Scope.Scope -> [Conjunct]
            whose s = foldMap (pure . Filter.HeldByBound Holder.Controller) (Scope.chooser s)
            unheld = Grammar.admitting (const (not . Foldable.any isHeld)) plain
            said = Grammar.both (Grammar.after unheld " they control") (Grammar.before " with the greatest " characteristic)
            compared_ = Grammar.choice [Grammar.partial (Just . Just) id (Grammar.before " among " (Grammar.after (nouns kind Oracle.Filter.Plural) " they control")), Grammar.exactly "" Nothing]
            named s =
              Grammar.partial
                (\((fs, m), gs) -> Monad.guard (maybe True ((== List.sort (nouns_ fs)) . List.sort) gs) *> Just (fs <> whose s <> [most CandidateScope.SameController m]))
                (const Nothing)
                (Grammar.both said compared_)
            worded s fs = case List.partition (Maybe.isJust . mostOf) fs of
              ([f], others)
                | Just (CandidateScope.SameController, m) <- mostOf f,
                  Foldable.all (\b -> Foldable.elem b others) (whose s) ->
                    let rest = filter (\g -> Foldable.notElem g (whose s)) others in [((rest, m), Just (nouns_ rest)), ((rest, m), Nothing)]
              _ -> []
         in Grammar.MkGrammar {Grammar.opens = Grammar.opens said, Grammar.parse = \s t -> Grammar.parse (named s) s t, Grammar.render = \s fs -> foldMap (Grammar.render (Grammar.both said compared_) s) (worded s fs)}
   in Grammar.whereSaid [" with the greatest ", " with the lowest "] $
        Grammar.choice
          [ among CandidateScope.EveryCandidate [] " on the battlefield",
            theirOwn,
            among CandidateScope.SameController [] " that player controls",
            among CandidateScope.EveryCandidate [theirs] " your opponents control",
            alone,
            unheldLeast,
            Scope.rarely heldFirst
          ]

-- | What one of a filter's permanents may be called: "Hero", "land".
callings :: Conjunct -> [Text.Text]
callings =
  let noun f = case f of
        Filter.HasSubtype s -> [Subtype.subtypeWord s]
        Filter.HasCardType t -> [Oracle.Filter.cardType Oracle.Filter.Singular t]
        _ -> []
   in Foldable.concatMap noun . conjuncts
