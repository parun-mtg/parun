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
import qualified Numeric.Natural as Natural.Type
import qualified Parun.Extra.Natural as Natural
import qualified Parun.Play.Draft as Draft
import qualified Parun.Types.Card as Card
import qualified Parun.Types.CardName as CardName
import qualified Parun.Types.Color as Color
import qualified Parun.Types.DraftNote as DraftNote
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.Printing as Printing
import qualified Parun.Types.PrintingIdentity as PrintingIdentity
import qualified Parun.Types.Rarity as Rarity
import qualified Parun.Types.Subtype as Subtype
import qualified Parun.Web.CardIndex as CardIndex
import qualified Parun.Web.DeckBrowser as DeckBrowser
import qualified Parun.Web.Element as Element
import qualified Parun.Web.Html as Html
import qualified Parun.Web.Mana as Mana
import qualified Parun.Web.Packs as Packs
import qualified Parun.Web.Rarity as Web.Rarity

data Drafting = MkDrafting
  { -- | The event it is for, as its player calls it.
    event :: Text.Text,
    -- | Every card of the draft.
    cards :: Draft.Cards,
    -- | The rarity of each card whose own is known.
    rarities :: Map.Map PrintingIdentity.PrintingIdentity Rarity.Rarity,
    -- | What each seat is called, the player's first.
    players :: [Text.Text],
    draft :: Draft.Draft,
    -- | Which of the cards to choose from is selected, from none.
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
  | -- | Answers what the draft asks with this one of its options.
    MkAnswer Int
  | -- | Shows or hides a narrow screen's picks.
    MkToggle
  | -- | Goes back to the event; the shell does it.
    MkBack
  deriving (Eq, Show)

-- | This draft among seats called so, no card selected.
new :: Text.Text -> [Text.Text] -> Map.Map PrintingIdentity.PrintingIdentity Rarity.Rarity -> Draft.Cards -> Draft.Draft -> Drafting
new called names rare known now = MkDrafting {event = called, cards = known, rarities = rare, players = names, draft = now, selected = Nothing, unfolded = False}

-- | The player's seat: the pack in front of them, and their picks.
yours :: Draft.Draft -> ([PrintingIdentity.PrintingIdentity], [PrintingIdentity.PrintingIdentity])
yours = foldMap (\seat -> (Draft.pack seat, Draft.picks seat)) . Maybe.listToMaybe . Draft.seats

-- | The cards to choose from, each with its place among what may be answered.
choices :: Drafting -> [(Int, PrintingIdentity.PrintingIdentity)]
choices shown = do
  asking <- Maybe.maybeToList (Draft.asked (cards shown) (draft shown))
  (place', option) <- zip [0 ..] (Draft.options asking)
  card <- Maybe.maybeToList (Draft.cardOf option)
  pure (place', card)

update :: Event -> Drafting -> Drafting
update what shown =
  let at i = if i < 0 then Nothing else fmap fst (Maybe.listToMaybe (drop i (choices shown)))
   in case what of
        MkTap i | selected shown == Just i -> update MkPick shown
        MkTap i -> update (MkSelect i) shown
        MkSelect i -> maybe shown (const shown {selected = Just i}) (at i)
        MkPick -> maybe shown (\answer -> update (MkAnswer answer) shown) (selected shown >>= at)
        MkAnswer answer -> shown {draft = Draft.answered (cards shown) answer (draft shown), selected = Nothing}
        MkToggle -> shown {unfolded = not (unfolded shown)}
        MkBack -> shown

-- | Where a draft has got to: "Pack 2, pick 5".
place :: Draft.Draft -> Text.Text
place now
  | Draft.over now = Text.pack "Every card is picked"
  | otherwise = Text.pack ("Pack " <> show (Draft.roundNumber now) <> ", pick " <> show (Draft.pickNumber now))

view :: Drafting -> Html.Html Event
view shown =
  let asking = Draft.asked (cards shown) (draft shown)
      now = maybe (draft shown) Draft.during asking
      what = fmap Draft.question asking
      picked = snd (yours now)
      count = Foldable.length picked
      passing = case Draft.direction now of
        Draft.MkLeft -> "\x2190 Passing left"
        Draft.MkRight -> "Passing right \x2192"
      unselected = Maybe.isNothing (selected shown)
      offered = fmap snd (choices shown)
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
                  (printed Mana.MkHeld identity)
              ]
      printed reveal identity = maybe [Element.text (PrintingIdentity.number identity)] (Packs.face reveal "strong" "strong" (Map.lookup identity (rarities shown))) (cardOf shown identity)
      -- A card shown and not chosen from.
      plain identity = Element.el "li" [] [] [Element.el "div" ["pack-card", maybe "c-none" Packs.colour (cardOf shown identity)] [] (printed Mana.MkEach identity)]
      buttons = do
        asked <- Maybe.maybeToList asking
        (i, chosen) <- zip [0 ..] (Draft.options asked)
        Monad.guard (Maybe.isNothing (Draft.cardOf chosen))
        pure (Element.button ["draft-option"] (MkAnswer i) [Element.text (optionText shown now (Draft.question asked) chosen)])
      told = foldMap (questionText shown) what
   in Element.keyed
        "main"
        (["packs", "drafting"] <> (Monad.guard (unfolded shown) *> ["unfolded"]))
        []
        [ ( Text.pack "head",
            Element.el
              "div"
              ["packs-head"]
              []
              $ [ Element.button ["home-button"] MkBack [Element.string "Back"],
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
                    $ (Monad.guard (not (Foldable.null offered)) *> [Element.el "button" ["primary", "pick"] ([Element.attr "type" (Text.pack "button"), Element.on "click" MkPick] <> (Monad.guard unselected *> [Element.attr "disabled" Text.empty])) [Element.string (maybe "Pick" choosing what)]])
                      <> [Element.el "button" ["picks-toggle"] [Element.attr "type" (Text.pack "button"), Element.attr "aria-expanded" (Text.pack (if unfolded shown then "true" else "false")), Element.attr "aria-controls" (Text.pack "picks"), Element.on "click" MkToggle] [Element.string (show count <> (if count == 1 then " pick" else " picks"))]]
                ]
                <> (Monad.guard (not (Text.null told && Foldable.null buttons)) *> [Element.el "div" ["draft-question"] [Element.attr "role" (Text.pack "group"), Element.attr "aria-live" (Text.pack "polite")] ((Monad.guard (not (Text.null told)) *> [Element.el "p" [] [] [Element.text told]]) <> buttons)])
          ),
          -- A new pack is built anew, not patched from the one passed on.
          ( Text.pack ("pack-" <> show count <> "-" <> show (Foldable.length (Draft.answers (draft shown)))),
            Element.el "ul" ["pack"] [Element.attr "aria-label" (Text.pack "The pack")] (if Foldable.null offered then fmap plain (foldMap (laidOut shown now) what) else fmap option (zip [0 ..] offered))
          ),
          (Text.pack "picks", Element.el "div" ["draft-side"] [] (picksView shown picked : tableView shown now))
        ]

-- | The cards a question that offers none is about: the pack only while the
-- player may look at it.
laidOut :: Drafting -> Draft.Draft -> Draft.Question -> [PrintingIdentity.PrintingIdentity]
laidOut shown now what =
  let unseen = Foldable.any (Draft.unseeing (cards shown)) (Maybe.listToMaybe (Draft.seats now))
      pack = if unseen then [] else fst (yours now)
   in case what of
        -- No option of a pick is a card where the pack may not be seen.
        Draft.MkPick -> []
        Draft.MkPassing -> pack
        Draft.MkAnother -> pack
        Draft.MkNote card -> [card]
        Draft.MkRemove card -> [card]
        Draft.MkAddPack card -> [card]
        Draft.MkColorFor card _ -> [card]
        Draft.MkGuess _ -> []
        Draft.MkLastCard -> pack
        Draft.MkSeen _ _ seen -> seen
        Draft.MkReveal -> []
        Draft.MkOffer _ card -> [card]
        Draft.MkAccept card -> [card]

-- | What choosing a card answers.
choosing :: Draft.Question -> String
choosing what = case what of
  Draft.MkGuess _ -> "Guess"
  Draft.MkReveal -> "Reveal"
  Draft.MkOffer _ _ -> "Offer"
  Draft.MkAccept _ -> "Accept"
  _ -> "Pick"

-- | A question in words; none for a plain pick.
questionText :: Drafting -> Draft.Question -> Text.Text
questionText shown what =
  let the = named shown
      who = seatName shown
      say = Text.concat
      text = Text.pack
   in case what of
        Draft.MkPick -> Text.empty
        Draft.MkPassing -> text "You pass this pack without drafting from it."
        Draft.MkAnother -> text "Draft an additional card from this pack?"
        Draft.MkNote card -> say [text "Reveal ", the card, text " and note it?"]
        Draft.MkRemove card -> say [text "Remove ", the card, text " from the draft?"]
        Draft.MkAddPack card -> say [the card, text ": add a booster pack to the draft?"]
        Draft.MkColorFor card i -> say [text "Choose a color for ", the card, text ", which ", who i, text " drafted."]
        Draft.MkGuess i -> say [who i, text " drafted a card from the pack you passed. Guess which."]
        Draft.MkLastCard -> text "Whom do you pass the last card to?"
        Draft.MkSeen card from _ -> say [the card, text " shows you this", foldMap (\i -> text ", from " <> who i) from, text "."]
        Draft.MkReveal -> text "The draft is over. Reveal a card to be exchanged?"
        Draft.MkOffer i card -> say [who i, text " reveals ", the card, text ". Offer a card for it?"]
        Draft.MkAccept card -> say [text "Accept a card for ", the card, text "?"]

-- | An answer that names no card to choose, in words.
optionText :: Drafting -> Draft.Draft -> Draft.Question -> Draft.Option -> Text.Text
optionText shown now what option =
  let the = named shown
      who = seatName shown
      say = Text.concat
      text = Text.pack
   in case option of
        Draft.MkCard card -> the card
        Draft.MkOffered _ card -> the card
        Draft.MkRandom -> text "Draft a card at random"
        Draft.MkUse card -> case what of
          Draft.MkPick -> say [the card, text ": draft the whole pack"]
          Draft.MkNote _ -> say [text "Note it for ", the card]
          Draft.MkRemove _ -> say [text "Remove it with ", the card]
          Draft.MkAddPack _ -> text "Add a pack"
          _ -> say [text "Use ", the card]
        Draft.MkLookAt card i (Left n) -> say [the card, text ": look at the pack ", who i, text (" opens in round " <> show (Draft.roundNumber now + 1 + n))]
        Draft.MkLookAt card i (Right _) -> say [the card, text ": look at a pack waiting for ", who i]
        Draft.MkSeatOf (Just card) i -> say [the card, text ": look at the next card ", who i, text " drafts"]
        Draft.MkSeatOf Nothing i -> who i
        Draft.MkColor color -> colorName color
        Draft.MkGoOn -> text $ case what of
          Draft.MkPassing -> "Pass it on"
          Draft.MkSeen {} -> "Go on"
          _ -> "No"

-- | A colour's name.
colorName :: Color.Color -> Text.Text
colorName = Text.pack . show

-- | A card's name; its number if not known.
named :: Drafting -> PrintingIdentity.PrintingIdentity -> Text.Text
named shown = CardName.unwrap . Draft.nameOf (cards shown)

-- | What a seat is called.
seatName :: Drafting -> Int -> Text.Text
seatName shown i
  | i == 0 = Text.pack "you"
  | otherwise = Maybe.fromMaybe (Text.pack ("seat " <> show (i + 1))) (Maybe.listToMaybe (drop i (players shown)))

-- | What every player may see: each seat's face-up cards and its notes (CR
-- 905.2b, 905.2c); nothing where there are none.
tableView :: Drafting -> Draft.Draft -> [Html.Html Event]
tableView shown now =
  let line (i, seat) = do
        let up = fmap (named shown . fst) (Draft.faceUp seat)
            noted = fmap (\(name, notes) -> CardName.unwrap name <> Text.pack ": " <> Text.intercalate (Text.pack ", ") (fmap (noteText shown) (Foldable.toList notes))) (Map.toAscList (Draft.notes seat))
        Monad.guard (not (Foldable.null up && Foldable.null noted))
        [ Element.el "li" [] [] $
            Element.el "strong" [] [] [Element.text (if i == 0 then Text.pack "You" else seatName shown i)]
              : (Monad.guard (not (Foldable.null up)) *> [Element.el "span" [] [] [Element.text (Text.pack "Face up: " <> Text.intercalate (Text.pack ", ") up)]])
                <> fmap (\text -> Element.el "span" [] [] [Element.text text]) noted
          ]
      seen = Foldable.concatMap line (zip [0 ..] (Draft.seats now))
   in Monad.guard (not (Foldable.null seen))
        *> [Element.el "section" ["panel", "draft-table"] [Element.attr "aria-label" (Text.pack "Face up and noted")] [Element.el "h2" [] [] [Element.string "Face up and noted"], Element.el "ul" [] [] seen]]

-- | A note in words.
noteText :: Drafting -> DraftNote.DraftNote -> Text.Text
noteText shown note = case note of
  DraftNote.Number n -> Text.pack (show n)
  DraftNote.Color color -> colorName color
  DraftNote.Name name -> CardName.unwrap name
  DraftNote.CreatureType subtype -> Subtype.subtypeWord subtype
  DraftNote.Player pid -> seatName shown (Natural.toIntSaturating (PlayerId.unwrap pid))
  DraftNote.Removed name _ -> CardName.unwrap name

-- | The card of this printing, if known.
cardOf :: Drafting -> PrintingIdentity.PrintingIdentity -> Maybe Card.Card
cardOf shown identity = fmap (Printing.card . snd) (Map.lookup identity (cards shown))

-- | The cards picked, grouped by colour, each group by mana value, over their
-- curve, one picked at two rarities under the rarer.
picksView :: Drafting -> [PrintingIdentity.PrintingIdentity] -> Html.Html Event
picksView shown picked =
  let held = Maybe.mapMaybe (\identity -> fmap ((,) (Map.lookup identity (rarities shown))) (cardOf shown identity)) picked
      counted = Map.fromListWith add (fmap (\(rarity, card) -> ((Packs.colour card, Packs.nameOf card), (1 :: Natural.Type.Natural, rarity, card))) held)
      add (n, rarity, card) (m, other, _) = (n + m, max rarity other, card)
      line ((group, name), (n, rarity, card)) = (group, (rarity, DeckBrowser.lineOf n name (CardIndex.entryOf card)))
      lines' = fmap line (Map.toList counted)
      row (rarity, one) =
        Element.el "li" [] [] $
          [Element.el "span" ["copies"] [] [Element.string (show (DeckBrowser.copies one))], Element.el "span" ["card-name"] [] [Element.text (CardName.unwrap (DeckBrowser.card one))]]
            <> Web.Rarity.mark rarity
            <> foldMap (pure . Mana.cost) (DeckBrowser.cost one)
      groupView (colour, title) = case List.sortOn (\(_, one) -> (DeckBrowser.value one, DeckBrowser.card one)) (fmap snd (filter ((== colour) . fst) lines')) of
        [] -> []
        some ->
          [ Element.el "h3" [] [] [Element.string (title <> " \xb7 " <> show (Foldable.sum (fmap (DeckBrowser.copies . snd) some)))],
            Element.el "ul" [] [] (fmap row some)
          ]
   in Element.el "section" ["panel", "picks"] [Element.attr "id" (Text.pack "picks"), Element.attr "aria-label" (Text.pack "Your picks")] $
        Element.el "h2" [] [] [Element.string ("Your picks \xb7 " <> show (Foldable.length picked))]
          : if Foldable.null held
            then [Element.el "p" ["muted"] [] [Element.string "None yet."]]
            else DeckBrowser.curve ["builder-curve"] (DeckBrowser.curveOf (fmap (snd . snd) lines')) : Foldable.concatMap groupView groups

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
