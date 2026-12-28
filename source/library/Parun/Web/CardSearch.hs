{-# LANGUAGE Safe #-}

-- | The card search as the deck builder (Parun.Web.Builder) and the Cards
-- screen (Parun.Web.Cards) draw it: its text box and filters, its results,
-- and the card being read, each tap sent as the screen's own event.
module Parun.Web.CardSearch where

import qualified Control.Monad as Monad
import qualified Data.Foldable as Foldable
import qualified Data.Maybe as Maybe
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified Data.Void as Void
import qualified Parun.Types.CardName as CardName
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.Color as Color
import qualified Parun.Web.CardIndex as CardIndex
import qualified Parun.Web.DeckBrowser as DeckBrowser
import qualified Parun.Web.Element as Element
import qualified Parun.Web.Html as Html
import qualified Parun.Web.Mana as Mana
import qualified Text.Read as Read

-- | The event a screen sends for each thing done in the search.
data Events msg = MkEvents
  { -- | The text typed.
    onText :: msg,
    onColour :: Color.Color -> msg,
    onKind :: CardType.CardType -> msg,
    -- | The mana value chosen.
    onValue :: msg,
    -- | Shows or hides a narrow screen's filters.
    onFilters :: msg,
    -- | Shows more of the results.
    onMore :: msg,
    onRead :: CardName.CardName -> msg
  }

-- | The query for this text.
typing :: Text.Text -> CardIndex.Query -> CardIndex.Query
typing typed q = q {CardIndex.text = typed}

togglingColour :: Color.Color -> CardIndex.Query -> CardIndex.Query
togglingColour c q = q {CardIndex.wanted = toggle c (CardIndex.wanted q)}

togglingKind :: CardType.CardType -> CardIndex.Query -> CardIndex.Query
togglingKind k q = q {CardIndex.kinds = toggle k (CardIndex.kinds q)}

-- | The query for the mana value the menu sends, any where it reads as none.
valuing :: Text.Text -> CardIndex.Query -> CardIndex.Query
valuing typed q = q {CardIndex.valued = Read.readMaybe (Text.unpack typed)}

toggle :: (Ord a) => a -> Set.Set a -> Set.Set a
toggle x xs = if Set.member x xs then Set.delete x xs else Set.insert x xs

-- | The card types a deck's search may be narrowed to.
kinds :: [CardType.CardType]
kinds = [CardType.Creature, CardType.Instant, CardType.Sorcery, CardType.Artifact, CardType.Enchantment, CardType.Planeswalker, CardType.Battle, CardType.Land]

-- | The classes of a toggle, pressed or not.
toggled :: Bool -> [String]
toggled on = ["toggle"] <> (Monad.guard on *> ["on"])

-- | A menu's option, selected where it is the current one.
option :: Text.Text -> (Text.Text, Text.Text) -> Html.Html msg
option current (value, label) =
  Element.el
    "option"
    []
    ([Element.attr "value" value] <> (Monad.guard (current == value) *> [Element.attr "selected" Text.empty]))
    [Element.text label]

-- | The text box, and the filters, these card types among them, which a
-- narrow screen folds away unless `open`.
controls :: Events msg -> [CardType.CardType] -> Bool -> CardIndex.Query -> [Html.Html msg]
controls events offered open q =
  let -- How many filters narrow the search, its text aside.
      filtering = Set.size (CardIndex.wanted q) + Set.size (CardIndex.kinds q) + Foldable.length (Maybe.maybeToList (CardIndex.valued q))
      valueChoices = (Text.empty, Text.pack "Any mana value") : fmap (\n -> (Text.pack (show n), Text.pack (show n))) [0 .. 6 :: Int] <> [(Text.pack "7", Text.pack "7+")]
      chosenValue = maybe Text.empty (Text.pack . show) (CardIndex.valued q)
   in [ Element.el
          "div"
          ["search-row"]
          []
          [ Element.el "label" ["sr-only"] [Element.attr "for" (Text.pack "card-search")] [Element.string "Search cards"],
            Element.el "input" ["search"] [Element.attr "id" (Text.pack "card-search"), Element.attr "type" (Text.pack "search"), Element.attr "placeholder" (Text.pack "Search names and rules text"), Element.attr "autocomplete" (Text.pack "off"), Element.on "input" (onText events)] [],
            Element.el "button" (toggled open <> ["filters-toggle"]) [Element.attr "type" (Text.pack "button"), Element.attr "aria-expanded" (Text.pack (if open then "true" else "false")), Element.attr "aria-controls" (Text.pack "card-filters"), Element.on "click" (onFilters events)] [Element.string ("Filters" <> (if filtering > 0 then " \x00b7 " <> show filtering else ""))]
          ],
        Element.el
          "div"
          (["filters"] <> (Monad.guard open *> ["open"]))
          [Element.attr "id" (Text.pack "card-filters"), Element.attr "role" (Text.pack "group"), Element.attr "aria-label" (Text.pack "Filters")]
          $ [Element.el "div" ["colour-toggles"] [Element.attr "role" (Text.pack "group"), Element.attr "aria-label" (Text.pack "Colours")] (fmap (\c -> DeckBrowser.colourToggle (Set.member c (CardIndex.wanted q)) (onColour events c) c) [minBound .. maxBound])]
            <> [Element.el "select" ["mana-value", "deck-menu"] [Element.attr "aria-label" (Text.pack "Mana value"), Element.on "change" (onValue events)] (fmap (option chosenValue) valueChoices)]
            <> fmap (\k -> Element.el "button" (toggled (Set.member k (CardIndex.kinds q))) [Element.attr "type" (Text.pack "button"), Element.attr "aria-pressed" (Text.pack (if Set.member k (CardIndex.kinds q) then "true" else "false")), Element.on "click" (onKind events k)] [Element.string (show k)]) offered
      ]

-- | The first `showing` cards the query finds, a row each with the classes
-- and the parts the screen adds to it, and the way to more; that the cards
-- are being prepared until they are indexed.
results :: Events msg -> (CardIndex.Entry -> ([String], [Html.Html msg])) -> Int -> CardIndex.Query -> Maybe (Seq.Seq CardIndex.Entry) -> [Html.Html msg]
results events added showing q indexed = case indexed of
  Nothing -> [Element.el "p" ["empty"] [] [Element.string "Preparing the cards\x2026"]]
  Just entries ->
    let (count, shown) = CardIndex.search showing q entries
        row e =
          let (classes, parts) = added e
           in Element.el
                "div"
                (["result"] <> classes)
                []
                $ [nameButton events (CardIndex.name e)]
                  <> foldMap (pure . Mana.cost) (CardIndex.cost e)
                  <> [Element.el "span" ["type-line"] [] [Element.text (CardIndex.typeLine e)]]
                  <> parts
     in (Monad.guard (count == 0) *> [noMatch])
          <> ( do
                 Monad.guard (count > Seq.length shown)
                 [Element.el "p" ["shown-count"] [] [Element.string ("Showing " <> show (Seq.length shown) <> " of " <> show count <> "; narrow the search, or show more.")]]
             )
          <> ( do
                 Monad.guard (count > 0)
                 [Element.el "div" ["results", "panel"] [] (fmap row (Foldable.toList shown))]
             )
          <> (Monad.guard (count > Seq.length shown) *> [Element.button ["show-more"] (onMore events) [Element.string ("Show " <> show (min CardIndex.cap (count - Seq.length shown)) <> " more")]])

-- | What a search that finds nothing says.
noMatch :: Html.Html msg
noMatch = Element.el "p" ["empty"] [] [Element.string "No card matches."]

-- | A card's name, which reads the card on a tap.
nameButton :: Events msg -> CardName.CardName -> Html.Html msg
nameButton events card = Element.button ["card-name"] (onRead events card) [Element.text (CardName.unwrap card)]

-- | The card being read, by its name, and every face as printed from its
-- entry, if it has one.
reader :: msg -> CardName.CardName -> Maybe CardIndex.Entry -> Html.Html msg
reader close card found =
  Element.el "section" ["card-reading"] [Element.attr "aria-label" (CardName.unwrap card)] (printed "h2" "h3" card found <> [closing close])

-- | A card as printed, each face's name, cost, type line, rules text and
-- stats: its name under this heading, and each of several faces' under that.
printed :: String -> String -> CardName.CardName -> Maybe CardIndex.Entry -> [Html.Html msg]
printed whole part card found =
  let heading tag title cost = Element.el "div" ["face-head"] [] (Element.el tag [] [] [Element.text title] : foldMap (pure . Mana.cost) cost)
      -- Its type line, rules text and stats.
      body face =
        [Element.el "p" ["type-line"] [] [Element.text (CardIndex.faceType face)]]
          <> Mana.oracle ["rules"] (CardIndex.faceText face)
          <> (Monad.guard (not (Foldable.null (CardIndex.faceStats face))) *> [Element.el "div" ["stats-row"] [] (fmap (fmap Void.absurd) (CardIndex.faceStats face))])
   in case foldMap CardIndex.faces found of
        [face] -> heading whole (CardName.unwrap card) (CardIndex.faceCost face) : body face
        faces -> heading whole (CardName.unwrap card) Nothing : foldMap (\face -> heading part (CardIndex.faceName face) (CardIndex.faceCost face) : body face) faces

-- | The foot of a card being read, which closes it.
closing :: msg -> Html.Html msg
closing close = Element.el "div" ["card-foot"] [] [Element.button [] close [Element.string "Close"]]
