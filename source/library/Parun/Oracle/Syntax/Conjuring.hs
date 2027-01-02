{-# LANGUAGE Safe #-}

-- Alchemy's cards out of nowhere and out of a library: conjured, drafted from a
-- spellbook, sought and heisted, and what is done next with those. Digital-only,
-- so Arena's own text is the authority.
module Parun.Oracle.Syntax.Conjuring where

import qualified Control.Monad as Monad
import qualified Data.Bifunctor as Bifunctor
import qualified Data.Char as Char
import qualified Data.Foldable as Foldable
import qualified Data.List as List
import Data.List.NonEmpty (NonEmpty ((:|)))
import qualified Data.List.NonEmpty as NonEmpty
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified Data.Tuple as Tuple
import qualified Parun.Extra.Integer as Integer
import qualified Parun.Oracle.Filter as Oracle.Filter
import qualified Parun.Oracle.Syntax.Attaching as Attaching
import qualified Parun.Oracle.Syntax.Attempt as Attempt
import qualified Parun.Oracle.Syntax.Cost as Cost
import qualified Parun.Oracle.Syntax.Count as Count
import qualified Parun.Oracle.Syntax.CounterWord as CounterWord
import qualified Parun.Oracle.Syntax.Grammar as Grammar
import qualified Parun.Oracle.Syntax.Library as Library
import qualified Parun.Oracle.Syntax.Move as Move
import qualified Parun.Oracle.Syntax.Noun as Noun
import qualified Parun.Oracle.Syntax.Number as Number
import qualified Parun.Oracle.Syntax.PhraseBook as PhraseBook
import qualified Parun.Oracle.Syntax.Pile as Pile
import qualified Parun.Oracle.Syntax.Reference as Reference
import qualified Parun.Oracle.Syntax.Scope as Scope
import qualified Parun.Oracle.Syntax.Searching as Searching
import qualified Parun.Oracle.Target as Target
import qualified Parun.Types.ActivatedAbility as ActivatedAbility
import qualified Parun.Types.Aggregation as Aggregation
import qualified Parun.Types.Arithmetic as Arithmetic
import qualified Parun.Types.AtMost as AtMost
import qualified Parun.Types.BindAmount as BindAmount
import qualified Parun.Types.BindObjects as BindObjects
import qualified Parun.Types.BoundMeasure as BoundMeasure
import qualified Parun.Types.Card as Card
import qualified Parun.Types.CardName as CardName
import qualified Parun.Types.CardSelection as CardSelection
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.ChosenCardFromAmong as ChosenCardFromAmong
import qualified Parun.Types.Clause as Clause
import qualified Parun.Types.Cloak as Cloak
import qualified Parun.Types.Comparison as Comparison
import qualified Parun.Types.Conjure as Conjure
import qualified Parun.Types.ConjureCards as ConjureCards
import qualified Parun.Types.ConjureDestination as ConjureDestination
import qualified Parun.Types.ConjureEntry as ConjureEntry
import qualified Parun.Types.ConjurePart as ConjurePart
import qualified Parun.Types.Count as Count.Type
import qualified Parun.Types.Discard as Discard
import qualified Parun.Types.Duration as Duration
import qualified Parun.Types.EachCardFromAmong as EachCardFromAmong
import qualified Parun.Types.EachCardInHiddenZone as EachCardInHiddenZone
import qualified Parun.Types.Effect as Effect
import qualified Parun.Types.EntryController as EntryController
import qualified Parun.Types.EntryR as EntryR
import qualified Parun.Types.EntryRewrite as EntryRewrite
import qualified Parun.Types.EntryRiders as EntryRiders
import qualified Parun.Types.Face as Face
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.ForEachNumber as ForEachNumber
import qualified Parun.Types.FromReference as FromReference
import qualified Parun.Types.HiddenZone as HiddenZone
import qualified Parun.Types.HowMany as HowMany
import qualified Parun.Types.InZone as InZone
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.LibraryDepth as LibraryDepth
import qualified Parun.Types.LibraryPlacement as LibraryPlacement
import qualified Parun.Types.ManaSpending as ManaSpending
import qualified Parun.Types.Measure as Measure
import qualified Parun.Types.Measures as Measures
import qualified Parun.Types.Modal as Modal
import qualified Parun.Types.Mode as Mode
import qualified Parun.Types.MoveToZone as MoveToZone
import qualified Parun.Types.ObjectRef as ObjectRef
import qualified Parun.Types.Operand as Operand
import qualified Parun.Types.PermissionVerb as PermissionVerb
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.PlayerScope as PlayerScope
import qualified Parun.Types.Plus as Plus
import qualified Parun.Types.PrintedReplacement as PrintedReplacement
import qualified Parun.Types.PutCounters as PutCounters
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.RandomCard as RandomCard
import qualified Parun.Types.RepeatIf as RepeatIf
import qualified Parun.Types.ReplacementEffect as ReplacementEffect
import qualified Parun.Types.Reveal as Reveal
import qualified Parun.Types.Scope as Scope.Type
import qualified Parun.Types.ShuffleIntoLibrary as ShuffleIntoLibrary
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.TapState as TapState
import qualified Parun.Types.TheseDiscard as TheseDiscard
import qualified Parun.Types.TopOfLibrary as TopOfLibrary
import qualified Parun.Types.TriggeredAbility as TriggeredAbility
import qualified Parun.Types.Zone as Zone
import qualified Parun.Types.ZoneScope as ZoneScope

type Grammar = Reference.Grammar

type Effect = Pile.Effect

-- | How many of which cards, and who or what picks them.
type Conjured = (Quantity.Quantity, (ConjureCards.ConjureCards Card.Card, CardSelection.CardSelection))

-- | What a player conjures, drafts or seeks, given their verb.
performs :: (String -> String -> String) -> PlayerRef.PlayerRef -> [Grammar Effect]
performs verb who = [conjures verb who, drafts verb who, seeks verb who, plucks verb who] <> (Monad.guard (who == Reference.you) *> [wagered, cloaks, manifests])

-- | Whom such an instruction is told to.
actor :: Effect -> [PlayerRef.PlayerRef]
actor e = case e of
  Effect.Conjure c -> [Conjure.conjurer c]
  Effect.MoveToZone m | ObjectRef.RandomCard c <- MoveToZone.ref m -> [RandomCard.player c]
  _ -> []

their :: PlayerRef.PlayerRef -> String -> String
their who rest = (if who == Reference.you then "your " else "their ") <> rest

conjuring :: PlayerRef.PlayerRef -> Bool -> (Conjured, ConjureDestination.ConjureDestination) -> Effect
conjuring who drafted ((n, (cards, selection)), to) =
  Effect.Conjure
    Conjure.MkConjure
      { Conjure.quantity = n,
        Conjure.cards = cards,
        Conjure.selection = selection,
        Conjure.drafted = drafted,
        Conjure.destination = to,
        Conjure.slot = Nothing,
        Conjure.conjurer = who,
        Conjure.owner = Nothing,
        Conjure.also = []
      }

conjured :: Effect -> Maybe (Conjured, ConjureDestination.ConjureDestination)
conjured e = case e of
  Effect.Conjure c | Foldable.null (Conjure.also c) -> Just ((Conjure.quantity c, (Conjure.cards c, Conjure.selection c)), Conjure.destination c)
  _ -> Nothing

-- | "Conjure a card named Ornithopter into your hand", after which "it", "that
-- card" and "the duplicate" are what was conjured.
conjures :: (String -> String -> String) -> PlayerRef.PlayerRef -> Grammar Effect
conjures verb who =
  named . Grammar.before (verb "conjure" "conjures") $
    Grammar.choice
      [ Grammar.embed (conjuring who False) conjured (Grammar.both (Grammar.choice [called, eitherOf, duplicates, picked, spellbound]) (destination who)),
        paired who,
        oneOfEach who
      ]

-- | "Conjure a duplicate of a random creature card from an opponent's library into
-- your hand", the card picked first
-- (docs/decisions/which-opponents-library-clone-crafter-picks-from.md).
fetches :: Grammar [Effect]
fetches =
  let random = SlotName.MkSlotName (Text.pack "random")
      libraries f = ObjectRef.EachCardInHiddenZone EachCardInHiddenZone.MkEachCardInHiddenZone {EachCardInHiddenZone.zone = HiddenZone.Library, EachCardInHiddenZone.scope = ZoneScope.Scoped (PlayerScope.Related PlayerRelation.Opponent), EachCardInHiddenZone.filter = Just f}
      make f =
        [ Effect.BindObjects BindObjects.MkBindObjects {BindObjects.objects = ObjectRef.OneAmong CardSelection.AtRandom (libraries f), BindObjects.slot = random, BindObjects.act = Nothing},
          conjuring Reference.you False ((Quantity.Literal 1, (ConjureCards.Duplicate (ObjectRef.InSlot random), Conjure.defaultSelection)), ConjureDestination.Hand)
        ]
      match es = case es of
        [Effect.BindObjects b, _] | ObjectRef.OneAmong _ (ObjectRef.EachCardInHiddenZone c) <- BindObjects.objects b -> EachCardInHiddenZone.filter c
        _ -> Nothing
      get es = case es of
        [_, Effect.Conjure c] -> Conjure.slot c
        _ -> Nothing
      set slot es = case es of
        [b, Effect.Conjure c] -> [b, Effect.Conjure c {Conjure.slot = slot}]
        _ -> es
   in Reference.filling "conjured" get set (\slot _ -> held slot True [Text.pack "duplicate", Text.pack "card"] False) . Reference.forgetting $
        Grammar.embed make match (Grammar.before "conjure a duplicate of a random " (Grammar.closed (Noun.filtered (Noun.phrase Noun.Card Oracle.Filter.Singular)) " from an opponent's library into your hand"))

-- | "Conjure ~'s spellbook into your library twice, then shuffle": every card of
-- it, two of each, as one action (CR 608.2f).
stocks :: Grammar [Effect]
stocks =
  let make cards =
        [ case conjuring Reference.you False ((Quantity.Literal (titled cards), (cards, CardSelection.ByChoice)), ConjureDestination.Library Nothing) of
            Effect.Conjure c -> Effect.Conjure c {Conjure.also = [ConjurePart.MkConjurePart {ConjurePart.quantity = Conjure.quantity c, ConjurePart.cards = cards}]}
            e -> e,
          Effect.Shuffle Reference.you
        ]
      match es = case es of
        [Effect.Conjure c, _] -> Just (Conjure.cards c)
        _ -> Nothing
   in Reference.forgetting . Grammar.embed make match $
        Grammar.before "conjure " (Grammar.after spellbook " into your library twice, then shuffle")

-- | "That player drafts a card from ~'s spellbook and reveals it" (CR 701.20a).
unveils :: Grammar [Effect]
unveils =
  let slot = SlotName.MkSlotName (Text.pack "drafted")
      make (who, cards) =
        [ case conjuring (PlayerRef.InSlot who) True ((Quantity.Literal 1, (cards, CardSelection.ByChoice)), ConjureDestination.Hand) of
            Effect.Conjure c -> Effect.Conjure c {Conjure.slot = Just slot}
            e -> e,
          Effect.Reveal Reveal.MkReveal {Reveal.ref = ObjectRef.InSlot slot, Reveal.slot = Nothing, Reveal.revealer = Nothing}
        ]
      match es = case es of
        [Effect.Conjure c, _] | PlayerRef.InSlot who <- Conjure.conjurer c -> Just (who, Conjure.cards c)
        _ -> Nothing
   in Reference.forgetting . Grammar.embed make match $
        Grammar.both (Grammar.after Reference.thatPlayer " drafts a card from ") (Grammar.after spellbook " and reveals it")

-- | "Conjure a card named Darksteel Ingot and a card named Darksteel Plate into
-- your hand", as one action (CR 608.2f).
conjuresBoth :: Grammar Effect
conjuresBoth =
  let make ((a, (n, (cards, _))), to) = case conjuring Reference.you False (a, to) of
        Effect.Conjure c -> Effect.Conjure c {Conjure.also = [ConjurePart.MkConjurePart {ConjurePart.quantity = n, ConjurePart.cards = cards}]}
        e -> e
      match e = case e of
        Effect.Conjure c | [part] <- Conjure.also c -> do
          (a, to) <- conjured (Effect.Conjure c {Conjure.also = []})
          Monad.mfilter ((== e) . make) (Just ((a, (ConjurePart.quantity part, (ConjurePart.cards part, Conjure.defaultSelection))), to))
        _ -> Nothing
   in Reference.forgetting . Grammar.embed make match . Grammar.before "conjure " $
        Grammar.both (Grammar.both called (Grammar.before " and " called)) (destination Reference.you)

-- | "Conjure three cards named Sunscorched Desert into the top ten cards of each
-- player's library at random": as many for each, whose cards they are.
strews :: Grammar Effect
strews =
  let everyone = PlayerRef.Relative PlayerRelation.AnyPlayer
      make (c, n) = case conjuring Reference.you False (c, ConjureDestination.Library (Just (LibraryDepth.AtRandomInTop (Integer.toNaturalSaturating n)))) of
        Effect.Conjure x -> Effect.Conjure x {Conjure.owner = Just everyone}
        e -> e
      match e = case conjured e of
        Just (c, ConjureDestination.Library (Just (LibraryDepth.AtRandomInTop n))) -> Just (c, toInteger n)
        _ -> Nothing
   in Grammar.mentioning " cards of each player's library at random" . Reference.forgetting . Grammar.embed make match . Grammar.before "conjure " $
        Grammar.both called (Grammar.before " into the top " (Grammar.after Number.several " cards of each player's library at random"))

-- | "Draft a card from ~'s spellbook", one of three drawn at random from it,
-- which is put into its drafter's hand unless they are told to exile it.
drafts :: (String -> String -> String) -> PlayerRef.PlayerRef -> Grammar Effect
drafts verb who =
  let whole ((n, cards), to) = ((n, (cards, CardSelection.ByChoice)), to)
      match (c, to) = case c of
        (n, (cards, CardSelection.ByChoice)) -> Just ((n, cards), to)
        _ -> Nothing
      kept = Grammar.choice [inHand, Grammar.exactly " and exile it" (ConjureDestination.Exile False), Grammar.exactly " and exile it face down" (ConjureDestination.Exile True)]
      -- What is exiled was never in the hand.
      inHand = let hand = Grammar.exactly "" ConjureDestination.Hand in hand {Grammar.parse = \s t -> Monad.guard (not (Text.isPrefixOf (Text.pack " and exile it") t)) *> Grammar.parse hand s t}
      often = Grammar.choice [Grammar.exactly "" (Quantity.Literal 1), Grammar.exactly " twice" (Quantity.Literal 2)]
   in named . Grammar.embed (conjuring who True . whole) (conjured Monad.>=> match) $
        Grammar.both (Grammar.partial (\(cards, n) -> Just (n, cards)) (\(n, cards) -> Just (cards, n)) (Grammar.both (Grammar.before (verb "draft" "drafts" <> "a card from ") spellbook) often)) kept

-- | "Conjure a random card from ~'s spellbook into exile face down with three egg
-- counters on it", after which "it gains" an ability there.
incubates :: Grammar [Effect]
incubates =
  let slot = SlotName.MkSlotName (Text.pack "conjured")
      holding to e = case e of
        Effect.Conjure c -> Effect.Conjure c {Conjure.slot = to}
        _ -> e
      make (cards, (kind, n)) =
        [ holding (Just slot) (conjuring Reference.you False (cards, ConjureDestination.Exile True)),
          PhraseBook.tallying kind n (ObjectRef.InSlot slot)
        ]
      match es = case es of
        [e, Effect.PutCounters p] | Just (cards, _) <- conjured (holding Nothing e) -> Just (cards, (PutCounters.kind p, PutCounters.quantity p))
        _ -> Nothing
      counters =
        Grammar.partial
          (\(n, kind) -> Just (kind, Quantity.Literal n))
          (\(kind, n) -> case n of Quantity.Literal k -> Just (k, kind); _ -> Nothing)
          (Grammar.both (Grammar.after Number.several " ") CounterWord.counterKind)
   in Grammar.mentioning " into exile face down with "
        . Reference.noting (\_ s -> (held slot False [Text.pack "card"] False s) {Scope.exiled = Just (slot, False), Scope.filled = Set.insert slot (Scope.filled s)})
        . Reference.forgetting
        . Grammar.embed make match
        $ Grammar.before "conjure " (Grammar.both (Grammar.after spellbound " into exile face down with ") (Grammar.after counters " counters on it"))

-- | What was conjured, held where later words speak of it.
named :: Grammar Effect -> Grammar Effect
named =
  let get e = case e of
        Effect.Conjure c -> Conjure.slot c
        _ -> Nothing
      set slot e = case e of
        Effect.Conjure c -> Effect.Conjure c {Conjure.slot = slot}
        _ -> e
      copied e = case fmap (fst . snd . fst) (conjured (foremost e)) of
        Just (ConjureCards.Duplicate _) -> True
        _ -> False
      calling e = fmap Text.pack ((Monad.guard (copied e) *> ["duplicate"]) <> ["card"]) <> (Monad.guard (not (there e)) *> kinds e)
      -- "That creature", of one conjured onto the battlefield.
      kinds e = case fmap (fst . snd . fst) (conjured (foremost e)) of
        Just (ConjureCards.Reference r) -> Noun.callings (FromReference.filter r)
        _ -> []
      further e = case e of
        Effect.Conjure c -> not (Foldable.null (Conjure.also c))
        _ -> False
      -- Of targets, as many as were named.
      numerous e s =
        further e || case fmap fst (conjured (foremost e)) of
          Just (n, (ConjureCards.Duplicate (ObjectRef.InSlot _), _)) -> n /= Quantity.Literal 1 || Scope.plural s
          Just (n, (ConjureCards.Duplicate (ObjectRef.TopOfLibrary _), _)) -> n /= Quantity.Literal 1
          Just (_, (ConjureCards.Duplicate _, _)) -> True
          Just (n, _) -> n /= Quantity.Literal 1 && n /= atMostOne n
          Nothing -> False
      banished slot e s = case fmap snd (conjured (foremost e)) of
        Just (ConjureDestination.Exile _) -> s {Scope.exiled = Just (slot, numerous e s)}
        _ -> s
      there e = case fmap snd (conjured (foremost e)) of
        Just (ConjureDestination.Battlefield _) -> False
        _ -> True
   in Reference.filling "conjured" get set (\slot e s -> held slot (there e) (calling e) (numerous e s) (banished slot e s)) . Reference.forgetting

-- | The scope once cards in a slot were named, and whether they are to be put
-- elsewhere by the words after.
held :: SlotName.SlotName -> Bool -> [Text.Text] -> Bool -> Scope.Scope -> Scope.Scope
held slot loose words_ plural s = s {Scope.antecedent = [slot], Scope.called = words_, Scope.gathered = Nothing, Scope.plural = plural, Scope.loosed = Monad.guard loose *> Just slot, Scope.risen = Nothing, Scope.arrived = Nothing}

-- | So many cards of the reference (CR 108.1), which is all a name alone tells of
-- one.
reference :: Filter.Filter Keyword.Keyword -> Maybe Quantity.Quantity -> ConjureCards.ConjureCards Card.Card
reference f n = ConjureCards.Reference FromReference.MkFromReference {FromReference.filter = f, FromReference.amount = n, FromReference.set = Nothing, FromReference.pool = Nothing}

-- | "A card named Ornithopter", "four cards named Lightning Bolt".
called :: Grammar Conjured
called =
  Grammar.embed
    (Bifunctor.second (\name -> (reference (Filter.HasName name) Nothing, Conjure.defaultSelection)))
    (\(n, (cards, _)) -> case cards of ConjureCards.Reference r | Filter.HasName name <- FromReference.filter r -> Just (n, name); _ -> Nothing)
    (Grammar.both (Grammar.after (Number.counted "card" "cards") " named ") Reference.cardName)

-- | "A card named Ionize or a card named Electrolyze", whichever its conjurer picks.
eitherOf :: Grammar Conjured
eitherOf =
  let card = Grammar.before "a card named " Reference.cardName
   in Grammar.mentioning " or a card named " $
        Grammar.embed
          (\(a, b) -> (Conjure.defaultQuantity, (among (a :| [b]), CardSelection.ByChoice)))
          (\(_, (cards, _)) -> case cards of ConjureCards.Reference r | Filter.Or [Filter.HasName a, Filter.HasName b] <- FromReference.filter r -> Just (a, b); _ -> Nothing)
          (Grammar.both (Grammar.after card " or ") card)

-- | "If X is 1 or more, conjure a random creature card with mana value X into your
-- hand": one card where X is that much and none where it is 0.
wagered :: Grammar Effect
wagered =
  let make ((_, (cards, how)), to) = case cards of
        ConjureCards.Reference r | Just x <- FromReference.amount r -> Just (conjuring Reference.you False ((atMostOne x, (cards, how)), to))
        _ -> Nothing
      match e = do
        ((_, (cards, how)), to) <- conjured e
        Monad.mfilter ((== Just e) . make) (Just ((Conjure.defaultQuantity, (cards, how)), to))
   in Grammar.mentioning "if X is 1 or more, " . named . Grammar.partial make match $
        Grammar.before "if X is 1 or more, conjure " (Grammar.both picked (destination Reference.you))

-- | One, or none where the number is 0.
atMostOne :: Quantity.Quantity -> Quantity.Quantity
atMostOne n = case n of
  Quantity.AtMost (AtMost.MkAtMost x (Quantity.Literal 1 :| [])) -> atMostOne x
  _ -> Quantity.AtMost (AtMost.MkAtMost n (Quantity.Literal 1 :| []))

-- | "Cloak it", of a card just sought or conjured (CR 701.58a), after which "it" is
-- the permanent.
cloaks :: Grammar Effect
cloaks =
  let cloaking r = Effect.Cloak Cloak.MkCloak {Cloak.player = Reference.you, Cloak.cards = Just r, Cloak.shuffled = False, Cloak.tapped = TapState.Untapped, Cloak.slot = Nothing}
      match e = case e of
        Effect.Cloak c -> Cloak.cards c
        _ -> Nothing
      get e = case e of
        Effect.Cloak c -> Cloak.slot c
        _ -> Nothing
      set slot e = case e of
        Effect.Cloak c -> Effect.Cloak c {Cloak.slot = slot}
        _ -> e
   in Reference.filling "cloaked" get set (\slot _ -> held slot False [] False) . Reference.forgetting . Grammar.embed cloaking match $
        Grammar.before "cloak " (Reference.inSlot (Reference.pronoun "it"))

-- | "Manifest it", "manifest those duplicates", of cards just sought or conjured
-- (CR 701.40a).
manifests :: Grammar Effect
manifests =
  let make = Library.manifested . ObjectRef.InSlot
      match e = case e of
        Effect.MoveToZone m | ObjectRef.InSlot slot <- MoveToZone.ref m -> Just slot
        _ -> Nothing
      loose s slot = Scope.loosed s == Just slot
      copied = Grammar.admitting (\s _ -> Foldable.elem (Text.pack "duplicate") (Scope.called s))
   in Reference.forgetting . Grammar.embed make match . Grammar.before "manifest " . Grammar.admitting loose $
        Grammar.choice [Reference.pronoun "it", copied (Reference.pronouns "those duplicates"), Reference.pronouns "those cards"]

-- | "A card named Steelclaw Lance and a card named Brawler's Plate onto the
-- battlefield", in one action (CR 608.2f).
paired :: PlayerRef.PlayerRef -> Grammar Effect
paired who =
  let one = reference . Filter.HasName
      also name = [ConjurePart.MkConjurePart {ConjurePart.quantity = Conjure.defaultQuantity, ConjurePart.cards = one name Nothing}]
      make ((a, b), to) = case conjuring who False ((Conjure.defaultQuantity, (one a Nothing, Conjure.defaultSelection)), to) of
        Effect.Conjure c -> Effect.Conjure c {Conjure.also = also b}
        e -> e
      match e = do
        ((_, (cards, _)), to) <- conjured (foremost e)
        a <- nameOf cards
        b <- case e of
          Effect.Conjure c | [part] <- Conjure.also c -> nameOf (ConjurePart.cards part)
          _ -> Nothing
        Monad.guard (make ((a, b), to) == e) *> Just ((a, b), to)
      nameOf cards = case cards of
        ConjureCards.Reference r | Filter.HasName name <- FromReference.filter r -> Just name
        _ -> Nothing
      card = Grammar.before "a card named " Reference.cardName
   in Grammar.mentioning " and a card named " (Grammar.embed make match (Grammar.both (Grammar.both (Grammar.after card " and ") card) (destination who)))

-- | "Cards named Urza's Mine and Urza's Tower into your library": one of each, in
-- one action likewise. A name with a comma of its own would not be told from two.
oneOfEach :: PlayerRef.PlayerRef -> Grammar Effect
oneOfEach who =
  let one name = reference (Filter.HasName name) Nothing
      also name = ConjurePart.MkConjurePart {ConjurePart.quantity = Conjure.defaultQuantity, ConjurePart.cards = one name}
      make (names, to) = case names of
        a : rest@(_ : _) | Effect.Conjure c <- conjuring who False ((Conjure.defaultQuantity, (one a, Conjure.defaultSelection)), to) -> Just (Effect.Conjure c {Conjure.also = fmap also rest})
        _ -> Nothing
      match e = do
        (_, to) <- conjured (foremost e)
        names <- case e of
          Effect.Conjure c -> traverse (nameOf . ConjurePart.cards) (Conjure.parts c)
          _ -> Nothing
        Monad.mfilter ((== Just e) . make) (Just (names, to))
      nameOf cards = case cards of
        ConjureCards.Reference r | Filter.HasName name <- FromReference.filter r -> Just name
        _ -> Nothing
      plain = Grammar.admitting (const (Text.all (/= ',') . CardName.unwrap)) Reference.cardName
   in Grammar.partial make match (Grammar.before "cards named " (Grammar.both (Grammar.listed "and" plain) (destination who)))

-- | A conjure of its first cards alone.
foremost :: Effect -> Effect
foremost e = case e of
  Effect.Conjure c -> Effect.Conjure c {Conjure.also = []}
  _ -> e

-- | "A duplicate of that card", "X duplicates of it".
duplicates :: Grammar Conjured
duplicates =
  let singular = Grammar.choice [Reference.pronoun "it", Reference.that, cast, Reference.banished False ["that card"], Reference.source, Reference.victim, Reference.targetSpell, Reference.targetPermanent Oracle.Filter.Singular, Reference.targetCardExiled Oracle.Filter.Singular, inGraveyard]
      inGraveyard = Grammar.choice [Reference.targetCardFrom PlayerRelation.You Nothing " in your graveyard" Oracle.Filter.Singular, Reference.targetCardFrom PlayerRelation.Opponent Nothing " in an opponent's graveyard" Oracle.Filter.Singular, Reference.targetCardFrom PlayerRelation.AnyPlayer Nothing " in a graveyard" Oracle.Filter.Singular]
      -- "That card", of a spell just cast.
      cast = Reference.thatCalled (\s -> Monad.guard (Foldable.elem (Text.pack "spell") (Scope.called s)) *> [Text.pack "card"])
      -- "The top card of their library".
      topmost = Grammar.admitting (const (\r -> case r of ObjectRef.TopOfLibrary t -> TopOfLibrary.count t == Quantity.Literal 1; _ -> False)) (Pile.topCards Pile.whoseLibrary)
      each = Grammar.choice [Grammar.before "each of " (Reference.targetPermanent Oracle.Filter.Plural), Reference.pronouns "each of those cards", Reference.pronouns "each of them"]
   in Grammar.embed
        (Bifunctor.second (\r -> (ConjureCards.Duplicate r, Conjure.defaultSelection)))
        (\(n, (cards, _)) -> case cards of ConjureCards.Duplicate r -> Just (n, r); _ -> Nothing)
        (Grammar.both (Grammar.after (Number.counted "duplicate" "duplicates") " of ") (Grammar.choice [Reference.inSlot (Grammar.choice [singular, each]), topmost]))

-- | "A random creature card with mana value X", "a random instant or sorcery card
-- from the Lorwyn Eclipsed expansion".
picked :: Grammar Conjured
picked =
  let phrase = Noun.filtered (Noun.phrase Noun.Card Oracle.Filter.Singular)
      asks f = Foldable.any (\g -> case g of Filter.Measures m -> Measures.operand m == Operand.EnclosingAmount; _ -> False) (Noun.conjuncts f)
      described =
        Grammar.MkGrammar
          { Grammar.opens = Grammar.opens phrase,
            Grammar.parse = \s t -> do
              let number = Maybe.fromMaybe (Quantity.InSlot Target.xSlot) (Monad.mplus (Scope.defined s) (Scope.variable s))
              -- An X paid is known by the time a card is picked, no target being chosen.
              (f, inner, rest) <- Grammar.parse phrase s {Scope.limit = Just (Just number), Scope.known = if Scope.known s >= Scope.Paid then Scope.Announced else Scope.known s} t
              let amount = Monad.guard (asks f) *> Monad.join (Scope.limit inner)
              Monad.guard (Maybe.isJust amount == asks f)
              pure ((f, amount), inner {Scope.limit = Scope.limit s, Scope.known = Scope.known s}, rest),
            Grammar.render = \s (f, amount) -> fmap (fmap (\after -> after {Scope.limit = Scope.limit s})) (Grammar.render phrase s {Scope.limit = Just amount} f)
          }
      -- "With mana value X plus 1".
      raised =
        let over n = Quantity.Arithmetic (Arithmetic.Plus (Plus.MkPlus (Quantity.InSlot Target.xSlot) (Quantity.Literal n)))
            equal = Filter.Measures (Measures.MkMeasures Measure.ManaValue Comparison.Exactly Operand.EnclosingAmount)
         in Grammar.mentioning " with mana value X plus " $
              Grammar.embed
                (\(f, n) -> (Noun.conjunction (Noun.conjuncts f <> [equal]), Just (over n)))
                (\(f, amount) -> case amount of Just (Quantity.Arithmetic (Arithmetic.Plus (Plus.MkPlus _ (Quantity.Literal n)))) -> Just (Noun.conjunction (filter (/= equal) (Noun.conjuncts f)), n); _ -> Nothing)
                (Grammar.both phrase (Grammar.before " with mana value X plus " Grammar.digits))
      within = Grammar.choice [Grammar.exactly "" Nothing, Grammar.embed Just id (Grammar.before " " PhraseBook.sets)]
   in Grammar.embed
        (\((f, n), set) -> (Quantity.Literal 1, (ConjureCards.Reference FromReference.MkFromReference {FromReference.filter = f, FromReference.amount = n, FromReference.set = set, FromReference.pool = Nothing}, CardSelection.AtRandom)))
        (\(_, (cards, _)) -> case cards of ConjureCards.Reference r | not (titles (FromReference.filter r)), Maybe.isNothing (FromReference.pool r) -> Just ((FromReference.filter r, FromReference.amount r), FromReference.set r); _ -> Nothing)
        (Grammar.before "a random " (Grammar.both (Grammar.choice [described, raised]) within))

-- | Whether it is nothing but names.
titles :: Filter.Filter Keyword.Keyword -> Bool
titles f = case f of
  Filter.HasName _ -> True
  Filter.Or fs -> Foldable.all titles fs
  _ -> False

-- | "A random card from ~'s spellbook", "two cards of your choice from ~'s
-- spellbook", "each card from" it, which leaves nothing to choose.
spellbound :: Grammar Conjured
spellbound =
  let from n selection literal = Grammar.partial (\cards -> Just (Quantity.Literal n, (cards, selection))) (\(m, (cards, how)) -> Monad.guard (m == Quantity.Literal n && how == selection) *> Just cards) (Grammar.before literal spellbook)
      several = Grammar.partial (\(n, cards) -> Just (n, (cards, CardSelection.ByChoice))) (\(n, (cards, how)) -> Monad.guard (how == CardSelection.ByChoice) *> Just (n, cards)) (Grammar.both (Grammar.after Number.manifold " cards of your choice from ") spellbook)
      every :: Grammar Conjured
      every = Grammar.partial (\cards -> Just (Quantity.Literal (titled cards), (cards, CardSelection.ByChoice))) (\(n, (cards, how)) -> Monad.guard (n == Quantity.Literal (titled cards) && how == CardSelection.ByChoice && titled cards > 1) *> Just cards) (Grammar.before "each card from " spellbook)
      -- "A card with mana value equal to the number of counters on it from ~'s
      -- spellbook".
      valued =
        Grammar.partial
          (\(q, cards) -> case cards of ConjureCards.Reference r | Maybe.isNothing (FromReference.amount r) -> Just (Conjure.defaultQuantity, (ConjureCards.Reference r {FromReference.filter = Filter.And [FromReference.filter r, equal], FromReference.amount = Just q}, CardSelection.ByChoice)); _ -> Nothing)
          (\(n, (cards, how)) -> case cards of ConjureCards.Reference r | n == Conjure.defaultQuantity, how == CardSelection.ByChoice, Filter.And [f, g] <- FromReference.filter r, g == equal -> fmap (\q -> (q, ConjureCards.Reference r {FromReference.filter = f, FromReference.amount = Nothing})) (FromReference.amount r); _ -> Nothing)
          (Grammar.mentioning " with mana value equal to " (Grammar.both (Grammar.before "a card with mana value equal to " (Grammar.after Count.amount " from ")) spellbook))
      equal = Filter.Measures (Measures.MkMeasures Measure.ManaValue Comparison.Exactly Operand.EnclosingAmount)
      -- "X random cards".
      scattered = Grammar.partial (\(n, cards) -> Just (n, (cards, CardSelection.AtRandom))) (\(n, (cards, how)) -> Monad.guard (how == CardSelection.AtRandom) *> Just (n, cards)) (Grammar.both (Grammar.after Number.manifold " random cards from ") spellbook)
   in Grammar.choice [valued, scattered, from 1 CardSelection.AtRandom "a random card from ", from 1 CardSelection.ByChoice "a card of your choice from ", every, several]

-- | "For each number between 1 and X, conjure a random creature card with that mana
-- value onto the battlefield".
tiers :: Grammar Effect
tiers =
  let number = SlotName.MkSlotName (Text.pack "number")
      equal = Filter.Measures (Measures.MkMeasures Measure.ManaValue Comparison.Exactly Operand.EnclosingAmount)
      make f =
        let cards = reference (Noun.conjunction (Noun.conjuncts f <> [equal])) (Just (Quantity.InSlot number))
            one = conjuring Reference.you False ((Conjure.defaultQuantity, (cards, CardSelection.AtRandom)), ConjureDestination.Battlefield ConjureEntry.defaultValue)
         in Effect.ForEachNumber ForEachNumber.MkForEachNumber {ForEachNumber.upTo = Quantity.InSlot Target.xSlot, ForEachNumber.slot = number, ForEachNumber.body = Seq.singleton one, ForEachNumber.payGate = Nothing, ForEachNumber.individually = False}
      match e = case e of
        Effect.ForEachNumber n
          | [one] <- Foldable.toList (ForEachNumber.body n),
            Just ((_, (ConjureCards.Reference r, _)), _) <- conjured one ->
              Just (Noun.conjunction (filter (/= equal) (Noun.conjuncts (FromReference.filter r))))
        _ -> Nothing
   in Reference.forgetting . Grammar.embed make match . Grammar.before "for each number between 1 and X, conjure a random " $
        Grammar.after (Noun.filtered (Noun.phrase Noun.Card Oracle.Filter.Singular)) " with that mana value onto the battlefield"

-- | How many cards a spellbook names.
titled :: ConjureCards.ConjureCards Card.Card -> Integer
titled cards = case cards of
  ConjureCards.Reference r | Filter.Or fs <- FromReference.filter r -> List.genericLength fs
  _ -> 1

-- | "~'s spellbook", or "the Planets Spellbook", whose cards no words tell.
spellbook :: Grammar (ConjureCards.ConjureCards Card.Card)
spellbook =
  let listed s = foldMap pure (NonEmpty.nonEmpty (Scope.spellbook s))
      g s = Grammar.choice (fmap (Grammar.exactly (Reference.self <> "'s spellbook") . among) (listed s))
      (the_, noun) = (Text.pack "the ", Text.pack " spellbook")
      -- What such a book is called, with the words after it.
      entitled t = do
        after <- foldMap pure (Text.stripPrefix the_ t)
        let (name, rest) = Text.breakOn noun after
        Monad.guard (not (Text.null rest) && Text.all (\c -> Char.isAlpha c || c == ' ') name && Foldable.length (Text.words name) < 4)
        [(the_ <> name <> noun, Text.drop (Text.length noun) rest)]
   in Grammar.MkGrammar
        { Grammar.opens = Grammar.starting [Reference.self, "the "],
          Grammar.parse = \s t ->
            Grammar.parse (g s) s t <> do
              (_, rest) <- Attempt.each (entitled t)
              names <- Attempt.each (listed s)
              pure (among names, s, rest),
          Grammar.render = \s c ->
            Grammar.render (g s) s c <> do
              names <- listed s
              wanted <- foldMap pure (Scope.wanted s)
              Monad.guard (c == among names)
              (title, _) <- take 1 (Foldable.concatMap (entitled . (the_ <>)) (drop 1 (Text.splitOn the_ wanted)))
              [(title, s)]
        }

-- | One of the cards of these names.
among :: NonEmpty CardName.CardName -> ConjureCards.ConjureCards Card.Card
among names = flip reference Nothing $ case fmap Filter.HasName (NonEmpty.toList names) of
  [f] -> f
  fs -> Filter.Or fs

-- | The names in the spellbook a face's abilities conjure or draft from.
spellbooks :: Face.Face Card.Card -> [CardName.CardName]
spellbooks face =
  let titlesOf cards = case cards of
        ConjureCards.Written written | Foldable.length written > 1 -> fmap (Face.name . NonEmpty.head . Card.faces) (NonEmpty.toList written)
        ConjureCards.Reference r | Filter.Or fs <- listed (FromReference.filter r) -> Maybe.mapMaybe (\f -> case f of Filter.HasName name -> Just name; _ -> Nothing) fs
        _ -> []
      -- One of them of a mana value.
      listed f = case f of
        Filter.And [names, Filter.Measures _] -> names
        _ -> f
      done m = foldMap Mode.clauses (Modal.modes m) <> Modal.shared m
      -- What is done over again is held in one instruction.
      within e = case e of
        Effect.RepeatIf r -> Foldable.toList (RepeatIf.process r)
        _ -> [e]
      modals = Face.spell face : fmap ActivatedAbility.modal (Face.activatedAbilities face) <> fmap TriggeredAbility.modal (Face.triggeredAbilities face) <> fmap TriggeredAbility.modal (Foldable.toList (Face.delayedAbilities face))
      resolved = foldMap (foldMap (foldMap within . Clause.effects) . done) modals
      entering r = case PrintedReplacement.effect r of
        ReplacementEffect.EntryR (EntryR.MkEntryR _ (EntryRewrite.RunEffects _ es)) -> Foldable.toList es
        _ -> []
   in Foldable.fold . take 1 . filter (not . Foldable.null) $ do
        e <- resolved <> foldMap entering (Face.replacementEffects face)
        foldMap (pure . titlesOf . fst . snd . fst) (conjured (foremost e))

-- | " into your hand", " onto the battlefield tapped", " into your library
-- seventh from the top".
destination :: PlayerRef.PlayerRef -> Grammar ConjureDestination.ConjureDestination
destination who =
  let entry tapped attacking host = ConjureDestination.Battlefield ConjureEntry.MkConjureEntry {ConjureEntry.tapped = tapped, ConjureEntry.attacking = attacking, ConjureEntry.attachedTo = host, ConjureEntry.counters = Map.empty}
      -- "Tapped with eight charge counters on it" (CR 122.6a).
      laden =
        Grammar.mentioning " on it" $
          Grammar.partial
            (\(tapped, counted) -> Just (ConjureDestination.Battlefield ConjureEntry.defaultValue {ConjureEntry.tapped = tapped, ConjureEntry.counters = Map.fromList (fmap Tuple.swap counted)}))
            ( \d -> case d of
                ConjureDestination.Battlefield e | counted@(_ : _) <- Map.toList (ConjureEntry.counters e), e == ConjureEntry.defaultValue {ConjureEntry.tapped = ConjureEntry.tapped e, ConjureEntry.counters = ConjureEntry.counters e} -> Just (ConjureEntry.tapped e, fmap Tuple.swap counted)
                _ -> Nothing
            )
            (Grammar.both (Grammar.spelled [(Text.pack " onto the battlefield", TapState.Untapped), (Text.pack " onto the battlefield tapped", TapState.Tapped)]) (Grammar.before " with " (Grammar.after (Grammar.listed "and" Cost.tallied) " on it")))
      deep = Grammar.embed (ConjureDestination.Library . Just) (\d -> case d of ConjureDestination.Library x -> x; _ -> Nothing)
      reach = Grammar.embed (LibraryDepth.AtRandomInTop . Integer.toNaturalSaturating) (\d -> case d of LibraryDepth.AtRandomInTop n -> Just (toInteger n); _ -> Nothing)
      -- 'Library.nth' says how many are above it.
      nth = Grammar.embed (LibraryDepth.FromTop . Integer.toNaturalSaturating . (+ 1)) (\d -> case d of LibraryDepth.FromTop n -> Just (toInteger n - 1); _ -> Nothing)
   in Grammar.choice
        [ Grammar.exactly (" into " <> their who "hand") ConjureDestination.Hand,
          Grammar.exactly (" into " <> their who "graveyard") ConjureDestination.Graveyard,
          Grammar.exactly " into exile" (ConjureDestination.Exile False),
          Grammar.exactly " onto the battlefield" (entry TapState.Untapped False Nothing),
          Grammar.exactly " onto the battlefield tapped" (entry TapState.Tapped False Nothing),
          Grammar.exactly " onto the battlefield tapped and attacking" (entry TapState.Tapped True Nothing),
          laden,
          Grammar.embed (entry TapState.Untapped False . Just) (\d -> case d of ConjureDestination.Battlefield e -> ConjureEntry.attachedTo e; _ -> Nothing) (Grammar.before " onto the battlefield" Attaching.entering),
          Grammar.exactly (" into " <> their who "library") (ConjureDestination.Library Nothing),
          Grammar.exactly (" on top of " <> their who "library") (ConjureDestination.Library (Just (LibraryDepth.FromTop 1))),
          Grammar.exactly (" onto the top of " <> their who "library") (ConjureDestination.Library (Just (LibraryDepth.FromTop 1))),
          deep (reach (Grammar.before " into the top " (Grammar.after Number.several (" cards of " <> their who "library at random")))),
          deep (nth (Grammar.before (" into " <> their who "library ") Library.nth))
        ]

-- | "Seek a nonland card": one at random from the seeker's library, put into
-- their hand, as its reminder text says.
seeks :: (String -> String -> String) -> PlayerRef.PlayerRef -> Grammar Effect
seeks verb who =
  let one (n, f) = ObjectRef.RandomCard RandomCard.MkRandomCard {RandomCard.zone = HiddenZone.Library, RandomCard.player = who, RandomCard.filter = f, RandomCard.count = n}
      sought parts = case parts of
        first :| [] -> one first
        _ -> ObjectRef.AllOf (fmap one parts)
      part r = case r of
        ObjectRef.RandomCard c | RandomCard.zone c == HiddenZone.Library -> Just (RandomCard.count c, RandomCard.filter c)
        _ -> Nothing
      found e = case e of
        Effect.MoveToZone m -> case MoveToZone.ref m of
          ObjectRef.AllOf rs -> traverse part rs
          r -> fmap pure (part r)
        _ -> Nothing
      make x = Pile.putting (sought x) (Zone.Hand, (TapState.Untapped, LibraryPlacement.defaultValue))
      described =
        Grammar.choice
          [ alone single,
            alone (Grammar.both (Grammar.after Number.manifold " ") (Noun.workedOut (Noun.filtered (Noun.phrase Noun.Card Oracle.Filter.Plural)))),
            -- "A land card and a nonland card".
            Grammar.mentioning " and a" (Grammar.partial (\(a, b) -> Just (a :| [b])) (\parts -> case parts of a :| [b] -> Just (a, b); _ -> Nothing) (Grammar.both (Grammar.after single " and ") single)),
            -- "A Mountain card, a Forest card, and a non-Mountain, non-Forest land
            -- card".
            Grammar.mentioning ", and a" (Grammar.partial (\(a, (b, c)) -> Just (a :| [b, c])) (\parts -> case parts of a :| [b, c] -> Just (a, (b, c)); _ -> Nothing) (Grammar.both (Grammar.after single ", ") (Grammar.both (Grammar.after single ", and ") single)))
          ]
      single = Grammar.partial (\f -> Just (Quantity.Literal 1, f)) (\(n, f) -> Monad.guard (n == Quantity.Literal 1) *> Just f) (Noun.workedOut (Grammar.choice [Cost.articled Noun.Card, Searching.reckoning (Cost.articled Noun.Card)]))
      alone = Grammar.partial (Just . pure) (\parts -> case parts of a :| [] -> Just a; _ -> Nothing)
      get e = case e of
        Effect.MoveToZone m -> MoveToZone.slot m
        _ -> Nothing
      set slot e = case e of
        Effect.MoveToZone m -> Effect.MoveToZone m {MoveToZone.slot = slot}
        _ -> e
   in -- "It" is no longer what was exiled before.
      Reference.noting (\_ s -> s {Scope.exiled = Nothing}) . Reference.filling "sought" get set (\slot e -> held slot True [Text.pack "card"] (fmap (fmap fst) (found e) /= Just (pure (Quantity.Literal 1)))) . Reference.forgetting $
        Grammar.embed make found (Grammar.before (verb "seek" "seeks") described)

-- | "Seek a card with the highest mana value among cards in your library with
-- mana value less than or equal to the amount of life you gained this turn", the
-- bound worked out first and then the highest there is within it (CR 608.2h).
crests :: Grammar [Effect]
crests =
  let (most, highest) = (SlotName.MkSlotName (Text.pack "most"), SlotName.MkSlotName (Text.pack "highest"))
      valued comparison slot = Filter.Measures (Measures.MkMeasures Measure.ManaValue comparison (Operand.AmountInSlot slot))
      top = Quantity.Count Count.Type.MkCount {Count.Type.scope = Scope.Type.InZone (InZone.MkInZone Zone.Library Reference.you), Count.Type.filter = valued Comparison.AtMost most, Count.Type.aggregation = Aggregation.Greatest (Quantity.Measure Measure.ManaValue)}
      found = ObjectRef.RandomCard RandomCard.MkRandomCard {RandomCard.zone = HiddenZone.Library, RandomCard.player = Reference.you, RandomCard.filter = valued Comparison.Exactly highest, RandomCard.count = Quantity.Literal 1}
      make q = [Effect.BindAmount (BindAmount.MkBindAmount q most), Effect.BindAmount (BindAmount.MkBindAmount top highest), Pile.putting found (Zone.Hand, (TapState.Untapped, LibraryPlacement.defaultValue))]
      match es = case es of
        Effect.BindAmount b : _ | let q = BindAmount.quantity b, make q == es -> Just q
        _ -> Nothing
      within = Grammar.choice [Grammar.before "less than or equal to " Count.amount, Scope.rarely (Grammar.before "X or less, where X is " Count.amount)]
   in Reference.forgetting . Grammar.embed make match $
        Grammar.before "seek a card with the highest mana value among cards in your library with mana value " within

-- | "Exile a random artifact card with lesser mana value from your library", "put a
-- random land card from your library into your graveyard": one card nothing but
-- chance picks (CR 701.9b), which no one sought and so is not said to be.
plucks :: (String -> String -> String) -> PlayerRef.PlayerRef -> Grammar Effect
plucks verb who =
  let one (f, whose) = ObjectRef.RandomCard RandomCard.MkRandomCard {RandomCard.zone = HiddenZone.Library, RandomCard.player = whose, RandomCard.filter = f, RandomCard.count = Quantity.Literal 1}
      make (what, (zone, tapped, under)) = case Pile.putting (one what) (zone, (tapped, LibraryPlacement.defaultValue)) of
        Effect.MoveToZone m -> Effect.MoveToZone m {MoveToZone.riders = (MoveToZone.riders m) {EntryRiders.under = under}}
        e -> e
      match e = case e of
        Effect.MoveToZone m | ObjectRef.RandomCard c <- MoveToZone.ref m, let riders = MoveToZone.riders m -> Just ((RandomCard.filter c, RandomCard.player c), (MoveToZone.zone m, EntryRiders.tapped riders, EntryRiders.under riders))
        _ -> Nothing
      whence
        | who == Reference.you = Pile.whoseLibrary
        | otherwise = Grammar.exactly "their library" who
      owned = EntryRiders.under EntryRiders.defaultValue
      -- Whoever puts it there controls it (CR 110.2a).
      theirs = if who == Reference.you then owned else EntryController.Instructed who
      onto literal tapped = Grammar.admitting (const (\((_, whose), _) -> whose == who)) . toward (literal, (Zone.Battlefield, tapped, theirs))
      toward (literal, to) g = Grammar.partial (\c -> Just (c, to)) (\(c, x) -> Monad.guard (x == to) *> Just c) (Grammar.after g literal)
      stolen = Grammar.admitting (const (\((_, whose), _) -> whose /= who)) . toward (" onto the battlefield under your control", (Zone.Battlefield, TapState.Untapped, owned))
      card = Grammar.both (Grammar.after ranked " from ") whence
      whereto =
        Grammar.choice $
          fmap
            ($ card)
            [toward (" into " <> their who "graveyard", (Zone.Graveyard, TapState.Untapped, owned)), onto " onto the battlefield" TapState.Untapped, onto " onto the battlefield tapped" TapState.Tapped, stolen]
      get e = case e of
        Effect.MoveToZone m -> MoveToZone.slot m
        _ -> Nothing
      set slot e = case e of
        Effect.MoveToZone m -> Effect.MoveToZone m {MoveToZone.slot = slot}
        _ -> e
      noun e = if fmap (\(_, (zone, _, _)) -> zone) (match e) == Just Zone.Battlefield then [] else [Text.pack "card"]
      -- What was exiled is a pile of one, which leave to cast it is of.
      piled slot e s = case match e of
        Just ((_, whose), (Zone.Exile, _, _)) -> s {Scope.pile = Just (Pile.heap Scope.Exiled whose) {Scope.cards = slot, Scope.left = Just 1}}
        _ -> s
   in Grammar.mentioning " random " . Reference.filling "drawn" get set (\slot e -> piled slot e . held slot False (noun e) False) . Reference.forgetting . Grammar.embed make match $
        Grammar.choice [Grammar.before (verb "exile" "exiles" <> "a random ") (toward ("", (Zone.Exile, TapState.Untapped, owned)) card), Grammar.before (verb "put" "puts" <> "a random ") whereto]

-- | "Creature card", "creature card with lesser mana value": than the object named
-- last, as it is or last was (CR 608.2h).
ranked :: Grammar Noun.Conjunct
ranked =
  let plain = Noun.workedOut (Noun.filtered (Noun.phrase Noun.Card Oracle.Filter.Singular))
      below slot = Filter.Measures (Measures.MkMeasures Measure.ManaValue Comparison.LessThan (Operand.OfBound (BoundMeasure.MkBoundMeasure slot Measure.ManaValue)))
      than slot =
        Grammar.partial
          (\f -> Just (Noun.conjunction (filter (/= Filter.And []) (Noun.conjuncts f) <> [below slot])))
          (\f -> case List.partition (== below slot) (Noun.conjuncts f) of ([_], fs) -> Just (Noun.conjunction fs); _ -> Nothing)
          (Grammar.after plain " with lesser mana value")
      worded s = Grammar.choice (plain : fmap than (take 1 (filter (/= Target.selfSlot) (Scope.antecedent s <> Foldable.toList (Scope.adrift s)))))
   in Grammar.MkGrammar {Grammar.opens = Grammar.opens plain, Grammar.parse = \s t -> Grammar.parse (worded s) s t, Grammar.render = \s f -> Grammar.render (worded s) s f}

-- | "Put a random Shrine card from among the top seven cards of your library into
-- your hand", "seek two creature cards from among the top ten cards of your
-- library": none of them looked at.
sifts :: Grammar [Effect]
sifts =
  let top = SlotName.MkSlotName (Text.pack "top")
      make ((n, f), r) =
        [ Effect.BindObjects BindObjects.MkBindObjects {BindObjects.objects = r, BindObjects.slot = top, BindObjects.act = Nothing},
          Pile.putting (ObjectRef.ChosenCardFromAmong (Pile.amongst top (HowMany.Exactly n) f) {ChosenCardFromAmong.selection = CardSelection.AtRandom}) (Zone.Hand, (TapState.Untapped, LibraryPlacement.defaultValue))
        ]
      match es = case es of
        [Effect.BindObjects b, Effect.MoveToZone m] | ObjectRef.ChosenCardFromAmong c <- MoveToZone.ref m, HowMany.Exactly n <- ChosenCardFromAmong.count c -> Just ((n, ChosenCardFromAmong.filter c), BindObjects.objects b)
        _ -> Nothing
      get es = case es of
        [_, Effect.MoveToZone m] -> MoveToZone.slot m
        _ -> Nothing
      set slot es = case es of
        [b, Effect.MoveToZone m] -> [b, Effect.MoveToZone m {MoveToZone.slot = slot}]
        _ -> es
      lone = Grammar.partial (\f -> Just (Quantity.Literal 1, f)) (\(n, f) -> Monad.guard (n == Quantity.Literal 1) *> Just f) . Noun.workedOut
      described = Noun.filtered . Noun.phrase Noun.Card
      library = Pile.topCards (Grammar.exactly "your library" Reference.you)
      several = Grammar.both (Grammar.after Number.manifold " ") (Noun.workedOut (described Oracle.Filter.Plural))
      many es = case es of
        [_, Effect.MoveToZone m] | ObjectRef.ChosenCardFromAmong c <- MoveToZone.ref m -> ChosenCardFromAmong.count c /= HowMany.one
        _ -> False
      found name = Reference.filling name get set (\slot es -> held slot True [Text.pack "card"] (many es)) . Reference.forgetting . Grammar.embed make match
   in Grammar.mentioning " from among the top " $
        Grammar.choice
          [ found "drawn" (Grammar.before "put a random " (Grammar.both (Grammar.after (lone (described Oracle.Filter.Singular)) " from among ") (Grammar.after library " into your hand"))),
            found "sought" (Grammar.before "seek " (Grammar.both (Grammar.after (Grammar.choice [lone (Cost.articled Noun.Card), several]) " from among ") library))
          ]

-- | "Conjure a duplicate of a random card from their library into your hand", the
-- card picked first.
samples :: Grammar [Effect]
samples =
  let picked_ = SlotName.MkSlotName (Text.pack "random")
      library =
        Grammar.partial
          (\p -> case p of PlayerRef.InSlot slot -> Just (ZoneScope.InSlot slot); _ -> Monad.guard (p == Reference.you) *> Just yours)
          (\z -> case z of ZoneScope.InSlot slot -> Just (PlayerRef.InSlot slot); _ -> Monad.guard (z == yours) *> Just Reference.you)
          Pile.whoseLibrary
      yours = ZoneScope.Scoped (PlayerScope.Related PlayerRelation.You)
      make ((f, whose), to) =
        [ Effect.BindObjects BindObjects.MkBindObjects {BindObjects.objects = ObjectRef.OneAmong CardSelection.AtRandom (ObjectRef.EachCardInHiddenZone EachCardInHiddenZone.MkEachCardInHiddenZone {EachCardInHiddenZone.zone = HiddenZone.Library, EachCardInHiddenZone.scope = whose, EachCardInHiddenZone.filter = Monad.mfilter (/= Filter.And []) (Just f)}), BindObjects.slot = picked_, BindObjects.act = Nothing},
          conjuring Reference.you False ((Quantity.Literal 1, (ConjureCards.Duplicate (ObjectRef.InSlot picked_), Conjure.defaultSelection)), to)
        ]
      match es = case es of
        [Effect.BindObjects b, Effect.Conjure c] | ObjectRef.OneAmong CardSelection.AtRandom (ObjectRef.EachCardInHiddenZone r) <- BindObjects.objects b -> Just ((Maybe.fromMaybe (Filter.And []) (EachCardInHiddenZone.filter r), EachCardInHiddenZone.scope r), Conjure.destination c)
        _ -> Nothing
      get es = case es of
        [_, Effect.Conjure c] -> Conjure.slot c
        _ -> Nothing
      set slot es = case es of
        [b, Effect.Conjure c] -> [b, Effect.Conjure c {Conjure.slot = slot}]
        _ -> es
   in Reference.filling "conjured" get set (\slot _ -> held slot True (fmap Text.pack ["duplicate", "card"]) False) . Reference.forgetting . Grammar.embed make match $
        Grammar.before "conjure a duplicate of a random " (Grammar.both (Grammar.both (Grammar.after (Noun.workedOut (Noun.filtered (Noun.phrase Noun.Card Oracle.Filter.Singular))) " from ") library) (destination Reference.you))

-- | "Heist target opponent's library", or twice: a look at three random nonland
-- cards of it, one of them exiled face down for you to cast with mana of any
-- type, as its reminder text says.
heists :: Grammar [Effect]
heists =
  let sought who = ObjectRef.RandomCard RandomCard.MkRandomCard {RandomCard.zone = HiddenZone.Library, RandomCard.player = who, RandomCard.filter = Filter.Not (Filter.HasCardType CardType.Land), RandomCard.count = Quantity.Literal 3}
      heist who =
        Pile.looking (sought who)
          : Pile.hide (ObjectRef.ChosenCardFromAmong (Pile.amongst Pile.lookedSlot HowMany.one (Filter.And [])))
            <> [Pile.permission Duration.Indefinite PermissionVerb.Cast (ObjectRef.InSlot Pile.exiledSlot) ManaSpending.AnyType]
      make (who, n) = Foldable.fold (List.genericReplicate n (heist who))
      match es = do
        ObjectRef.RandomCard c <- Maybe.listToMaybe es >>= Pile.looked
        let who = RandomCard.player c
            n = toInteger (div (Foldable.length es) (Foldable.length (heist who)))
        Monad.guard (make (who, n) == es) *> Just (who, n)
   in Grammar.partial (Just . make) match . Grammar.before "heist " $
        Grammar.both (Grammar.after Reference.player "'s library") (Grammar.choice [Grammar.exactly "" 1, Grammar.before " " Number.times])

-- | "Put one of them onto the battlefield and shuffle the other into your
-- library", of two cards sought last.
split :: Grammar [Effect]
split =
  let one = SlotName.MkSlotName (Text.pack "chosen")
      make found =
        [ Effect.BindObjects BindObjects.MkBindObjects {BindObjects.objects = ObjectRef.ChosenCardFromAmong (Pile.amongst found HowMany.one (Filter.And [])), BindObjects.slot = one, BindObjects.act = Nothing},
          Pile.putting (ObjectRef.InSlot one) (Zone.Battlefield, (TapState.Untapped, LibraryPlacement.defaultValue)),
          Effect.ShuffleIntoLibrary ShuffleIntoLibrary.MkShuffleIntoLibrary {ShuffleIntoLibrary.library = Just Reference.you, ShuffleIntoLibrary.ref = ObjectRef.EachCardFromAmong (EachCardFromAmong.MkEachCardFromAmong found (Filter.Not (Filter.IsBound one)) False), ShuffleIntoLibrary.slot = Nothing}
        ]
      match es = case es of
        Effect.BindObjects b : _ | ObjectRef.ChosenCardFromAmong c <- BindObjects.objects b -> Just (ChosenCardFromAmong.slot c)
        _ -> Nothing
      loose s slot = Scope.loosed s == Just slot
   in Reference.noting (\_ s -> s {Scope.loosed = Nothing}) . Reference.forgetting . Grammar.embed make match $
        Grammar.before "put " (Grammar.after (Grammar.admitting loose (Reference.pronouns "one of them")) " onto the battlefield and shuffle the other into your library")

-- | "Put it onto the battlefield tapped", "exile that card", "discard those
-- cards", of what was sought or conjured last, which is not on the battlefield.
placed :: Grammar Effect
placed =
  let loose s slot = Scope.loosed s == Just slot
      card = Reference.inSlot . Grammar.admitting loose $ Grammar.choice [Reference.pronoun "it", Reference.that, Reference.pronouns "them", Reference.pronouns "those cards"]
      -- One of several, which its holder chooses (CR 608.2d).
      oneOf =
        Grammar.embed
          (\slot -> ObjectRef.ChosenCardFromAmong (Pile.amongst slot HowMany.one (Filter.And [])))
          (\r -> case r of ObjectRef.ChosenCardFromAmong c | c == Pile.amongst (ChosenCardFromAmong.slot c) HowMany.one (Filter.And []) -> Just (ChosenCardFromAmong.slot c); _ -> Nothing)
          (Grammar.admitting loose (Grammar.choice [Reference.pronouns "one of them", Reference.pronouns "one of those cards"]))
      match e = case e of
        Effect.MoveToZone m | LibraryPlacement.Stated _ <- MoveToZone.placement m -> Just (MoveToZone.ref m)
        _ -> Nothing
      to literal opener place = Grammar.embed (\r -> Pile.putting r (place, (TapState.Untapped, LibraryPlacement.defaultValue))) match (Grammar.before opener (Grammar.after card literal))
      discarded :: Grammar Effect
      discarded = Grammar.embed (\r -> Effect.Discard (Discard.These TheseDiscard.MkTheseDiscard {TheseDiscard.cards = r, TheseDiscard.discarded = Nothing})) (\e -> case e of Effect.Discard (Discard.These d) -> Just (TheseDiscard.cards d); _ -> Nothing) (Grammar.before "discard " card)
      -- "Shuffle them into your library", where they were sought.
      shuffled :: Grammar Effect
      shuffled = Grammar.embed (\r -> Effect.ShuffleIntoLibrary ShuffleIntoLibrary.MkShuffleIntoLibrary {ShuffleIntoLibrary.library = Just Reference.you, ShuffleIntoLibrary.ref = r, ShuffleIntoLibrary.slot = Nothing}) (\e -> case e of Effect.ShuffleIntoLibrary s -> Just (ShuffleIntoLibrary.ref s); _ -> Nothing) (Grammar.before "shuffle " (Grammar.after card " into your library"))
      tapped = Grammar.embed (\r -> Pile.putting r (Zone.Battlefield, (TapState.Tapped, LibraryPlacement.defaultValue))) match (Grammar.before "put " (Grammar.after (Grammar.choice [card, oneOf]) " onto the battlefield tapped"))
   in -- What it became is another object (CR 400.7).
      Move.exiling . Reference.noting (\_ s -> s {Scope.loosed = Nothing}) . Reference.forgetting $
        Grammar.choice [to " onto the battlefield" "put " Zone.Battlefield, Grammar.embed (\r -> Pile.putting r (Zone.Battlefield, (TapState.Untapped, LibraryPlacement.defaultValue))) match (Grammar.before "put " (Grammar.after oneOf " onto the battlefield")), tapped, to "" "exile " Zone.Exile, discarded, shuffled, to " into your graveyard" "put " Zone.Graveyard]
