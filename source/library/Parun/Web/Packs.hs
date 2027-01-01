{-# LANGUAGE Safe #-}

-- | The packs a player opened for a sealed event, one shown at a time, on the
-- way to building a deck of them.
module Parun.Web.Packs where

import qualified Control.Monad as Monad
import qualified Data.Foldable as Foldable
import qualified Data.List.NonEmpty as NonEmpty
import qualified Data.Maybe as Maybe
import qualified Data.Text as Text
import qualified Parun.Engine.Card as EngineCard
import qualified Parun.Types.Card as Card
import qualified Parun.Types.CardName as CardName
import qualified Parun.Types.Face as Face
import qualified Parun.Types.Rarity as Rarity
import qualified Parun.Web.Card as Web.Card
import qualified Parun.Web.CardIndex as CardIndex
import qualified Parun.Web.CardSearch as CardSearch
import qualified Parun.Web.Element as Element
import qualified Parun.Web.Html as Html
import qualified Parun.Web.Mana as Mana
import qualified Parun.Web.Rarity as Web.Rarity

data Packs = MkPacks
  { -- | The event they were opened for, as its player calls it.
    event :: Text.Text,
    -- | Each card with its rarity, where that is known.
    packs :: [[(Card.Card, Maybe Rarity.Rarity)]],
    -- | Which is shown, from none.
    showing :: Int
  }
  deriving (Eq, Show)

data Event
  = -- | Shows this pack, from none.
    MkShow Int
  | -- | Shows the pack after the one shown, if there is one.
    MkNext
  | -- | Goes on to building; the shell does it.
    MkBuild
  | -- | Goes back to the event; the shell does it.
    MkBack
  deriving (Eq, Show)

update :: Event -> Packs -> Packs
update what shown = case what of
  MkShow i | i >= 0, i < Foldable.length (packs shown) -> shown {showing = i}
  MkNext -> update (MkShow (showing shown + 1)) shown
  _ -> shown

view :: Packs -> Html.Html Event
view shown =
  let count = Foldable.length (packs shown)
      pack = Maybe.fromMaybe [] (Maybe.listToMaybe (drop (showing shown) (packs shown)))
      numbered i =
        let on = showing shown == i
         in Element.el "button" (Monad.guard on *> ["on"]) [Element.attr "type" (Text.pack "button"), Element.attr "aria-label" (Text.pack ("Pack " <> show (i + 1))), Element.attr "aria-pressed" (Text.pack (if on then "true" else "false")), Element.on "click" (MkShow i)] [Element.string (show (i + 1))]
      lastPack = showing shown + 1 >= count
   in Element.el
        "main"
        ["packs"]
        []
        [ Element.el
            "div"
            ["packs-head"]
            []
            [ Element.button ["home-button"] MkBack [Element.string "Back"],
              Element.el
                "div"
                ["packs-title"]
                []
                [ Element.el "span" ["eyebrow"] [] [Element.text (event shown)],
                  Element.el "h1" [] [Element.attr "aria-live" (Text.pack "polite")] [Element.string ("Pack " <> show (showing shown + 1) <> " of " <> show count)]
                ],
              Element.el "div" ["segmented", "pack-numbers"] [Element.attr "role" (Text.pack "group"), Element.attr "aria-label" (Text.pack "Packs")] (fmap numbered [0 .. count - 1]),
              Element.el
                "div"
                ["choices", "pack-choices"]
                []
                -- Next stays where it is on the last pack, so a tap too many
                -- does not land on the way out.
                [ Element.el "button" (Monad.guard (not lastPack) *> ["primary"]) ([Element.attr "type" (Text.pack "button"), Element.on "click" MkNext] <> (Monad.guard lastPack *> [Element.attr "disabled" Text.empty])) [Element.string "Next pack"],
                  Element.button (Monad.guard lastPack *> ["primary"]) MkBuild [Element.string "Build your deck"]
                ]
            ],
          Element.el "ul" ["pack"] [] (fmap (\(card, rarity) -> Element.el "li" ["pack-card", colour card] [] (face Mana.MkEach "h2" "h3" rarity card)) pack)
        ]

-- | A card face up, as printed, its rarity marked: its name under this
-- heading, and each of several faces' under that, its reminders revealed so.
face :: Mana.Reveal -> String -> String -> Maybe Rarity.Rarity -> Card.Card -> [Html.Html msg]
face reveal whole part rarity card = CardSearch.printed reveal whole part (nameOf card) (Web.Rarity.mark rarity) (CardIndex.entryOf card)

-- | The class that colours a card ('Web.Card.colour').
colour :: Card.Card -> String
colour = Web.Card.colour . Web.Card.MkPrinted . EngineCard.combined

-- | A card's name as a deck list writes it.
nameOf :: Card.Card -> CardName.CardName
nameOf card = maybe (Face.name (NonEmpty.head (Card.faces card))) CardIndex.name (CardIndex.entryOf card)
