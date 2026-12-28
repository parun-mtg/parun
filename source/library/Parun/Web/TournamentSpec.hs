{-# LANGUAGE Safe #-}

module Parun.Web.TournamentSpec where

import qualified Data.Bifunctor as Bifunctor
import qualified Data.Foldable as Foldable
import qualified Data.Functor.Identity as Identity
import qualified Data.List.NonEmpty as NonEmpty
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Play.Series as Series
import qualified Parun.Play.Tournament as Tournament
import qualified Parun.Play.TournamentSpec as TournamentSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.Difficulty as Difficulty
import qualified Parun.Types.Persona as Persona
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Web.DeckBrowser as DeckBrowser
import qualified Parun.Web.Html as Html
import qualified Parun.Web.Link as Link
import qualified Parun.Web.Lobby as Lobby
import qualified Parun.Web.Name as Name
import qualified Parun.Web.Tournament as Web.Tournament

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Web.Tournament" $ do
  let begun = TournamentSpec.begun (TournamentSpec.keyed 3)
      won = TournamentSpec.won
      after = TournamentSpec.after
      -- The lobby opened with this event, if any.
      lobbyWith event = Lobby.opened (Lobby.withEvent event Lobby.new)
      page = Html.toText . Lobby.view
      shows' lobby t = Text.isInfixOf (Text.pack t) (page lobby)
      tapping lobby label = let shown = Lobby.view lobby in Html.labelled (Text.pack "button") (Text.pack label) shown >>= \path -> Html.handler (Text.pack "click") path shown
      does lobby event = Lobby.update (Lobby.MkTournament event) Text.empty lobby
      saved game = Link.MkSaved (TournamentSpec.keyed 0) (Link.MkLobby game) Map.empty [] Nothing

  Spec.it s "opens the lobby on the event while it has matches to play, else on a game" $ do
    Spec.assertEqWith s "none" (Lobby.side (lobbyWith Nothing)) Lobby.MkGames
    Spec.assertEqWith s "in progress" (Lobby.side (lobbyWith (Just begun))) Lobby.MkEvents
    Spec.assertEqWith s "finished" (Lobby.side (lobbyWith (Just (after [0, 0, 0] begun)))) Lobby.MkGames

  Spec.it s "switches sides, each marked, the deck chosen for a game yours for an event" $ do
    let games = Lobby.new {Lobby.mine = Just (Text.pack "a")}
        events = Lobby.update (Lobby.MkSide Lobby.MkEvents) Text.empty games
    Spec.assertEqWith s "to events" (tapping games "Event") (Just (Lobby.MkSide Lobby.MkEvents))
    Spec.assertBool s (shows' events "New event") "events"
    Spec.assertEqWith s "the deck" (Web.Tournament.entering (Lobby.tournament events)) (Just (Text.pack "a"))
    Spec.assertBool s (shows' (Lobby.update (Lobby.MkSide Lobby.MkGames) Text.empty events) "New game") "and back"

  Spec.describe s "starting one" $ do
    let named = Map.fromList (fmap (\n -> (Text.pack n, Text.pack "pauper")) ["a", "b", "c"] <> [(Text.pack "d", Text.pack "standard")])
        reading = Lobby.update (Lobby.MkSide Lobby.MkEvents) Text.empty (Lobby.withDecks (Seq.fromList (Map.keys named)) named Map.empty Lobby.new)
        picked = Lobby.update (Lobby.MkPick (Text.pack "a")) Text.empty reading

    Spec.it s "waits for a deck, picked as a game's is and leaving the game's alone" $ do
      Spec.assertBool s (shows' reading "Choose your deck to start.") "waits"
      Spec.assertEqWith s "blocked" (Lobby.pressable (Lobby.entering reading)) False
      Spec.assertEqWith s "picked" (Lobby.pressable (Lobby.entering picked), Lobby.mine picked) (True, Nothing)
      Spec.assertEqWith s "starts" (tapping picked "Start event") (Just (Lobby.MkTournament Web.Tournament.MkEnter))

    Spec.it s "refuses a deck that breaks its format, saying why" $ do
      let broken = Lobby.browsed (\b -> b {DeckBrowser.illegal = Map.singleton (Text.pack "a") [Text.pack "3 cards in the deck, fewer than 60"]}) picked
      Spec.assertBool s (shows' broken "3 cards in the deck, fewer than 60") "why"
      Spec.assertEqWith s "blocked" (Lobby.pressable (Lobby.entering broken)) False

    Spec.it s "sets how every bot plays" $ do
      let styled = Lobby.update (Lobby.MkTournament Web.Tournament.MkPersona) (Text.pack "control") (Lobby.update (Lobby.MkTournament Web.Tournament.MkDifficulty) (Text.pack "easy") picked)
      Spec.assertEq s (Web.Tournament.bots (Lobby.tournament styled)) (Difficulty.MkEasy, Persona.MkControl)

    Spec.it s "draws seven bots, each its own name and a deck yours may meet, none a third time before every one is dealt twice" $ do
      let drawnBy n = Identity.runIdentity (Lobby.botsDrawn (TournamentSpec.keyed n) (const (Identity.Identity True)) (Lobby.withYourName (Name.chosen (Text.pack "Maya")) (Lobby.entering picked)))
      Foldable.for_ [0 .. 9] $ \n -> do
        let bots = drawnBy n
            dealt = Map.fromListWith (+) (fmap (\(_, deck) -> (deck, 1 :: Int)) bots)
        Spec.assertEqWith s "names" (Set.size (Set.insert (Text.pack "Maya") (Set.fromList (fmap (Name.text . fst) bots)))) 8
        Spec.assertEqWith s "decks" (Map.keysSet dealt, Foldable.sum dealt, Foldable.all (\n' -> Foldable.elem n' [2, 3]) dealt) (Set.fromList (fmap Text.pack ["a", "b", "c"]), 7, True)
      Spec.assertEqWith s "the same from the same key" (drawnBy 2) (drawnBy 2)
      Spec.assertBool s (drawnBy 2 /= drawnBy 3) "others from another"

    Spec.it s "deals no bot a deck too small to meet yours" $
      Spec.assertEq s (Set.fromList (fmap snd (Identity.runIdentity (Lobby.botsDrawn (TournamentSpec.keyed 1) (Identity.Identity . (/= Text.pack "b")) (Lobby.entering picked))))) (Set.fromList [Text.pack "a", Text.pack "c"])

  Spec.describe s "starting a sealed one" $ do
    let set code name date = Web.Tournament.MkSet (Text.pack code) (Text.pack name) (Text.pack date)
        listed = [set "FDN" "Foundations" "2024-11-15", set "DSK" "Duskmourn: House of Horror" "2024-09-27", set "MIR" "Mirage" "1996-10-08"]
        screened f lobby = lobby {Lobby.tournament = f (Lobby.tournament lobby)}
        reading = does (Lobby.update (Lobby.MkSide Lobby.MkEvents) Text.empty Lobby.new) (Web.Tournament.MkSource Web.Tournament.MkSealed)
        choosing = screened (\screen -> screen {Web.Tournament.sets = Just (Right listed)}) reading
        chosen = does choosing (Web.Tournament.MkChoose (Text.pack "DSK"))

    Spec.it s "asks for a set in place of a deck, and starts once one is chosen" $ do
      Spec.assertEqWith s "offered" (tapping (Lobby.update (Lobby.MkSide Lobby.MkEvents) Text.empty Lobby.new) "Sealed") (Just (Lobby.MkTournament (Web.Tournament.MkSource Web.Tournament.MkSealed)))
      Spec.assertBool s (shows' reading "Reading the sets") "reads them"
      Spec.assertBool s (not (shows' choosing "Import a deck") && shows' choosing "Choose a set to start.") "no deck"
      Spec.assertEqWith s "starts" (fmap Lobby.enterable [reading, choosing, chosen]) [False, False, True]
      Spec.assertEqWith s "with it" (fmap Web.Tournament.code (Web.Tournament.chosenSet (Lobby.tournament chosen))) (Just (Text.pack "DSK"))
      Spec.assertEqWith s "Start" (tapping chosen "Start event") (Just (Lobby.MkTournament Web.Tournament.MkEnter))
      Spec.assertBool s (shows' (does chosen (Web.Tournament.MkSource Web.Tournament.MkConstructed)) "Import a deck") "and back"

    Spec.it s "finds a set by its name or code" $ do
      let search typed = let screen = Lobby.tournament (Lobby.update (Lobby.MkTournament Web.Tournament.MkSearch) (Text.pack typed) choosing) in fmap (Text.unpack . Web.Tournament.code) (Web.Tournament.found screen listed)
      Spec.assertEq s (fmap search ["house", "mir", "", "zendikar"]) [["DSK"], ["MIR"], ["FDN", "DSK", "MIR"], []]
      Spec.assertBool s (shows' (Lobby.update (Lobby.MkTournament Web.Tournament.MkSearch) (Text.pack "zendikar") choosing) "No set matches.") "says none does"

    Spec.it s "lists the sets newest first, each named as the decks' are, else as its boosters are" $ do
      let releases = Map.fromList [(Text.pack "FDN", DeckBrowser.MkRelease (Text.pack "Foundations") (Text.pack "2024-11-15")), (Text.pack "MIR", DeckBrowser.MkRelease (Text.pack "Mirage") (Text.pack "1996-10-08")), (Text.pack "ZEN", DeckBrowser.MkRelease (Text.pack "Zendikar") (Text.pack "2009-10-02"))]
      Spec.assertEq s (Web.Tournament.setsOf releases (Map.singleton (Text.pack "DSK") (set "DSK" "Duskmourn: House of Horror" "2024-09-27")) (fmap Text.pack ["MIR", "DSK", "FDN"])) listed

    Spec.it s "names seven bots, none twice or as you are" $ do
      let named n = Lobby.botsNamedFor (TournamentSpec.keyed n) (Name.chosen (Text.pack "Maya"))
      Foldable.for_ [0 .. 9] $ \n -> Spec.assertEqWith s "names" (Set.size (Set.insert (Text.pack "Maya") (Set.fromList (fmap Name.text (named n))))) 8
      Spec.assertBool s (named 2 /= named 3) "others from another key"

  Spec.describe s "drafting" $ do
    let start = TournamentSpec.drafting (TournamentSpec.keyed 3)

    Spec.it s "is offered beside the others, with the sets a sealed one has" $ do
      let events = Lobby.update (Lobby.MkSide Lobby.MkEvents) Text.empty Lobby.new
      Spec.assertEqWith s "offered" (tapping events "Draft") (Just (Lobby.MkTournament (Web.Tournament.MkSource Web.Tournament.MkDraft)))
      Spec.assertBool s (shows' (does events (Web.Tournament.MkSource Web.Tournament.MkDraft)) "Choose a set") "the sets"
      Spec.assertEqWith s "named" (Web.Tournament.called Web.Tournament.MkDraft (Text.pack "Foundations")) (Text.pack "Foundations draft")

    Spec.it s "leads back to the pick it is at, and asks before dropping out" $ do
      let lobby = lobbyWith (Just start)
      Spec.assertBool s (shows' lobby "Pack 1, pick 1" && not (shows' lobby "Standings")) "where it is"
      Spec.assertEqWith s "goes on" (tapping lobby "Continue drafting") (Just (Lobby.MkTournament Web.Tournament.MkBuild))
      Spec.assertEqWith s "asks" (tapping lobby "Drop out") (Just (Lobby.MkTournament Web.Tournament.MkLeave))
      Spec.assertEqWith s "round-trips" (Web.Tournament.decode (Web.Tournament.encode start)) (Right start)

  Spec.describe s "building" $ do
    let bare = TournamentSpec.sealed (TournamentSpec.keyed 3)
        half = Tournament.rebuilt (Text.pack "half") bare

    Spec.it s "leads to the packs, then to the deck so far, and to no round" $ do
      Spec.assertEqWith s "packs" (tapping (lobbyWith (Just bare)) "See your packs") (Just (Lobby.MkTournament Web.Tournament.MkBuild))
      Spec.assertEqWith s "the deck" (tapping (lobbyWith (Just half)) "Continue building") (Just (Lobby.MkTournament Web.Tournament.MkBuild))
      Spec.assertBool s (shows' (lobbyWith (Just half)) "Foundations sealed" && not (shows' (lobbyWith (Just half)) "Standings")) "no standings"
      Spec.assertEqWith s "no game" (Web.Tournament.dealt half) Nothing
      Spec.assertEqWith s "nor one against a deck unbuilt" (Web.Tournament.dealt (Tournament.entered half)) Nothing
      Spec.assertEqWith s "but one built" (fmap (fmap snd . NonEmpty.toList . Link.seats) (Web.Tournament.dealt (Tournament.built [] (Text.pack "theirs") (Tournament.entered half)))) (Just (fmap Text.pack ["half", "theirs"]))

    Spec.it s "only drops an event with a card this build has none of" $ do
      let lacking = (\lobby -> lobby {Lobby.tournament = (Lobby.tournament lobby) {Web.Tournament.missing = Just [Text.pack "FDN 7"]}}) . lobbyWith . Just
      Foldable.for_ [half, Tournament.entered half] $ \event -> do
        Spec.assertBool s (shows' (lacking event) "FDN 7") "which"
        Spec.assertEqWith s "no way on" (fmap (tapping (lacking event)) ["Continue building", "Play round 1"]) [Nothing, Nothing]
        Spec.assertEqWith s "drops" (tapping (lacking event) "Drop out") (Just (Lobby.MkTournament Web.Tournament.MkLeave))

  Spec.it s "shows the round to play, the standings and the pairings between rounds" $ do
    let start = lobbyWith (Just begun)
        second = lobbyWith (Just (after [1] begun))
    Spec.assertEqWith s "round 1" (tapping start "Play round 1") (Just (Lobby.MkTournament Web.Tournament.MkPlay))
    Spec.assertBool s (Foldable.all (shows' start) ["Round 1 of 3", "Round 1 pairings", "Standings", "Results between bots are simulated."]) "the first"
    Spec.assertBool s (not (shows' start "results</h2>")) "no results yet"
    Spec.assertEqWith s "round 2" (Maybe.isJust (tapping second "Play round 2")) True
    Spec.assertBool s (Foldable.all (shows' second) ["Round 2 pairings", "Round 1 results", "wins the match 2-0"]) "then"

  Spec.it s "goes on mid-match with the game it is at, its score told" $ do
    let middle = lobbyWith (Just (won 0 begun))
    Spec.assertEqWith s "offered" (tapping middle "Continue round 1, game 2") (Just (Lobby.MkTournament Web.Tournament.MkPlay))
    Spec.assertBool s (shows' middle "You lead 1-0") "the score"

  Spec.it s "says where you finished, and offers another event" $ do
    let over = Lobby.forEvents (Lobby.withEvent (Just (after [0, 0, 0] begun)) Lobby.new)
    Spec.assertBool s (Foldable.all (shows' over) ["You finished 1st", "Final standings", "Round 3 results"]) "over"
    Spec.assertEqWith s "another" (tapping over "New event") (Just (Lobby.MkTournament Web.Tournament.MkAnother))
    Spec.assertEqWith s "no more to play or leave" (tapping over "Drop out") Nothing

  Spec.it s "asks before dropping out" $ do
    let start = lobbyWith (Just begun)
        asked = does start Web.Tournament.MkLeave
    Spec.assertEqWith s "asks" (tapping start "Drop out") (Just (Lobby.MkTournament Web.Tournament.MkLeave))
    Spec.assertBool s (shows' asked "Dropping out ends the event") "the question"
    Spec.assertEqWith s "drops out" (tapping asked "Drop out") (Just (Lobby.MkTournament Web.Tournament.MkDropOut))
    Spec.assertEqWith s "stays" (does asked Web.Tournament.MkStay) start

  Spec.describe s "with a game set aside" $ do
    Spec.it s "goes back to the event's own without asking" $ do
      let aside = Lobby.setAside True (lobbyWith (Just begun))
      Spec.assertEqWith s "goes on" (Maybe.isJust (tapping aside "Continue round 1, game 1")) True
      Spec.assertEqWith s "unasked" (Lobby.abandoning (does aside Web.Tournament.MkPlay)) Nothing

    Spec.it s "asks before abandoning another for the event's" $ do
      let asked = does (Lobby.setAside False (lobbyWith (Just begun))) Web.Tournament.MkPlay
      Spec.assertBool s (shows' asked "which Replays won't keep.") "asks"
      Spec.assertEqWith s "goes on" (tapping asked "Abandon and play") (Just Lobby.MkAbandon)

    Spec.it s "says the event stays before abandoning its game for another" $ do
      let games = Lobby.withDecks (Seq.singleton (Text.pack "a")) Map.empty Map.empty (Lobby.withEvent (Just begun) Lobby.new) {Lobby.mine = Just (Text.pack "a")}
          asked = Lobby.update Lobby.MkStart Text.empty (Lobby.setAside True games)
      Spec.assertBool s (shows' asked "Your event stays") "says so"
      Spec.assertEqWith s "nothing set aside after" (fmap (Web.Tournament.underway . Lobby.tournament . fst) (Lobby.abandoned asked)) (Just False)

  Spec.it s "deals the match's next game from the decks last played, the player first" $ do
    let game = Web.Tournament.dealt (won 0 begun)
        opponent = maybe 0 (Tournament.two . snd) (Tournament.current begun)
    Spec.assertEqWith s "seats" (fmap (fmap snd . NonEmpty.toList . Link.seats) game) (Just (Tournament.listsOf begun [0, opponent]))
    Spec.assertEqWith s "round and game" (fmap (\g -> (Link.inRound g, Series.number <$> Link.series g)) game) (Just (Just 1, Just 2))
    Spec.assertEqWith s "none once over" (Web.Tournament.dealt (after [0, 0, 0] begun)) Nothing

  Spec.it s "counts a game its page reports, once, and takes a kept one it has counted for over" $ do
    let game = Web.Tournament.dealt begun
        report event = maybe event (\g -> Web.Tournament.reported g Nothing (Series.MkWonBy (PlayerId.MkPlayerId 0)) event) game
        once = report begun
    Spec.assertEqWith s "counted" (Web.Tournament.encode once) (Web.Tournament.encode (won 0 begun))
    Spec.assertEqWith s "once" (report once) once
    Spec.assertEqWith s "waited on" (fmap (Web.Tournament.stale (Just begun) . saved) game) (Just False)
    Spec.assertEqWith s "over" (fmap (Web.Tournament.stale (Just once) . saved) game) (Just True)
    Spec.assertEqWith s "of no event" (fmap (Web.Tournament.stale Nothing . saved) game) (Just True)
    Spec.assertEqWith s "no event's" (fmap (\g -> Web.Tournament.stale Nothing (saved g {Link.inRound = Nothing})) game) (Just False)
    Spec.assertEqWith s "another game counts for nothing" (fmap (\g -> Web.Tournament.reported g {Link.inRound = Nothing} Nothing Series.MkDrawn begun) game) (Just begun)

  Spec.it s "keeps an event as a line, and says why another does not read" $ do
    let kept = Web.Tournament.encode (won 0 begun)
    Spec.assertEqWith s "a line" (Foldable.length (Text.lines kept)) 1
    Spec.assertEqWith s "back" (Web.Tournament.decode kept) (Right (won 0 begun))
    Spec.assertEqWith s "not one" (Bifunctor.first (const ()) (Web.Tournament.decode (Text.pack "{\"seed\":1}"))) (Left ())
