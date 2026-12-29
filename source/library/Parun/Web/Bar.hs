{-# LANGUAGE Safe #-}

-- | The top bar of every screen but the game's (#9421): the logo and the
-- name, which lead home, the client's other sections, and the settings, which the game's turn bar
-- carries instead.
module Parun.Web.Bar where

import qualified Control.Monad as Monad
import qualified Data.Text as Text
import qualified Parun.Web.Element as Element
import qualified Parun.Web.Html as Html
import qualified Parun.Web.Icon as Icon

-- | A section of the client the bar leads to.
data Section
  = MkHome
  | -- | The lobby, where a game is set up.
    MkPlay
  | -- | The decks screen (Parun.Web.Decks), and the builder from it.
    MkDecks
  | -- | The card pool, to search and read (Parun.Web.Cards).
    MkCards
  | -- | The scenarios' replays.
    MkReplays
  deriving (Bounded, Enum, Eq, Ord, Show)

-- | A section's name on the bar.
title :: Section -> String
title section = case section of
  MkHome -> "Home"
  MkPlay -> "Play"
  MkDecks -> "Decks"
  MkCards -> "Cards"
  MkReplays -> "Replays"

-- | The bar, the section shown marked as the current page; a tap on a
-- section sends it, and one on the logo or the name, home.
view :: Maybe Section -> Html.Html Section
view current =
  let link classes section attrs =
        Element.el
          "button"
          classes
          ([Element.attr "type" (Text.pack "button"), Element.on "click" section] <> attrs <> (Monad.guard (current == Just section) *> [Element.attr "aria-current" (Text.pack "page")]))
   in Element.el
        "header"
        ["topbar"]
        []
        [ link
            ["brand"]
            MkHome
            [Element.attr "aria-label" (Text.pack ("Parun: " <> title MkHome))]
            [ Element.el "img" ["logo"] [Element.attr "src" (Text.pack "./icon.svg"), Element.attr "alt" Text.empty, Element.attr "width" (Text.pack "34"), Element.attr "height" (Text.pack "34")] [],
              Element.el "span" ["wordmark"] [] [Element.string "Parun"]
            ],
          Element.el "nav" ["sections"] [Element.attr "aria-label" (Text.pack "Sections")] (fmap (\section -> link ["section"] section [] [Element.string (title section)]) (filter (/= MkHome) [minBound .. maxBound])),
          settingsButton Icon.MkGear "Settings" Nothing Nothing Nothing
        ]

-- | A screen under the bar, its section taps sent as `nav` makes them.
framed :: (Section -> msg) -> Maybe Section -> Html.Html msg -> Html.Html msg
framed nav current screen = Element.el "div" ["framed"] [] [fmap nav (view current), screen]

-- | The button page.js opens its settings menu from (index.html's
-- #settings), with this icon and name, carrying the game's Home, Table and
-- Concede events where given (page.js offers each in the menu).
settingsButton :: Icon.Icon -> String -> Maybe msg -> Maybe msg -> Maybe msg -> Html.Html msg
settingsButton i name home table concede =
  Element.el
    "button"
    ["settings-button"]
    ( [Element.attr "type" (Text.pack "button"), Element.attr "aria-label" (Text.pack name), Element.attr "aria-haspopup" (Text.pack "true"), Element.attr "aria-controls" (Text.pack "settings"), Element.attr "data-settings" Text.empty]
        <> foldMap (\event -> [Element.attr "data-home" Text.empty, Element.on "home" event]) home
        <> foldMap (\event -> [Element.attr "data-table" Text.empty, Element.on "table" event]) table
        <> foldMap (\event -> [Element.attr "data-concede" Text.empty, Element.on "concede" event]) concede
    )
    [Icon.icon [] i]
