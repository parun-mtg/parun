{-# LANGUAGE Safe #-}

-- Searching a library or another zone (CR 701.23).
module Parun.Oracle.Syntax.Searching where

import qualified Control.Monad as Monad
import qualified Data.Bifunctor as Bifunctor
import qualified Data.Foldable as Foldable
import qualified Data.List as List
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified Parun.Extra.Integer as Integer
import qualified Parun.Oracle.Filter as Oracle.Filter
import qualified Parun.Oracle.Prose as Prose
import qualified Parun.Oracle.Syntax.Cost as Syntax.Cost
import qualified Parun.Oracle.Syntax.Count as Count
import qualified Parun.Oracle.Syntax.Grammar as Grammar
import qualified Parun.Oracle.Syntax.Mood as Mood
import qualified Parun.Oracle.Syntax.Move as Move
import qualified Parun.Oracle.Syntax.Noun as Noun
import qualified Parun.Oracle.Syntax.Number as Number
import qualified Parun.Oracle.Syntax.Pile as Pile
import qualified Parun.Oracle.Syntax.Reference as Reference
import qualified Parun.Oracle.Syntax.Scope as Scope
import qualified Parun.Oracle.Target as Target
import qualified Parun.Types.Aggregation as Aggregation
import qualified Parun.Types.Anchor as Anchor
import qualified Parun.Types.Card as Card
import qualified Parun.Types.CardSelection as CardSelection
import qualified Parun.Types.ChosenCardFromAmong as ChosenCardFromAmong
import qualified Parun.Types.Count as Count.Type
import qualified Parun.Types.CounterKind as CounterKind
import qualified Parun.Types.DifferentIn as DifferentIn
import qualified Parun.Types.EachCardFromAmong as EachCardFromAmong
import qualified Parun.Types.Effect as Effect
import qualified Parun.Types.EntryRiders as EntryRiders
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.GrantedAbility as GrantedAbility
import qualified Parun.Types.HowMany as HowMany
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.LibraryPlacement as LibraryPlacement
import qualified Parun.Types.LibraryPosition as LibraryPosition
import qualified Parun.Types.Measures as Measures
import qualified Parun.Types.MoveToZone as MoveToZone
import qualified Parun.Types.ObjectRef as ObjectRef
import qualified Parun.Types.Operand as Operand
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.Scope as Scope.Type
import qualified Parun.Types.Search as Search
import qualified Parun.Types.SearchDestination as SearchDestination
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.TapState as TapState
import qualified Parun.Types.Trait as Trait
import qualified Parun.Types.Zone as Zone

type Ability = GrantedAbility.GrantedAbility Card.Card

type Effect = Effect.Effect Card.Card Ability

type Grammar = Grammar.Grammar Scope.Scope

-- | Where a search looks, whose words end with "for", and how it says a player
-- shuffles after.
data Searching = MkSearching
  { searching :: PlayerRef.PlayerRef,
    -- | Whose cards are looked through.
    searchedOf :: PlayerRef.PlayerRef,
    places :: Set.Set Zone.Zone,
    -- | "And/or", of which the player says which.
    eitherOf :: Bool
  }
  deriving (Eq, Ord, Show)

-- | The counters a card found enters with (CR 122.6).
type Laden = Map.Map (CounterKind.CounterKind Keyword.Keyword) Quantity.Quantity

-- | "Search your library for a basic land card, put it onto the battlefield
-- tapped, then shuffle" (CR 701.23a, CR 701.24b), said of one player or of each
-- of several who may.
searched :: Mood.Person -> PlayerRef.PlayerRef -> Grammar Effect
searched person who =
  let -- Whose library was really searched, where words after ask.
      held slot = Quantity.Count Count.Type.MkCount {Count.Type.scope = Scope.Type.OverPlayers (PlayerRef.InSlot slot), Count.Type.filter = Filter.And [], Count.Type.aggregation = Aggregation.Members}
      get e = case e of
        Effect.Search x -> Search.librarySlot x
        _ -> Nothing
      set slot e = case e of
        Effect.Search x -> Effect.Search x {Search.librarySlot = slot}
        _ -> e
      noted slot _ s = let after = Scope.tallying False ("library searched", "") (held slot) s in after {Scope.much = Scope.much s}
   in if who == Reference.you then Reference.foretold ["when you search your library this way"] "searched" get set noted (seeking person who found) else seeking person who found

-- | "Search your library for a card, put that card into your graveyard, then
-- shuffle", whose cards no destination of a search's own takes there.
buries :: Mood.Person -> PlayerRef.PlayerRef -> Grammar [Effect]
buries person who =
  let slot = SlotName.MkSlotName (Text.pack "found")
      interred e = case e of
        Effect.Search x -> [Effect.Search x {Search.slot = Just slot}, Move.moving Zone.Graveyard Nothing LibraryPlacement.defaultValue (ObjectRef.InSlot slot), Effect.Shuffle who]
        _ -> [e]
      own s = Search.zones s == Set.singleton Zone.Library && Search.owner s == who
      sought es = case es of
        [Effect.Search x, _, _] | own x -> Just (Effect.Search x {Search.slot = Nothing})
        _ -> Nothing
      into verb your shuffling number = Grammar.choice (Monad.guard (shuffling == Own) *> [Grammar.partial (const (Just (SearchDestination.Stay, Map.empty))) (\d -> Monad.guard (d == (SearchDestination.Stay, Map.empty))) (inTurn [anyOf [", "] [" and "], Grammar.word (verb "put"), foundCards number, Grammar.word (" into " <> your <> " graveyard"), shuffled verb your shuffling])])
   in Grammar.partial (\e -> case e of Effect.Search x | own x -> Just (interred e); _ -> Nothing) (\es -> Monad.mfilter ((== es) . interred) (sought es)) (seeking person who into)

-- | "Search your library for a card, exile it face down, then shuffle", "search
-- target opponent's library for a card and exile it face down. Then that player
-- shuffles", which having found it you may look at (CR 406.3).
conceals :: Mood.Person -> PlayerRef.PlayerRef -> Grammar [Effect]
conceals person who =
  let slot = SlotName.MkSlotName (Text.pack "found")
      hides e = case e of
        Effect.Search x -> [Effect.Search x {Search.slot = Just slot}] <> Pile.hide (ObjectRef.InSlot slot) <> [Effect.Shuffle (Search.owner x)]
        _ -> [e]
      own s = who == Reference.you && Search.zones s == Set.singleton Zone.Library
      sought es = case es of
        Effect.Search x : _ | own x -> Just (Effect.Search x {Search.slot = Nothing})
        _ -> Nothing
      number_ es = case es of
        Effect.Search x : _ | Search.quantity x == Just (Quantity.Literal 1) -> Oracle.Filter.Singular
        _ -> Oracle.Filter.Plural
      away verb your shuffling number =
        let joints = if shuffling == Others then anyOf [" and "] [", "] else anyOf [", "] [" and "]
         in Grammar.partial (const (Just (SearchDestination.Stay, Map.empty))) (\d -> Monad.guard (d == (SearchDestination.Stay, Map.empty))) (inTurn [joints, Grammar.word (verb "exile"), foundCards number, Grammar.word " face down", shuffled verb your shuffling])
   in Reference.noting (Pile.concealing . number_) (Reference.forgetting (Grammar.partial (\e -> case e of Effect.Search x | own x -> Just (hides e); _ -> Nothing) (\es -> Monad.mfilter ((== es) . hides) (sought es)) (seeking person who away)))

-- | "Search your library for up to four land cards with different names and
-- reveal them. An opponent chooses two of those cards. Put the chosen cards into
-- your graveyard and the rest into your hand. Then shuffle" (CR 701.23a).
conceded :: Mood.Person -> PlayerRef.PlayerRef -> Grammar [Effect]
conceded person who =
  let slot = SlotName.MkSlotName (Text.pack "found")
      -- What an opponent is to choose among is shown to them, said or not.
      shown _ _ shuffling number = Grammar.partial (const (Just (SearchDestination.Reveal, Map.empty))) (\d -> Monad.guard (d == (SearchDestination.Reveal, Map.empty))) (Grammar.choice (Monad.guard (shuffling == Own && number == Oracle.Filter.Plural) *> [Grammar.word " and reveal them", Scope.rarely (Grammar.word "")]))
      picks (chooser, n) = ObjectRef.ChosenCardFromAmong (Pile.amongst slot (HowMany.Exactly (Quantity.Literal n)) (Filter.And [])) {ChosenCardFromAmong.chooser = chooser}
      laid (zone, status) = case Move.moving zone Nothing LibraryPlacement.defaultValue (ObjectRef.InSlot slot) of
        Effect.MoveToZone m -> Effect.MoveToZone m {MoveToZone.riders = (MoveToZone.riders m) {EntryRiders.tapped = status}}
        e -> e
      make ((e, pick), rest) = case e of
        Effect.Search x -> [Effect.Search x {Search.slot = Just slot}, Move.moving Zone.Graveyard Nothing LibraryPlacement.defaultValue (picks pick), laid rest, Effect.Shuffle who]
        _ -> [e]
      match es = case es of
        [Effect.Search x, Effect.MoveToZone m, Effect.MoveToZone l, _]
          | ObjectRef.ChosenCardFromAmong c <- MoveToZone.ref m,
            HowMany.Exactly (Quantity.Literal n) <- ChosenCardFromAmong.count c,
            whole <- ((Effect.Search x {Search.slot = Nothing}, (ChosenCardFromAmong.chooser c, n)), (MoveToZone.zone l, EntryRiders.tapped (MoveToZone.riders l))),
            make whole == es ->
              Just whole
        _ -> Nothing
      picking = Grammar.both (Grammar.before ". " (Grammar.after Reference.anOpponent " chooses ")) (Grammar.after Number.several " of those cards")
      rests = Grammar.spelled [(Text.pack "into your hand. then shuffle", (Zone.Hand, TapState.Untapped)), (Text.pack "onto the battlefield tapped, then shuffle", (Zone.Battlefield, TapState.Tapped))]
   in Reference.forgetting . Grammar.partial (Just . make) match $
        Grammar.both (Grammar.both (seeking person who shown) picking) (Grammar.before ". put the chosen cards into your graveyard and the rest " rests)

-- | "Search your library for up to four creature cards with different powers and
-- reveal them. An opponent chooses two of those cards. Shuffle the chosen cards
-- into your library and put the rest into your hand", or "chooses one. Put that
-- card into your hand and the rest into your graveyard. Then shuffle" (CR
-- 701.23a).
relinquished :: Mood.Person -> PlayerRef.PlayerRef -> Grammar [Effect]
relinquished person who =
  let slot = SlotName.MkSlotName (Text.pack "found")
      chosenSlot = SlotName.MkSlotName (Text.pack "chosen")
      stays = (SearchDestination.Reveal, Map.empty)
      shown _ _ shuffling number = Grammar.partial (const (Just stays)) (\d -> Monad.guard (d == stays)) (Grammar.choice (Monad.guard (shuffling == Own && number == Oracle.Filter.Plural) *> [Grammar.word " and reveal them"]))
      picks (chooser, n) = ObjectRef.ChosenCardFromAmong (Pile.amongst slot (HowMany.Exactly (Quantity.Literal n)) (Filter.And [])) {ChosenCardFromAmong.chooser = chooser}
      lay zone = Move.moving zone Nothing LibraryPlacement.defaultValue
      held e = case e of
        Effect.MoveToZone m -> Effect.MoveToZone m {MoveToZone.slot = Just chosenSlot}
        _ -> e
      others = ObjectRef.EachCardFromAmong EachCardFromAmong.MkEachCardFromAmong {EachCardFromAmong.slot = slot, EachCardFromAmong.filter = Filter.Not (Filter.IsBound chosenSlot), EachCardFromAmong.first = False}
      -- Where the rest go, or that the one chosen is all that is kept.
      dealt pick rest = case rest of
        Just zone -> [held (Move.moving Zone.Library Nothing (LibraryPlacement.RandomOrder LibraryPosition.Top) (picks pick)), lay zone others]
        Nothing -> [lay Zone.Hand (picks pick), lay Zone.Graveyard (ObjectRef.InSlot slot)]
      make (e, (pick, rest)) = case e of
        Effect.Search x -> [Effect.Search x {Search.slot = Just slot}] <> dealt pick rest <> [Effect.Shuffle who]
        _ -> [e]
      match es = case es of
        [Effect.Search x, Effect.MoveToZone m, Effect.MoveToZone l, _]
          | ObjectRef.ChosenCardFromAmong c <- MoveToZone.ref m,
            HowMany.Exactly (Quantity.Literal n) <- ChosenCardFromAmong.count c ->
              Foldable.find ((== es) . make) (fmap (\rest -> (Effect.Search x {Search.slot = Nothing}, ((ChosenCardFromAmong.chooser c, n), rest))) [Just (MoveToZone.zone l), Nothing])
        _ -> Nothing
      chooses = Grammar.before ". " (Grammar.after Reference.anOpponent " chooses ")
      several = Grammar.both (Grammar.both chooses (Grammar.after Number.several " of those cards. shuffle the chosen cards into your library and put the rest ")) (Grammar.embed Just id (Grammar.spelled [(Text.pack "into your hand", Zone.Hand), (Text.pack "onto the battlefield", Zone.Battlefield)]))
      one :: Grammar ((PlayerRef.PlayerRef, Integer), Maybe Zone.Zone)
      one = Grammar.partial (\p -> Just ((p, 1), Nothing)) (\((p, n), rest) -> Monad.guard (n == 1 && Maybe.isNothing rest) *> Just p) (Grammar.after chooses "one. put that card into your hand and the rest into your graveyard. then shuffle")
   in Grammar.mentioning " chooses " . Reference.forgetting . Grammar.partial (Just . make) match $ Grammar.both (seeking person who shown) (Grammar.choice [several, one])

-- | "Search your library for a creature or land card and reveal it. Put it onto the
-- battlefield tapped if it's a land card. Otherwise, put it into your hand. Then
-- shuffle" (CR 701.23a).
sorted :: Mood.Person -> PlayerRef.PlayerRef -> Grammar [Effect]
sorted person who =
  let slot = SlotName.MkSlotName (Text.pack "found")
      stays = (SearchDestination.Reveal, Map.empty)
      shown _ _ shuffling number = Grammar.partial (const (Just stays)) (\d -> Monad.guard (d == stays)) (Grammar.choice (Monad.guard (shuffling == Own && number == Oracle.Filter.Singular) *> [Grammar.word " and reveal it"]))
      laid zone status f = case Move.moving zone Nothing LibraryPlacement.defaultValue (ObjectRef.EachCardFromAmong EachCardFromAmong.MkEachCardFromAmong {EachCardFromAmong.slot = slot, EachCardFromAmong.filter = f, EachCardFromAmong.first = False}) of
        Effect.MoveToZone m -> Effect.MoveToZone m {MoveToZone.riders = (MoveToZone.riders m) {EntryRiders.tapped = status}}
        e -> e
      make (e, (status, f)) = case e of
        Effect.Search x -> [Effect.Search x {Search.slot = Just slot}, laid Zone.Battlefield status f, laid Zone.Hand TapState.Untapped (Filter.Not f), Effect.Shuffle who]
        _ -> [e]
      match es = case es of
        [Effect.Search x, Effect.MoveToZone m, _, _]
          | ObjectRef.EachCardFromAmong c <- MoveToZone.ref m,
            whole <- (Effect.Search x {Search.slot = Nothing}, (EntryRiders.tapped (MoveToZone.riders m), EachCardFromAmong.filter c)),
            make whole == es ->
              Just whole
        _ -> Nothing
      status_ = Grammar.choice [Grammar.exactly " tapped" TapState.Tapped, Grammar.exactly "" TapState.Untapped]
      literal = Grammar.embed Operand.Literal (\o -> case o of Operand.Literal n -> Just n; _ -> Nothing) Grammar.digits
      asked = Grammar.choice [Grammar.before "it's " (Syntax.Cost.articled Noun.Card), Grammar.before "its " (Noun.comparedBy " is " literal)]
      ends = anyOf ["then shuffle"] ["if you search your library this way, shuffle"]
   in Grammar.mentioning ". otherwise, put it into your hand. " . Reference.forgetting . Grammar.partial (Just . make) match $
        Grammar.both (seeking person who shown) (Grammar.before ". put it onto the battlefield" (Grammar.both status_ (Grammar.before " if " (Grammar.partial (Just . fst) (\f -> Just (f, ())) (Grammar.both asked (inTurn [Grammar.word ". otherwise, put it into your hand. ", ends]))))))

-- | A search, given what becomes of the cards it finds.
seeking :: Mood.Person -> PlayerRef.PlayerRef -> ((String -> String) -> String -> Shuffling -> Oracle.Filter.Number -> Grammar (SearchDestination.SearchDestination, Laden)) -> Grammar Effect
seeking person who becoming =
  let (searcher, own) = case who of
        PlayerRef.EachInSlot _ -> (who, PlayerRef.Candidate)
        PlayerRef.Relative relation | relation /= PlayerRelation.You -> (who, PlayerRef.Candidate)
        PlayerRef.EachPlayerExcept _ -> (who, PlayerRef.Candidate)
        _ -> (who, who)
      your = if who == Reference.you then "your " else "their "
      verb base = if person == Mood.Third then base <> (if base == "search" then "es " else "s ") else base <> " "
      alone = MkSearching {searching = searcher, searchedOf = own, places = Set.singleton Zone.Library, eitherOf = False}
      among owner = Grammar.choice $ do
        zones <- Foldable.concatMap List.permutations [[Zone.Library, Zone.Graveyard], [Zone.Library, Zone.Hand, Zone.Graveyard]]
        (joint, isEither) <- [(" and/or ", True), (" and ", False)]
        (front, final) <- foldMap pure (List.unsnoc (fmap named zones))
        let comma = if Foldable.length zones > 2 then "," else ""
        pure (Grammar.exactly (List.intercalate ", " front <> comma <> joint <> final) MkSearching {searching = searcher, searchedOf = owner, places = Set.fromList zones, eitherOf = isEither})
      named zone = case zone of
        Zone.Library -> "library"
        Zone.Hand -> "hand"
        _ -> "graveyard"
      -- Another's library, which you search.
      theirs =
        Grammar.depending
          (Grammar.choice [Grammar.embed PlayerRef.InSlot (\p -> case p of PlayerRef.InSlot slot -> Just slot; _ -> Nothing) (Reference.possessed (Grammar.choice [Reference.targetPlayer, Reference.thatPlayer])), Reference.possessed Reference.whomever, Reference.possessor])
          (pure . searchedOf)
          (\owner -> Grammar.before " " (Grammar.choice (Grammar.exactly "library" alone {searchedOf = owner} : [among owner])))
      where_ = Grammar.choice (Grammar.before your (Grammar.choice (Grammar.exactly "library" alone : [among own])) : (Monad.guard (person == Mood.Imperative) *> [theirs]))
      make s (sought, ((((many, isUpTo), f), (different, shared)), (destination, carried))) =
        Effect.Search
          Search.MkSearch
            { Search.searcher = searching s,
              Search.owner = searchedOf s,
              Search.zones = places s,
              Search.outsideTheGame = False,
              Search.quantity = many,
              Search.filter = f,
              Search.descriptions = Seq.fromList sought,
              Search.upTo = isUpTo,
              Search.destination = destination,
              Search.counters = carried,
              Search.under = Nothing,
              Search.subject = Nothing,
              Search.slot = Nothing,
              Search.handSlot = Nothing,
              Search.librarySlot = Nothing,
              Search.differentIn = different,
              Search.exactly = False,
              Search.andOr = eitherOf s,
              Search.portion = Nothing,
              Search.selection = CardSelection.ByChoice,
              Search.total = Nothing,
              Search.sharing = shared
            }
      match e = case e of
        Effect.Search x -> Just (Foldable.toList (Search.descriptions x), ((((Search.quantity x, Search.upTo x), Search.filter x), (Search.differentIn x, Search.sharing x)), (Search.destination x, Search.counters x)))
        _ -> Nothing
      told e = case e of
        Effect.Search x -> [MkSearching {searching = Search.searcher x, searchedOf = Search.owner x, places = Search.zones x, eitherOf = Search.andOr x}]
        _ -> []
      isOne (((many, _), _), _) = many == (Just (Quantity.Literal 1), False)
      ending s = becoming verb (if who == Reference.you then "your" else "their") (if searchedOf s /= own then Others else if eitherOf s then Whichever else Own)
      exiles e = case e of
        Effect.Search x -> Search.destination x == SearchDestination.Exile
        _ -> False
      slotted e = case e of
        Effect.Search x -> Search.slot x
        _ -> Nothing
      held slot e = case e of
        Effect.Search x -> Effect.Search x {Search.slot = slot}
        _ -> e
      several e = case e of
        Effect.Search x -> Search.quantity x /= Just (Quantity.Literal 1)
        _ -> False
      -- The card found and put into a hand, which "it perpetually becomes" speaks
      -- of.
      handing g =
        let hands e = case e of
              Effect.Search x -> Foldable.elem (Search.destination x) [SearchDestination.Hand, SearchDestination.RevealThenHand] && not (several e)
              _ -> False
            spoken = Reference.fillingSuch hands "found" slotted held (\slot _ s -> s {Scope.antecedent = [slot], Scope.called = [Text.pack "card"], Scope.gathered = Nothing, Scope.plural = False, Scope.loosed = Just slot}) g
         in Grammar.MkGrammar
              { Grammar.opens = Grammar.opens g,
                Grammar.parse = \s t -> if Text.isInfixOf (Text.pack " perpetually ") t then Grammar.parse spoken s t else Grammar.parse g s t,
                Grammar.render = \s e -> Grammar.render (if hands e && Maybe.isJust (slotted e) then spoken else g) s e
              }
      -- One card you put onto the battlefield, which "it" then is, and nothing else.
      enters e = case e of
        Effect.Search x -> person == Mood.Imperative && not (several e) && Foldable.elem (Search.destination x) [SearchDestination.Battlefield, SearchDestination.BattlefieldTapped]
        _ -> False
      clearing e s = if enters e then s {Scope.antecedent = [], Scope.called = [], Scope.gathered = Nothing} else s
      entered slot _ s = s {Scope.antecedent = [slot], Scope.arrived = Just slot, Scope.called = [], Scope.gathered = Nothing, Scope.plural = False}
   in handing . Reference.fillingSuch enters "found" slotted held entered . Reference.noting clearing . Reference.fillingSuch exiles "exiled" slotted held (\slot e s -> s {Scope.exiled = Just (slot, several e)}) . Grammar.depending (Grammar.before (verb "search") (Grammar.after where_ " for ")) told $ \s ->
        Grammar.embed (make s) match $
          Grammar.choice
            [ undescribed . Grammar.admitting (const isOne) $ Grammar.both (Grammar.partial (\f -> Just (((Just (Quantity.Literal 1), False), f), (Set.empty, Nothing))) (\((_, f), alike) -> Monad.guard (alike == (Set.empty, Nothing)) *> Just f) oneSought) (ending s Oracle.Filter.Singular),
              undescribed . Grammar.admitting (const (not . isOne)) $ Grammar.both (Grammar.choice [Grammar.both manySought differing, weighed]) (ending s Oracle.Filter.Plural),
              eachSought (ending s Oracle.Filter.Plural)
            ]

-- | A search saying nothing apart of any card it looks for.
undescribed :: Grammar a -> Grammar ([Noun.Conjunct], a)
undescribed = Grammar.partial (Just . (,) []) (\(ds, a) -> Monad.guard (Foldable.null ds) *> Just a)

-- | "A Forest card and a Plains card", one card of each description, given what
-- becomes of them.
eachSought :: Grammar b -> Grammar ([Noun.Conjunct], ((((Maybe Quantity.Quantity, Bool), Noun.Conjunct), (Set.Set DifferentIn.DifferentIn, Maybe Trait.Trait)), b))
eachSought ends =
  let each = Grammar.choice [Syntax.Cost.single Noun.Card, Grammar.before "a card named " titled]
      whole ds b = (ds, ((((Just (Quantity.Literal (toInteger (Foldable.length ds))), False), Filter.And []), (Set.empty, Nothing)), b))
      several ds = Foldable.length ds > 1
   in Grammar.partial
        (\(ds, b) -> Monad.guard (several ds) *> Just (whole ds b))
        (\(ds, (asked, b)) -> Monad.guard (several ds && fst (snd (whole ds b)) == asked) *> Just (ds, b))
        (Grammar.both (Grammar.listed "and" each) ends)

-- | One card looked for: "a basic land card", "a card named Forest", "a creature
-- card or a card named Forest".
oneSought :: Grammar Noun.Conjunct
oneSought =
  let -- "A card named Festering Newt or Bubbling Cauldron".
      named = Grammar.before "a card named " (Grammar.choice [titled, together titled titled])
      plain = Syntax.Cost.articled Noun.Card
      together a b = Grammar.partial (\(f, g) -> Just (Filter.Or [f, g])) (\f -> case f of Filter.Or [g, h] -> Just (g, h); _ -> Nothing) (Grammar.both (Grammar.after a " or ") b)
   in Grammar.choice [plain, Scope.rarely (reckoning plain), named, namesake plain, together (Grammar.before "a card named " titled) (Grammar.before "a card named " titled), together (Syntax.Cost.single Noun.Card) named]

-- | "A creature card with mana value X or less, where X is 2 plus the sacrificed
-- creature's mana value", a number worked out before the search (CR 608.2h).
reckoning :: Grammar Noun.Conjunct -> Grammar Noun.Conjunct
reckoning g =
  let clause = ", where X is "
      swapped from to f = case f of
        Filter.Measures m | Measures.operand m == from -> Filter.Measures m {Measures.operand = to}
        _ -> f
      put from to f = let fs = fmap (swapped from to) (Noun.conjuncts f) in Monad.guard (fs /= Noun.conjuncts f) *> Just (Noun.conjunction fs)
      within q s = s {Scope.limit = Just (Just q), Scope.known = Scope.Announced}
      restored s after = after {Scope.limit = Scope.limit s, Scope.known = Scope.known s, Scope.defined = Scope.defined s}
   in Grammar.mentioning clause $
        Grammar.MkGrammar
          { Grammar.opens = Grammar.opens g,
            Grammar.parse = \s t -> do
              Monad.guard (Scope.reckoning s)
              (f, after, rest) <- Grammar.parse g (within (Quantity.InSlot Target.xSlot) s) t
              let slot = Noun.nextReckoned s
              held <- foldMap pure (put Operand.EnclosingAmount (Operand.AmountInSlot slot) f)
              (q, end, more) <- Grammar.parse (Grammar.before clause Count.amount) (restored s after) rest
              pure (held, end {Scope.reckoned = (slot, q) : Scope.reckoned s}, more),
            Grammar.render = \s f -> do
              (slot, q) <- Scope.reckoned s
              open <- foldMap pure (put (Operand.AmountInSlot slot) Operand.EnclosingAmount f)
              (t, after) <- Grammar.render g (within q s) open
              fmap (Bifunctor.first (t <>)) (Grammar.render (Grammar.before clause Count.amount) (restored s after) q)
          }

-- | "A card with the same name as target nontoken creature": the search has the
-- target its words announce (CR 115.1).
namesake :: Grammar Noun.Conjunct -> Grammar Noun.Conjunct
namesake g =
  let target f = case f of
        Filter.Shares Trait.Name (Anchor.Bound Nothing slot) -> Just slot
        _ -> Nothing
   in Grammar.partial
        (\(f, slot) -> Just (Noun.conjunction (filter (/= Filter.And []) (Noun.conjuncts f) <> [Filter.Shares Trait.Name (Anchor.Bound Nothing slot)])))
        (\f -> case List.unsnoc (Noun.conjuncts f) of Just (fs, final) -> fmap ((,) (Noun.conjunction fs)) (target final); _ -> Nothing)
        (Grammar.both (Grammar.after g " with the same name as ") (Reference.targetPermanent Oracle.Filter.Singular))

-- | A card of the name given (CR 201.2).
titled :: Grammar Noun.Conjunct
titled = Grammar.embed Filter.HasName (\f -> case f of Filter.HasName n -> Just n; _ -> Nothing) Noun.title

-- | Several cards looked for: "up to two basic land cards", "three cards", "any
-- number of cards named Forest". "Up to" is left out where a quality is asked
-- for, which says as much (CR 701.23b).
manySought :: Grammar ((Maybe Quantity.Quantity, Bool), Noun.Conjunct)
manySought =
  let phrase = Noun.filtered (Noun.phrase Noun.Card Oracle.Filter.Plural)
      described = Grammar.choice [phrase, Grammar.before "cards named " titled, namesake phrase]
      quality f = f /= Filter.And []
      counted isUpTo g = Grammar.embed (\(n, f) -> ((Just n, isUpTo), f)) (\((many, _), f) -> fmap (\n -> (n, f)) many) (Grammar.both (Grammar.after g " ") described)
      ceiling_ isUpTo = counted isUpTo (Grammar.before "up to " Number.manifold)
      unlimited isUpTo literal = Grammar.embed ((,) (Nothing, isUpTo)) (Just . snd) (Grammar.before literal described)
      asking wanted = Grammar.admitting (const ((== wanted) . quality . snd))
   in Count.defining (const id) (const Nothing) $
        Grammar.choice
          [ counted False Number.manifold,
            asking True (ceiling_ False),
            asking False (ceiling_ True),
            Reference.laxly (asking True (ceiling_ True)),
            unlimited True "any number of ",
            unlimited False "all "
          ]

-- | " with different names", of several cards (CR 201.2b), or what they share.
differing :: Grammar (Set.Set DifferentIn.DifferentIn, Maybe Trait.Trait)
differing =
  Grammar.spelled
    [ (Text.empty, (Set.empty, Nothing)),
      (Text.pack " with different names", (Set.singleton DifferentIn.Names, Nothing)),
      (Text.pack " that each have different names", (Set.singleton DifferentIn.Names, Nothing)),
      (Text.pack " that have different names", (Set.singleton DifferentIn.Names, Nothing)),
      (Text.pack " with different powers", (Set.singleton DifferentIn.Powers, Nothing)),
      (Text.pack " that don't share a mana value, power, toughness, or card type with each other", (Set.fromList [DifferentIn.ManaValues, DifferentIn.Powers, DifferentIn.Toughnesses, DifferentIn.CardTypes], Nothing)),
      (Text.pack " that share a land type", (Set.empty, Just Trait.LandType))
    ]

-- | "Up to four creature cards with different names that each have mana value X or
-- less".
weighed :: Grammar (((Maybe Quantity.Quantity, Bool), Noun.Conjunct), (Set.Set DifferentIn.DifferentIn, Maybe Trait.Trait))
weighed =
  let isWeight f = case f of
        Filter.Measures _ -> True
        _ -> False
   in Grammar.mentioning " that each have " $
        Grammar.partial
          (\((many, f), (different, g)) -> Monad.guard (not (Set.null (fst different))) *> Just ((many, Noun.conjunction (Noun.conjuncts f <> [g])), different))
          (\((many, f), different) -> case List.partition isWeight (Noun.conjuncts f) of ([g], fs@(_ : _)) -> Just ((many, Noun.conjunction fs), (different, g)); _ -> Nothing)
          (Grammar.both manySought (Grammar.both differing (Grammar.before " that each have " (Noun.compared Noun.variable))))

-- | Whose library is shuffled after a search, and when.
data Shuffling
  = -- | The searcher's own.
    Own
  | -- | The searcher's own, said in a sentence apart.
    Apart
  | -- | Another player's.
    Others
  | -- | The searcher's own, if it was looked through.
    Whichever
  deriving (Bounded, Enum, Eq, Show)

-- | What becomes of the cards a search finds, their player's verbs as given:
-- ", reveal it, put it into your hand, then shuffle".
found :: (String -> String) -> String -> Shuffling -> Oracle.Filter.Number -> Grammar (SearchDestination.SearchDestination, Laden)
found verb your shuffling number =
  let it = foundCards number
      ends = shuffled verb your shuffling
      control = if shuffling == Others then " under your control" else ""
      revealed = inTurn [anyOf [", "] [" and ", ". "], Grammar.word (verb "reveal"), it]
      -- What Oracle text joins with "and" it shuffles after in a sentence apart.
      put joints place = Grammar.choice (fmap (\(joint, end) -> inTurn [joint, Grammar.word (verb "put"), it, Grammar.word place, end]) joints)
      first = case shuffling of
        Own -> [(Grammar.word ", ", ends), (Grammar.word " and ", shuffled verb your Apart), (Scope.rarely (anyOf [", ", " and ", ". "] []), Scope.rarely (Grammar.choice [ends, shuffled verb your Apart]))]
        _ -> [(anyOf [" and "] [", ", ". "], ends)]
      later = [(anyOf (if shuffling == Whichever then [", and "] else [", "]) [", ", ", and ", " and ", ". ", ", then "], ends)]
      says words_ d = Grammar.partial (const (Just (d, Map.empty))) (\x -> Monad.guard (x == (d, Map.empty))) words_
      -- "Onto the battlefield with seven charge counters on it" (CR 122.6).
      borne = Grammar.partial (\(n, kind) -> Just (Map.singleton kind n)) (\held -> case Map.toList held of [(kind, n)] -> Just (n, kind); _ -> Nothing) (Grammar.after (Grammar.choice [Syntax.Cost.tallied, Scope.rarely Syntax.Cost.further]) (if number == Oracle.Filter.Singular then " on it" else " on each of them"))
      laden joints place d = Grammar.mentioning " counter" . Grammar.choice $ fmap (\(joint, end) -> Grammar.partial (\(((), held), ()) -> Just (d, held)) (\(x, held) -> Monad.guard (x == d && not (Map.null held)) *> Just (((), held), ())) (Grammar.both (Grammar.both (inTurn [joint, Grammar.word (verb "put"), it, Grammar.word (place <> " with ")]) borne) end)) joints
      nth = Foldable.concatMap (\n -> fmap (\w -> (Text.unpack w, SearchDestination.Top (Integer.toNaturalSaturating (n - 1)))) (Prose.ordinal n)) [2 .. 10]
      top place = inTurn [Grammar.word (", then " <> verb "shuffle" <> "and " <> verb "put"), it, Grammar.word place]
      hand = " into " <> your <> " hand"
   in Grammar.choice $
        [ says (put first hand) SearchDestination.Hand,
          says (inTurn [revealed, put later hand]) SearchDestination.RevealThenHand,
          says (put first (" onto the battlefield" <> control)) SearchDestination.Battlefield,
          laden first (" onto the battlefield" <> control) SearchDestination.Battlefield,
          laden first (" onto the battlefield tapped" <> control) SearchDestination.BattlefieldTapped,
          says (put first (" onto the battlefield tapped" <> control)) SearchDestination.BattlefieldTapped,
          says (inTurn [anyOf (if shuffling == Others then [" and ", ", "] else [", "]) [" and ", ", ", ". "], Grammar.word (verb "exile"), it, ends]) SearchDestination.Exile
        ]
          <> ( if shuffling == Own && number == Oracle.Filter.Singular
                 then
                   [ says (top " on top") (SearchDestination.Top 0),
                     says (inTurn [revealed, top " on top"]) SearchDestination.RevealThenTop
                   ]
                     <> fmap (\(place, d) -> says (top (" " <> place <> " from the top")) d) nth
                 else []
             )

-- | Any of the words given, the second read and not written.
anyOf :: [String] -> [String] -> Grammar ()
anyOf written others = Grammar.choice (fmap Grammar.word written <> fmap (Scope.rarely . Grammar.word) others)

-- | One after another.
inTurn :: [Grammar ()] -> Grammar ()
inTurn = Foldable.foldr1 (\a b -> Grammar.partial (const (Just ())) (const (Just ((), ()))) (Grammar.both a b))

-- | What a search found, after its verb.
foundCards :: Oracle.Filter.Number -> Grammar ()
foundCards number = case number of
  Oracle.Filter.Singular -> anyOf ["it", "that card", "the card"] []
  Oracle.Filter.Plural -> anyOf ["them", "those cards"] ["the cards"]

-- | The shuffle ending a search.
shuffled :: (String -> String) -> String -> Shuffling -> Grammar ()
shuffled verb your shuffling =
  let shuffle = List.dropWhileEnd (== ' ') (verb "shuffle")
   in case shuffling of
        -- "Put it into your hand, shuffle, then discard a card at random".
        Own -> anyOf [", then " <> shuffle, ", then " <> shuffle <> " " <> your <> " library"] [", " <> shuffle]
        Apart -> anyOf (". then " <> shuffle : (Monad.guard (your == "their") *> [". then each player who searched their library this way shuffles"])) []
        Others -> anyOf [". then that player shuffles"] [", then that player shuffles", ". then the player shuffles", ", then the player shuffles"]
        Whichever -> anyOf [". if you search your library this way, shuffle"] []
