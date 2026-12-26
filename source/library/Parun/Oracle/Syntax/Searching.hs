{-# LANGUAGE Safe #-}

-- Searching a library or another zone (CR 701.23).
module Parun.Oracle.Syntax.Searching where

import qualified Control.Monad as Monad
import qualified Data.Foldable as Foldable
import qualified Data.List as List
import qualified Data.Map.Strict as Map
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified Parun.Extra.Integer as Integer
import qualified Parun.Oracle.Filter as Oracle.Filter
import qualified Parun.Oracle.Prose as Prose
import qualified Parun.Oracle.Syntax.Cost as Syntax.Cost
import qualified Parun.Oracle.Syntax.Grammar as Grammar
import qualified Parun.Oracle.Syntax.Mood as Mood
import qualified Parun.Oracle.Syntax.Move as Move
import qualified Parun.Oracle.Syntax.Noun as Noun
import qualified Parun.Oracle.Syntax.Number as Number
import qualified Parun.Oracle.Syntax.Reference as Reference
import qualified Parun.Oracle.Syntax.Scope as Scope
import qualified Parun.Types.Anchor as Anchor
import qualified Parun.Types.Card as Card
import qualified Parun.Types.CardSelection as CardSelection
import qualified Parun.Types.Effect as Effect
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.GrantedAbility as GrantedAbility
import qualified Parun.Types.LibraryPlacement as LibraryPlacement
import qualified Parun.Types.ObjectRef as ObjectRef
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.Search as Search
import qualified Parun.Types.SearchDestination as SearchDestination
import qualified Parun.Types.SlotName as SlotName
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

-- | "Search your library for a basic land card, put it onto the battlefield
-- tapped, then shuffle" (CR 701.23a, CR 701.24b), said of one player or of each
-- of several who may.
searched :: Mood.Person -> PlayerRef.PlayerRef -> Grammar Effect
searched person who = seeking person who found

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
      into verb your shuffling number = Grammar.choice (Monad.guard (shuffling == Own) *> [Grammar.partial (const (Just SearchDestination.Stay)) (\d -> Monad.guard (d == SearchDestination.Stay)) (inTurn [anyOf [", "] [" and "], Grammar.word (verb "put"), foundCards number, Grammar.word (" into " <> your <> " graveyard"), shuffled verb your shuffling])])
   in Grammar.partial (\e -> case e of Effect.Search x | own x -> Just (interred e); _ -> Nothing) (\es -> Monad.mfilter ((== es) . interred) (sought es)) (seeking person who into)

-- | A search, given what becomes of the cards it finds.
seeking :: Mood.Person -> PlayerRef.PlayerRef -> ((String -> String) -> String -> Shuffling -> Oracle.Filter.Number -> Grammar SearchDestination.SearchDestination) -> Grammar Effect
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
      make s (((many, isUpTo), f), destination) =
        Effect.Search
          Search.MkSearch
            { Search.searcher = searching s,
              Search.owner = searchedOf s,
              Search.zones = places s,
              Search.outsideTheGame = False,
              Search.quantity = many,
              Search.filter = f,
              Search.descriptions = Seq.empty,
              Search.upTo = isUpTo,
              Search.destination = destination,
              Search.counters = Map.empty,
              Search.under = Nothing,
              Search.subject = Nothing,
              Search.slot = Nothing,
              Search.handSlot = Nothing,
              Search.librarySlot = Nothing,
              Search.differentIn = Set.empty,
              Search.exactly = False,
              Search.andOr = eitherOf s,
              Search.portion = Nothing,
              Search.selection = CardSelection.ByChoice,
              Search.total = Nothing,
              Search.sharing = Nothing
            }
      match e = case e of
        Effect.Search x -> Just (((Search.quantity x, Search.upTo x), Search.filter x), Search.destination x)
        _ -> Nothing
      told e = case e of
        Effect.Search x -> [MkSearching {searching = Search.searcher x, searchedOf = Search.owner x, places = Search.zones x, eitherOf = Search.andOr x}]
        _ -> []
      isOne ((many, _), _) = many == (Just (Quantity.Literal 1), False)
      ending s = becoming verb (if who == Reference.you then "your" else "their") (if searchedOf s /= own then Others else if eitherOf s then Whichever else Own)
   in Grammar.depending (Grammar.before (verb "search") (Grammar.after where_ " for ")) told $ \s ->
        Grammar.embed (make s) match $
          Grammar.choice
            [ Grammar.admitting (const isOne) (Grammar.both (Grammar.partial (\f -> Just ((Just (Quantity.Literal 1), False), f)) (Just . snd) oneSought) (ending s Oracle.Filter.Singular)),
              Grammar.admitting (const (not . isOne)) (Grammar.both manySought (ending s Oracle.Filter.Plural))
            ]

-- | One card looked for: "a basic land card", "a card named Forest", "a creature
-- card or a card named Forest".
oneSought :: Grammar Noun.Conjunct
oneSought =
  let -- "A card named Festering Newt or Bubbling Cauldron".
      named = Grammar.before "a card named " (Grammar.choice [titled, together titled titled])
      plain = Syntax.Cost.articled Noun.Card
      together a b = Grammar.partial (\(f, g) -> Just (Filter.Or [f, g])) (\f -> case f of Filter.Or [g, h] -> Just (g, h); _ -> Nothing) (Grammar.both (Grammar.after a " or ") b)
   in Grammar.choice [plain, named, Grammar.before "a card" sameName, together (Grammar.before "a card named " titled) (Grammar.before "a card named " titled), together (Syntax.Cost.single Noun.Card) named]

-- | A card of the name given (CR 201.2).
titled :: Grammar Noun.Conjunct
titled = Grammar.embed Filter.HasName (\f -> case f of Filter.HasName n -> Just n; _ -> Nothing) Noun.title

-- | "With the same name as that creature" (CR 201.2).
sameName :: Grammar Noun.Conjunct
sameName =
  let nouns = ["creature", "land", "permanent", "artifact", "enchantment", "card", "planeswalker"]
   in Grammar.before " with the same name as " $
        Grammar.embed
          (Filter.Shares Trait.Name . Anchor.Bound Nothing)
          (\f -> case f of Filter.Shares Trait.Name (Anchor.Bound Nothing slot) -> Just slot; _ -> Nothing)
          (Grammar.choice (Reference.thatSpell : fmap (\noun -> Reference.lastKnown (Reference.pronoun ("that " <> noun))) nouns))

-- | Several cards looked for: "up to two basic land cards", "three cards", "any
-- number of cards named Forest". "Up to" is left out where a quality is asked
-- for, which says as much (CR 701.23b).
manySought :: Grammar ((Maybe Quantity.Quantity, Bool), Noun.Conjunct)
manySought =
  let phrase = Noun.filtered (Noun.phrase Noun.Card Oracle.Filter.Plural)
      described = Grammar.choice [phrase, Grammar.before "cards named " titled, Grammar.before "cards" sameName]
      quality f = f /= Filter.And []
      counted isUpTo g = Grammar.embed (\(n, f) -> ((Just n, isUpTo), f)) (\((many, _), f) -> fmap (\n -> (n, f)) many) (Grammar.both (Grammar.after g " ") described)
      ceiling_ isUpTo = counted isUpTo (Grammar.before "up to " Number.manifold)
      unlimited isUpTo literal = Grammar.embed ((,) (Nothing, isUpTo)) (Just . snd) (Grammar.before literal described)
      asking wanted = Grammar.admitting (const ((== wanted) . quality . snd))
   in Grammar.choice
        [ counted False Number.manifold,
          asking True (ceiling_ False),
          asking False (ceiling_ True),
          Reference.laxly (asking True (ceiling_ True)),
          unlimited True "any number of ",
          unlimited False "all "
        ]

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
found :: (String -> String) -> String -> Shuffling -> Oracle.Filter.Number -> Grammar SearchDestination.SearchDestination
found verb your shuffling number =
  let it = foundCards number
      ends = shuffled verb your shuffling
      control = if shuffling == Others then " under your control" else ""
      revealed = inTurn [anyOf [", "] [" and "], Grammar.word (verb "reveal"), it]
      -- What Oracle text joins with "and" it shuffles after in a sentence apart.
      put joints place = Grammar.choice (fmap (\(joint, end) -> inTurn [joint, Grammar.word (verb "put"), it, Grammar.word place, end]) joints)
      first = case shuffling of
        Own -> [(Grammar.word ", ", ends), (Grammar.word " and ", shuffled verb your Apart), (Scope.rarely (anyOf [", ", " and ", ". "] []), Scope.rarely (Grammar.choice [ends, shuffled verb your Apart]))]
        _ -> [(anyOf [" and "] [", ", ". "], ends)]
      later = [(anyOf (if shuffling == Whichever then [", and "] else [", "]) [", ", ", and ", " and ", ". ", ", then "], ends)]
      says words_ d = Grammar.partial (const (Just d)) (\x -> Monad.guard (x == d)) words_
      nth = Foldable.concatMap (\n -> fmap (\w -> (Text.unpack w, SearchDestination.Top (Integer.toNaturalSaturating (n - 1)))) (Prose.ordinal n)) [2 .. 10]
      top place = inTurn [Grammar.word (", then " <> verb "shuffle" <> "and " <> verb "put"), it, Grammar.word place]
      hand = " into " <> your <> " hand"
   in Grammar.choice $
        [ says (put first hand) SearchDestination.Hand,
          says (inTurn [revealed, put later hand]) SearchDestination.RevealThenHand,
          says (put first (" onto the battlefield" <> control)) SearchDestination.Battlefield,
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
        Own -> anyOf [", then " <> shuffle, ", then " <> shuffle <> " " <> your <> " library"] []
        Apart -> anyOf (". then " <> shuffle : (Monad.guard (your == "their") *> [". then each player who searched their library this way shuffles"])) []
        Others -> anyOf [". then that player shuffles"] [", then that player shuffles", ". then the player shuffles", ", then the player shuffles"]
        Whichever -> anyOf [". if you search your library this way, shuffle"] []
