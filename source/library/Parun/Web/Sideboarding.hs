{-# LANGUAGE Safe #-}

-- | Between the games of a match, one player's main deck and sideboard side
-- by side, a tap moving a card across (Parun.Play.Sideboarding).
module Parun.Web.Sideboarding where

import qualified Control.Monad as Monad
import qualified Data.Foldable as Foldable
import qualified Data.List as List
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified Numeric.Natural as Natural
import qualified Parun.DeckList as DeckList
import qualified Parun.Play.Sideboarding as Sideboarding
import qualified Parun.Types.CardName as CardName
import qualified Parun.Types.CardType as CardType
import qualified Parun.Web.CardIndex as CardIndex
import qualified Parun.Web.CardSearch as CardSearch
import qualified Parun.Web.Element as Element
import qualified Parun.Web.Ending as Ending
import qualified Parun.Web.Html as Html
import qualified Parun.Web.Mana as Mana

data Screen = MkScreen
  { deck :: Sideboarding.Sideboarding,
    -- | Which game of the match is next, from one.
    game :: Natural.Natural,
    -- | Whose deck it is, where more than one person plays at this screen.
    whose :: Maybe Text.Text,
    -- | Each card the lists name, by that name.
    entries :: Map.Map CardName.CardName CardIndex.Entry,
    -- | The deck's format's limits (Legality.sizesFor), if it names one.
    limits :: Maybe (Natural.Natural, Bool, Maybe Natural.Natural),
    -- | Why the deck may not be played as it stands
    -- (Parun.Play.Sideboarding.broken).
    problems :: [Text.Text],
    -- | The card whose text is shown.
    reading :: Maybe CardName.CardName,
    -- | Whether giving the match up is being asked about.
    leaving :: Bool
  }
  deriving (Eq, Show)

data Event
  = -- | One copy into the main deck.
    MkInto Sideboarding.Written
  | -- | One copy out of the main deck.
    MkOut Sideboarding.Written
  | -- | Back to the deck the match started with.
    MkReset
  | MkRead CardName.CardName
  | MkCloseCard
  | -- | On to the next game.
    MkPlay
  | -- | The player handed the screen is there.
    MkReady
  | -- | The match given up.
    MkGiveUp
  | -- | Not given up after all.
    MkStay
  deriving (Eq, Show)

-- | The screen after an event; Play, Ready and Give up are the shell's to
-- carry out.
update :: Event -> Screen -> Screen
update event screen = case event of
  MkInto written -> screen {deck = Sideboarding.into written (deck screen)}
  MkOut written -> screen {deck = Sideboarding.out written (deck screen)}
  MkReset -> screen {deck = Sideboarding.reset (deck screen)}
  MkRead card -> screen {reading = Just card}
  MkCloseCard -> screen {reading = Nothing}
  MkPlay -> screen
  MkReady -> screen
  MkGiveUp -> screen
  MkStay -> screen {leaving = False}

-- | The basic lands offered beside a Limited deck's sideboard: each its list
-- names, and the five it does not.
lands :: Screen -> [Sideboarding.Written]
lands screen =
  let state = deck screen
      -- One taken out may be put back.
      written = Set.toList (Set.filter (Sideboarding.free state) (Map.keysSet (Sideboarding.counts state) <> foldMap (Map.keysSet . Sideboarding.countsOf) [Sideboarding.basis state, Sideboarding.started state]))
      named = fmap Sideboarding.nameOf written
   in if Sideboarding.limited (Sideboarding.started state)
        then written <> fmap CardName.unwrap (filter (\land -> Foldable.notElem land named) Sideboarding.offered)
        else []

-- | A player done sideboarding, or with nothing to swap, waiting for the
-- other for this game, or asked whether to give the match up.
waiting :: Natural.Natural -> Bool -> Html.Html Event
waiting game' leaving' =
  Element.el
    "main"
    ["sideboarding", "waiting"]
    []
    [ Element.el "h1" [] [] [Element.string ("Game " <> show game')],
      if leaving' then Ending.givingUp MkStay MkGiveUp else Element.el "p" [] [Element.attr "role" (Text.pack "status")] [Element.string "Waiting for the other player\x2026"]
    ]

view :: Screen -> Html.Html Event
view screen =
  let state = deck screen
      (deckSize, sideSize) = Sideboarding.sizes state
      cards = Map.toList (Sideboarding.counts state)
      entryOf written = Map.lookup (Sideboarding.nameOf written) (entries screen)
      ordered = List.sortOn (\(written, _) -> (maybe False (Set.member CardType.Land . CardIndex.types) (entryOf written), maybe 0 CardIndex.value (entryOf written), Text.toCaseFold written))
      -- What tells apart two of one name.
      told written =
        let name = Sideboarding.nameOf written
            shared = Foldable.length (filter (\other -> Sideboarding.nameOf other == name) (Map.keys (Sideboarding.counts state)))
            rest = Text.strip (Maybe.fromMaybe Text.empty (Text.stripPrefix (CardName.unwrap name) written))
         in Monad.guard (shared > 1 && not (Text.null rest)) *> [Element.el "span" ["printing"] [] [Element.text rest]]
      moving classes event label = Element.el "button" classes [Element.attr "type" (Text.pack "button"), Element.on "click" event] [Element.el "span" ["sr-only"] [] [Element.text label]]
      row copies written notes button =
        ( written,
          Element.el "div" ["deck-line"] [] $
            [Element.el "span" ["copies"] [] [Element.string copies], Element.button ["card-name"] (MkRead (Sideboarding.nameOf written)) [Element.text (CardName.unwrap (Sideboarding.nameOf written))]]
              <> told written
              <> notes
              <> foldMap (pure . Mana.cost) (entryOf written >>= CardIndex.cost)
              <> [button]
              <> foldMap (\entry -> [Element.el "span" ["type-line"] [] [Element.text (CardIndex.typeLine entry)]]) (entryOf written)
        )
      tag label = Element.el "span" ["chip"] [] [Element.string label]
      out written = moving ["remove"] (MkOut written) (Text.pack "Move " <> CardName.unwrap (Sideboarding.nameOf written) <> Text.pack " out of the deck")
      into written = moving ["add"] (MkInto written) (Text.pack "Move " <> CardName.unwrap (Sideboarding.nameOf written) <> Text.pack " into the deck")
      mains = fmap (\(written, n) -> row (show (Sideboarding.main n)) written [] (out written)) (ordered (filter ((> 0) . Sideboarding.main . snd) cards))
      sides =
        do
          (written, n) <- ordered cards
          let beside = Sideboarding.side n + Sideboarding.companion n
          Monad.guard (beside > 0)
          pure (row (show beside) written (Monad.guard (Sideboarding.companion n > 0) *> [tag "Companion"]) (into written))
      free = fmap (\written -> row "" written [] (into written)) (filter (\written -> maybe True (\n -> Sideboarding.side n == 0) (Map.lookup written (Sideboarding.counts state))) (lands screen))
      sized n = Text.pack (show n <> (if n == 1 then " card" else " cards"))
      -- A banked card still counts toward the minimum (Parun.Legality.inDeck).
      inDeck = deckSize + Sideboarding.countIn DeckList.Banked state
      deckCount = case limits screen of
        Just (least, counted, _) -> sized (inDeck + (if counted then Sideboarding.countIn DeckList.Commander state else 0)) <> Text.pack (", at least " <> show least)
        Nothing -> sized inDeck
      sideCount = case limits screen of
        Just (_, _, Just most) -> sized sideSize <> Text.pack (", at most " <> show most)
        _ -> sized sideSize
      column title count blocks =
        Element.el "section" ["builder-deck"] [Element.attr "aria-label" (Text.pack title)] $
          Element.el "h2" [] [] [Element.string title, Element.string " \x00b7 ", Element.string (show count)] : blocks
      block = Element.keyed "div" ["deck-section"] []
      blocked = not (Foldable.null (problems screen))
   in Element.keyed "main" ["sideboarding"] [] $
        [ ( Text.pack "top",
            Element.el "div" ["builder-head"] [] [Element.el "h1" [] [] [Element.text (foldMap (<> Text.pack ": ") (whose screen) <> Text.pack ("Sideboard for game " <> show (game screen)))]]
          ),
          ( Text.pack "decks",
            Element.el
              "div"
              ["sideboarding-body"]
              []
              [ column "Deck" deckSize [block mains],
                column "Sideboard" sideSize $
                  [block sides, Element.el "p" ["empty"] [] (Monad.guard (Foldable.null sides) *> [Element.string "No cards."])]
                    <> (Monad.guard (not (Foldable.null free)) *> [Element.el "h3" [] [] [Element.string "Basic lands, as many as you like"], block free])
              ]
          ),
          ( Text.pack "foot",
            if leaving screen
              then Ending.givingUp MkStay MkGiveUp
              else
                Element.el
                  "div"
                  ["sideboarding-foot", "panel"]
                  []
                  [ Element.el "p" ["sizes"] [Element.attr "aria-live" (Text.pack "polite")] [Element.el "span" [] [] [Element.string "Deck: ", Element.text deckCount], Element.el "span" [] [] [Element.string "Sideboard: ", Element.text sideCount]],
                    Element.el "ul" ["problems"] [Element.attr "role" (Text.pack "alert")] (fmap (\p -> Element.el "li" [] [] [Element.text p]) (problems screen)),
                    Element.el
                      "div"
                      ["choices"]
                      []
                      [ Element.el "button" [] ([Element.attr "type" (Text.pack "button"), Element.on "click" MkReset] <> (Monad.guard (Sideboarding.listText state == Sideboarding.started state) *> [Element.attr "disabled" Text.empty])) [Element.string "Reset"],
                        Element.el "button" ["primary"] ([Element.attr "type" (Text.pack "button"), Element.on "click" MkPlay] <> (Monad.guard blocked *> [Element.attr "disabled" Text.empty])) [Element.string ("Play game " <> show (game screen))]
                      ]
                  ]
          )
        ]
          <> foldMap (\card -> [(Text.pack "card", CardSearch.reader MkCloseCard card (Map.lookup card (entries screen)))]) (reading screen)
