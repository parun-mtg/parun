{-# LANGUAGE Safe #-}

module Parun.Web.LobbySpec where

import qualified Control.Monad as Monad
import qualified Data.Bifunctor as Bifunctor
import qualified Data.Either as Either
import qualified Data.Foldable as Foldable
import qualified Data.Functor.Identity as Identity
import qualified Data.List as List
import Data.List.NonEmpty (NonEmpty ((:|)))
import qualified Data.List.NonEmpty as NonEmpty
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Numeric.Natural as Natural
import qualified Parun.Codec.Card as Codec.Card
import qualified Parun.DeckList as DeckList
import qualified Parun.Engine.Turn as Turn
import qualified Parun.Extra.Text as Text.Extra
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.Play.Opponent as Opponent
import qualified Parun.Registry as Registry
import qualified Parun.Spec as Spec
import qualified Parun.Types.AttackOption as AttackOption
import qualified Parun.Types.Card as Card
import qualified Parun.Types.CardName as CardName
import qualified Parun.Types.Color as Color
import qualified Parun.Types.Difficulty as Difficulty
import qualified Parun.Types.Emperors as Emperors
import qualified Parun.Types.GameSettings as GameSettings
import qualified Parun.Types.Persona as Persona
import qualified Parun.Types.PlayOptions as PlayOptions
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.RangeOfInfluence as RangeOfInfluence
import qualified Parun.Types.SideDeck as SideDeck
import qualified Parun.Types.TeamId as TeamId
import qualified Parun.Types.Teams as Teams
import qualified Parun.Types.Viewpoint as Viewpoint
import qualified Parun.Web.Attribute as Attribute
import qualified Parun.Web.BotSettings as BotSettings
import qualified Parun.Web.DeckBrowser as DeckBrowser
import qualified Parun.Web.Diff as Diff
import qualified Parun.Web.Html as Html
import qualified Parun.Web.Link as Link
import qualified Parun.Web.Lobby as Lobby
import qualified Parun.Web.Name as Name
import qualified Parun.Web.Patch as Patch
import qualified Parun.Web.Replay as Replay
import qualified Parun.Web.Route as Route

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Web.Lobby" $ do
  Spec.describe s "deckName" $ do
    Spec.it s "drops the root and the extension" $ do
      Spec.assertEq s (Lobby.deckName "/data/decks" "/data/decks/sets/por/demo-a.txt") $ Text.pack "sets/por/demo-a"

    Spec.it s "keeps a path outside the root" $ do
      Spec.assertEq s (Lobby.deckName "/data/decks" "/elsewhere/a.txt") $ Text.pack "/elsewhere/a"

  Spec.describe s "deckColours" $ do
    Spec.it s "unions the colours of the cards its lines name, skipping the rest" $ do
      let known = Map.fromList [(CardName.MkCardName (Text.pack "Shock"), Set.singleton Color.Red), (CardName.MkCardName (Text.pack "Forest"), Set.empty), (CardName.MkCardName (Text.pack "Giant Growth"), Set.singleton Color.Green)]
      Spec.assertEq s (Lobby.deckColours (\name -> Map.findWithDefault Set.empty name known) (Text.pack "4 Shock (M19) 156\n18 Forest\n# a comment\n2 Giant Growth\n1 Unknown Card")) (Set.fromList [Color.Red, Color.Green])

  Spec.describe s "seatOf" $ do
    Spec.it s "seats the player invited to a bot's slot after yours" $ do
      Spec.assertEq s ((,) <$> fmap (Lobby.seatOf (Nothing :: Maybe ())) [0, 2] <*> fmap (Lobby.seatOf (Just ())) [0]) (fmap (\n -> (PlayerId.MkPlayerId n, PlayerId.MkPlayerId 0)) [1, 3])

  Spec.describe s "capitalised" $ do
    Spec.it s "begins a problem as a sentence" $ do
      Spec.assertEq s (fmap (Lobby.capitalised . Text.pack) ["the offer expired", "", "Already"]) (fmap Text.pack ["The offer expired", "", "Already"])

  Spec.describe s "colourIn" $ do
    let root = "cards"
        fileOf = Registry.cardPath root . Registry.slugFor . CardName.MkCardName . Text.pack
        byFile = Map.fromList [(fileOf "Commit // Memory", Right commitMemory), (fileOf "Broken", Left (Text.pack "unreadable"))]
    Spec.it s "colours a card read by its file" $ do
      Spec.assertEq s (Lobby.colourIn root byFile (CardName.MkCardName (Text.pack "Commit // Memory"))) (Set.singleton Color.Blue)

    Spec.it s "colours a card not read, or that did not read, nothing" $ do
      Spec.assertEqWith s "absent" (Lobby.colourIn root byFile (CardName.MkCardName (Text.pack "Island"))) Set.empty
      Spec.assertEqWith s "broken" (Lobby.colourIn root byFile (CardName.MkCardName (Text.pack "Broken"))) Set.empty

  Spec.describe s "lineOf" $ do
    let root = "cards"
        named = CardName.MkCardName . Text.pack
        fileOf = Registry.cardPath root . Registry.slugFor . named
        byFile = Map.fromList [(fileOf "Commit // Memory", Right commitMemory), (fileOf "Forest", Right (oneTyped "Forest" "Land")), (fileOf "Elf", Right (oneTyped "Elf" "Creature"))]
    Spec.it s "previews a split card at its halves' combined cost (CR 709.4b)" $ do
      let line = Lobby.lineOf root byFile 2 (named "Commit // Memory")
      Spec.assertEqWith s "copies" (DeckBrowser.copies line) 2
      Spec.assertEqWith s "value" (DeckBrowser.value line) 10
      Spec.assertEqWith s "cost" (Maybe.isJust (DeckBrowser.cost line)) True
      Spec.assertEqWith s "kind" (DeckBrowser.kind line) DeckBrowser.MkSpell

    Spec.it s "sorts a land and a creature by their types" $ do
      Spec.assertEq s (fmap (DeckBrowser.kind . Lobby.lineOf root byFile 1 . named) ["Forest", "Elf"]) [DeckBrowser.MkLand, DeckBrowser.MkCreature]

    Spec.it s "previews a card not read as a spell of no cost" $ do
      Spec.assertEq s (Lobby.lineOf root byFile 3 (named "Island")) (DeckBrowser.MkLine 3 (named "Island") Nothing 0 DeckBrowser.MkSpell)

  Spec.describe s "update" $ do
    Spec.it s "picks your deck and stays on your seat" $ do
      let picked = Lobby.update (Lobby.MkPick b) Text.empty lobby
      Spec.assertEq s (Lobby.mine picked, Lobby.choosing picked) (Just b, Lobby.MkMine)

    Spec.it s "never moves the seat chosen for on a pick" $ do
      let seats = [Lobby.MkMine, Lobby.MkTheirs 0, Lobby.MkTheirs 1, Lobby.MkTheirs 2]
          three = Lobby.update (Lobby.MkAdd Lobby.MkBot) Text.empty (Lobby.update (Lobby.MkAdd Lobby.MkBot) Text.empty lobby)
          moved = do
            slot <- seats
            let held = Lobby.update (Lobby.MkChoose slot) Text.empty three
            deck <- [a, b, c, d]
            Monad.guard (Lobby.choosing (Lobby.update (Lobby.MkPick deck) Text.empty held) /= slot)
            pure (slot, deck)
      Spec.assertEq s moved []

    Spec.it s "picks the bot's deck once its seat is chosen" $ do
      let picked = Lobby.update (Lobby.MkPick a) Text.empty . Lobby.update (Lobby.MkChoose (Lobby.MkTheirs 0)) Text.empty $ Lobby.update (Lobby.MkPick b) Text.empty lobby
      Spec.assertEq s (Lobby.mine picked, Lobby.theirs picked) (Just b, [Just a])

    Spec.it s "ignores a deck it does not hold" $ do
      Spec.assertEq s (Lobby.update (Lobby.MkPick $ Text.pack "nope") Text.empty lobby) lobby

    Spec.it s "drops the bot's deck when your deck is under another format" $ do
      let picked = Lobby.update (Lobby.MkPick c) Text.empty . Lobby.update (Lobby.MkChoose Lobby.MkMine) Text.empty . botPicks a $ Lobby.update (Lobby.MkPick b) Text.empty lobby
      Spec.assertEq s (Lobby.mine picked, Lobby.theirs picked) (Just c, [Nothing])

    Spec.it s "keeps the bot's deck when your deck is under its format" $ do
      let picked = Lobby.update (Lobby.MkPick d) Text.empty . Lobby.update (Lobby.MkChoose Lobby.MkMine) Text.empty . botPicks d $ Lobby.update (Lobby.MkPick c) Text.empty lobby
      Spec.assertEq s (Lobby.mine picked, Lobby.theirs picked) (Just d, [Just d])

    Spec.it s "refuses the bot a deck under another format than yours" $ do
      Spec.assertEq s (Lobby.theirs (botPicks a (Lobby.update (Lobby.MkPick c) Text.empty lobby))) [Nothing]

    Spec.it s "seats up to eleven bots, each with its own deck, and unseats the last" $ do
      let added = Lobby.update (Lobby.MkAdd Lobby.MkBot) Text.empty
          three = added (added lobby)
          picked = Lobby.update (Lobby.MkPick a) Text.empty . Lobby.update (Lobby.MkChoose (Lobby.MkTheirs 2)) Text.empty . botPicks b $ Lobby.update (Lobby.MkPick a) Text.empty three
          eleven = withBots 11
      Spec.assertEqWith s "three bots" (Lobby.theirs picked) [Just b, Nothing, Just a]
      Spec.assertEqWith s "eleven bots" (Foldable.length (Lobby.theirs eleven)) 11
      Spec.assertEqWith s "no twelfth" (Lobby.theirs (added eleven)) (Lobby.theirs eleven)
      let dropped = Lobby.update (Lobby.MkDrop 2) Text.empty picked
      Spec.assertEqWith s "the last unseated, and its slot no longer chosen" (Lobby.theirs dropped, Lobby.choosing dropped) ([Just b, Nothing], Lobby.MkMine)
      Spec.assertEqWith s "the last bot unseated too, your seat alone" (Lobby.theirs (Lobby.update (Lobby.MkDrop 0) Text.empty lobby)) []
      Spec.assertEqWith s "yours stays" (Lobby.update (Lobby.MkDrop 0) Text.empty alone) alone

    Spec.it s "chooses for a seat as it is added, unless it is invited" $ do
      let add occupant = Lobby.update (Lobby.MkAdd occupant) Text.empty
          mine = Lobby.update (Lobby.MkPick a) Text.empty alone
          here = Lobby.update (Lobby.MkPick b) Text.empty (add (Lobby.MkHere Link.MkHandedOver) mine)
      Spec.assertEqWith s "a bot" (Lobby.choosing (add Lobby.MkBot mine)) (Lobby.MkTheirs 0)
      Spec.assertEqWith s "a player here, the next pick theirs" (Lobby.choosing here, Lobby.mine here, Lobby.theirs here) (Lobby.MkTheirs 0, Just a, [Just b])
      Spec.assertEqWith s "yourself again" (Lobby.choosing (add (Lobby.MkHere Link.MkYours) (add Lobby.MkBot mine))) (Lobby.MkTheirs 1)
      Spec.assertEqWith s "an invite, chosen there" (Lobby.choosing (add Lobby.MkInvited mine)) Lobby.MkMine

    Spec.it s "unseats any seat, those after it moving up, and with it the seat chosen" $ do
      let add occupant = Lobby.update (Lobby.MkAdd occupant) Text.empty
          three = Lobby.update (Lobby.MkPick d) Text.empty . add Lobby.MkBot . add (Lobby.MkHere Link.MkHandedOver) $ add Lobby.MkBot alone
          page = Lobby.view three
          first = Lobby.update (Lobby.MkDrop 0) Text.empty three
      Spec.assertEqWith s "a Remove on each" (Html.search (\node -> Text.isPrefixOf (Text.pack "<button") (Html.toText node) && Html.spoken node == Text.pack "Remove Player 2") page >>= \path -> Html.handler (Text.pack "click") path page) (Just (Lobby.MkDrop 0))
      Spec.assertEqWith s "the first unseated" (Lobby.theirs first, Lobby.locals first, Lobby.choosing first) ([Nothing, Just d], Map.singleton 0 Link.MkHandedOver, Lobby.MkTheirs 1)
      Spec.assertEqWith s "the one chosen unseated" (Lobby.choosing (Lobby.update (Lobby.MkDrop 2) Text.empty three)) Lobby.MkMine
      Spec.assertEqWith s "none past the last" (Lobby.update (Lobby.MkDrop 3) Text.empty three) three

    Spec.it s "drops each bot's deck under another format than yours" $ do
      let two = Lobby.update (Lobby.MkPick a) Text.empty . Lobby.update (Lobby.MkChoose (Lobby.MkTheirs 1)) Text.empty . botPicks c $ Lobby.update (Lobby.MkAdd Lobby.MkBot) Text.empty lobby
          picked = Lobby.update (Lobby.MkPick b) Text.empty (Lobby.update (Lobby.MkChoose Lobby.MkMine) Text.empty two)
      Spec.assertEqWith s "the commander deck dropped" (Lobby.theirs picked, Lobby.choosing picked) ([Nothing, Just a], Lobby.MkMine)

    Spec.it s "filters by what is typed" $ do
      Spec.assertEq s (DeckBrowser.search . Lobby.browser $ Lobby.update (Lobby.MkBrowse DeckBrowser.MkSearch) (Text.pack "webs") lobby) (Text.pack "webs")

    Spec.it s "shows only the decks holding every colour toggled on" $ do
      let red = Lobby.update (Lobby.MkBrowse (DeckBrowser.MkColour Color.Red)) Text.empty coloured
          redGreen = Lobby.update (Lobby.MkBrowse (DeckBrowser.MkColour Color.Green)) Text.empty red
      Spec.assertEqWith s "red" (Lobby.shown red) [a, b]
      Spec.assertEqWith s "red and green" (Lobby.shown redGreen) [b]
      Spec.assertEqWith s "toggled off" (Lobby.shown (Lobby.update (Lobby.MkBrowse (DeckBrowser.MkColour Color.Red)) Text.empty red)) (Lobby.shown coloured)
      Spec.assertEqWith s "pressed" (Maybe.isJust (Html.search (pressedWith (Text.pack "Red")) (Lobby.view red)), Maybe.isJust (Html.search (pressedWith (Text.pack "Red")) (Lobby.view coloured))) (True, False)

    Spec.it s "keeps a deck whose colours are still to read shown under a colour toggled on" $ do
      let unread = Lobby.browsed (\b' -> b' {DeckBrowser.palette = Map.delete c (DeckBrowser.palette b')}) (Lobby.update (Lobby.MkBrowse (DeckBrowser.MkColour Color.Red)) Text.empty coloured)
      Spec.assertEq s (Lobby.shown unread) [c, a, b]

    Spec.it s "shows only the set chosen, and every set for none" $ do
      let m12 = Lobby.update (Lobby.MkBrowse DeckBrowser.MkSet) (Text.pack "M12") lobby
      Spec.assertEqWith s "one set" (Lobby.shown m12) [b]
      Spec.assertEqWith s "every set" (Lobby.shown (Lobby.update (Lobby.MkBrowse DeckBrowser.MkSet) Text.empty m12)) [c, a, b, d]
      Spec.assertEqWith s "the sets offered, undated, by code" (DeckBrowser.setsOf (Lobby.browser lobby)) (fmap Text.pack ["FDC", "M12", "POR"])
      Spec.assertBool s (Text.isInfixOf (Text.pack "<option value=\"M12\" selected=\"\">M12</option>") (Html.toText (Lobby.view m12))) "chosen in the menu"

    Spec.it s "starts with your seat alone, and adds a seat past the last, filled as chosen, up to eleven" $ do
      let page = Lobby.view alone
          tapped label = Html.labelled (Text.pack "button") (Text.pack label) page >>= \path -> Html.handler (Text.pack "click") path page
          add occupant = Lobby.update (Lobby.MkAdd occupant) Text.empty
          four = add (Lobby.MkHere Link.MkYours) . add (Lobby.MkHere Link.MkHandedOver) . add Lobby.MkInvited $ add Lobby.MkBot alone
          full :: Lobby.Lobby
          full = add Lobby.MkInvited (add (Lobby.MkHere Link.MkHandedOver) (iterate (add Lobby.MkBot) four !! 5))
      Spec.assertEqWith s "alone" (Lobby.theirs alone) []
      Spec.assertEqWith s "offered" (fmap tapped ["Bot", "Player here", "Invite a player", "Yourself"]) (fmap (Just . Lobby.MkAdd) [Lobby.MkBot, Lobby.MkHere Link.MkHandedOver, Lobby.MkInvited, Lobby.MkHere Link.MkYours])
      Spec.assertEqWith s "seated in order" (Lobby.theirs four, Map.keys (Lobby.invites four), Lobby.locals four) ([Nothing, Nothing, Nothing, Nothing], [1], Map.fromList [(2, Link.MkHandedOver), (3, Link.MkYours)])
      Spec.assertBool s (Text.isInfixOf (Text.pack "seat-tools") (Html.toText (Lobby.view four))) "a sixth seat to add"
      Spec.assertEqWith s "the last seats, a player here and an invite" (Foldable.length (Lobby.theirs full), Map.keys (Lobby.invites full), Map.lookup 9 (Lobby.locals full)) (11, [1, 10], Just Link.MkHandedOver)
      Spec.assertEqWith s "no twelfth" (add Lobby.MkBot full) full
      Spec.assertBool s (not (Lobby.abandons (Lobby.MkAdd Lobby.MkInvited) Text.empty full {Lobby.paused = True})) "no invite past the last abandons a game"
      Spec.assertBool s (not (Text.isInfixOf (Text.pack "seat-tools") (Html.toText (Lobby.view full)))) "nothing to add once full"
      Spec.assertBool s (not (Foldable.any (Text.isInfixOf (Text.pack "instead") . Html.toText . Lobby.view) [lobby, full])) "no seat switched in place"

    Spec.it s "opens against a bot, your deck the one to choose, ready once it is chosen" $ do
      let against = Lobby.againstBot (Lobby.browsed (const (Lobby.browser lobby)) Lobby.new)
          picked = Lobby.update (Lobby.MkPick a) Text.empty against
      Spec.assertEqWith s "a bot's random deck" (Lobby.theirs against, Map.null (Lobby.locals against), Map.null (Lobby.invites against)) ([Nothing], True, True)
      Spec.assertEqWith s "yours to choose" (Lobby.choosing against) Lobby.MkMine
      Spec.assertEqWith s "one pick starts it" (Lobby.startsOnTap against, Lobby.mine picked, Lobby.startsOnTap picked) (False, Just a, True)

    Spec.it s "keeps what is folded open as a seat is added, its parts keyed" $ do
      let against = Lobby.againstBot (Lobby.browsed (const (Lobby.browser lobby)) Lobby.new)
          keysOf l = foldMap (\html -> case html of Html.MkElement node | Html.MkKeyed kids <- Html.children node -> fmap (Text.unpack . fst) (Foldable.toList kids); _ -> []) (take 1 (Html.elements (Text.pack "section") (Lobby.view l)))
      Spec.assertEqWith s "one bot" (keysOf against) ["sides", "title", "seat-0", "versus-1", "seat-1", "add", "spectators", "options", "start"]
      Spec.assertEqWith s "two" (keysOf (Lobby.update (Lobby.MkAdd Lobby.MkBot) Text.empty against)) ["sides", "title", "seat-0", "versus-1", "seat-1", "versus-2", "seat-2", "add", "spectators", "options", "start"]

    Spec.it s "says how many of the game's options are changed, folded away, and none not in use" $ do
      let titled l = filter (Text.isPrefixOf (Text.pack "Game options")) (fmap Html.content (Html.elements (Text.pack "summary") (Lobby.view l)))
          duel = Lobby.againstBot (Lobby.browsed (const (Lobby.browser lobby)) Lobby.new)
          ante = Lobby.update Lobby.MkAnte Text.empty duel
          team = duel {Lobby.options = (Lobby.options duel) {Lobby.variant = Lobby.MkTeamVsTeam, Lobby.sharedTeamTurns = True}}
          watched = Lobby.update (Lobby.MkWatch True) Text.empty ante
      Spec.assertEqWith s "none" (titled duel) [Text.pack "Game options"]
      Spec.assertEqWith s "ante" (titled ante) [Text.pack "Game options \x00b7 1"]
      Spec.assertEqWith s "a variant two seats do not use" (titled team) [Text.pack "Game options"]
      Spec.assertEqWith s "at three seats" (titled (Lobby.update (Lobby.MkAdd Lobby.MkBot) Text.empty team)) [Text.pack "Game options \x00b7 2"]
      Spec.assertEqWith s "watching" (titled watched) [Text.pack "Game options \x00b7 2"]

    Spec.it s "sets each bot's level and style on its own seat by the name chosen, ignoring one it does not know" $ do
      let set event value = Lobby.update event (Text.pack value)
          two = Lobby.update (Lobby.MkChoose Lobby.MkMine) Text.empty (Lobby.update (Lobby.MkAdd Lobby.MkBot) Text.empty lobby)
          styled = set (Lobby.MkPersona 1) "control" (set (Lobby.MkDifficulty 0) "easy" (set (Lobby.MkPersona 0) "aggro" two))
          page = Lobby.view styled
          changed field = Html.search (Text.isPrefixOf (Text.pack ("<select class=\"" <> field)) . Html.toText) page >>= \path -> Html.handler (Text.pack "change") path page
      Spec.assertEqWith s "unless told otherwise" (Lobby.botAt 0 (Lobby.bots two), Lobby.botAt 1 (Lobby.bots two)) (BotSettings.defaultBot, BotSettings.defaultBot)
      Spec.assertEqWith s "each its own" (Lobby.botAt 0 (Lobby.bots styled), Lobby.botAt 1 (Lobby.bots styled)) ((Difficulty.MkEasy, Persona.MkAggro), (Difficulty.MkHard, Persona.MkControl))
      Spec.assertEqWith s "unknown" (set (Lobby.MkDifficulty 0) "impossible" styled) styled
      Spec.assertEqWith s "no such seat" (set (Lobby.MkDifficulty 2) "easy" styled) styled
      Spec.assertEqWith s "each seat's menus" (fmap changed ["bot-difficulty", "bot-persona"]) [Just (Lobby.MkDifficulty 0), Just (Lobby.MkPersona 0)]
      Spec.assertBool s (Text.isInfixOf (Text.pack "<option value=\"easy\" selected=\"\">Easy</option>") (Html.toText page)) "the level chosen in its menu"
      Spec.assertBool s (Text.isInfixOf (Text.pack "<option value=\"control\" selected=\"\">Control</option>") (Html.toText page)) "the style chosen in its menu"
      Spec.assertEqWith s "the second's settings move up when the first is unseated" (Lobby.botAt 0 (Lobby.bots (Lobby.update (Lobby.MkDrop 0) Text.empty styled))) (Difficulty.MkHard, Persona.MkControl)
      Spec.assertEqWith
        s
        "a three-seat game plays each bot at its own"
        (PlayOptions.bots (Lobby.playOptions (Lobby.bots styled) 3 (Just (PlayerId.MkPlayerId 0)) Set.empty))
        (Map.fromList [(2, (Opponent.budgetAt Difficulty.MkEasy PlayOptions.budget, Opponent.weightsOf Persona.MkAggro)), (3, (PlayOptions.budget, Opponent.weightsOf Persona.MkControl))])
      Spec.assertEqWith
        s
        "the player in the second seat, the bots take the first and third in order"
        (PlayOptions.bots (Lobby.playOptions (Lobby.bots styled) 3 (Just (PlayerId.MkPlayerId 1)) Set.empty))
        (Map.fromList [(1, (Opponent.budgetAt Difficulty.MkEasy PlayOptions.budget, Opponent.weightsOf Persona.MkAggro)), (3, (PlayOptions.budget, Opponent.weightsOf Persona.MkControl))])

    Spec.it s "offers the bots' level and style only while a bot is seated" $ do
      let invited = Lobby.update (Lobby.MkAdd Lobby.MkInvited) Text.empty alone
          offers = Text.isInfixOf (Text.pack "bot-settings") . Html.toText . Lobby.view
      Spec.assertBool s (offers lobby) "a bot seated"
      Spec.assertBool s (not (offers invited)) "every seat invited"
      Spec.assertBool s (not (offers alone)) "no seat but yours"

    Spec.it s "CR 800.2 sets the game's options, CR 806.2's at three seats or more only" $ do
      let set event value = Lobby.update event (Text.pack value)
          three = Lobby.update (Lobby.MkChoose Lobby.MkMine) Text.empty (Lobby.update (Lobby.MkAdd Lobby.MkBot) Text.empty lobby)
          chosen l = set Lobby.MkRangeOfInfluence "1" (set Lobby.MkAttackOption "left" (set Lobby.MkSinglePlanarDeck "" (set Lobby.MkPlanechase "" (set Lobby.MkAnte "" l))))
          page = Lobby.view (chosen three)
          handled prefix l = Html.search (Text.isPrefixOf (Text.pack prefix) . Html.toText) (Lobby.view l) >>= \path -> Html.handler (Text.pack "change") path (Lobby.view l)
          everyOne n = RangeOfInfluence.MkRangeOfInfluence (Map.fromList (fmap (\k -> (PlayerId.MkPlayerId k, n)) [0 .. 2]))
      Spec.assertEqWith s "none unless told otherwise" (Lobby.settings three) (Right GameSettings.plain)
      Spec.assertEqWith
        s
        "CR 407.1, 901.15, 806.2b, 806.2a: three seats"
        (Lobby.settings (chosen three))
        (Right GameSettings.plain {GameSettings.ante = True, GameSettings.singlePlanarDeck = True, GameSettings.attackOption = Just AttackOption.Leftward, GameSettings.rangeOfInfluence = everyOne 1})
      Spec.assertEqWith s "CR 800.1: two seats choose no multiplayer option" (Lobby.settings (chosen lobby)) (Right GameSettings.plain {GameSettings.ante = True, GameSettings.singlePlanarDeck = True})
      Spec.assertEqWith s "a switch toggles off" (Lobby.settings (set Lobby.MkAnte "" (chosen three))) (fmap (\g -> g {GameSettings.ante = False}) (Lobby.settings (chosen three)))
      Spec.assertEqWith s "CR 901.15: no single planar deck without Planechase" (Lobby.settings (set Lobby.MkPlanechase "" (chosen three))) (fmap (\g -> g {GameSettings.singlePlanarDeck = False}) (Lobby.settings (chosen three)))
      Spec.assertEqWith s "the single planar deck offered only with Planechase on" (handled "<input id=\"option-single-planar-deck\"" three) Nothing
      Spec.assertEqWith s "unknown" (set Lobby.MkAttackOption "sideways" (chosen three)) (chosen three)
      Spec.assertEqWith s "unlimited again" (fmap GameSettings.rangeOfInfluence (Lobby.settings (set Lobby.MkRangeOfInfluence "unlimited" (chosen three)))) (Right RangeOfInfluence.unlimited)
      Spec.assertEqWith s "each switch and menu" (fmap (\y -> handled y (chosen three)) ["<input id=\"option-ante\"", "<input id=\"option-planechase\"", "<input id=\"option-single-planar-deck\"", "<select class=\"deck-menu\" id=\"option-attack\"", "<select class=\"deck-menu\" id=\"option-range\""]) [Just Lobby.MkAnte, Just Lobby.MkPlanechase, Just Lobby.MkSinglePlanarDeck, Just Lobby.MkAttackOption, Just Lobby.MkRangeOfInfluence]
      Spec.assertEqWith s "no attack option at two seats" (handled "<select class=\"deck-menu\" id=\"option-attack\"" lobby) Nothing
      Spec.assertBool s (Text.isInfixOf (Text.pack "<option value=\"left\" selected=\"\">Attack left</option>") (Html.toText page)) "the attack option chosen in its menu"
      Spec.assertBool s (Text.isInfixOf (Text.pack "id=\"option-ante\" type=\"checkbox\" aria-describedby=\"option-ante-note\" checked=\"\"") (Html.toText page)) "ante checked"
      Spec.assertEqWith s "a change clears ready" (Lobby.ready (set Lobby.MkAnte "" (Lobby.update Lobby.MkReady Text.empty lobby))) False

    Spec.it s "CR 800.2 plays the variant chosen over each seat's team, Start refusing a table it can't seat" $ do
      let set event value = Lobby.update event (Text.pack value)
          four = Lobby.update (Lobby.MkAdd Lobby.MkBot) Text.empty (Lobby.update (Lobby.MkAdd Lobby.MkBot) Text.empty lobby)
          three = Lobby.update (Lobby.MkAdd Lobby.MkBot) Text.empty lobby
          teamsOf ns = Teams.MkTeams (Map.fromList (fmap (Bifunctor.bimap PlayerId.MkPlayerId TeamId.MkTeamId) (zip [0 ..] ns)))
          giant = set Lobby.MkVariant "two-headed-giant" four
          alternating = set Lobby.MkVariant "alternating-teams" four
          versus = set Lobby.MkVariant "team-vs-team" three
          refused = either (const True) (const False) . Lobby.settings
      Spec.assertEqWith
        s
        "CR 810.1, 810.2, 810.4: Two-Headed Giant, each team sitting together"
        (Lobby.settings giant)
        (Right GameSettings.plain {GameSettings.teams = teamsOf [0, 0, 1, 1], GameSettings.twoHeadedGiant = True, GameSettings.sharedTeamTurns = True, GameSettings.sharedTeamLife = True})
      Spec.assertBool s (refused (set Lobby.MkVariant "two-headed-giant" three)) "CR 810.1: three seats"
      Spec.assertBool s (refused (set (Lobby.MkTeam 2) "0" (set (Lobby.MkTeam 1) "1" giant))) "CR 810.3: teammates apart"
      Spec.assertEqWith s "Start waits on the table" (Lobby.pressable (set Lobby.MkVariant "two-headed-giant" three)) False
      Spec.assertEqWith
        s
        "CR 811.1, 811.3: Alternating Teams, the teams taking turns round the table"
        (Lobby.settings alternating)
        (Right GameSettings.plain {GameSettings.teams = teamsOf [0, 1, 0, 1], GameSettings.alternatingTeams = True})
      Spec.assertBool s (refused (set (Lobby.MkTeam 2) "1" (set (Lobby.MkTeam 1) "0" alternating))) "CR 811.3: teammates side by side"
      Spec.assertEqWith s "CR 808.1: Team vs. Team" (fmap GameSettings.teams (Lobby.settings versus)) (Right (teamsOf [0, 0, 1]))
      Spec.assertBool s (refused (set (Lobby.MkTeam 2) "0" versus)) "CR 808.1: one team"
      Spec.assertEqWith s "CR 800.1: no variant at two seats" (Lobby.settings (set Lobby.MkVariant "two-headed-giant" lobby)) (Lobby.settings lobby)
      Spec.assertEqWith s "a new variant puts each seat back" (Lobby.teams (set Lobby.MkVariant "alternating-teams" (set (Lobby.MkTeam 1) "1" giant))) Map.empty
      Spec.assertEqWith s "a team past the variant's" (set (Lobby.MkTeam 1) "2" giant) giant
      Spec.assertEqWith s "a team below the first" (set (Lobby.MkTeam 1) "-1" giant) giant
      Spec.assertEqWith s "a seat past the table" (set (Lobby.MkTeam 4) "1" giant) giant
      Spec.assertEqWith s "the seats after one unseated move up" (Lobby.teams (Lobby.update (Lobby.MkDrop 0) Text.empty (set (Lobby.MkTeam 3) "0" (set (Lobby.MkTeam 0) "1" giant)))) (Map.fromList [(0, 1), (2, 0)])
      Spec.assertEqWith s "a team change clears ready" (Lobby.ready (set (Lobby.MkTeam 1) "1" (Lobby.update Lobby.MkReady Text.empty giant))) False

    Spec.it s "CR 809 plays Emperor over each team and the emperor it chose" $ do
      let set event value = Lobby.update event (Text.pack value)
          six = set Lobby.MkVariant "emperor" (withBots 5)
          teamsOf ns = Teams.MkTeams (Map.fromList (fmap (Bifunctor.bimap PlayerId.MkPlayerId TeamId.MkTeamId) (zip [0 ..] ns)))
          handled prefix l = Html.search (Text.isPrefixOf (Text.pack prefix) . Html.toText) (Lobby.view l) >>= \path -> Html.handler (Text.pack "change") path (Lobby.view l)
          refused = either (const True) (const False) . Lobby.settings
          pairs :: [(Text.Text, Text.Text)] -> [(String, String)]
          pairs = fmap (Bifunctor.bimap Text.unpack Text.unpack)
      Spec.assertEqWith
        s
        "CR 809.1, 809.2, 809.3: two teams of three, each emperor in its middle"
        (Lobby.settings six)
        ( Right
            GameSettings.plain
              { GameSettings.teams = teamsOf [0, 0, 0, 1, 1, 1],
                GameSettings.emperors = Emperors.MkEmperors (Map.fromList [(TeamId.MkTeamId 0, PlayerId.MkPlayerId 1), (TeamId.MkTeamId 1, PlayerId.MkPlayerId 4)]),
                GameSettings.rangeOfInfluence = RangeOfInfluence.MkRangeOfInfluence (Map.fromList (zip (fmap PlayerId.MkPlayerId [0 ..]) [1, 2, 1, 1, 2, 1])),
                GameSettings.deployCreatures = True,
                GameSettings.attackOption = Just AttackOption.Adjacent
              }
        )
      Spec.assertBool s (refused (set (Lobby.MkEmperorSeat 0) "0" six)) "CR 809.2: an emperor at the end of its team"
      Spec.assertEqWith s "a seat on another team" (set (Lobby.MkEmperorSeat 0) "4" six) six
      Spec.assertEqWith s "a seat past the table" (set (Lobby.MkEmperorSeat 1) "6" six) six
      Spec.assertBool s (refused (set Lobby.MkVariant "emperor" (withBots 4))) "CR 809.6: teams of unequal size"
      Spec.assertEqWith s "CR 809.1: three teams of three at nine seats" (fmap GameSettings.teams (Lobby.settings (set Lobby.MkVariant "emperor" (withBots 8)))) (Right (teamsOf [0, 0, 0, 1, 1, 1, 2, 2, 2]))
      Spec.assertEqWith s "each team's emperor menu" (fmap (\team -> handled ("<select class=\"deck-menu\" id=\"emperor-" <> show team <> "\"") six) [0, 1 :: Natural.Natural]) [Just (Lobby.MkEmperorSeat 0), Just (Lobby.MkEmperorSeat 1)]
      Spec.assertBool s (Text.isInfixOf (Text.pack "<option value=\"4\" selected=\"\">Player 5</option>") (Html.toText (Lobby.view six))) "the emperor in its menu"
      Spec.assertEqWith s "no emperor menu in another variant" (handled "<select class=\"deck-menu\" id=\"emperor-0\"" (set Lobby.MkVariant "team-vs-team" six)) Nothing
      Spec.assertEqWith s "CR 809.3c: no attack option" (handled "<select class=\"deck-menu\" id=\"option-attack\"" six) Nothing
      Spec.assertEqWith s "told the variant" (take 1 (pairs (Lobby.told (Lobby.MkPlayer 0) six))) [("Variant", "Emperor")]
      Spec.assertEqWith s "told who is emperor" (take 2 (Link.placeLabels (Lobby.placesFor (const Set.empty) (const Set.empty) (Just 0) six))) (fmap Text.pack ["Player 1, Team 1", "Player 2, Team 1, emperor"])
      Spec.assertEqWith s "the emperor chosen moves up as a seat before it is unseated" (Lobby.emperors (Lobby.update (Lobby.MkDrop 0) Text.empty (set (Lobby.MkEmperorSeat 1) "5" (set (Lobby.MkEmperorSeat 0) "1" six)))) (Map.fromList [(1, 4)])
      Spec.assertEqWith s "a new variant forgets the emperors" (Lobby.emperors (set Lobby.MkVariant "emperor" (set (Lobby.MkEmperorSeat 1) "5" six))) Map.empty
      Spec.assertEqWith s "an emperor change clears ready" (Lobby.ready (set (Lobby.MkEmperorSeat 1) "5" (Lobby.update Lobby.MkReady Text.empty six))) False

    Spec.it s "CR 804.1 offers the deploy creatures option in a game between teams only" $ do
      let set event value = Lobby.update event (Text.pack value)
          three = withBots 2
          four = withBots 3
          versus = set Lobby.MkVariant "team-vs-team" three
          handled prefix l = Html.search (Text.isPrefixOf (Text.pack prefix) . Html.toText) (Lobby.view l) >>= \path -> Html.handler (Text.pack "change") path (Lobby.view l)
          deploys = fmap GameSettings.deployCreatures . Lobby.settings
          told = lookup (Text.pack "Deploy creatures") . Lobby.told (Lobby.MkPlayer 0)
      Spec.assertEqWith s "the switch" (handled "<input id=\"option-deploy-creatures\"" versus) (Just Lobby.MkDeployCreatures)
      Spec.assertEqWith s "off unless told otherwise" (deploys versus) (Right False)
      Spec.assertEqWith s "CR 804.2: Team vs. Team" (deploys (set Lobby.MkDeployCreatures "" versus)) (Right True)
      Spec.assertEqWith s "CR 804.2: Two-Headed Giant" (deploys (set Lobby.MkDeployCreatures "" (set Lobby.MkVariant "two-headed-giant" four))) (Right True)
      Spec.assertEqWith s "CR 804.2: Alternating Teams" (deploys (set Lobby.MkDeployCreatures "" (set Lobby.MkVariant "alternating-teams" four))) (Right True)
      Spec.assertEqWith s "a switch toggles off" (deploys (set Lobby.MkDeployCreatures "" (set Lobby.MkDeployCreatures "" versus))) (Right False)
      Spec.assertEqWith s "told it" (told (set Lobby.MkDeployCreatures "" versus)) (Just (Text.pack "Yes"))
      Spec.assertEqWith s "a change clears ready" (Lobby.ready (set Lobby.MkDeployCreatures "" (Lobby.update Lobby.MkReady Text.empty versus))) False
      Spec.assertEqWith s "no switch in Free-for-All" (handled "<input id=\"option-deploy-creatures\"" three) Nothing
      Spec.assertEqWith s "no switch in Grand Melee" (handled "<input id=\"option-deploy-creatures\"" (set Lobby.MkVariant "grand-melee" (withBots 9))) Nothing
      Spec.assertEqWith s "CR 804.1: no switch in Emperor, which always uses it" (handled "<input id=\"option-deploy-creatures\"" (set Lobby.MkVariant "emperor" (withBots 5))) Nothing
      Spec.assertEqWith s "not told without teams" (told three) Nothing
      Spec.assertEqWith s "not played without teams, switched on before" (deploys (set Lobby.MkVariant "free-for-all" (set Lobby.MkDeployCreatures "" versus))) (Right False)

    Spec.it s "CR 805.1 offers the shared team turns option in Team vs. Team and Emperor only" $ do
      let set event value = Lobby.update event (Text.pack value)
          four = withBots 3
          versus = set (Lobby.MkTeam 3) "1" (set (Lobby.MkTeam 2) "1" (set Lobby.MkVariant "team-vs-team" four))
          shared = set Lobby.MkSharedTeamTurns ""
          handled prefix l = Html.search (Text.isPrefixOf (Text.pack prefix) . Html.toText) (Lobby.view l) >>= \path -> Html.handler (Text.pack "change") path (Lobby.view l)
          shares = fmap (\g -> Turn.sharesTurnUnder g (PlayerId.MkPlayerId 0) (PlayerId.MkPlayerId 1)) . Lobby.settings
          told = lookup (Text.pack "Shared team turns") . Lobby.told (Lobby.MkPlayer 0)
      Spec.assertEqWith s "the switch" (handled "<input id=\"option-shared-team-turns\"" versus) (Just Lobby.MkSharedTeamTurns)
      Spec.assertEqWith s "off unless told otherwise" (shares versus) (Right False)
      Spec.assertEqWith s "CR 805.4: teammates take one turn" (shares (shared versus)) (Right True)
      Spec.assertEqWith s "CR 805.10a: the team attacks as a group, not left" (fmap GameSettings.attackOption (Lobby.settings (shared (set Lobby.MkAttackOption "left" versus)))) (Right (Just AttackOption.MultiplePlayers))
      Spec.assertEqWith s "CR 805.10a: no attack option offered" (handled "<select class=\"deck-menu\" id=\"option-attack\"" (shared versus)) Nothing
      Spec.assertEqWith s "the attack option offered without it" (handled "<select class=\"deck-menu\" id=\"option-attack\"" versus) (Just Lobby.MkAttackOption)
      Spec.assertBool s (either (const True) (const False) (Lobby.settings (shared (set (Lobby.MkTeam 2) "0" (set (Lobby.MkTeam 1) "1" versus))))) "CR 805.1: teammates apart"
      Spec.assertEqWith s "a switch toggles off" (shares (shared (shared versus))) (Right False)
      Spec.assertEqWith s "told it" (told (shared versus)) (Just (Text.pack "Yes"))
      Spec.assertEqWith s "a change clears ready" (Lobby.ready (shared (Lobby.update Lobby.MkReady Text.empty versus))) False
      Spec.assertEqWith s "CR 810.2: no switch in Two-Headed Giant, which always uses it" (handled "<input id=\"option-shared-team-turns\"" (set Lobby.MkVariant "two-headed-giant" four)) Nothing
      Spec.assertEqWith s "CR 811.3: no switch in Alternating Teams" (handled "<input id=\"option-shared-team-turns\"" (set Lobby.MkVariant "alternating-teams" four)) Nothing
      Spec.assertEqWith s "no switch in Free-for-All" (handled "<input id=\"option-shared-team-turns\"" four) Nothing
      Spec.assertEqWith s "not told without it offered" (told four) Nothing
      Spec.assertEqWith s "not played in another variant, switched on before" (fmap GameSettings.sharedTeamTurns (Lobby.settings (set Lobby.MkVariant "alternating-teams" (shared versus)))) (Right False)
      let six = set Lobby.MkVariant "emperor" (withBots 5)
          emperorShares = fmap (\g -> Turn.sharesTurnUnder g (PlayerId.MkPlayerId 0) (PlayerId.MkPlayerId 1)) . Lobby.settings
      Spec.assertEqWith s "CR 809.2: the switch in Emperor" (handled "<input id=\"option-shared-team-turns\"" six) (Just Lobby.MkSharedTeamTurns)
      Spec.assertEqWith s "Emperor off unless told otherwise" (emperorShares six) (Right False)
      Spec.assertEqWith s "CR 805.4: an Emperor team takes one turn" (emperorShares (shared six)) (Right True)
      Spec.assertEqWith s "CR 809.3c: an Emperor game keeps the adjacent attack" (fmap GameSettings.attackOption (Lobby.settings (shared six))) (Right (Just AttackOption.Adjacent))
      Spec.assertEqWith s "CR 809.3a: and its ranges" (fmap GameSettings.rangeOfInfluence (Lobby.settings (shared six))) (fmap GameSettings.rangeOfInfluence (Lobby.settings six))

    Spec.it s "CR 807 plays Grand Melee, on no teams, with its own options" $ do
      let set event value = Lobby.update event (Text.pack value)
          ten = set Lobby.MkVariant "grand-melee" (withBots 9)
          handled prefix l = Html.search (Text.isPrefixOf (Text.pack prefix) . Html.toText) (Lobby.view l) >>= \path -> Html.handler (Text.pack "change") path (Lobby.view l)
      Spec.assertEqWith
        s
        "CR 807.2: range of influence 1, attack left"
        (Lobby.settings ten)
        (Right GameSettings.plain {GameSettings.grandMelee = True, GameSettings.rangeOfInfluence = RangeOfInfluence.MkRangeOfInfluence (Map.fromList (fmap (\k -> (PlayerId.MkPlayerId k, 1)) [0 .. 9])), GameSettings.attackOption = Just AttackOption.Leftward})
      Spec.assertEqWith s "CR 807.1: no team" (handled "<select class=\"deck-menu\" id=\"team-0\"" ten) Nothing
      Spec.assertEqWith s "CR 807.2c: no attack option" (handled "<select class=\"deck-menu\" id=\"option-attack\"" ten) Nothing

    Spec.it s "offers the variant at three seats or more, and each seat's team where it has teams" $ do
      let set event value = Lobby.update event (Text.pack value)
          four = Lobby.update (Lobby.MkAdd Lobby.MkInvited) Text.empty (Lobby.update (Lobby.MkAdd (Lobby.MkHere Link.MkHandedOver)) Text.empty lobby)
          giant = set Lobby.MkVariant "two-headed-giant" four
          handled prefix l = Html.search (Text.isPrefixOf (Text.pack prefix) . Html.toText) (Lobby.view l) >>= \path -> Html.handler (Text.pack "change") path (Lobby.view l)
          pairs :: [(Text.Text, Text.Text)] -> [(String, String)]
          pairs = fmap (Bifunctor.bimap Text.unpack Text.unpack)
      Spec.assertEqWith s "the variant menu" (handled "<select class=\"deck-menu\" id=\"option-variant\"" four) (Just Lobby.MkVariant)
      Spec.assertEqWith s "no variant at two seats" (handled "<select class=\"deck-menu\" id=\"option-variant\"" lobby) Nothing
      Spec.assertEqWith s "no team in Free-for-All" (handled "<select class=\"deck-menu\" id=\"team-0\"" four) Nothing
      Spec.assertEqWith
        s
        "yours, a bot's, a player's here and an invited player's"
        (fmap (\place -> handled ("<select class=\"deck-menu\" id=\"team-" <> show place <> "\"") giant) [0 .. 3 :: Int])
        (fmap (Just . Lobby.MkTeam) [0 .. 3])
      Spec.assertBool s (Text.isInfixOf (Text.pack "<option value=\"1\" selected=\"\">Team 2</option>") (Html.toText (Lobby.view giant))) "the team in its menu"
      Spec.assertEqWith s "CR 805.10: no attack option in Two-Headed Giant" (handled "<select class=\"deck-menu\" id=\"option-attack\"" giant) Nothing
      Spec.assertEqWith s "told the variant" (take 1 (pairs (Lobby.told (Lobby.MkPlayer 0) giant))) [("Variant", "Two-Headed Giant")]
      Spec.assertEqWith s "told who is on whose team" (Link.placeLabels (Lobby.placesFor (const Set.empty) (const Set.empty) (Just 2) giant)) (fmap Text.pack ["Player 1, Team 1", "Player 2, Team 1", "Player 3, Team 2", "You, Team 2"])

    Spec.it s "tells an invited player the game's options, CR 806.2's at three seats or more only" $ do
      let set event value = Lobby.update event (Text.pack value)
          three = Lobby.update (Lobby.MkChoose Lobby.MkMine) Text.empty (Lobby.update (Lobby.MkAdd Lobby.MkBot) Text.empty lobby)
          chosen l = set Lobby.MkClock "10" (set Lobby.MkRangeOfInfluence "1" (set Lobby.MkAttackOption "left" (set Lobby.MkAnte "" l)))
          pairs :: [(Text.Text, Text.Text)] -> [(String, String)]
          pairs = fmap (Bifunctor.bimap Text.unpack Text.unpack)
      Spec.assertEqWith s "none chosen" (pairs (Lobby.told (Lobby.MkPlayer 0) lobby)) [("Play for ante", "No"), ("Planechase", "No"), ("Archenemy", "No"), ("Clock", "Off"), ("Match", "Single game")]
      Spec.assertEqWith s "two seats" (pairs (Lobby.told (Lobby.MkPlayer 0) (chosen lobby))) [("Play for ante", "Yes"), ("Planechase", "No"), ("Archenemy", "No"), ("Clock", "10 minutes"), ("Match", "Single game")]
      Spec.assertEqWith s "three seats" (pairs (Lobby.told (Lobby.MkPlayer 0) (chosen three))) [("Variant", "Free-for-All"), ("Play for ante", "Yes"), ("Planechase", "No"), ("Archenemy", "No"), ("Clock", "10 minutes"), ("Attacks", "Attack left"), ("Range of influence", "1 seat")]
      Spec.assertEqWith s "Planechase" (pairs (Lobby.told (Lobby.MkPlayer 0) (set Lobby.MkPlanechase "" lobby))) [("Play for ante", "No"), ("Planechase", "Yes"), ("Single planar deck", "No"), ("Archenemy", "No"), ("Clock", "Off"), ("Match", "Single game")]

    Spec.it s "sets each seat's clock from its menu, untimed unless told otherwise, at any count of seats" $ do
      let set value = Lobby.update Lobby.MkClock (Text.pack value)
          timed = set "10" lobby
          handled l = Html.search (Text.isPrefixOf (Text.pack "<select class=\"deck-menu\" id=\"option-clock\"") . Html.toText) (Lobby.view l) >>= \path -> Html.handler (Text.pack "change") path (Lobby.view l)
      Spec.assertEqWith s "untimed" (Lobby.clock (Lobby.options lobby)) Nothing
      Spec.assertEqWith s "ten minutes" (Lobby.clock (Lobby.options timed)) (Just 10)
      Spec.assertEqWith s "off again" (Lobby.clock (Lobby.options (set "off" timed))) Nothing
      Spec.assertEqWith s "unknown" (set "7" timed) timed
      Spec.assertEqWith s "no rule's option" (Lobby.settings timed) (Lobby.settings lobby)
      Spec.assertEqWith s "the menu" (handled lobby) (Just Lobby.MkClock)
      Spec.assertBool s (Text.isInfixOf (Text.pack "<option value=\"10\" selected=\"\">10 minutes</option>") (Html.toText (Lobby.view timed))) "the time chosen in its menu"

    Spec.it s "CR 100.6a offers a best-of-three match at two seats, at most one of them a guest's, and no archenemy, plays one only there and tells the guest" $ do
      let set event value = Lobby.update event (Text.pack value)
          bestOf = set Lobby.MkMatch "best-of-three"
          offered l = Html.search (Text.isPrefixOf (Text.pack "<select class=\"deck-menu\" id=\"option-match\"") . Html.toText) (Lobby.view l) >>= \path -> Html.handler (Text.pack "change") path (Lobby.view l)
          both l = (offered l, Lobby.playsSeries l)
          here = set (Lobby.MkAdd (Lobby.MkHere Link.MkHandedOver)) "" alone
      Spec.assertEqWith s "a single game unless chosen" (both lobby) (Just Lobby.MkMatch, False)
      Spec.assertEqWith s "against a bot" (both (bestOf lobby)) (Just Lobby.MkMatch, True)
      Spec.assertEqWith s "on a shared screen" (both (bestOf here)) (Just Lobby.MkMatch, True)
      Spec.assertEqWith s "back to a single game" (both (set Lobby.MkMatch "single" (bestOf lobby))) (Just Lobby.MkMatch, False)
      Spec.assertEqWith s "alone" (both (bestOf alone)) (Nothing, False)
      Spec.assertEqWith s "three seats, chosen at two" (both (set (Lobby.MkAdd Lobby.MkBot) "" (bestOf lobby))) (Nothing, False)
      Spec.assertEqWith s "an archenemy, who always plays first (CR 103.1b)" (both (set Lobby.MkArchenemy "" (bestOf lobby))) (Nothing, False)
      let guest = set (Lobby.MkAdd Lobby.MkInvited) ""
          told = lookup (Text.pack "Match") . Lobby.told (Lobby.MkPlayer 0)
      Spec.assertEqWith s "a player invited" (both (bestOf (guest alone))) (Just Lobby.MkMatch, True)
      Spec.assertEqWith s "two" (both (bestOf (guest (guest alone)))) (Nothing, False)
      Spec.assertEqWith s "the guest told" (told (bestOf (guest alone))) (Just (Text.pack "Best of three"))

    Spec.it s "shows the saved decks apart from the shipped" $ do
      let holding = Lobby.withDecks (Seq.fromList [a, saved]) Map.empty Map.empty Lobby.new
      Spec.assertEqWith s "precons" (Lobby.shown holding) [a]
      Spec.assertEqWith s "my decks" (Lobby.shown (Lobby.update (Lobby.MkBrowse (DeckBrowser.MkShelf DeckBrowser.MkSaved)) Text.empty holding)) [saved]

    Spec.it s "names the deck chosen as its header does on its seat, and the match-up only that it is chosen" $ do
      let named = Lobby.update (Lobby.MkPick saved) Text.empty (Lobby.withDecks (Seq.fromList [a, saved]) Map.empty (Map.singleton saved (Text.pack "Tiny <b>Bolt</b>")) Lobby.new)
      Spec.assertBool s (Text.isInfixOf (Text.pack "<span class=\"seat-deck-name\">Tiny &lt;b&gt;Bolt&lt;/b&gt;</span>") (Html.toText (Lobby.view named))) "the seat card"
      Spec.assertEqWith s "the match-up" (fmap Link.deck (take 1 (Lobby.placesFor (const Set.empty) (const Set.empty) (Just 0) named))) [Link.MkChosen]

    Spec.it s "seats a player on this screen, their deck chosen there" $ do
      let here = Lobby.update (Lobby.MkAdd (Lobby.MkHere Link.MkHandedOver)) Text.empty (Lobby.update (Lobby.MkPick a) Text.empty alone)
          chosen = botPicks b here
      Spec.assertEqWith s "seated" (Lobby.locals here, Lobby.seatName here (Lobby.MkTheirs 0)) (Map.singleton 0 Link.MkHandedOver, "Player 2")
      Spec.assertEqWith s "their deck chosen" (Lobby.theirs chosen) [Just b]
      Spec.assertBool s (not (Text.isInfixOf (Text.pack "bot-settings") (Html.toText (Lobby.view chosen)))) "no bot to set"
      Spec.assertEqWith s "the guest is shown them as a player" (Link.placeLabels (Lobby.placesFor (const Set.empty) (const Set.empty) (Just 1) (Lobby.update (Lobby.MkAdd Lobby.MkInvited) Text.empty chosen))) [Text.pack "Player 1", Text.pack "Player 2", Text.pack "You"]
      Spec.assertEqWith s "a change clears ready" (Lobby.ready (Lobby.update (Lobby.MkAdd (Lobby.MkHere Link.MkHandedOver)) Text.empty (Lobby.update Lobby.MkReady Text.empty lobby))) False

    Spec.it s "unseats any seat, with it its invite or its place here, an invite after it keeping its link" $ do
      let added = Lobby.update (Lobby.MkAdd (Lobby.MkHere Link.MkYours)) Text.empty (Lobby.update (Lobby.MkAdd Lobby.MkInvited) Text.empty lobby)
          page = Lobby.view added
          removes :: Int
          removes = Foldable.length (Text.Extra.breakOnAll ('>' :| "Remove<") (Html.toText page))
          once = Lobby.update (Lobby.MkDrop 2) Text.empty added
          twice = Lobby.update (Lobby.MkDrop 1) Text.empty once
          botGone = Lobby.update (Lobby.MkDrop 0) Text.empty added
      Spec.assertEqWith s "a Remove on every seat" (removes, Html.search (\node -> Text.isPrefixOf (Text.pack "<button") (Html.toText node) && Html.spoken node == Text.pack "Remove Player 2") page >>= \path -> Html.handler (Text.pack "click") path page) (3, Just (Lobby.MkDrop 0))
      Spec.assertEqWith s "the bot before the invite unseated, the invite moving up on its link" (Foldable.length (Lobby.theirs botGone), fmap Lobby.linkNumber (Lobby.invites botGone), Lobby.locals botGone, fmap fst (Map.lookup 0 (Lobby.invitees botGone))) (2, Map.singleton 0 0, Map.singleton 1 Link.MkYours, Just (Lobby.MkPlayer 0))
      Spec.assertEqWith s "the seat you play too" (Lobby.locals once, Map.keys (Lobby.invites once)) (Map.empty, [1])
      Spec.assertEqWith s "the invite" (Lobby.theirs twice, Map.keys (Lobby.invites twice), fmap fst (Map.lookup 0 (Lobby.invitees twice))) ([Nothing], [], Nothing)
      Spec.assertEqWith s "an invite added after takes a link number no invite took" (fmap Lobby.linkNumber (Lobby.invites (Lobby.update (Lobby.MkAdd Lobby.MkInvited) Text.empty twice))) (Map.singleton 1 1)

  Spec.describe s "names" $ do
    let add occupant = Lobby.update (Lobby.MkAdd occupant) Text.empty
        name place typed = Lobby.update (Lobby.MkName place) (Text.pack typed)
        -- Your seat, a bot's, one played here and an invited player's.
        table = add Lobby.MkInvited (add (Lobby.MkHere Link.MkHandedOver) (add Lobby.MkBot Lobby.new))
        listed = Just . Name.MkListed . Text.pack
    Spec.it s "names yours and each seat played here, from the list or typed, never a bot's or an invited player's" $ do
      let named = name 3 "Zoe" (name 2 "Jo" (name 1 "Ben" (name 0 "Maya" table)))
      Spec.assertEqWith s "named" (Lobby.seatNames named) [listed "Maya", Nothing, Just (Name.MkTyped (Text.pack "Jo")), Nothing]
      Spec.assertEqWith s "unnamed by a reserved name" (Lobby.seatNames (name 0 "you" named)) [Nothing, Nothing, Just (Name.MkTyped (Text.pack "Jo")), Nothing]
      Spec.assertEqWith s "labelled, an unnamed seat by its number" (Lobby.seatLabels named) (fmap Text.pack ["Maya", "Player 2", "Jo", "Player 4"])
    Spec.it s "draws each bot a listed name no other seat holds, once" $ do
      let named = name 0 "Aaron" table
          drawn = Identity.runIdentity (Lobby.botsNamed (const (Identity.Identity 0)) named)
      Spec.assertEqWith s "the bot's" (Lobby.seatNames drawn) [listed "Aaron", listed "Ben", Nothing, Nothing]
      Spec.assertEqWith s "kept" (Lobby.seatNames (Identity.runIdentity (Lobby.botsNamed (const (Identity.Identity 5)) drawn))) (Lobby.seatNames drawn)
    Spec.it s "tells an invited player listed names only, their own seat marked" $ do
      let named = Lobby.heard (Lobby.MkPlayer 2) (Link.MkHello (Just (Text.pack "Zoe")) Nothing) (name 2 "Jo" (name 0 "Maya" (Identity.runIdentity (Lobby.botsNamed (const (Identity.Identity 0)) table))))
          told = Lobby.placesFor (const Set.empty) (const Set.empty) (Just 2) named
      Spec.assertEqWith s "names sent" (fmap Link.who told) [Just (Text.pack "Maya"), Just (Text.pack "Aaron"), Nothing, Just (Text.pack "Zoe")]
      Spec.assertEqWith s "their own" (fmap Link.yours told) [False, False, False, True]
      Spec.assertEqWith s "as they are shown it" (Link.placeLabels told) (fmap Text.pack ["Maya", "Aaron", "Player 3", "You"])
      Spec.assertEqWith s "as the host is" (Lobby.seatLabels named) (fmap Text.pack ["Maya", "Aaron", "Jo", "Zoe"])
    Spec.it s "keeps an invited player's name only if it is on the list" $ do
      let hello who = Lobby.seatNames (Lobby.heard (Lobby.MkPlayer 2) (Link.MkHello (Just (Text.pack who)) Nothing) table)
      Spec.assertEqWith s "listed" (hello "Zoe") [Nothing, Nothing, Nothing, listed "Zoe"]
      Spec.assertEqWith s "not" (hello "Mallory") [Nothing, Nothing, Nothing, Nothing]
    Spec.it s "tells two seats of one name apart by their seats" $ do
      Spec.assertEqWith s "labels" (Lobby.seatLabels (name 2 "maya" (name 0 "Maya" table))) (fmap Text.pack ["Maya (seat 1)", "Player 2", "maya (seat 3)", "Player 4"])
    Spec.it s "moves each name with its seat as one before it is unseated" $ do
      Spec.assertEqWith s "moved" (Lobby.seatNames (Lobby.update (Lobby.MkDrop 0) Text.empty (name 2 "Jo" table))) [Nothing, Just (Name.MkTyped (Text.pack "Jo")), Nothing]
    Spec.it s "shows a named seat's initial and an unnamed seat's number as its avatar" $ do
      let shown = Html.toText (Lobby.view (name 2 "jo" (name 0 "Maya" table)))
          avatars = fmap (Text.takeWhile (/= '<')) (drop 1 (Text.Extra.splitOn ('<' :| "span class=\"avatar\">") shown))
      Spec.assertEqWith s "avatars" (take 4 avatars) (fmap Text.pack ["M", "", "J", "4"])
    Spec.it s "offers a seat's listed names as a visible menu, and a box below it for one typed here" $ do
      let shown = Html.toText (Lobby.view (name 2 "jo" (name 0 "Maya" table)))
          has = flip Text.isInfixOf shown . Text.pack
      Spec.assertBool s (has "<select class=\"seat-name-menu\" id=\"seat-name-0\"><option value=\"\">Choose a name</option><option value=\"Aaron\">Aaron</option>") "the menu, its placeholder first"
      Spec.assertBool s (has "<option value=\"Maya\" selected=\"\">Maya</option>") "the listed name picked"
      Spec.assertBool s (has "<select class=\"seat-name-menu\" id=\"seat-name-2\"><option value=\"\" selected=\"\">Typed name</option>") "a typed name picks none"
      Spec.assertBool s (has "id=\"seat-name-2-typed\"") "the box"
      Spec.assertBool s (has "value=\"jo\"") "the typed name in its box"
      Spec.assertBool s (has "placeholder=\"Or type one (this device only)\"") "the box says a typed name stays here"
      Spec.assertBool s (not (has "<datalist")) "no hidden list"
    Spec.it s "names a seat listed from its menu and typed from its box" $ do
      let page = Lobby.view table
          via prefix typed = do
            path <- Html.search (Text.isPrefixOf (Text.pack prefix) . Html.toText) page
            event <- Html.handler (Text.pack "change") path page
            pure (take 1 (Lobby.seatNames (Lobby.update event (Text.pack typed) table)))
      Spec.assertEqWith s "picked" (via "<select class=\"seat-name-menu\" id=\"seat-name-0\"" "Maya") (Just [listed "Maya"])
      Spec.assertEqWith s "typed" (via "<input class=\"seat-name-input\" id=\"seat-name-0-typed\"" "Jo") (Just [Just (Name.MkTyped (Text.pack "Jo"))])
      Spec.assertEqWith s "a listed name typed" (via "<input class=\"seat-name-input\" id=\"seat-name-0-typed\"" "Maya") (Just [listed "Maya"])
      Spec.assertEqWith s "the menu's placeholder unnames" (via "<select class=\"seat-name-menu\" id=\"seat-name-0\"" "") (Just [Nothing])

  Spec.describe s "pairing" $ do
    Spec.it s "offers a Limited deck the decks naming no format that a Limited game takes" $ do
      let holding = Lobby.browsed (\b' -> b' {DeckBrowser.sizes = Map.fromList [(a, 40), (b, 30)]}) (Lobby.withDecks (Seq.fromList [a, b, saved]) (Map.singleton saved (Text.pack "limited")) Map.empty Lobby.new)
      Spec.assertEq s (Lobby.opponents (Lobby.update (Lobby.MkPick saved) Text.empty holding)) (Seq.fromList [a, saved])

    Spec.it s "counts a deck list's main deck" $ do
      Spec.assertEq s (Lobby.mainCount (Text.pack "Format: commander\nCommander\n1 Sai\nDeck\n4 Island\n2 Shock\nSideboard\n3 Bolt\n")) 6

  Spec.describe s "mainEntries" $ do
    Spec.it s "keeps the main deck's lines alone" $ do
      Spec.assertEq s (fmap fst (Lobby.mainEntries (Text.pack "Format: commander\nCommander\n1 Sai\nDeck\n4 Island\n2 Shock\nSideboard\n3 Bolt\n"))) [4, 2]

  Spec.describe s "sectioned" $ do
    Spec.it s "keeps each line's section" $ do
      Spec.assertEq s (fmap (\(section, n, _) -> (section, n)) (Lobby.sectioned (Text.pack "4 Island\nSideboard\n3 Bolt\nDeck\n2 Shock\n"))) [(DeckList.Main, 4), (DeckList.Side, 3), (DeckList.Main, 2)]

  Spec.describe s "planarDealt" $ do
    let planar, phenomenon :: Int -> CardName.CardName
        planar n = CardName.MkCardName (Text.pack ("Plane " <> show n))
        phenomenon n = CardName.MkCardName (Text.pack ("Phenomenon " <> show n))
        -- Three phenomena first, so the third is passed over (CR 901.3).
        pool planes = fmap (\n -> (phenomenon n, True)) [1 .. 3] <> fmap (\n -> (planar n, False)) [1 .. planes]
        list = Text.pack "Deck\n20 Forest\n"
        bringing = Text.pack "20 Forest\nPlanar Deck\n1 Plane 1\n"
        options planechase single = Lobby.noOptions {Lobby.planechase = planechase, Lobby.singlePlanarDeck = single}
        seats :: (Stack.HasCallStack) => Int -> [deck] -> NonEmpty.NonEmpty (Text.Text, deck)
        seats n lists = NonEmpty.fromList (fmap (\(i, contents) -> (Text.pack ("seat " <> show i), contents)) (zip [1 .. n :: Int] lists))
        deal chosen' planes = Identity.runIdentity . Lobby.planarDealt pure chosen' (pool planes)
        decksOf :: Either Text.Text (NonEmpty.NonEmpty (Text.Text, Text.Text)) -> Either Text.Text [[CardName.CardName]]
        decksOf = fmap (fmap (Lobby.sideNames SideDeck.Planar . snd) . NonEmpty.toList)
        hand = [phenomenon 1, phenomenon 2] <> fmap planar [1 .. 8]
    Spec.it s "leaves the lists alone with Planechase off" $ do
      Spec.assertEq s (deal (options False False) 30 (seats 2 (repeat list))) (Right (seats 2 (repeat list)))

    Spec.it s "refuses a list bringing a planar deck with Planechase off" $ do
      Spec.assertBool s (either (Text.isInfixOf (Text.pack "turn Planechase on")) (const False) (deal (options False False) 30 (seats 2 [list, bringing]))) "refused, saying why"

    Spec.it s "CR 901.3 deals each list bringing none ten names, no more than two phenomena, its main deck kept" $ do
      let dealt = deal (options True False) 12 (seats 4 [list, bringing, list, list])
      Spec.assertEq s (decksOf dealt) (Right [hand, [planar 1], hand, hand])
      Spec.assertEq s (fmap (fmap (Lobby.mainEntries . snd) . NonEmpty.toList) dealt) (Right (replicate 4 [(20, CardName.MkCardName (Text.pack "Forest"))]))

    Spec.it s "CR 901.15a deals a single planar deck no name twice, nor one a list brings" $ do
      let dealt = decksOf (deal (options True True) 30 (seats 3 [list, bringing, list]))
      Spec.assertEq s dealt (Right ([phenomenon 1, phenomenon 2] <> fmap planar [2 .. 9] : [planar 1] : [[phenomenon 3] <> fmap planar [10 .. 18]]))
      Spec.assertBool s (either (const False) (\decks -> let names = Foldable.concat decks in Foldable.length names == Set.size (Set.fromList names)) dealt) "no name twice"

    Spec.it s "refuses what the pool can't deal" $ do
      let refused = either (Text.isInfixOf (Text.pack "can't deal")) (const False)
      Spec.assertBool s (refused (deal (options True True) 32 (seats 4 (repeat list)))) "a single planar deck for four seats"
      Spec.assertBool s (refused (deal (options True False) 7 (seats 2 (repeat list)))) "a planar deck of ten from nine"

    Spec.it s "says why Start refused until the match-up changes" $ do
      let refused = lobby {Lobby.refusal = Just (Text.pack "Too few planes.")}
      Spec.assertBool s (Text.isInfixOf (Text.pack "Too few planes.") (Html.toText (Lobby.view refused))) "shown"
      Spec.assertEq s (Lobby.refusal (Lobby.update (Lobby.MkBrowse DeckBrowser.MkSearch) Text.empty refused)) (Just (Text.pack "Too few planes."))
      Spec.assertEq s (Lobby.refusal (Lobby.update Lobby.MkPlanechase Text.empty refused)) Nothing

  Spec.describe s "schemeDealt" $ do
    let scheme :: Int -> CardName.CardName
        scheme n = CardName.MkCardName (Text.pack ("Scheme " <> show n))
        list = Text.pack "Deck\n20 Forest\n"
        bringing = Text.pack "20 Forest\nScheme Deck\n2 Scheme 1\n"
        options archenemy = Lobby.noOptions {Lobby.archenemy = archenemy}
        seats :: (Stack.HasCallStack) => [deck] -> NonEmpty.NonEmpty (Text.Text, deck)
        seats lists = NonEmpty.fromList (fmap (\(i, contents) -> (Text.pack ("seat " <> show i), contents)) (zip [1 :: Int ..] lists))
        deal chosen' schemes = Identity.runIdentity . Lobby.schemeDealt pure chosen' (fmap scheme [1 .. schemes])
        decksOf :: Either Text.Text (NonEmpty.NonEmpty (Text.Text, Text.Text)) -> Either Text.Text [[CardName.CardName]]
        decksOf = fmap (fmap (Lobby.sideNames SideDeck.Scheme . snd) . NonEmpty.toList)
        refused phrase = either (Text.isInfixOf (Text.pack phrase)) (const False)
    Spec.it s "leaves the lists alone with Archenemy off, and refuses one bringing a scheme deck" $ do
      Spec.assertEq s (deal (options Nothing) 30 (seats [list, list])) (Right (seats [list, list]))
      Spec.assertBool s (refused "turn Archenemy on" (deal (options Nothing) 30 (seats [list, bringing]))) "refused, saying why"

    Spec.it s "CR 904.3 deals the archenemy alone twenty schemes, two of a name at most, its main deck kept" $ do
      let dealt = deal (options (Just 1)) 12 (seats [list, list, list])
      Spec.assertEq s (decksOf dealt) (Right [[], fmap scheme ([1 .. 12] <> [1 .. 8]), []])
      Spec.assertEq s (fmap (fmap (Lobby.mainEntries . snd) . NonEmpty.toList) dealt) (Right (replicate 3 [(20, CardName.MkCardName (Text.pack "Forest"))]))

    Spec.it s "keeps the scheme deck the archenemy's list brings" $ do
      Spec.assertEq s (decksOf (deal (options (Just 0)) 0 (seats [bringing, list]))) (Right [[scheme 1, scheme 1], []])

    Spec.it s "CR 904.2a refuses a scheme deck another seat brings" $ do
      Spec.assertBool s (refused "Only the archenemy" (deal (options (Just 0)) 30 (seats [list, bringing]))) "refused, saying why"

    Spec.it s "refuses what the pool can't deal" $ do
      Spec.assertBool s (refused "can't deal" (deal (options (Just 0)) 9 (seats [list, list]))) "twenty from nine names"
      Spec.assertEq s (decksOf (deal (options (Just 0)) 10 (seats [list, list]))) (Right [fmap scheme ([1 .. 10] <> [1 .. 10]), []])

    Spec.it s "CR 904.2 turns Archenemy on, the archenemy's seat chosen, the variant and CR 806.2's options left to it" $ do
      let set event value = Lobby.update event (Text.pack value)
          four = Lobby.update (Lobby.MkAdd Lobby.MkBot) Text.empty (Lobby.update (Lobby.MkAdd Lobby.MkBot) Text.empty lobby)
          on = set Lobby.MkArchenemy "" (set Lobby.MkVariant "team-vs-team" four)
          handled prefix l = Html.search (Text.isPrefixOf (Text.pack prefix) . Html.toText) (Lobby.view l) >>= \path -> Html.handler (Text.pack "change") path (Lobby.view l)
          pairs :: [(Text.Text, Text.Text)] -> [(String, String)]
          pairs = fmap (Bifunctor.bimap Text.unpack Text.unpack)
      Spec.assertEqWith s "yours the archenemy's seat" (Lobby.archenemy (Lobby.options on)) (Just 0)
      Spec.assertEqWith s "the switch and the seat menu" (fmap (\y -> handled y on) ["<input id=\"option-archenemy\"", "<select class=\"deck-menu\" id=\"option-archenemy-seat\""]) [Just Lobby.MkArchenemy, Just Lobby.MkArchenemySeat]
      Spec.assertEqWith s "no seat menu with Archenemy off" (handled "<select class=\"deck-menu\" id=\"option-archenemy-seat\"" four) Nothing
      Spec.assertEqWith s "no variant, team or attack option" (fmap (\y -> handled y on) ["<select class=\"deck-menu\" id=\"option-variant\"", "<select class=\"deck-menu\" id=\"team-0\"", "<select class=\"deck-menu\" id=\"option-attack\""]) [Nothing, Nothing, Nothing]
      Spec.assertEqWith s "CR 904.2: no option but Parun.Engine.Archenemy.setUp's" (Lobby.settings on) (Right GameSettings.plain)
      Spec.assertEqWith s "a seat chosen" (Lobby.archenemy (Lobby.options (set Lobby.MkArchenemySeat "2" on))) (Just 2)
      Spec.assertEqWith s "a seat past the table" (set Lobby.MkArchenemySeat "4" on) on
      Spec.assertEqWith s "told the archenemy" (lookup "Archenemy" (pairs (Lobby.told (Lobby.MkPlayer 0) (set Lobby.MkArchenemySeat "2" on)))) (Just "Player 3")
      Spec.assertEqWith s "the seats after one unseated move up" (Lobby.archenemy (Lobby.options (Lobby.update (Lobby.MkDrop 0) Text.empty (set Lobby.MkArchenemySeat "3" on)))) (Just 2)
      Spec.assertEqWith s "the archenemy unseated, yours" (Lobby.archenemy (Lobby.options (Lobby.update (Lobby.MkDrop 1) Text.empty (set Lobby.MkArchenemySeat "2" on)))) (Just 0)
      Spec.assertEqWith s "toggled off" (Lobby.archenemy (Lobby.options (set Lobby.MkArchenemy "" on))) Nothing
      Spec.assertBool s (Either.isLeft (Lobby.settings (set Lobby.MkArchenemy "" alone))) "CR 904.2: a seat against the archenemy"

  Spec.describe s "dealt" $ do
    Spec.it s "never deals a bot a deck smaller than its fewest" $ do
      let sizes :: Map.Map Text.Text Natural.Natural
          sizes = Map.fromList [(Text.pack "demo-a", 12), (Text.pack "sampler", 10), (Text.pack "starter", 22), (Text.pack "deck-a", 30), (Text.pack "theme", 40), (Text.pack "big", 60)]
          deals yours = Lobby.dealt everyRoll (\name -> [Map.findWithDefault 0 name sizes >= Lobby.fewestDealt yours]) (Seq.fromList (Map.keys sizes))
      Spec.assertEqWith s "against 40" (Set.fromList (deals 40)) (Set.fromList [Just (Text.pack "theme"), Just (Text.pack "big")])
      Spec.assertEqWith s "against 60" (Set.fromList (deals 60)) (Set.fromList [Just (Text.pack "theme"), Just (Text.pack "big")])
      Spec.assertEqWith s "against 30" (Set.fromList (deals 30)) (Set.fromList [Just (Text.pack "deck-a"), Just (Text.pack "theme"), Just (Text.pack "big")])
      Spec.assertEqWith s "against 12" (Set.fromList (deals 12)) (Set.fromList (fmap Just [Text.pack "demo-a", Text.pack "starter", Text.pack "deck-a", Text.pack "theme", Text.pack "big"]))

    Spec.it s "deals nothing once every deck is refused" $ do
      Spec.assertEq s (Lobby.dealt everyRoll (const [False]) (Seq.fromList [a, b])) [Nothing, Nothing]

  Spec.describe s "flagged decks" $ do
    Spec.it s "badges a saved deck with problems Not legal" $ do
      let holding = Lobby.browsed (\b' -> b' {DeckBrowser.illegal = Map.singleton saved [Text.pack "43 cards in the deck, fewer than 60"], DeckBrowser.shelf = DeckBrowser.MkSaved}) (Lobby.withDecks (Seq.fromList [a, saved]) Map.empty Map.empty Lobby.new)
      Spec.assertBool s (Text.isInfixOf (Text.pack "Not legal") (Html.toText (Lobby.view holding))) "badge"
      Spec.assertBool s (not (Text.isInfixOf (Text.pack "Not legal") (Html.toText (Lobby.view (Lobby.browsed (\b' -> b' {DeckBrowser.illegal = Map.empty}) holding))))) "no badge"

    Spec.it s "cannot start a flagged deck, listing why" $ do
      let page = Html.toText (Lobby.view flaggedMine)
      Spec.assertEq s (Lobby.startable flaggedMine) (Left [Text.pack "43 cards in the deck, fewer than 60"])
      Spec.assertBool s (Text.isInfixOf (Text.pack "disabled=\"\">Start game") page) "disabled"
      Spec.assertBool s (Text.isInfixOf (Text.pack "43 cards in the deck, fewer than 60") page) "reason"

    Spec.it s "starts an unflagged deck" $ do
      Spec.assertEq s (Lobby.startable (Lobby.update (Lobby.MkPick a) Text.empty flaggedMine)) (Right ())

    Spec.it s "offers Build a deck" $ do
      let page = Lobby.view lobby
      Spec.assertEq s (Html.labelled (Text.pack "button") (Text.pack "Build a deck") page >>= \path -> Html.handler (Text.pack "click") path page) (Just Lobby.MkOpenBuilder)

  Spec.describe s "a game paused" $ do
    Spec.it s "asks at Start before abandoning it" $ do
      let chosen = Lobby.update (Lobby.MkPick a) Text.empty lobby {Lobby.paused = True}
          asked = Lobby.update Lobby.MkStart Text.empty chosen
          page = Lobby.view asked
          tapping label = Html.labelled (Text.pack "button") (Text.pack label) page >>= \path -> Html.handler (Text.pack "click") path page
      Spec.assertEqWith s "asks" (Lobby.abandoning asked) (Just (Lobby.MkStart, Text.empty))
      Spec.assertBool s (Text.isInfixOf (Text.pack "Starting a new game abandons the one in progress, which Replays won't keep.") (Html.toText page)) "the question shows"
      Spec.assertEqWith s "the game offered back" (tapping "Resume") (Just Lobby.MkResume)
      Spec.assertEqWith s "abandoned" (tapping "Abandon and play") (Just Lobby.MkAbandon)
      Spec.assertEqWith s "abandoned, then started" (Lobby.abandoned asked) (Just (chosen {Lobby.paused = False}, (Lobby.MkStart, Text.empty)))
      Spec.assertEqWith s "cancelled" (Lobby.update Lobby.MkCancel Text.empty asked) chosen

    Spec.it s "asks before inviting a player, whose link the game holds" $ do
      let asked = Lobby.update (Lobby.MkAdd Lobby.MkInvited) Text.empty lobby {Lobby.paused = True}
      Spec.assertEq s (Lobby.abandoning asked, Lobby.invites asked) (Just (Lobby.MkAdd Lobby.MkInvited, Text.empty), Map.empty)

    Spec.it s "picks decks and seats bots without asking" $ do
      let picked = Lobby.update (Lobby.MkAdd Lobby.MkBot) Text.empty (Lobby.update (Lobby.MkPick a) Text.empty lobby {Lobby.paused = True})
      Spec.assertEq s (Lobby.abandoning picked, Lobby.mine picked, Foldable.length (Lobby.theirs picked)) (Nothing, Just a, 2)

    Spec.it s "asks before inviting a spectator, whose link the game holds" $ do
      let asked = Lobby.update Lobby.MkAddSpectator Text.empty (Lobby.update (Lobby.MkPick a) Text.empty lobby {Lobby.paused = True})
      Spec.assertEq s (fmap fst (Lobby.abandoning asked), Map.null (Lobby.spectators asked)) (Just Lobby.MkAddSpectator, True)

    Spec.it s "starts at once with no game paused" $ do
      Spec.assertEq s (Lobby.abandoning (Lobby.update Lobby.MkStart Text.empty (Lobby.update (Lobby.MkPick a) Text.empty lobby))) Nothing

  Spec.describe s "spectators" $ do
    let set event = Lobby.update event Text.empty
        invited = set (Lobby.MkAdd Lobby.MkInvited) (set (Lobby.MkPick a) alone)
        connected = Lobby.linked (Lobby.MkPlayer 0) (\invite -> invite {Lobby.connected = True, Lobby.guestDeck = Just (Text.pack "list b")}) invited
        readied = readying 0 True . set Lobby.MkReady
        flags l = (Lobby.ready l, fmap Lobby.guestReady (Lobby.invites l))
        joined n = Lobby.linked (Lobby.MkSpectator n) (\invite -> invite {Lobby.connected = True})
        text l = Html.toText (Lobby.view l)
        spectatorLine l = lookup (Text.pack "Spectators") (Lobby.told (Lobby.MkPlayer 0) l)

    Spec.it s "invites each on a link of its own, numbered with the players', and uninvites it" $ do
      let two = set Lobby.MkAddSpectator (set Lobby.MkAddSpectator invited)
      Spec.assertEqWith s "each link's" (fmap fst (Lobby.invitees two)) (Map.fromList [(0, Lobby.MkPlayer 0), (1, Lobby.MkSpectator 1), (2, Lobby.MkSpectator 2)])
      Spec.assertEqWith s "each stage" (fmap (Lobby.inviteStage two) [Lobby.MkPlayer 0, Lobby.MkSpectator 1]) [Route.MkGathering, Route.MkSpectating]
      Spec.assertEqWith s "one gone, its number never used again" (Map.keys (Lobby.spectators (set Lobby.MkAddSpectator (set (Lobby.MkDropSpectator 2) two)))) [1, 3]
      Spec.assertEqWith s "no seat taken" (Lobby.theirs two) (Lobby.theirs invited)

    Spec.it s "holds up no Start: one not connected, or connected and not ready, is never waited on" $ do
      Spec.assertBool s (Lobby.starts (readied (set Lobby.MkAddSpectator connected))) "not connected"
      Spec.assertBool s (Lobby.starts (readied (joined 1 (set Lobby.MkAddSpectator connected)))) "connected"
      let alone' = set Lobby.MkAddSpectator (botPicks b (set (Lobby.MkPick a) lobby))
      Spec.assertBool s (Text.isInfixOf (Text.pack "Start game") (text alone') && Map.null (Lobby.invites alone')) "with only a spectator invited, Start as against bots"

    Spec.it s "clears every ready flag as one is invited or uninvited, not as it connects, says its name or drops" $ do
      let ready' = readied (set Lobby.MkAddSpectator connected)
      Spec.assertEqWith s "ready" (flags ready') (True, Map.singleton 0 True)
      Spec.assertEqWith s "another invited" (flags (set Lobby.MkAddSpectator ready')) (False, Map.singleton 0 False)
      Spec.assertEqWith s "uninvited" (flags (set (Lobby.MkDropSpectator 1) ready')) (False, Map.singleton 0 False)
      Spec.assertEqWith s "connecting" (flags (joined 1 ready')) (True, Map.singleton 0 True)
      Spec.assertEqWith s "named" (flags (Lobby.heard (Lobby.MkSpectator 1) (Link.MkHello (Just (Text.pack "Zoe")) Nothing) ready')) (True, Map.singleton 0 True)
      Spec.assertEqWith s "dropping" (flags (Lobby.linked (Lobby.MkSpectator 1) (const (Lobby.newInvite 1)) (joined 1 ready'))) (True, Map.singleton 0 True)

    Spec.it s "tells every player each one and what they see, each spectator what they see too, and nothing while there are none" $ do
      let two = set Lobby.MkAddSpectator (set Lobby.MkAddSpectator connected)
          named = Lobby.heard (Lobby.MkSpectator 2) (Link.MkHello (Just (Text.pack "Zoe")) Nothing) (Lobby.update (Lobby.MkSees 2) (Text.pack "everything") two)
          youSee invitee l = lookup (Text.pack "You see") (Lobby.told invitee l)
      Spec.assertEqWith s "none" (spectatorLine connected) Nothing
      Spec.assertEqWith s "one, connected or not" (spectatorLine (set Lobby.MkAddSpectator connected)) (Just (Text.pack "Spectator 1: Public information"))
      Spec.assertEqWith s "two, one named" (spectatorLine named) (Just (Text.pack "Spectator 1: Public information; Zoe: Everything"))
      Spec.assertEqWith s "a spectator their own, a player none" (fmap (\invitee -> youSee invitee named) [Lobby.MkSpectator 1, Lobby.MkSpectator 2, Lobby.MkPlayer 0]) [Just (Text.pack "Public information"), Just (Text.pack "Everything"), Nothing]

    Spec.it s "shows each public information until the host chooses otherwise, from a menu on their row with a note, clearing every ready flag" $ do
      let one = set Lobby.MkAddSpectator connected
          choosing value = Lobby.update (Lobby.MkSees 1) (Text.pack value)
          level = fmap Lobby.sees . Lobby.spectators
          ready' = readied one
          menu l = Html.search (Text.isPrefixOf (Text.pack "<select class=\"deck-menu\" id=\"sees-1\"") . Html.toText) (Lobby.view l) >>= \path -> Html.handler (Text.pack "change") path (Lobby.view l)
          says value l = Text.isInfixOf (Text.pack value) (text l)
      Spec.assertEqWith s "at first" (level one) (Map.singleton 1 Viewpoint.Public)
      Spec.assertEqWith s "each choice" (fmap (\value -> level (choosing value one)) ["public", "hands", "everything", "nonsense"]) (fmap (Map.singleton 1) [Viewpoint.Public, Viewpoint.EverySeat, Viewpoint.Everything, Viewpoint.Public])
      Spec.assertEqWith s "the menu" (menu one) (Just (Lobby.MkSees 1))
      Spec.assertEqWith s "its choices" (filter (not . flip says one) ["Public information", "Every player's hand", ">Everything<"]) []
      Spec.assertEqWith s "the note" (fmap (says "Includes libraries in order and face-down cards.") [one, choosing "everything" one]) [False, True]
      Spec.assertEqWith s "ready, then neither once changed" (flags ready', flags (choosing "everything" ready')) ((True, Map.singleton 0 True), (False, Map.singleton 0 False))
      Spec.assertEqWith s "the same level again changes nothing" (flags (choosing "public" ready')) (flags ready')
      Spec.assertEqWith s "an invite made afresh keeps it" (level (Lobby.linked (Lobby.MkSpectator 1) (Lobby.renewed (Text.pack "Gone.")) (choosing "hands" one))) (Map.singleton 1 Viewpoint.EverySeat)

    Spec.it s "heeds no player ready under options since changed" $ do
      let one = set Lobby.MkAddSpectator connected
          changed = Lobby.update (Lobby.MkSees 1) (Text.pack "everything") one
          saying l on = Lobby.heard (Lobby.MkPlayer 0) (Link.MkReady on (Lobby.told (Lobby.MkPlayer 0) l))
      Spec.assertEqWith s "told before the change, and after it" (fmap (\l -> flags (saying l True changed)) [one, changed]) [(False, Map.singleton 0 False), (False, Map.singleton 0 True)]
      Spec.assertEqWith s "no longer ready, whatever they were told" (flags (saying one False (saying changed True changed))) (False, Map.singleton 0 False)

    Spec.it s "takes from one only a listed name: no deck, and no word of being ready" $ do
      let hello name = Lobby.spectators (Lobby.heard (Lobby.MkSpectator 1) (Link.MkReady True []) (Lobby.heard (Lobby.MkSpectator 1) (Link.MkHello (Just (Text.pack name)) (Just (Text.pack "20 Forest"))) (set Lobby.MkAddSpectator connected)))
          about :: Map.Map Int Lobby.Invite -> Map.Map Int (Maybe Text.Text, Maybe Text.Text, Bool)
          about = fmap (\invite -> (fmap Name.text (Lobby.guestName invite), Lobby.guestDeck invite, Lobby.guestReady invite))
      Spec.assertEqWith s "listed" (about (hello "Zoe")) (Map.singleton 1 (Just (Text.pack "Zoe"), Nothing, False))
      Spec.assertEqWith s "typed" (about (hello "Mallory")) (Map.singleton 1 (Nothing, Nothing, False))

    Spec.it s "is told every seat's place and none as its own" $ do
      let places = Lobby.placesFor (const Set.empty) (const Set.empty) (Lobby.slotOf (Lobby.MkSpectator 1)) (set Lobby.MkAddSpectator connected)
      Spec.assertEq s (Link.placeLabels places) (fmap Text.pack ["Player 1", "Player 2"])

    Spec.it s "shows each its link, its reply box and a way to remove it, by its name or number, and what it is shown" $ do
      let offered = Lobby.linked (Lobby.MkSpectator 1) (\invite -> invite {Lobby.link = Just (Text.pack "https://example.test/#offer")}) (set Lobby.MkAddSpectator connected)
      Spec.assertEqWith s "shown" (filter (\x -> not (Text.isInfixOf x (text offered))) (fmap Text.pack ["id=\"invite-link-spectator-1\"", "id=\"invite-reply-spectator-1\"", "#offer", "Remove Spectator 1", "No player's hand, library or face-down cards."])) []

    Spec.it s "a game played on takes them too, and a Rematch keeps those still connected, on links past every one used" $ do
      let playedOn = Lobby.playingOnFrom (Link.playedOn (Replay.MkScenario (Text.pack "rules/601 cast")) 3 (PlayerId.MkPlayerId 0)) [Text.pack "Elves", Text.pack "Goblins"]
          watched = set Lobby.MkAddSpectator playedOn
          back = Lobby.rematch Nothing ((a, Text.pack "list a") :| [(b, Text.pack "list b")]) Map.empty Set.empty Set.empty Map.empty (0, Map.singleton 4 (Lobby.newInvite 4) {Lobby.connected = True, Lobby.sees = Viewpoint.EverySeat})
      Spec.assertEqWith s "played on" (fmap fst (Map.elems (Lobby.invitees watched)), spectatorLine (Lobby.update (Lobby.MkSees 0) (Text.pack "hands") watched)) ([Lobby.MkSpectator 0], Just (Text.pack "Spectator 1: Every player's hand"))
      Spec.assertBool s (Text.isInfixOf (Text.pack "Invite a spectator") (text playedOn)) "offered"
      Spec.assertEqWith s "after a Rematch" (fmap (\invite -> (Lobby.connected invite, Lobby.sees invite)) (Lobby.spectators back), Map.keys (Lobby.spectators (set Lobby.MkAddSpectator back))) (Map.singleton 4 (True, Viewpoint.EverySeat), [4, 5])

  Spec.describe s "watching" $ do
    let tap event = Lobby.update event Text.empty
        text = Html.toText . Lobby.view
        has piece l = Text.isInfixOf (Text.pack piece) (text l)
        mo = Name.chosen (Text.pack "Mo")
        playing = Lobby.withYourName mo (tap (Lobby.MkPick a) (Lobby.withDecks (Seq.fromList [a, b, c, d]) Map.empty Map.empty Lobby.new))
        -- A bot, two players invited, one connected, and one on this screen.
        four = Foldable.foldl' (flip tap) playing [Lobby.MkAdd Lobby.MkBot, Lobby.MkAdd Lobby.MkInvited, Lobby.MkAdd Lobby.MkInvited, Lobby.MkAdd (Lobby.MkHere Link.MkHandedOver)]
        joined i l = Lobby.heard (Lobby.MkPlayer i) (Link.MkHello Nothing (Just (Text.pack "20 Forest\n"))) (Lobby.linked (Lobby.MkPlayer i) (\invite -> invite {Lobby.connected = True}) l)
        linksOf = fmap Lobby.linkNumber . Lobby.invites
        places = Lobby.placesFor (const Set.empty) (const Set.empty) Nothing

    Spec.it s "hands your seat to a bot with your deck, each other seat keeping its place, deck, team, name and link, and a seat on this screen a bot's; going back undoes it" $ do
      let before = Lobby.update (Lobby.MkTeam 1) (Text.pack "1") (joined 1 four)
          watched = tap (Lobby.MkWatch True) before
          back = tap (Lobby.MkWatch False) watched
      Spec.assertEqWith s "setup: a seat on this screen" (Map.keys (Lobby.locals before)) [3]
      Spec.assertEqWith s "the host at everything" (Lobby.hostSees watched, Lobby.yourPlace watched) (Just Viewpoint.Everything, Nothing)
      Spec.assertEqWith s "as many seats, your deck in the first" (Lobby.seatCount watched, Lobby.mine watched, Lobby.theirs watched) (Lobby.seatCount before, Nothing, Lobby.mine before : Lobby.theirs before)
      Spec.assertEqWith s "bots but for the invited" (fmap Link.bot (places watched)) [True, True, False, False, True]
      Spec.assertEqWith s "each link its seat's still" (linksOf watched) (Map.mapKeys (+ 1) (linksOf before))
      Spec.assertEqWith s "still connected, each with its deck" (fmap (\i -> (Lobby.connected i, Lobby.guestDeck i)) (Lobby.invites watched)) (fmap (\i -> (Lobby.connected i, Lobby.guestDeck i)) (Map.mapKeys (+ 1) (Lobby.invites before)))
      Spec.assertEqWith s "each other seat's team" (fmap Link.team (places watched)) (fmap Link.team (places before))
      Spec.assertEqWith s "each other seat's name, the bot's too" (fmap (take 3 . drop 1 . Lobby.seatNames) [watched, back]) (replicate 2 (take 3 (drop 1 (Lobby.seatNames before))))
      Spec.assertBool s (take 1 (Lobby.seatNames watched) /= [mo]) "the bot does not take your name"
      Spec.assertEqWith s "back" (Lobby.hostSees back, Lobby.mine back, Lobby.theirs back, linksOf back, Lobby.yourName back) (Nothing, Lobby.mine before, Lobby.theirs before, linksOf before, mo)
      Spec.assertEqWith s "the seat on this screen a bot's still" (Lobby.locals back) Map.empty

    Spec.it s "waits on every invited player, then starts on a tap, the host having no Ready of its own" $ do
      let watched = Foldable.foldl' (flip tap) playing [Lobby.MkAdd Lobby.MkInvited, Lobby.MkAdd Lobby.MkInvited, Lobby.MkWatch True, Lobby.MkDrop 0]
          both = joined 1 (joined 0 watched)
          one = readying 0 True both
          every = readying 1 True one
      Spec.assertEqWith s "a tap" (fmap Lobby.startsOnTap [watched, both, one, every]) [False, False, False, True]
      Spec.assertEqWith s "never by itself" (fmap Lobby.starts [watched, both, one, every]) [False, False, False, False]
      Spec.assertEqWith s "the button" (fmap (has "disabled=\"\">Start game") [one, every], has ">Ready<" every) ([True, False], False)

    Spec.it s "offers no seat on this screen, and starts a game of bots alone" $ do
      let watched = tap (Lobby.MkWatch True) (tap (Lobby.MkAdd Lobby.MkBot) playing)
      Spec.assertEqWith s "offered while playing" (has "Yourself" playing) True
      Spec.assertEqWith s "not while watching" (fmap (\label -> has label watched) ["Yourself", "Player here"]) [False, False]
      Spec.assertEqWith s "nor taken" (Lobby.locals (tap (Lobby.MkAdd (Lobby.MkHere Link.MkYours)) watched)) Map.empty
      Spec.assertEqWith s "bots alone" (Lobby.startsOnTap watched, Map.keys (PlayOptions.bots (Lobby.playOptions (Lobby.bots watched) 2 Nothing Set.empty))) (True, [1, 2])
      Spec.assertEqWith s "one seat is no game to watch" (Lobby.startsOnTap (tap (Lobby.MkWatch True) playing)) False

    Spec.it s "tells every player that the host watches and at what level, a change clearing their Ready" $ do
      let watched = joined 0 (Foldable.foldl' (flip tap) playing [Lobby.MkAdd Lobby.MkInvited, Lobby.MkWatch True, Lobby.MkDrop 0])
          at = joined 0 (Foldable.foldl' (flip tap) playing [Lobby.MkAdd Lobby.MkInvited, Lobby.MkAdd Lobby.MkBot, Lobby.MkWatch True])
          told l = List.lookup (Text.pack "Host") (Lobby.told (Lobby.MkPlayer 1) l)
          ready' = readying 1 True at
          lower = Lobby.update Lobby.MkHostSees (Text.pack "public") ready'
      Spec.assertEqWith s "none while the host plays" (told (tap (Lobby.MkWatch False) watched)) Nothing
      Spec.assertEqWith s "told" (fmap told [at, lower]) (fmap (Just . Text.pack) ["Watching; sees: Everything", "Watching; sees: Public information"])
      Spec.assertEqWith s "ready, then not" (fmap (fmap Lobby.guestReady . Map.elems . Lobby.invites) [ready', lower]) [[True], [False]]

    Spec.it s "a game played on offers the same, the host's seat the default bot's and a seat on this screen too" $ do
      let three = Lobby.playingOnFrom (Link.playedOn (Replay.MkScenario (Text.pack "rules/601 cast")) 3 (PlayerId.MkPlayerId 1)) [Text.pack "Elves", Text.pack "Goblins", Text.pack "Merfolk"]
          here = Lobby.update (Lobby.MkFill 0) (Text.pack "here") three
          watched = tap (Lobby.MkWatch True) here
          game = Lobby.playedOn watched
      Spec.assertEqWith s "the host" (fmap Link.host game) (Just (Link.MkWatching Viewpoint.Everything))
      Spec.assertEqWith s "every seat a bot's" (fmap (\g -> fmap (Link.fillingAt g . PlayerId.MkPlayerId) [0, 1, 2]) game) (Just (replicate 3 Link.defaultFilling))
      Spec.assertEqWith s "no seat on this screen offered" (fmap (has "Player here") [three, watched]) [True, False]
      Spec.assertEqWith s "starts" (Lobby.startsOnTap watched) True
      Spec.assertEqWith s "back in the first seat" (fmap Link.host (Lobby.playedOn (tap (Lobby.MkWatch False) watched))) (Just (Link.MkPlaying (PlayerId.MkPlayerId 0)))

    Spec.it s "a Rematch of a game the host watched returns to watching it" $ do
      let back = Lobby.rematch (Just Viewpoint.EverySeat) ((a, Text.pack "list a") :| [(b, Text.pack "list b")]) (Map.singleton 1 4) Set.empty Set.empty Map.empty (0, Map.empty)
      Spec.assertEqWith s "watching" (Lobby.hostSees back, Lobby.mine back, Lobby.theirs back) (Just Viewpoint.EverySeat, Nothing, [Just a, Nothing])
      Spec.assertEqWith s "the invited seat" (linksOf back) (Map.singleton 1 4)

  Spec.describe s "playing on" $ do
    let three = Lobby.playingOnFrom (Link.playedOn (Replay.MkScenario (Text.pack "rules/601 cast")) 3 (PlayerId.MkPlayerId 0)) [Text.pack "Elves", Text.pack "Goblins", Text.pack "Merfolk"]
        at = fmap Lobby.begun . Lobby.playingOn
        filled n = fmap (\y -> Link.fillingAt y (PlayerId.MkPlayerId n)) . at
        set event value = Lobby.update event (Text.pack value)
        tapping label l = Html.search (\node -> Text.isPrefixOf (Text.pack "<button") (Html.toText node) && Html.spoken node == Text.pack label) (Lobby.view l) >>= \path -> Html.handler (Text.pack "click") path (Lobby.view l)
        changed prefix l = Html.search (Text.isPrefixOf (Text.pack prefix) . Html.toText) (Lobby.view l) >>= \path -> Html.handler (Text.pack "change") path (Lobby.view l)
        has text l = Text.isInfixOf (Text.pack text) (Html.toText (Lobby.view l))

    Spec.it s "seats as the replay does, each seat's deck fixed, no seat added or deck picked" $ do
      Spec.assertEqWith s "each seat and its deck" (fmap (\y -> has y three) ["Player 1", "Player 2", "Player 3", "Elves", "Goblins", "Merfolk"]) (replicate 6 True)
      Spec.assertEqWith s "no seat to add, no deck to pick" (fmap (\y -> has y three) ["Add a seat", "Deck for", "Remove"]) [False, False, False]
      let unchanged = Foldable.foldr (\(event, value) l -> set event value l) three [(Lobby.MkAdd Lobby.MkBot, ""), (Lobby.MkPick a, ""), (Lobby.MkDrop 0, ""), (Lobby.MkAnte, ""), (Lobby.MkVariant, "team-vs-team"), (Lobby.MkChoose (Lobby.MkTheirs 0), "")]
      Spec.assertEqWith s "a new game's events change nothing" unchanged three
      Spec.assertEqWith s "starts with no deck chosen" (Lobby.pressable three, tapping "Start game" three) (True, Just Lobby.MkStart)

    Spec.it s "takes its options from the replay, offering only the clock" $ do
      Spec.assertEqWith s "no option but the clock" (fmap (\y -> has y three) ["option-ante", "option-planechase", "option-archenemy", "option-variant"]) [False, False, False, False]
      Spec.assertEqWith s "the clock" (changed "<select class=\"deck-menu\" id=\"option-clock\"" three) (Just Lobby.MkClock)
      Spec.assertEqWith s "played with the clock chosen" (Link.minutes <$> Lobby.playedOn (set Lobby.MkClock "10" three)) (Just (Just 10))

    Spec.it s "fills each seat but the host's by a bot, a player here, the host too, or the goldfish" $ do
      let bot = Link.MkFilledByBot Difficulty.MkEasy Persona.MkAggro
          styled = set (Lobby.MkPersona 1) "aggro" (set (Lobby.MkDifficulty 1) "easy" three)
      Spec.assertEqWith s "the default bot" (filled 1 three, filled 2 three) (Just Link.defaultFilling, Just Link.defaultFilling)
      Spec.assertEqWith s "each menu" (fmap (\y -> changed y three) ["<select class=\"deck-menu\" id=\"play-on-1\"", "<select class=\"bot-difficulty deck-menu\" id=\"bot-difficulty-play-on-2\""]) [Just (Lobby.MkFill 1), Just (Lobby.MkDifficulty 2)]
      Spec.assertEqWith s "a bot's settings" (filled 1 styled) (Just bot)
      Spec.assertEqWith s "a bot chosen again keeps them" (filled 1 (set (Lobby.MkFill 1) "bot" styled)) (Just bot)
      Spec.assertEqWith s "each other kind" (fmap (\value -> filled 1 (set (Lobby.MkFill 1) value three)) ["here", "yours", "goldfish"]) (fmap Just [Link.MkFilledHere Link.MkHandedOver, Link.MkFilledHere Link.MkYours, Link.MkFilledByGoldfish])
      Spec.assertEqWith s "no bot menus for the goldfish" (has "bot-difficulty-play-on-1" (set (Lobby.MkFill 1) "goldfish" three)) False
      Spec.assertEqWith s "the host's seat, a seat past the last and a kind unknown, unfilled" (fmap (\l -> at l == at three) [set (Lobby.MkFill 0) "goldfish" three, set (Lobby.MkFill 3) "goldfish" three, set (Lobby.MkFill 1) "nobody" three]) [True, True, True]
      Spec.assertEqWith s "the host's seat has no menu" (has "id=\"play-on-0\"" three) False

    Spec.it s "lets the host take any seat, the seat left filled as that one was" $ do
      let goldfish = set (Lobby.MkFill 2) "goldfish" three
          moved = set (Lobby.MkTakeSeat 2) "" goldfish
      Spec.assertEqWith s "the way to take it" (tapping "Take Player 3" goldfish) (Just (Lobby.MkTakeSeat 2))
      Spec.assertEqWith s "the host's seat" (Link.host <$> at moved) (Just (Link.MkPlaying (PlayerId.MkPlayerId 2)))
      Spec.assertEqWith s "the seat left" (filled 0 moved) (Just Link.MkFilledByGoldfish)
      Spec.assertEqWith s "the seat taken holds no filling" (Map.member (PlayerId.MkPlayerId 2) . Link.fillings <$> at moved) (Just False)
      Spec.assertEqWith s "the host's own seat, and one past the last, not taken" (fmap (\place -> at (set (Lobby.MkTakeSeat place) "" goldfish) == at goldfish) [0, 3, -1]) [True, True, True]

    Spec.it s "asks at Start before abandoning a game paused" $ do
      let asked = Lobby.update Lobby.MkStart Text.empty three {Lobby.paused = True}
      Spec.assertEqWith s "asks" (Lobby.abandoning asked) (Just (Lobby.MkStart, Text.empty))
      Spec.assertEqWith s "abandoned, then started" (Lobby.abandoned asked) (Just (three, (Lobby.MkStart, Text.empty)))

    Spec.it s "asks before inviting a player to a seat, keeping the value chosen, and seats bots without asking" $ do
      let paused = three {Lobby.paused = True}
          asked = set (Lobby.MkFill 1) "invited" paused
      Spec.assertEqWith s "asks, the value kept" (Lobby.abandoning asked, Lobby.invites asked) (Just (Lobby.MkFill 1, Text.pack "invited"), Map.empty)
      Spec.assertEqWith s "abandoned, then invited" (fmap (\(l, (event, value)) -> Map.keys (Lobby.invites (Lobby.update event value l))) (Lobby.abandoned asked)) (Just [1])
      Spec.assertEqWith s "a goldfish not asked about" (Lobby.abandoning (set (Lobby.MkFill 1) "goldfish" paused)) Nothing

    Spec.it s "invites a player to a seat, its link its own, dropped once the seat is filled otherwise" $ do
      let invited = set (Lobby.MkFill 2) "invited" (set (Lobby.MkFill 1) "invited" three)
          again = set (Lobby.MkFill 1) "invited" (set (Lobby.MkFill 1) "bot" invited)
      Spec.assertEqWith s "the seat's filling" (filled 1 invited) (Just Link.MkFilledByInvite)
      Spec.assertEqWith s "each seat's invite, by its place at the table, a link each" (fmap Lobby.linkNumber (Lobby.invites invited)) (Map.fromList [(1, 0), (2, 1)])
      Spec.assertEqWith s "a bot again drops it, and an invite again takes a new link" (fmap Lobby.linkNumber (Lobby.invites again)) (Map.fromList [(1, 2), (2, 1)])
      let linkedTo = Lobby.linked (Lobby.MkPlayer 1) (\invite -> invite {Lobby.link = Just (Text.pack "https://example.com/#offer")}) invited
      Spec.assertEqWith s "the link and the reply code's box in the seat, the other's link still making" (fmap (\y -> has y linkedTo) ["invite-link-1", "id=\"invite-reply-1\"", "Making the link", "invite only friends"]) [True, True, True, True]
      Spec.assertEqWith s "the reply code typed" (Lobby.replyCode <$> Map.lookup 1 (Lobby.invites (set (Lobby.MkReplyCode (Lobby.MkPlayer 1)) "code" invited))) (Just (Text.pack "code"))
      Spec.assertEqWith s "an invited seat not taken, nor offered" (at (set (Lobby.MkTakeSeat 1) "" invited) == at invited, tapping "Take Player 2" invited, tapping "Take Player 3" (set (Lobby.MkFill 2) "bot" invited)) (True, Nothing, Just (Lobby.MkTakeSeat 2))
      Spec.assertEqWith s "each link naming the decks fixed" (Lobby.inviteStage invited (Lobby.MkPlayer 1), Lobby.inviteStage lobby (Lobby.MkPlayer 1)) (Route.MkSeated, Route.MkGathering)
      Spec.assertEqWith s "kept by a game played on again" (Map.keys . Lobby.invites <$> (Lobby.playingOnFrom <$> at invited <*> pure [Text.pack "Elves", Text.pack "Goblins", Text.pack "Merfolk"])) (Just [1, 2])

    Spec.it s "keeps no name a guest's hello or list sends, and deals their deck by their seat" $ do
      let line = Text.pack "{\"type\":\"hello\",\"build\":\"b\",\"name\":\"Secret Brew\",\"list\":\"Name: Secret Brew\\n20 Forest\\n\"}"
          connected = Lobby.linked (Lobby.MkPlayer 0) (\invite -> invite {Lobby.connected = True}) (Lobby.update (Lobby.MkAdd Lobby.MkInvited) Text.empty (Lobby.update (Lobby.MkPick a) Text.empty (Lobby.withDecks (Seq.fromList [a]) Map.empty Map.empty Lobby.new)))
          heard = either (const connected) (\told -> Lobby.heard (Lobby.MkPlayer 0) told connected) (Link.decode (Text.pack "b") line)
          secret = Text.isInfixOf (Text.pack "Secret")
      Spec.assertEqWith s "the list heard" (Lobby.guestDeck =<< Map.lookup 0 (Lobby.invites heard)) (Just (Text.pack "20 Forest\n"))
      Spec.assertBool s (not (Foldable.any secret [Text.pack (show heard), Html.toText (Lobby.view heard), Text.pack (show (Lobby.placesFor (const Set.empty) (const Set.empty) (Just 0) heard))])) "the name nowhere"
      Spec.assertBool s (Text.isInfixOf (Text.pack "<span class=\"seat-deck-name\">Player 2's deck</span>") (Html.toText (Lobby.view heard))) "the seat card naming it by the seat"
      let lucas = either (const connected) (\told -> Lobby.heard (Lobby.MkPlayer 0) told connected) (Link.decode (Text.pack "b") (Text.Extra.replace ('S' :| "ecret Brew") (Text.pack "Lucas") line))
      Spec.assertBool s (Text.isInfixOf (Text.pack "<span class=\"seat-deck-name\">Lucas's deck</span>") (Html.toText (Lobby.view lucas))) "by the seat's name"
      Spec.assertEqWith s "dealt by the seat" (Lobby.guestSeat (PlayerId.MkPlayerId 1) (Text.pack "20 Forest\n")) (Text.pack "Player 2's deck", Text.pack "Name: Player 2's deck\n20 Forest\n")

    Spec.it s "starts once every player invited is connected and ready, waiting on no deck of theirs" $ do
      let invited = set (Lobby.MkFill 1) "invited" three
          joined = Lobby.linked (Lobby.MkPlayer 1) (\invite -> invite {Lobby.connected = True}) invited
          readied = readying 1 True joined
      Spec.assertEqWith s "Ready, not Start" (tapping "Ready" invited, tapping "Start game" invited) (Just Lobby.MkReady, Nothing)
      Spec.assertEqWith s "waits on the connection, then the player being ready" (Lobby.waiting invited, Lobby.waiting joined) (Just "Player 2 is still to connect.", Just "Player 2 is not ready yet.")
      Spec.assertEqWith s "the players invited ready, with no deck sent" (Lobby.guestsReady readied, Lobby.starts readied) (True, False)
      Spec.assertEqWith s "starts once you are ready too" (Lobby.starts (set Lobby.MkReady "" readied)) True
      Spec.assertEqWith s "a deck sent is ignored" (Lobby.heard (Lobby.MkPlayer 1) (Link.MkHello Nothing (Just (Text.pack "20 Forest"))) readied) readied

    Spec.it s "shows a player invited the seats, their own as You, and the clock alone" $ do
      let invited = set (Lobby.MkFill 2) "invited" (set (Lobby.MkFill 1) "here" (set Lobby.MkClock "10" three))
          joined = readying 2 True (Lobby.linked (Lobby.MkPlayer 2) (\invite -> invite {Lobby.connected = True}) invited)
          seats = Lobby.placesFor (const Set.empty) (const Set.empty) (Just 2) joined
      Spec.assertEqWith s "each seat" (zipWith (\label p -> (label, Link.deck p, Link.ready p, Link.bot p)) (Link.placeLabels seats) seats) [(Text.pack "Player 1", Link.MkChosen, Just False, False), (Text.pack "Player 2", Link.MkChosen, Nothing, False), (Text.pack "You", Link.MkChosen, Just True, False)]
      Spec.assertEqWith s "a bot's seat" (fmap Link.bot (Lobby.placesFor (const Set.empty) (const Set.empty) (Just 2) (set (Lobby.MkFill 1) "goldfish" joined))) [False, True, False]
      Spec.assertEqWith s "the clock alone" (Lobby.told (Lobby.MkPlayer 0) joined) [(Text.pack "Clock", Text.pack "10 minutes")]

    Spec.describe s "names" $ do
      let name place = set (Lobby.MkName place)
          listed = Just . Name.MkListed . Text.pack
          typedName = Just . Name.MkTyped . Text.pack
          drawn = Identity.runIdentity . Lobby.botsNamed (const (Identity.Identity 0))
          four = fmap Text.pack ["Elves", "Goblins", "Merfolk", "Saprolings"]
          -- The host at the second seat, the third played here, the fourth
          -- the goldfish's, the first a bot's.
          hosted = set (Lobby.MkFill 3) "goldfish" (set (Lobby.MkFill 2) "here" (Lobby.playingOnFrom (Link.playedOn (Replay.MkScenario (Text.pack "rules/601 cast")) 3 (PlayerId.MkPlayerId 1)) four))
          named = name 3 "Wes" (name 2 "Jo" (name 1 "Maya" (name 0 "Ben" hosted)))

      Spec.it s "names the host's seat, wherever it sits, and each played here, never a bot's or an invited player's" $ do
        Spec.assertEqWith s "the host's place" (Lobby.yourPlace hosted, Lobby.yourPlace three) (Just 1, Just 0)
        Spec.assertEqWith s "named" (Lobby.seatNames named) [Nothing, listed "Maya", typedName "Jo", Nothing]
        Spec.assertEqWith s "labelled, an unnamed seat by its number" (Lobby.seatLabels named) (fmap Text.pack ["Player 1", "Maya", "Jo", "Player 4"])
        Spec.assertEqWith s "an invited seat unnamed" (Lobby.seatNames (name 0 "Ben" (set (Lobby.MkFill 0) "invited" named))) [Nothing, listed "Maya", typedName "Jo", Nothing]
        Spec.assertEqWith s "a field for each seat named here" (fmap (\y -> has y named) ["id=\"seat-name-0\"", "id=\"seat-name-1\"", "id=\"seat-name-2\"", "id=\"seat-name-3\""]) [False, True, True, False]
        Spec.assertEqWith s "the field" (changed "<select class=\"seat-name-menu\" id=\"seat-name-2\"" named, changed "<input class=\"seat-name-input\" id=\"seat-name-2-typed\"" named) (Just (Lobby.MkName 2), Just (Lobby.MkName 2))
        Spec.assertEqWith s "the seat by its name, its avatar its initial" (fmap (\y -> has y named) ["<strong class=\"seat-name\">Maya</strong>", "<span class=\"avatar\">M</span>", "<strong class=\"seat-name\">Jo</strong>", "aria-label=\"Take Jo\""]) [True, True, True, True]

      Spec.it s "draws each bot and the goldfish a listed name no other seat holds, once" $ do
        let bots = drawn named
        Spec.assertEqWith s "the bot's and the goldfish's" (Lobby.seatNames bots) [listed "Aaron", listed "Maya", typedName "Jo", listed "Ben"]
        Spec.assertEqWith s "kept" (Lobby.seatNames (Identity.runIdentity (Lobby.botsNamed (const (Identity.Identity 5)) bots))) (Lobby.seatNames bots)
        Spec.assertEqWith s "none for the host or a seat played here" (Lobby.seatNames (drawn hosted)) [listed "Aaron", Nothing, Nothing, listed "Ben"]

      Spec.it s "moves a name with the host taking a seat, the one there moving to the seat left" $ do
        let bots = drawn (name 0 "Maya" three)
            moved = set (Lobby.MkTakeSeat 2) "" bots
        Spec.assertEqWith s "drawn" (Lobby.seatNames bots) [listed "Maya", listed "Aaron", listed "Ben"]
        Spec.assertEqWith s "moved" (Lobby.yourPlace moved, Lobby.seatNames moved) (Just 2, [listed "Ben", listed "Aaron", listed "Maya"])
        Spec.assertEqWith s "the host's name still the host's to change" (Lobby.seatNames (name 2 "Zoe" moved)) [listed "Ben", listed "Aaron", listed "Zoe"]

      Spec.it s "drops a seat's name when its filling changes kind, keeping it through a bot's settings" $ do
        let bots = drawn named
        Spec.assertEqWith s "a bot's settings" (Lobby.seatNames (set (Lobby.MkDifficulty 0) "easy" bots)) (Lobby.seatNames bots)
        Spec.assertEqWith s "a bot played here instead" (Lobby.seatNames (set (Lobby.MkFill 0) "here" bots)) [Nothing, listed "Maya", typedName "Jo", listed "Ben"]
        Spec.assertEqWith s "a seat played here, the goldfish's" (Lobby.seatNames (set (Lobby.MkFill 2) "goldfish" bots)) [listed "Aaron", listed "Maya", Nothing, listed "Ben"]
        Spec.assertEqWith s "the goldfish's, invited" (Lobby.seatNames (set (Lobby.MkFill 3) "invited" bots)) [listed "Aaron", listed "Maya", typedName "Jo", Nothing]
        Spec.assertEqWith s "a bot's again draws afresh" (Lobby.seatNames (drawn (set (Lobby.MkFill 2) "bot" bots))) [listed "Aaron", listed "Maya", listed "Chloe", listed "Ben"]

      Spec.it s "tells an invited player listed names only, their own marked, and shows the host theirs" $ do
        let invited = Lobby.linked (Lobby.MkPlayer 3) (\invite -> invite {Lobby.connected = True}) (set (Lobby.MkFill 3) "invited" named)
            heard = Lobby.heard (Lobby.MkPlayer 3) (Link.MkHello (Just (Text.pack "Zoe")) Nothing) (drawn invited)
            told = Lobby.placesFor (const Set.empty) (const Set.empty) (Just 3) heard
        Spec.assertEqWith s "names sent" (fmap Link.who told) [Just (Text.pack "Aaron"), Just (Text.pack "Maya"), Nothing, Just (Text.pack "Zoe")]
        Spec.assertEqWith s "as they are shown it" (Link.placeLabels told) (fmap Text.pack ["Aaron", "Maya", "Player 3", "You"])
        Spec.assertEqWith s "as the host is" (Lobby.seatLabels heard) (fmap Text.pack ["Aaron", "Maya", "Jo", "Zoe"])
        Spec.assertEqWith s "their avatar and who is waited on" (has "<span class=\"avatar\">Z</span>" heard, Lobby.waiting heard) (True, Just "Zoe is not ready yet.")

      Spec.it s "plays the game with the names, and a game played on again names its seats so, typed names on an invited seat dropped" $ do
        let invited = Lobby.heard (Lobby.MkPlayer 3) (Link.MkHello (Just (Text.pack "Zoe")) Nothing) (drawn (set (Lobby.MkFill 3) "invited" named))
            played = Lobby.playedOn invited
            again = Lobby.playingOnFrom <$> played <*> pure four
        Spec.assertEqWith s "played with" (Link.seatNames <$> played) (Just [listed "Aaron", listed "Maya", typedName "Jo", listed "Zoe"])
        Spec.assertEqWith s "again" (Lobby.seatNames <$> again) (Just [listed "Aaron", listed "Maya", typedName "Jo", listed "Zoe"])
        Spec.assertEqWith s "a guest's name only listed" (Lobby.seatNames <$> (Lobby.playingOnFrom <$> fmap (\game -> game {Link.seatNames = [Nothing, Nothing, Nothing, typedName "Zed"]}) played <*> pure four)) (Just [Nothing, Nothing, Nothing, Nothing])

  Spec.describe s "edit" $ do
    Spec.it s "offers Edit under a saved deck shown" $ do
      let page = Lobby.view (previewing (Map.singleton saved []) flaggedMine)
      Spec.assertEq s (Html.labelled (Text.pack "button") (Text.pack "Edit") page >>= \path -> Html.handler (Text.pack "click") path page) (Just (Lobby.MkEdit saved))

    Spec.it s "offers Edit a copy under a precon shown" $ do
      let page = Lobby.view (previewing (Map.singleton a []) (Lobby.update (Lobby.MkPick a) Text.empty lobby))
      Spec.assertEq s (Html.labelled (Text.pack "button") (Text.pack "Edit a copy") page >>= \path -> Html.handler (Text.pack "click") path page) (Just (Lobby.MkEdit a))

  Spec.describe s "import" $ do
    Spec.it s "keeps what is typed into the panel" $ do
      let opened = Lobby.update (Lobby.MkBrowse DeckBrowser.MkOpenImport) Text.empty lobby
          typed = Lobby.update (Lobby.MkBrowse DeckBrowser.MkImportText) (Text.pack "4 Forest") (Lobby.update (Lobby.MkBrowse DeckBrowser.MkImportName) (Text.pack "Mine") opened)
      Spec.assertEqWith s "typed" (fmap (\i -> (DeckBrowser.importName i, DeckBrowser.importText i)) (DeckBrowser.importing (Lobby.browser typed))) (Just (Text.pack "Mine", Text.pack "4 Forest"))
      Spec.assertEqWith s "closed" (DeckBrowser.importing (Lobby.browser (Lobby.update (Lobby.MkBrowse DeckBrowser.MkCloseImport) Text.empty typed))) Nothing

    Spec.it s "gives an imported deck to the seat chosen for, shows the saved decks and closes the panel" $ do
      let opened = Lobby.withDecks (Seq.fromList [a, saved]) Map.empty Map.empty (Lobby.update (Lobby.MkBrowse DeckBrowser.MkOpenImport) Text.empty lobby)
          done = Lobby.imported saved opened
          forBot = Lobby.imported saved (Lobby.update (Lobby.MkChoose (Lobby.MkTheirs 0)) Text.empty opened)
      Spec.assertEqWith s "yours" (Lobby.mine done, Lobby.choosing done) (Just saved, Lobby.MkMine)
      Spec.assertEqWith s "the bot's" (Lobby.mine forBot, Lobby.theirs forBot, Lobby.choosing forBot) (Nothing, [Just saved], Lobby.MkTheirs 0)
      Spec.assertEqWith s "shelf" (DeckBrowser.shelf (Lobby.browser done)) DeckBrowser.MkSaved
      Spec.assertEqWith s "closed" (DeckBrowser.importing (Lobby.browser done)) Nothing

    Spec.it s "empties every seat a deleted deck held" $ do
      let holding = Lobby.update (Lobby.MkChoose Lobby.MkMine) Text.empty (Lobby.update (Lobby.MkAdd Lobby.MkBot) Text.empty (Lobby.withDecks (Seq.fromList [a, saved]) Map.empty Map.empty Lobby.new))
          seated = Lobby.update (Lobby.MkPick saved) Text.empty . Lobby.update (Lobby.MkChoose (Lobby.MkTheirs 0)) Text.empty $ Lobby.update (Lobby.MkPick saved) Text.empty holding
          gone = Lobby.deleted saved seated
      Spec.assertEqWith s "seats" (Lobby.mine gone, Lobby.theirs gone) (Nothing, [Nothing])
      Spec.assertEqWith s "decks" (Lobby.decks gone) (Seq.singleton a)

    Spec.it s "plays every deck but a set's whole card list, a saved deck named All included" $ do
      Spec.assertEqWith s "a set's list" (Lobby.playable (Text.pack "sets/m12/all")) False
      Spec.assertEqWith s "a set's deck" (Lobby.playable b) True
      Spec.assertEqWith s "saved" (Lobby.playable (Text.pack "saved/all")) True

    Spec.it s "seats an imported deck on yours where the bot chosen for may not play it" $ do
      let opened = Lobby.update (Lobby.MkBrowse DeckBrowser.MkOpenImport) Text.empty . Lobby.update (Lobby.MkAdd Lobby.MkBot) Text.empty . Lobby.update (Lobby.MkPick c) Text.empty $ Lobby.withDecks (Seq.fromList [a, c, saved]) (Map.singleton c (Text.pack "commander")) Map.empty Lobby.new
          done = Lobby.imported saved opened
      Spec.assertEq s (Lobby.mine done, Lobby.theirs done, Lobby.choosing done) (Just saved, [Nothing], Lobby.MkMine)

    Spec.it s "shows each problem with the deck imported" $ do
      let failed = Lobby.browsed (\b' -> b' {DeckBrowser.importing = Just (DeckBrowser.MkImport (Text.pack "x") (Text.pack "1 Nope") [Text.pack "pasted: no card is named Nope"] False)}) lobby
      Spec.assertBool s (Text.isInfixOf (Text.pack "no card is named Nope") (Html.toText (Lobby.view failed))) "problem"

    Spec.it s "keeps the panel's fields, and the filter's, when a deck's list appears above them" $ do
      let opened = Lobby.update (Lobby.MkBrowse DeckBrowser.MkOpenImport) Text.empty (Lobby.update (Lobby.MkPick a) Text.empty lobby)
          shown = previewing (Map.fromList [(a, [])]) opened
          rebuilt = Foldable.toList (Diff.diff (Lobby.view opened) (Lobby.view shown)) >>= rebuilds
      Spec.assertBool s (Foldable.all (\y -> Foldable.notElem y rebuilt) [Text.pack "import-text", Text.pack "import-name", Text.pack "deck-search"]) (show rebuilt)

    Spec.it s "keeps the filter's field when the panel opens above it" $ do
      let rebuilt = Foldable.toList (Diff.diff (Lobby.view lobby) (Lobby.view (Lobby.update (Lobby.MkBrowse DeckBrowser.MkOpenImport) Text.empty lobby))) >>= rebuilds
      Spec.assertBool s (Foldable.notElem (Text.pack "deck-search") rebuilt) (show rebuilt)

    Spec.it s "offers a saved deck chosen as yours for export and deletion, and no other" $ do
      let holding = Lobby.withDecks (Seq.fromList [a, saved]) Map.empty Map.empty Lobby.new
          page deck = Html.toText (Lobby.view (previewing (Map.fromList [(deck, [])]) (Lobby.update (Lobby.MkPick deck) Text.empty holding)))
      Spec.assertBool s (Text.isInfixOf (Text.pack "Delete") (page saved)) "saved"
      Spec.assertBool s (not (Text.isInfixOf (Text.pack "Delete") (page a))) "shipped"

  Spec.describe s "opponents" $ do
    Spec.it s "offers the bot the decks under your deck's format" $ do
      Spec.assertEq s (Lobby.opponents (Lobby.update (Lobby.MkPick c) Text.empty lobby)) (Seq.fromList [c, d])
      Spec.assertEq s (Lobby.opponents (Lobby.update (Lobby.MkPick a) Text.empty lobby)) (Seq.fromList [a, b])

  Spec.describe s "rematch" $ do
    Spec.it s "returns to the decks played, the invited slot still connected, and nobody ready" $ do
      let back = Lobby.rematch Nothing ((a, Text.pack "list a") :| [(b, Text.pack "list b"), (c, Text.pack "list c")]) (Map.singleton 1 5) Set.empty Set.empty Map.empty (0, Map.empty)
      Spec.assertEq s (Lobby.mine back, Lobby.theirs back) (Just a, [Just b, Nothing])
      Spec.assertEq s (Map.toList (fmap (\i -> (Lobby.linkNumber i, Lobby.connected i, Lobby.guestDeck i, Lobby.guestReady i)) (Lobby.invites back))) [(1, (5, True, Just (Text.pack "list c"), False))]
      Spec.assertEqWith s "a new invite takes a link number of its own" (fmap Lobby.linkNumber (Map.lookup 2 (Lobby.invites (Lobby.update (Lobby.MkAdd Lobby.MkInvited) Text.empty back)))) (Just 6)
      Spec.assertBool s (not (Lobby.ready back) && not (Lobby.starts back)) "nobody ready"
      Spec.assertBool s (Lobby.starts (readying 1 True (Lobby.update Lobby.MkReady Text.empty back))) "starts once both are ready"

    Spec.it s "seats a bot with a random deck, in place of the invite, where one took over a player's seat" $ do
      let back = Lobby.rematch Nothing ((a, Text.pack "list a") :| [(b, Text.pack "list b"), (c, Text.pack "list c")]) (Map.fromList [(0, 3), (1, 5)]) (Set.singleton 1) Set.empty Map.empty (0, Map.empty)
      Spec.assertEqWith s "no deck held, the player's unnamed here" (Lobby.theirs back) [Nothing, Nothing]
      Spec.assertEqWith s "the other's invite" (Map.keys (Lobby.invites back)) [0]
      Spec.assertEqWith s "the default bot's" (Lobby.botAt 1 (Lobby.bots back)) BotSettings.defaultBot
      Spec.assertEqWith s "a new invite takes a link number the closed one never had" (fmap Lobby.linkNumber (Map.lookup 2 (Lobby.invites (Lobby.update (Lobby.MkAdd Lobby.MkInvited) Text.empty back)))) (Just 6)

    Spec.it s "returns a player on this screen to their slot and their deck" $ do
      let back = Lobby.rematch Nothing ((a, Text.pack "list a") :| [(b, Text.pack "list b"), (c, Text.pack "list c")]) (Map.singleton 1 1) Set.empty Set.empty (Map.fromList [(0, Link.MkYours), (1, Link.MkHandedOver)]) (0, Map.empty)
      Spec.assertEq s (Lobby.theirs back, Lobby.locals back, Map.keys (Lobby.invites back)) ([Just b, Nothing], Map.singleton 0 Link.MkYours, [1])

  Spec.describe s "withDecks" $ do
    Spec.it s "keeps what was picked and typed" $ do
      let early = Lobby.browsed (\b' -> b' {DeckBrowser.search = Text.pack "web"}) (Lobby.update (Lobby.MkPick a) Text.empty lobby)
          later = Lobby.withDecks (Seq.fromList [a, b]) Map.empty Map.empty early
      Spec.assertEqWith s "mine" (Lobby.mine later) (Just a)
      Spec.assertEqWith s "search" (DeckBrowser.search (Lobby.browser later)) (Text.pack "web")
      Spec.assertEqWith s "read" (DeckBrowser.reading (Lobby.browser later)) False

  Spec.describe s "view" $ do
    Spec.it s "draws a page of the precons, not every one, and a page more on a tap" $ do
      let many = Lobby.withDecks (Seq.fromList (fmap (\i -> Text.pack ("sets/por/demo-" <> show i)) [1 .. 400 :: Int])) Map.empty Map.empty Lobby.new
          drawn = Text.count (Text.pack "class=\"deck-name\"") . Html.toText . Lobby.view
      Spec.assertEqWith s "first" (drawn many) DeckBrowser.page
      Spec.assertEqWith s "more" (drawn (Lobby.update (Lobby.MkBrowse DeckBrowser.MkMore) Text.empty many)) (2 * DeckBrowser.page)

    Spec.it s "lists the decks matching the filter, each badged with its set" $ do
      let page = Html.toText . Lobby.view $ Lobby.browsed (\b' -> b' {DeckBrowser.search = Text.pack "WEB"}) lobby
      Spec.assertBool s (Text.isInfixOf (Text.pack "<span class=\"set-badge\">M12</span>") page) "badge"
      Spec.assertBool s (not (Text.isInfixOf (Text.pack "<h2>M12</h2>") page)) "no heading"
      Spec.assertBool s (Text.isInfixOf (Text.pack "Entangling Webs") page) "match"
      Spec.assertBool s (not $ Text.isInfixOf (Text.pack "Demo A") page) "filtered out"

    Spec.it s "lists only the decks the bot may play while choosing its deck" $ do
      let page = Html.toText . Lobby.view . Lobby.update (Lobby.MkChoose (Lobby.MkTheirs 0)) Text.empty $ Lobby.update (Lobby.MkPick c) Text.empty lobby
      Spec.assertBool s (Text.isInfixOf (Text.pack "Wretched Ranks") page) "your format"
      Spec.assertBool s (not $ Text.isInfixOf (Text.pack "Entangling Webs") page) "another format"

    Spec.it s "heads the decks with the seat chosen for, and marks that seat alone" $ do
      let forBot = Lobby.update (Lobby.MkChoose (Lobby.MkTheirs 0)) Text.empty lobby
          marked page = fmap Html.content (filter pressed (seatPicks page))
      Spec.assertEqWith s "yours" (marked (Lobby.view lobby)) [Text.pack "YYouChoosing a deckNo deck yetChoose one to start"]
      Spec.assertEqWith s "the bot's" (marked (Lobby.view forBot)) [Text.pack "Player 2BotChoosing a deckRandom deckDrawn when the game starts"]
      Spec.assertBool s (Text.isInfixOf (Text.pack "<h2>Deck for Player 2</h2>") (Html.toText (Lobby.view forBot))) "heading"
      Spec.assertEqWith s "once yours is chosen" (marked (Lobby.view (Lobby.update (Lobby.MkPick a) Text.empty lobby))) [Text.pack "YYouDemo APOR"]

    Spec.it s "shows a deck's list to copy only under that deck" $ do
      let holding = Lobby.update (Lobby.MkChoose Lobby.MkMine) Text.empty (Lobby.update (Lobby.MkAdd Lobby.MkBot) Text.empty (Lobby.withDecks (Seq.fromList [a, saved]) Map.empty Map.empty Lobby.new))
          exported = Lobby.browsed (\b' -> b' {DeckBrowser.exporting = Just (saved, Text.pack "4 Exported Card"), DeckBrowser.previews = Map.fromList [(saved, []), (a, [])]}) (Lobby.update (Lobby.MkPick saved) Text.empty holding)
          elsewhere = Lobby.update (Lobby.MkPick a) Text.empty . Lobby.update (Lobby.MkChoose (Lobby.MkTheirs 0)) Text.empty $ exported
      Spec.assertBool s (Text.isInfixOf (Text.pack "4 Exported Card") (Html.toText (Lobby.view exported))) "its own"
      Spec.assertBool s (not (Text.isInfixOf (Text.pack "4 Exported Card") (Html.toText (Lobby.view elsewhere)))) "not the bot's"

    Spec.it s "gives an invited seat's link a Copy button naming its box" $ do
      let offered = Lobby.linked (Lobby.MkPlayer 0) (\invite -> invite {Lobby.link = Just (Text.pack "https://parun.example/#xyz")}) (Lobby.update (Lobby.MkAdd Lobby.MkInvited) Text.empty flaggedMine)
          shown = Html.toText (Lobby.view offered)
      Spec.assertBool s (Foldable.all ((\y -> Text.isInfixOf y shown) . Text.pack) ["id=\"invite-link-0\"", "data-copy=\"invite-link-0\""]) "the box and its button"

    Spec.it s "keeps Ready off, with players invited, while your deck breaks its format" $ do
      let invited = Lobby.linked (Lobby.MkPlayer 0) (\invite -> invite {Lobby.connected = True}) (Lobby.update (Lobby.MkAdd Lobby.MkInvited) Text.empty flaggedMine)
          fixed = Lobby.browsed (\b' -> b' {DeckBrowser.illegal = Map.empty}) invited
      Spec.assertEqWith s "flagged" (Lobby.pressable invited, Lobby.waiting invited) (False, Just "Your deck breaks its format:")
      Spec.assertEqWith s "only the guest awaited" (Lobby.pressable fixed, Lobby.waiting fixed) (True, Just "Player 2 is choosing a deck.")
      Spec.assertBool s (Text.isInfixOf (Text.pack "disabled=\"\">Ready") (Html.toText (Lobby.view invited))) "drawn disabled"

    Spec.it s "calls Ready Start game once every player invited is ready, since it starts the game" $ do
      let invited = Lobby.browsed (\b' -> b' {DeckBrowser.illegal = Map.empty}) (Lobby.update (Lobby.MkAdd Lobby.MkInvited) Text.empty flaggedMine)
          guest ready' = readying 0 ready' (Lobby.linked (Lobby.MkPlayer 0) (\invite -> invite {Lobby.connected = True, Lobby.guestDeck = Just (Text.pack "list c")}) invited)
          label lobby' = fmap Html.content (filter (\button -> propertyOf "class" button == Just (Text.pack "primary start ready")) (Html.elements (Text.pack "button") (Lobby.view lobby')))
      Spec.assertEqWith s "the guest not ready" (label (guest False)) [Text.pack "Ready"]
      Spec.assertEqWith s "the guest ready" (label (guest True)) [Text.pack "Start game"]

    Spec.it s "names a deck's format" $ do
      Spec.assertBool s (Text.isInfixOf (Text.pack "Commander") . Html.toText $ Lobby.view lobby) "format"

    Spec.it s "disables Start, saying why, until every seat is ready" $ do
      let state held = (Text.isInfixOf (Text.pack "disabled=\"\">Start game") (Html.toText (Lobby.view held)), Lobby.waiting held)
          picked = Lobby.update (Lobby.MkPick a) Text.empty lobby
      Spec.assertEqWith s "reading" (state Lobby.new) (True, Just "Reading the decks\x2026")
      Spec.assertEqWith s "no deck" (state lobby) (True, Just "Choose your deck to start.")
      Spec.assertEqWith s "ready" (state picked) (False, Nothing)
      Spec.assertBool s (Text.isInfixOf (Text.pack "Choose your deck to start.") (Html.toText (Lobby.view lobby))) "the reason said"
      Spec.assertBool s (Text.isInfixOf (Text.pack "Every seat has a deck. Ready to start.") (Html.toText (Lobby.view picked))) "ready said"
      Spec.assertEqWith s "alone" (state (Lobby.update (Lobby.MkPick a) Text.empty alone)) (False, Nothing)
      Spec.assertBool s (Text.isInfixOf (Text.pack "Just you: a goldfish game. Ready to start.") (Html.toText (Lobby.view (Lobby.update (Lobby.MkPick a) Text.empty alone)))) "alone said"

    Spec.it s "names each seat as the game will, a bot's marked as one" $ do
      let two = Lobby.update (Lobby.MkAdd (Lobby.MkHere Link.MkHandedOver)) Text.empty (Lobby.update (Lobby.MkAdd Lobby.MkBot) Text.empty lobby)
          page = Html.toText (Lobby.view two)
          name who = Text.pack ("<strong class=\"seat-name\">" <> who <> "</strong>")
          bot = Text.pack "<span class=\"chip bot\">Bot</span>"
      Spec.assertEqWith s "by seat" (fmap ((\y -> Text.isInfixOf y page) . name) ["You", "Player 2", "Player 3", "Player 4"]) [True, True, True, True]
      Spec.assertEqWith s "the bots alone marked" (Text.count bot page, Text.isInfixOf (name "Player 2" <> bot) page, Text.isInfixOf (name "Player 3" <> bot) page) (2, True, True)
      Spec.assertEqWith s "the guest is shown the same" ((\ps -> zip (Link.placeLabels ps) (fmap Link.bot ps)) (Lobby.placesFor (const Set.empty) (const Set.empty) (Just 2) (Lobby.update (Lobby.MkAdd Lobby.MkInvited) Text.empty (Lobby.update (Lobby.MkAdd (Lobby.MkHere Link.MkHandedOver)) Text.empty lobby)))) [(Text.pack "Player 1", False), (Text.pack "Player 2", True), (Text.pack "Player 3", False), (Text.pack "You", False)]

    Spec.it s "says the decks are being read until they are" $ do
      let page = Html.toText (Lobby.view Lobby.new)
      Spec.assertBool s (Text.isInfixOf (Text.pack "Reading the decks") page) "reading"
      Spec.assertBool s (not (Text.isInfixOf (Text.pack "No deck matches") page)) "no empty match"

    Spec.it s "says why the decks did not load in place of reading them" $ do
      let page = Html.toText (Lobby.view (Lobby.browsed (\b' -> b' {DeckBrowser.problem = Just (Text.pack "Reload to try again.")}) Lobby.new))
      Spec.assertBool s (Text.isInfixOf (Text.pack "role=\"alert\">Reload to try again.") page) "problem"
      Spec.assertBool s (not (Text.isInfixOf (Text.pack "<p class=\"empty\">Reading the decks") page)) "not reading"

    Spec.it s "sends a deck's name when it is tapped" $ do
      let page = Lobby.view lobby
      Spec.assertEq s (Html.search (tileOf (Text.pack "Entangling Webs")) page >>= \path -> Html.handler (Text.pack "click") path page) . Just $ Lobby.MkPick b

    Spec.it s "puts My decks first, as the Decks screen does" $ do
      let tabs :: [Text.Text]
          tabs = Text.Extra.splitOn ('r' :| "ole=\"tab\"") (Html.toText (Lobby.view lobby))
      Spec.assertEq s (fmap (Text.isInfixOf (Text.pack "My decks")) (drop 1 tabs)) [True, False]

    Spec.it s "draws a deck's curve on its tile once read" $ do
      let page = Html.toText (Lobby.view (Lobby.browsed (\b' -> b' {DeckBrowser.curves = Map.singleton b [0, 4, 8, 6, 2, 0, 1]}) lobby))
      Spec.assertBool s (Text.isInfixOf (Text.pack "class=\"curve spark\" aria-hidden=\"true\"><span class=\"bar\" title=\"0 at mana value 0\"") page && Text.isInfixOf (Text.pack "title=\"8 at mana value 2\"") page) "curve"

    Spec.it s "details the chosen deck: its kinds of card and its curve" $ do
      let lines' = [DeckBrowser.MkLine 4 (CardName.MkCardName (Text.pack "Shock")) Nothing 1 DeckBrowser.MkSpell, DeckBrowser.MkLine 2 (CardName.MkCardName (Text.pack "Bears")) Nothing 2 DeckBrowser.MkCreature, DeckBrowser.MkLine 17 (CardName.MkCardName (Text.pack "Mountain")) Nothing 0 DeckBrowser.MkLand]
          page = Html.toText (Lobby.view (previewing (Map.singleton a lines') (Lobby.update (Lobby.MkPick a) Text.empty lobby)))
      Spec.assertEqWith s "curve" (DeckBrowser.curveOf lines') [0, 4, 2, 0, 0, 0, 0]
      Spec.assertBool s (Text.isInfixOf (Text.pack "<dt>Creatures</dt><dd class=\"muted\">2</dd>") page && Text.isInfixOf (Text.pack "<dt>Lands</dt><dd class=\"muted\">17</dd>") page) "kinds"
      Spec.assertBool s (Text.isInfixOf (Text.pack "See all 23 cards") page) "list"

    Spec.it s "counts a deck's main deck alone, its sideboard said apart" $ do
      let lines' = [DeckBrowser.MkLine 4 (CardName.MkCardName (Text.pack "Shock")) Nothing 1 DeckBrowser.MkSpell, DeckBrowser.MkLine 20 (CardName.MkCardName (Text.pack "Mountain")) Nothing 0 DeckBrowser.MkLand, DeckBrowser.MkLine 2 (CardName.MkCardName (Text.pack "Naturalize")) Nothing 2 (DeckBrowser.MkBeside DeckList.Side)]
          page = Html.toText (Lobby.view (previewing (Map.singleton a lines') (Lobby.update (Lobby.MkPick a) Text.empty lobby)))
      Spec.assertEqWith s "curve" (DeckBrowser.curveOf lines') [0, 4, 0, 0, 0, 0, 0]
      Spec.assertBool s (Text.isInfixOf (Text.pack "<dt>Other spells</dt><dd class=\"muted\">4</dd>") page) "kinds"
      Spec.assertBool s (Text.isInfixOf (Text.pack "See all 24 cards, and the sideboard\x2019s 2") page) "summary"
      Spec.assertBool s (Text.isInfixOf (Text.pack "<h3>Sideboard \x00b7 2</h3>") page) "section"

a :: Text.Text
a = Text.pack "sets/por/demo-a"

b :: Text.Text
b = Text.pack "sets/m12/entangling-webs"

c :: Text.Text
c = Text.pack "sets/fdc/calling-all-angels"

d :: Text.Text
d = Text.pack "sets/fdc/wretched-ranks"

saved :: Text.Text
saved = Text.pack "saved/my-deck"

-- | Your deck a saved one the check flagged.
flaggedMine :: Lobby.Lobby
flaggedMine = Lobby.browsed (\b' -> b' {DeckBrowser.illegal = Map.singleton saved [Text.pack "43 cards in the deck, fewer than 60"]}) (Lobby.update (Lobby.MkPick saved) Text.empty (Lobby.withDecks (Seq.fromList [a, saved]) Map.empty Map.empty Lobby.new))

-- | The bot's seat chosen, this deck picked for it.
botPicks :: Text.Text -> Lobby.Lobby -> Lobby.Lobby
botPicks deck = Lobby.update (Lobby.MkPick deck) Text.empty . Lobby.update (Lobby.MkChoose (Lobby.MkTheirs 0)) Text.empty

-- | 'lobby' with each deck's colours read: a red, b red and green, c white,
-- d black.
coloured :: Lobby.Lobby
coloured = Lobby.browsed (\b' -> b' {DeckBrowser.palette = Map.fromList [(a, Set.singleton Color.Red), (b, Set.fromList [Color.Red, Color.Green]), (c, Set.singleton Color.White), (d, Set.singleton Color.Black)]}) lobby

-- | An element's property by name, if it has it.
propertyOf :: String -> Html.Html msg -> Maybe Text.Text
propertyOf name html = case html of
  Html.MkElement node ->
    Maybe.listToMaybe
      ( do
          Attribute.MkProperty k v <- Foldable.toList (Html.attributes node)
          Monad.guard (k == Text.pack name)
          pure v
      )
  Html.MkText _ -> Nothing

-- | The lobby with these decks' lists read.
previewing :: Map.Map Text.Text [DeckBrowser.Line] -> Lobby.Lobby -> Lobby.Lobby
previewing lists = Lobby.browsed (\b' -> b' {DeckBrowser.previews = lists})

-- | Whether an element is a pressed toggle with this label.
pressedWith :: Text.Text -> Html.Html msg -> Bool
pressedWith label html = propertyOf "aria-label" html == Just label && pressed html

-- | Whether an element is marked pressed.
pressed :: Html.Html msg -> Bool
pressed html = propertyOf "aria-pressed" html == Just (Text.pack "true")

-- | Whether an element is the deck tile naming this deck.
tileOf :: Text.Text -> Html.Html msg -> Bool
tileOf name html = propertyOf "class" html == Just (Text.pack "deck") && Text.isInfixOf name (Html.content html)

-- | Each seat's button choosing it, in order.
seatPicks :: Html.Html msg -> [Html.Html msg]
seatPicks html = case html of
  Html.MkElement node
    | propertyOf "class" html == Just (Text.pack "seat-pick") -> [html]
    | otherwise -> foldMap seatPicks (Html.childList (Html.children node))
  Html.MkText _ -> []

-- | The decks read, your seat alone.
alone :: Lobby.Lobby
alone = Lobby.withDecks (Seq.fromList [a, b, c, d]) (Map.fromList [(c, Text.pack "commander"), (d, Text.pack "commander")]) Map.empty Lobby.new

-- | 'alone' with so many bots seated, your seat chosen for.
withBots :: (Stack.HasCallStack) => Int -> Lobby.Lobby
withBots n = Lobby.update (Lobby.MkChoose Lobby.MkMine) Text.empty (iterate (Lobby.update (Lobby.MkAdd Lobby.MkBot) Text.empty) alone !! n)

-- | 'alone' with a bot seated, your seat chosen for.
lobby :: Lobby.Lobby
lobby = Lobby.update (Lobby.MkChoose Lobby.MkMine) Text.empty (Lobby.update (Lobby.MkAdd Lobby.MkBot) Text.empty alone)

-- The ids of the fields a patch builds afresh or turns another element
-- into: a field built afresh loses what was typed into it.
rebuilds :: Patch.Patch msg -> [Text.Text]
rebuilds patch =
  let fields html = filter (\field -> Text.isInfixOf (Text.pack "id=\"" <> field <> Text.pack "\"") (Html.toText html)) [Text.pack "import-text", Text.pack "import-name", Text.pack "deck-search"]
   in case patch of
        Patch.MkReplace _ html -> fields html
        Patch.MkAppend _ htmls -> foldMap fields htmls
        Patch.MkArrange _ sources -> foldMap (\source -> case source of Patch.MkCreated html -> fields html; Patch.MkKept _ -> []) sources
        Patch.MkSetProperty _ name value | name == Text.pack "id" -> [value]
        _ -> []

-- | Every deck a roll may pick among these, as the list monad's branches,
-- so 'Lobby.dealt' over it is every deal; nothing among none, as the
-- shell's roll.
everyRoll :: Seq.Seq Text.Text -> [Maybe Text.Text]
everyRoll among = if Seq.null among then [Nothing] else fmap Just (Foldable.toList among)

-- | Commit // Memory: a split card whose halves cost {3}{U} and {4}{U}{U}.
commitMemory :: (Stack.HasCallStack) => Card.Card
commitMemory = decodedCard "{\"faces\":[{\"name\":\"Commit\",\"manaCost\":[{\"type\":\"Generic\",\"value\":3},{\"type\":\"OfType\",\"value\":{\"type\":\"Colored\",\"value\":\"Blue\"}}],\"typeLine\":{\"types\":[\"Instant\"]}},{\"name\":\"Memory\",\"manaCost\":[{\"type\":\"Generic\",\"value\":4},{\"type\":\"OfType\",\"value\":{\"type\":\"Colored\",\"value\":\"Blue\"}},{\"type\":\"OfType\",\"value\":{\"type\":\"Colored\",\"value\":\"Blue\"}}],\"typeLine\":{\"types\":[\"Sorcery\"]}}],\"layout\":{\"type\":\"Split\"}}"

-- | A one-face card of this name and the one type given.
oneTyped :: (Stack.HasCallStack) => String -> String -> Card.Card
oneTyped name kind = decodedCard ("{\"faces\":[{\"name\":\"" <> name <> "\",\"typeLine\":{\"types\":[\"" <> kind <> "\"]}}]}")

-- | A card from its JSON.
decodedCard :: (Stack.HasCallStack) => String -> Card.Card
decodedCard json = Maybe.fromMaybe (error ("undecodable card: " <> json)) $ do
  value <- either (const Nothing) Just (Common.parse (Text.pack json))
  either (const Nothing) Just (Codec.decode Codec.Card.codec value)

-- The lobby once this invited player says they are ready, or not, under the
-- options they were last told.
readying :: Int -> Bool -> Lobby.Lobby -> Lobby.Lobby
readying i on l = Lobby.heard (Lobby.MkPlayer i) (Link.MkReady on (Lobby.told (Lobby.MkPlayer i) l)) l
