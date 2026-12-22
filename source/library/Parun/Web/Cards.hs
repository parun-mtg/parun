{-# LANGUAGE Safe #-}

-- | The web client's Cards screen: every card but the synthetic ones,
-- searched as the builder searches a deck's (Parun.Web.CardSearch), and the
-- one chosen read in full beside them.
module Parun.Web.Cards where

import qualified Control.Monad as Monad
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified Parun.Types.CardName as CardName
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.Color as Color
import qualified Parun.Web.CardIndex as CardIndex
import qualified Parun.Web.CardSearch as CardSearch
import qualified Parun.Web.Element as Element
import qualified Parun.Web.Html as Html

data Cards = MkCards
  { -- | Every card, by name, once indexed.
    index :: Maybe (Seq.Seq CardIndex.Entry),
    -- | Each card of the index by its name, and the card each way of naming
    -- one means (CardIndex.aliasesOf).
    byName :: Map.Map CardName.CardName CardIndex.Entry,
    aliases :: Map.Map Text.Text CardName.CardName,
    query :: CardIndex.Query,
    -- | How many of the search's results are shown (CardIndex.cap).
    showing :: Int,
    -- | Whether a narrow screen shows the search's filters.
    filtersOpen :: Bool,
    -- | The sets the search may be narrowed to, by code, each with its name.
    sets :: [(Text.Text, Text.Text)],
    -- | The set it is narrowed to, by code, and the cards its list names.
    set :: Maybe (Text.Text, [CardName.CardName]),
    -- | Why the last set chosen was not read.
    setProblem :: Maybe Text.Text,
    -- | The card being read, as the link or the tap named it.
    reading :: Maybe Text.Text,
    -- | Why the cards did not load, if they did not.
    loadProblem :: Maybe Text.Text
  }
  deriving (Eq, Show)

-- | What a tap or a keystroke on the Cards screen does.
data Event
  = MkSearch
  | MkToggleColour Color.Color
  | MkToggleKind CardType.CardType
  | MkValue
  | -- | The set chosen, by code, which the shell reads; empty for every card.
    MkSet
  | -- | Shows or hides a narrow screen's filters.
    MkToggleFilters
  | -- | Shows more of the search's results.
    MkMore
  | MkRead CardName.CardName
  | MkClose
  deriving (Eq, Show)

-- | Every card, not yet indexed, the one of this name read, if any.
new :: Maybe Text.Text -> Cards
new chosen =
  MkCards
    { index = Nothing,
      byName = Map.empty,
      aliases = Map.empty,
      query = CardIndex.everything {CardIndex.pile = CardIndex.MkAnyPile, CardIndex.withBasics = False},
      showing = CardIndex.cap,
      filtersOpen = False,
      sets = [],
      set = Nothing,
      setProblem = Nothing,
      reading = chosen,
      loadProblem = Nothing
    }

-- | The screen with its cards indexed.
withIndex :: Seq.Seq CardIndex.Entry -> Cards -> Cards
withIndex entries screen =
  screen
    { -- By name, as the search wants them (CardIndex.search).
      index = Just (Seq.sortOn CardIndex.name entries),
      byName = Map.fromList (foldMap (\e -> [(CardIndex.name e, e)]) entries),
      aliases = CardIndex.aliasesOf entries
    }

-- | The screen narrowed to a set, by its code, as its list names its cards,
-- or why they were not read.
ofSet :: Text.Text -> Either Text.Text [CardName.CardName] -> Cards -> Cards
ofSet code listed screen = case listed of
  Left problem -> screen {setProblem = Just problem}
  Right names -> screen {set = Just (code, names), setProblem = Nothing, showing = CardIndex.cap}

update :: Event -> Text.Text -> Cards -> Cards
update event typed screen =
  let withQuery f = screen {query = f (query screen), showing = CardIndex.cap}
   in case event of
        MkSearch -> withQuery (CardSearch.typing typed)
        MkToggleColour c -> withQuery (CardSearch.togglingColour c)
        MkToggleKind k -> withQuery (CardSearch.togglingKind k)
        MkValue -> withQuery (CardSearch.valuing typed)
        MkSet
          | Text.null typed -> screen {set = Nothing, setProblem = Nothing, showing = CardIndex.cap}
          | otherwise -> screen
        MkToggleFilters -> screen {filtersOpen = not (filtersOpen screen)}
        MkMore -> screen {showing = showing screen + CardIndex.cap}
        MkRead card -> screen {reading = Just (CardName.unwrap card)}
        MkClose -> screen {reading = Nothing}

-- | The card a name means, by any face, whatever its case.
named :: Text.Text -> Cards -> Maybe CardIndex.Entry
named typed screen = Map.lookup (Text.toCaseFold (Text.strip typed)) (aliases screen) >>= \card -> Map.lookup card (byName screen)

-- | The search as the set narrows it.
searchQuery :: Cards -> CardIndex.Query
searchQuery screen =
  let canonical card = let folded = Text.toCaseFold (CardName.unwrap card) in maybe folded (Text.toCaseFold . CardName.unwrap) (Map.lookup folded (aliases screen))
   in (query screen) {CardIndex.among = fmap (Set.fromList . fmap canonical . snd) (set screen)}

-- | The card types the search may be narrowed to: a deck's, then those no
-- traditional deck holds.
kinds :: [CardType.CardType]
kinds = CardSearch.kinds <> [CardType.Plane, CardType.Phenomenon, CardType.Vanguard, CardType.Scheme, CardType.Dungeon, CardType.Conspiracy]

-- | The search's events, as the screen's.
searchEvents :: CardSearch.Events Event
searchEvents =
  CardSearch.MkEvents
    { CardSearch.onText = MkSearch,
      CardSearch.onColour = MkToggleColour,
      CardSearch.onKind = MkToggleKind,
      CardSearch.onValue = MkValue,
      CardSearch.onFilters = MkToggleFilters,
      CardSearch.onMore = MkMore,
      CardSearch.onRead = MkRead,
      CardSearch.onClose = MkClose
    }

view :: Cards -> Html.Html Event
view screen =
  let problems = Maybe.catMaybes [loadProblem screen, setProblem screen]
      chosenSet = foldMap fst (set screen)
      -- The card read, keyed by its name so the next opens at its top; a name
      -- no card has says so once the index is built.
      detail = case reading screen of
        Nothing -> [(Text.pack "none", Element.el "p" ["card-none", "muted"] [] [Element.string "Pick a card to read it here."])]
        Just asked -> case named asked screen of
          Just e -> [(Text.pack "card:" <> CardName.unwrap (CardIndex.name e), CardSearch.reader searchEvents (CardIndex.name e) (Just e))]
          Nothing -> do
            Monad.guard (Maybe.isJust (index screen))
            [(Text.pack "unknown", Element.el "section" ["card-reading"] [Element.attr "aria-label" asked] [Element.el "h2" [] [] [Element.text asked], CardSearch.noMatch, Element.button [] MkClose [Element.string "Close"]])]
   in Element.keyed "main" (["cards-screen"] <> (Monad.guard (Maybe.isJust (reading screen)) *> ["detailing"])) [] $
        ( Text.pack "search",
          Element.el "section" ["card-search"] [Element.attr "aria-label" (Text.pack "Cards")] $
            [ Element.el
                "div"
                ["cards-head"]
                []
                [ Element.el "h1" [] [] [Element.string "Cards"],
                  Element.el "label" ["sr-only"] [Element.attr "for" (Text.pack "card-set")] [Element.string "Set"],
                  Element.el "select" ["deck-menu"] [Element.attr "id" (Text.pack "card-set"), Element.on "change" MkSet] (fmap (CardSearch.option chosenSet) ((Text.empty, Text.pack "Every card") : sets screen))
                ]
            ]
              <> fmap (\p -> Element.el "p" ["problem"] [Element.attr "role" (Text.pack "alert")] [Element.text p]) problems
              <> CardSearch.controls searchEvents kinds (filtersOpen screen) (query screen)
              <> CardSearch.results searchEvents (const ([], [])) (showing screen) (searchQuery screen) (index screen)
        )
          : detail
