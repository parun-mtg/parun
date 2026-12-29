{-# LANGUAGE Safe #-}

-- | What the web client has loaded of its data, chunk by chunk (engine.js),
-- what its screens wait on, and the screen shown while they wait.
module Parun.Web.Loading where

import qualified Data.Foldable as Foldable
import qualified Data.Maybe as Maybe
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified Numeric.Natural as Natural
import qualified Parun.Extra.Int as Int
import qualified Parun.Web.Element as Element
import qualified Parun.Web.Html as Html

-- | Something a screen waits on.
data Need
  = -- | The deck lists, formats and puzzles.
    MkDecks
  | -- | Every card.
    MkCards
  | -- | The legalities, printings and sticker sheets a game needs.
    MkRules
  | -- | The scenarios a replay plays.
    MkScenarios
  | -- | What each set's boosters hold.
    MkBoosters
  deriving (Eq, Ord, Show, Enum, Bounded)

data Loading = MkLoading
  { -- | The chunks merged into the data directory.
    arrived :: Set.Set Text.Text,
    -- | The chunks that failed to download.
    failed :: Set.Set Text.Text,
    -- | What screens have waited on, first first.
    wanted :: [Need]
  }
  deriving (Eq, Show)

-- | Nothing loaded, nothing wanted.
new :: Loading
new = MkLoading Set.empty Set.empty []

-- | The chunks a need is made of (script/build-web.sh).
chunksOf :: Need -> [Text.Text]
chunksOf need = fmap Text.pack $ case need of
  MkDecks -> ["decks"]
  MkCards -> fmap (\k -> "cards-" <> show k) [0 :: Int .. 3]
  MkRules -> ["rules"]
  MkScenarios -> ["scenarios"]
  MkBoosters -> ["boosters"]

-- | A chunk merged (Right) or failed (Left).
arrive :: Either Text.Text Text.Text -> Loading -> Loading
arrive chunk loading = case chunk of
  Right name -> loading {arrived = Set.insert name (arrived loading)}
  Left name -> loading {failed = Set.insert name (failed loading)}

-- | Whether every chunk of the need has arrived.
ready :: Need -> Loading -> Bool
ready need loading = Foldable.all (\x -> Set.member x (arrived loading)) (chunksOf need)

-- | The first chunk of the need that failed, if any.
blocked :: Need -> Loading -> Maybe Text.Text
blocked need loading = Foldable.find (\x -> Set.member x (failed loading)) (chunksOf need)

-- | The need recorded as wanted, and its chunks yet to arrive, to ask the
-- worker for.
demand :: Need -> Loading -> (Loading, [Text.Text])
demand need loading =
  ( loading {wanted = if Foldable.elem need (wanted loading) then wanted loading else wanted loading <> [need]},
    filter (\x -> Set.notMember x (arrived loading)) (chunksOf need)
  )

-- | Why the first need that cannot load did not, said for the screen
-- waiting on it.
problem :: Loading -> Maybe Text.Text
problem loading = Maybe.listToMaybe (Maybe.mapMaybe (\x -> problemFor x loading) [minBound .. maxBound])

-- | Why this need did not load, if it cannot.
problemFor :: Need -> Loading -> Maybe Text.Text
problemFor need loading =
  let said = case need of
        MkDecks -> "decks"
        MkCards -> "cards"
        MkRules -> "rules"
        MkScenarios -> "scenarios"
        MkBoosters -> "boosters"
   in Text.pack ("Couldn't load the " <> said <> ". Reload to try again.") <$ blocked need loading

-- | What a loading screen waits on, as the splash (index.html) says it, and
-- how far it has come, in percent: the cards, as far as their chunks have
-- arrived; then the rest, read and built, how far unknown.
progress :: Loading -> (String, Natural.Natural)
progress loading =
  let cards = chunksOf MkCards
      fetched = Foldable.length (filter (\x -> Set.member x (arrived loading)) cards)
   in if ready MkCards loading
        then ("Setting the table\x2026", 100)
        else ("Loading the cards\x2026", Int.toNaturalSaturating (div (100 * fetched) (Foldable.length cards)))

-- | The screen shown while loading: the logo in a turning ring, and how far
-- it has come.
view :: Loading -> Html.Html msg
view loading =
  let (doing, percent) = progress loading
   in Element.el
        "main"
        ["message", "loading"]
        [Element.attr "aria-busy" (Text.pack "true")]
        [ ring,
          Element.el
            "div"
            ["load-progress"]
            []
            [ Element.el "label" ["muted"] [Element.attr "for" (Text.pack "load-bar")] [Element.string doing],
              Element.el "progress" [] [Element.attr "id" (Text.pack "load-bar"), Element.attr "max" (Text.pack "100"), Element.attr "value" (Text.pack (show percent))] []
            ]
        ]

-- | The logo in a ring whose arc turns while something loads (index.html's
-- splash draws the same).
ring :: Html.Html msg
ring =
  Element.el
    "div"
    ["loading-ring"]
    []
    [ Element.el
        "svg"
        []
        [Element.attr "viewBox" (Text.pack "0 0 168 168"), Element.attr "aria-hidden" (Text.pack "true"), Element.attr "focusable" (Text.pack "false")]
        [ Element.el "circle" ["track"] [Element.attr "cx" (Text.pack "84"), Element.attr "cy" (Text.pack "84"), Element.attr "r" (Text.pack "78")] [],
          Element.el "circle" ["arc"] [Element.attr "cx" (Text.pack "84"), Element.attr "cy" (Text.pack "84"), Element.attr "r" (Text.pack "78")] []
        ],
      Element.el "img" ["logo"] [Element.attr "src" (Text.pack "./icon.svg"), Element.attr "alt" Text.empty, Element.attr "width" (Text.pack "104"), Element.attr "height" (Text.pack "104")] []
    ]
