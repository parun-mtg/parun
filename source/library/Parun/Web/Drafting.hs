{-# LANGUAGE Safe #-}

-- | The screen of a draft (Parun.Play.Draft): the pack in front of the player,
-- which way it goes next, and the cards they have picked.
module Parun.Web.Drafting where

import qualified Control.Monad as Monad
import qualified Data.Foldable as Foldable
import qualified Data.List as List
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Text as Text
import qualified Numeric.Natural as Natural
import qualified Parun.Play.Draft as Draft
import qualified Parun.Types.Card as Card
import qualified Parun.Types.CardName as CardName
import qualified Parun.Types.Printing as Printing
import qualified Parun.Types.PrintingIdentity as PrintingIdentity
import qualified Parun.Web.CardIndex as CardIndex
import qualified Parun.Web.CardSearch as CardSearch
import qualified Parun.Web.DeckBrowser as DeckBrowser
import qualified Parun.Web.Element as Element
import qualified Parun.Web.Html as Html
import qualified Parun.Web.Mana as Mana
import qualified Parun.Web.Packs as Packs

data Drafting = MkDrafting
  { -- | The event it is for, as its player calls it.
    event :: Text.Text,
    -- | Every card of the draft.
    cards :: Draft.Cards,
    draft :: Draft.Draft,
    -- | Which card of the pack is selected, from none.
    selected :: Maybe Int,
    -- | Whether a narrow screen shows the picks.
    unfolded :: Bool
  }
  deriving (Eq, Show)

data Event
  = -- | Selects this card of the pack, from none, or takes it if it is.
    MkTap Int
  | -- | Selects this card of the pack, as the arrow keys move to it.
    MkSelect Int
  | -- | Takes the card selected.
    MkPick
  | -- | Shows or hides a narrow screen's picks.
    MkToggle
  | -- | Goes back to the event; the shell does it.
    MkBack
  deriving (Eq, Show)

-- | This draft, no card selected.
new :: Text.Text -> Draft.Cards -> Draft.Draft -> Drafting
new called known now = MkDrafting {event = called, cards = known, draft = now, selected = Nothing, unfolded = False}

-- | The player's seat: the pack in front of them, and their picks.
yours :: Draft.Draft -> ([PrintingIdentity.PrintingIdentity], [PrintingIdentity.PrintingIdentity])
yours = foldMap (\seat -> (Draft.pack seat, Draft.picks seat)) . Maybe.listToMaybe . Draft.seats

update :: Event -> Drafting -> Drafting
update what shown =
  let pack = fst (yours (draft shown))
      at i = if i < 0 then Nothing else Maybe.listToMaybe (drop i pack)
   in case what of
        MkTap i | selected shown == Just i -> update MkPick shown
        MkTap i -> update (MkSelect i) shown
        MkSelect i -> maybe shown (const shown {selected = Just i}) (at i)
        MkPick -> maybe shown (\card -> shown {draft = Draft.picking (cards shown) card (draft shown), selected = Nothing}) (selected shown >>= at)
        MkToggle -> shown {unfolded = not (unfolded shown)}
        MkBack -> shown

-- | Where a draft has got to: "Pack 2, pick 5".
place :: Draft.Draft -> Text.Text
place now
  | Draft.over now = Text.pack "Every card is picked"
  | otherwise = Text.pack ("Pack " <> show (Draft.roundNumber now) <> ", pick " <> show (Draft.pickNumber now))

view :: Drafting -> Html.Html Event
view shown =
  let now = draft shown
      (pack, picked) = yours now
      count = Foldable.length picked
      passing = case Draft.direction now of
        Draft.MkLeft -> "\x2190 Passing left"
        Draft.MkRight -> "Passing right \x2192"
      unselected = Maybe.isNothing (selected shown)
      -- The first card is brought into view as each pack arrives.
      option (i, identity) =
        let on = selected shown == Just i
            classes = maybe "c-none" Packs.colour (cardOf shown identity)
         in Element.el
              "li"
              []
              (Monad.guard (i == 0) *> [Element.attr "data-reveal" Text.empty])
              [ Element.el
                  "button"
                  (["pack-card", classes] <> (Monad.guard on *> ["on"]))
                  [Element.attr "type" (Text.pack "button"), Element.attr "aria-pressed" (Text.pack (if on then "true" else "false")), Element.attr "data-choose" Text.empty, Element.on "click" (MkTap i), Element.on "choose" (MkSelect i)]
                  (maybe [Element.text (PrintingIdentity.number identity)] (\card -> CardSearch.printed "strong" "strong" (Packs.nameOf card) (CardIndex.entryOf card)) (cardOf shown identity))
              ]
   in Element.keyed
        "main"
        (["packs", "drafting"] <> (Monad.guard (unfolded shown) *> ["unfolded"]))
        []
        [ ( Text.pack "head",
            Element.el
              "div"
              ["packs-head"]
              []
              [ Element.button ["home-button"] MkBack [Element.string "Back"],
                Element.el
                  "div"
                  ["packs-title"]
                  []
                  [ Element.el "span" ["eyebrow"] [] [Element.text (event shown)],
                    Element.el "h1" [] [Element.attr "aria-live" (Text.pack "polite")] [Element.text (place now)]
                  ],
                Element.el "span" ["passing"] [] [Element.string passing],
                Element.el
                  "div"
                  ["choices", "pack-choices"]
                  []
                  [ Element.el "button" ["primary", "pick"] ([Element.attr "type" (Text.pack "button"), Element.on "click" MkPick] <> (Monad.guard unselected *> [Element.attr "disabled" Text.empty])) [Element.string "Pick"],
                    Element.el "button" ["picks-toggle"] [Element.attr "type" (Text.pack "button"), Element.attr "aria-expanded" (Text.pack (if unfolded shown then "true" else "false")), Element.attr "aria-controls" (Text.pack "picks"), Element.on "click" MkToggle] [Element.string (show count <> (if count == 1 then " pick" else " picks"))]
                  ]
              ]
          ),
          -- A new pack is built anew, not patched from the one passed on.
          (Text.pack ("pack-" <> show count), Element.el "ul" ["pack"] [Element.attr "aria-label" (Text.pack "The pack")] (fmap option (zip [0 ..] pack))),
          (Text.pack "picks", picksView shown picked)
        ]

-- | The card of this printing, if known.
cardOf :: Drafting -> PrintingIdentity.PrintingIdentity -> Maybe Card.Card
cardOf shown identity = fmap (Printing.card . snd) (Map.lookup identity (cards shown))

-- | The cards picked, grouped by colour, each group by mana value, over their
-- curve.
picksView :: Drafting -> [PrintingIdentity.PrintingIdentity] -> Html.Html Event
picksView shown picked =
  let held = Maybe.mapMaybe (cardOf shown) picked
      counted = Map.fromListWith add (fmap (\card -> ((Packs.colour card, Packs.nameOf card), (1 :: Natural.Natural, card))) held)
      add (n, card) (m, _) = (n + m, card)
      line ((group, name), (n, card)) = (group, DeckBrowser.lineOf n name (CardIndex.entryOf card))
      lines' = fmap line (Map.toList counted)
      row one =
        Element.el "li" [] [] $
          [Element.el "span" ["copies"] [] [Element.string (show (DeckBrowser.copies one))], Element.el "span" ["card-name"] [] [Element.text (CardName.unwrap (DeckBrowser.card one))]]
            <> foldMap (pure . Mana.cost) (DeckBrowser.cost one)
      groupView (colour, title) = case List.sortOn (\one -> (DeckBrowser.value one, DeckBrowser.card one)) (fmap snd (filter ((== colour) . fst) lines')) of
        [] -> []
        some ->
          [ Element.el "h3" [] [] [Element.string (title <> " \xb7 " <> show (Foldable.sum (fmap DeckBrowser.copies some)))],
            Element.el "ul" [] [] (fmap row some)
          ]
   in Element.el "section" ["panel", "picks"] [Element.attr "id" (Text.pack "picks"), Element.attr "aria-label" (Text.pack "Your picks")] $
        Element.el "h2" [] [] [Element.string ("Your picks \xb7 " <> show (Foldable.length picked))]
          : if Foldable.null held
            then [Element.el "p" ["muted"] [] [Element.string "None yet."]]
            else DeckBrowser.curve ["builder-curve"] (DeckBrowser.curveOf (fmap snd lines')) : Foldable.concatMap groupView groups

-- | The groups the picks are shown in: each colour's class ('Packs.colour')
-- and its heading.
groups :: [(String, String)]
groups =
  [ ("c-w", "White"),
    ("c-u", "Blue"),
    ("c-b", "Black"),
    ("c-r", "Red"),
    ("c-g", "Green"),
    ("c-multi", "Multicolor"),
    ("c-none", "Colorless"),
    ("c-land", "Lands")
  ]
