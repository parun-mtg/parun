{-# LANGUAGE Safe #-}

module Parun.Web.JoinSpec where

import qualified Data.Foldable as Foldable
import qualified Data.Map.Strict as Map
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Spec as Spec
import qualified Parun.Web.DeckBrowser as DeckBrowser
import qualified Parun.Web.Html as Html
import qualified Parun.Web.Join as Join
import qualified Parun.Web.Link as Link
import qualified Parun.Web.Name as Name
import qualified Parun.Web.Route as Route

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s =
  let mine = Text.pack "saved/mine"
      decked = (Join.new Route.MkGathering) {Join.browser = DeckBrowser.withDecks (Seq.fromList [mine, Text.pack "sets/fdc/calling-all-angels"]) Map.empty Map.empty DeckBrowser.new}
      place :: String -> Maybe Bool -> Bool -> Link.Place
      place who ready bot = Link.MkPlace Nothing (who == "You") Nothing Link.MkChosen ready bot Set.empty
   in Spec.describe s "Parun.Web.Join" $ do
        Spec.describe s "rematched" $ do
          Spec.it s "keeps the deck and the match-up, connected, with every player's ready flag cleared" $ do
            let played = (Join.new Route.MkGathering) {Join.picked = Just (Text.pack "saved/mine"), Join.problem = Just (Text.pack "old"), Join.places = [place "Player 1" (Just True) False, place "You" (Just True) False, place "Player 3" Nothing True]}
                back = Join.rematched played
            Spec.assertEq s (Join.picked back, Join.connected back, Join.problem back) (Just (Text.pack "saved/mine"), True, Nothing)
            Spec.assertEq s (fmap Link.ready (Join.places back)) [Just False, Just False, Nothing]
            Spec.assertBool s (not (Join.isReady back)) "not ready"
          Spec.it s "goes back to the lobby from a game rejoined, its deck chosen again" $ do
            Spec.assertEq s (Join.stage (Join.rematched (Join.new Route.MkUnderWay))) Route.MkGathering
        Spec.describe s "yourDeck" $ do
          Spec.it s "is the deck chosen, else one the host says you have chosen, unnamed" $ do
            let held = (Join.new Route.MkGathering) {Join.places = [place "Player 1" (Just False) False, place "You" (Just False) False]}
                unchosen = (Join.new Route.MkGathering) {Join.places = [Link.MkPlace Nothing True Nothing Link.MkChoosing (Just False) False Set.empty]}
            Spec.assertEqWith s "the host's" (Join.yourDeck held) (Just (Text.pack "The deck you played"))
            Spec.assertEqWith s "none chosen anywhere" (Join.yourDeck unchosen) Nothing
            Spec.assertEqWith s "chosen here" (Join.yourDeck (Join.update (Join.MkPick mine) Text.empty decked)) (Just (Text.pack "Mine"))
        Spec.describe s "labels" $ do
          Spec.it s "names your deck as you do and every other by its seat" $ do
            let screen = (Join.update (Join.MkPick mine) Text.empty decked) {Join.places = [place "Player 1" (Just False) False, place "You" (Just False) False, (place "Player 3" Nothing True) {Link.deck = Link.MkRandom}, (place "Player 4" (Just False) False) {Link.deck = Link.MkChoosing}]}
            Spec.assertEq s (Join.labels screen) (fmap Text.pack ["Player 1's deck", "Mine", "Random deck", "Choosing a deck"])
            Spec.assertBool s (Text.isInfixOf (Text.pack "Player 1's deck") (Html.toText (Join.view screen {Join.connected = True}))) "shown"
            Spec.assertEqWith s "by the seat's name" (take 1 (Join.labels screen {Join.places = (place "Player 1" (Just False) False) {Link.who = Just (Text.pack "Lucas")} : drop 1 (Join.places screen)})) [Text.pack "Lucas's deck"]
        Spec.describe s "names" $ do
          Spec.it s "names you as picked or typed, and calls your seat You whatever it is sent" $ do
            let named = Join.update Join.MkName (Text.pack "Maya") (Join.new Route.MkGathering)
                seats = [(place "Player 1" (Just True) False) {Link.who = Just (Text.pack "Zoe")}, (place "You" (Just False) False) {Link.who = Just (Text.pack "Maya")}, place "Player 3" Nothing True]
                shown = Html.toText (Join.view named {Join.connected = True, Join.places = seats})
            Spec.assertEqWith s "listed" (Join.yourName named) (Just (Name.MkListed (Text.pack "Maya")))
            Spec.assertEqWith s "typed" (Join.yourName (Join.update Join.MkName (Text.pack "Jo") named)) (Just (Name.MkTyped (Text.pack "Jo")))
            Spec.assertEqWith s "labelled" (Link.placeLabels seats) (fmap Text.pack ["Zoe", "You", "Player 3"])
            Spec.assertBool s (Foldable.all ((\x -> Text.isInfixOf x shown) . Text.pack) ["<span class=\"slot-title\">Zoe</span>", "<span class=\"slot-title\">You</span>", "<select class=\"seat-name-menu\" id=\"join-name\">", "<option value=\"Maya\" selected=\"\">Maya</option>", "id=\"join-name-typed\""]) "shown"
          Spec.it s "tells the host your name again only where its lobby, new or played on, shows your seat with another" $ do
            let seated who = [place "Player 1" (Just True) False, (place "You" (Just False) False) {Link.who = who}]
                screen named stage' who = (Join.new stage') {Join.yourName = Name.chosen (Text.pack named), Join.places = seated who}
            Spec.assertBool s (Join.retell (screen "Maya" Route.MkGathering Nothing)) "lost after a Rematch"
            Spec.assertBool s (not (Join.retell (screen "Maya" Route.MkGathering (Just (Text.pack "Maya"))))) "told"
            Spec.assertBool s (not (Join.retell (screen "Jo" Route.MkGathering Nothing))) "typed, so never told"
            Spec.assertBool s (Join.retell (screen "Maya" Route.MkSeated Nothing)) "lost in a game played on"
            Spec.assertBool s (not (Join.retell (screen "Maya" Route.MkUnderWay Nothing))) "under way"
        Spec.describe s "view" $ do
          Spec.it s "shows the decks as the lobby does: shelves, filters, tiles with their colours" $ do
            let shown = Html.toText (Join.view decked {Join.browser = (Join.browser decked) {DeckBrowser.shelf = DeckBrowser.MkSaved}})
            Spec.assertBool s (Foldable.all ((\x -> Text.isInfixOf x shown) . Text.pack) ["class=\"shelves\"", "class=\"colour-toggles\"", "class=\"deck-grid\"", "class=\"pips\""]) "the lobby's browser"
          Spec.it s "keeps Make my reply code off until a deck is chosen" $ do
            let replyButton screen = filter (\b -> Html.content b == Text.pack "Make my reply code") (Html.elements (Text.pack "button") (Join.view screen))
                disabled b = Text.isInfixOf (Text.pack "disabled") (Html.toText b)
            Spec.assertEqWith s "no deck" (fmap disabled (replyButton decked)) [True]
            Spec.assertEqWith s "a deck" (fmap disabled (replyButton (Join.update (Join.MkPick mine) Text.empty decked))) [False]
          Spec.it s "asks no deck of a game under way, its reply code to make at once" $ do
            let underWay = decked {Join.stage = Route.MkUnderWay}
                shown = Html.toText (Join.view underWay)
            Spec.assertEqWith
              s
              "Make my reply code on"
              (fmap (Text.isInfixOf (Text.pack "disabled") . Html.toText) (filter (\b -> Html.content b == Text.pack "Make my reply code") (Html.elements (Text.pack "button") (Join.view underWay))))
              [False]
            Spec.assertBool s (not (Foldable.any ((\x -> Text.isInfixOf x shown) . Text.pack) ["Choose your deck", "class=\"deck-grid\"", "Your deck"])) "no deck picker"
            Spec.assertBool s (Join.canReply underWay) "the reply code made"
          Spec.it s "asks no deck of a game whose decks are fixed, its reply code to make at once" $ do
            let seated = decked {Join.stage = Route.MkSeated}
                shown = Html.toText (Join.view seated)
                held = seated {Join.connected = True, Join.places = [place "Player 1" (Just False) False, place "You" (Just False) False]}
            Spec.assertEqWith
              s
              "Make my reply code on"
              (fmap (Text.isInfixOf (Text.pack "disabled") . Html.toText) (filter (\b -> Html.content b == Text.pack "Make my reply code") (Html.elements (Text.pack "button") (Join.view seated))))
              [False]
            Spec.assertEqWith s "no deck picker" (fmap ((\x -> Text.isInfixOf x shown) . Text.pack) ["Choose your deck", "class=\"deck-grid\"", "Your deck", "each seat's deck set"]) [False, False, False, True]
            Spec.assertEqWith
              s
              "Ready on, the deck the host holds"
              (fmap (Text.isInfixOf (Text.pack "disabled") . Html.toText) (filter (\b -> Html.content b == Text.pack "Ready") (Html.elements (Text.pack "button") (Join.view held))))
              [False]
          Spec.it s "asks a spectator no deck and never whether they are ready, a Rematch keeping them one" $ do
            let watching = decked {Join.stage = Route.MkSpectating}
                told = watching {Join.connected = True, Join.places = [place "Player 1" (Just False) False, place "Player 2" (Just False) False]}
                buttons screen = fmap Html.content (Html.elements (Text.pack "button") (Join.view screen))
            Spec.assertBool s (Join.canReply watching && Foldable.elem (Text.pack "Make my reply code") (buttons watching)) "the reply code made at once"
            Spec.assertBool s (not (Text.isInfixOf (Text.pack "Choose your deck") (Html.toText (Join.view watching)))) "no deck picker"
            Spec.assertEqWith s "no Ready, connected or after a Rematch" (fmap (Foldable.any (Text.isPrefixOf (Text.pack "Ready")) . buttons) [told, Join.rematched told]) [False, False]
            Spec.assertBool s (not (Join.retell told)) "no place of theirs to tell again"
          Spec.it s "takes your deck as the host holds it after a Rematch of a game rejoined, the host naming none" $ do
            let back = Join.rematched decked {Join.connected = True, Join.places = [place "Player 1" (Just True) False, place "You" (Just True) False]}
                shown = Html.toText (Join.view back)
            Spec.assertBool s (Text.isInfixOf (Text.pack "Your deck: The deck you played") shown && not (Text.isInfixOf (Text.pack "Choose your deck") shown)) "your deck named"
            Spec.assertEqWith
              s
              "Ready on"
              (fmap (Text.isInfixOf (Text.pack "disabled") . Html.toText) (filter (\b -> Html.content b == Text.pack "Ready") (Html.elements (Text.pack "button") (Join.view back))))
              [False]
          Spec.it s "says to one who joins a game under way that they play it from where it stands, bringing no deck, and names their seat as the host does where they give no name" $ do
            let under = Join.new Route.MkUnderWay
                noah = (place "Player 2" Nothing False) {Link.yours = True, Link.who = Just (Text.pack "Noah")}
                joined = under {Join.connected = True, Join.places = [place "Player 1" Nothing False, noah]}
                says shown = Text.isInfixOf (Text.pack shown) . Html.toText . Join.view
            Spec.assertEqWith s "the reply code, at once" (Join.canReply under, says "you play from where it stands, with the deck your seat has." under) (True, True)
            Spec.assertEqWith s "once connected, no Ready" (says "You play from your seat's next question." joined, says ">Ready<" joined) (True, False)
            Spec.assertEqWith s "the name the seat has, then theirs" (fmap (fmap (fmap Name.text) . Join.seatNames) [joined, joined {Join.yourName = Name.listed (Text.pack "Zoe")}]) (fmap (fmap (fmap Text.pack)) [[Nothing, Just "Noah"], [Nothing, Just "Zoe"]])
          Spec.it s "names each seat as the game will, marking a bot's" $ do
            let shown = Html.toText (Join.view (Join.new Route.MkGathering) {Join.connected = True, Join.places = [place "Player 1" (Just True) False, place "You" (Just False) False, place "Player 3" Nothing True, place "Player 4" Nothing False]})
                slot who = Text.pack ("<span class=\"slot-title\">" <> who <> "</span>")
                bot = Text.pack "<span class=\"chip bot\">Bot</span>"
            Spec.assertEqWith s "the host" (Text.isInfixOf (slot "Player 1") shown) True
            Spec.assertEqWith s "one bot, after its name" (Text.count bot shown, Text.isInfixOf (slot "Player 3" <> bot) shown) (1, True)
          Spec.it s "shows the game's options as the host sent them" $ do
            let connected = (Join.new Route.MkGathering) {Join.connected = True, Join.places = [place "Player 1" (Just True) False, place "You" (Just False) False]}
                shown = Html.toText (Join.view connected {Join.options = [(Text.pack "Play for ante", Text.pack "Yes")]})
            Spec.assertBool s (Text.isInfixOf (Text.pack "<ul class=\"places told-options\" aria-label=\"Game options\"><li class=\"place\"><span class=\"slot-title\">Play for ante</span><span class=\"slot-deck\">Yes</span></li></ul>") shown) "ante played for"
            Spec.assertBool s (not (Text.isInfixOf (Text.pack "told-options") (Html.toText (Join.view connected)))) "no options sent, none shown"
          Spec.it s "gives the reply code a Copy button naming its box" $ do
            let shown = Html.toText (Join.view (Join.new Route.MkGathering) {Join.reply = Just (Text.pack "reply-code")})
            Spec.assertBool s (Foldable.all ((\x -> Text.isInfixOf x shown) . Text.pack) ["reply-code", "id=\"join-reply\"", "data-copy=\"join-reply\""]) "the code and its button"
