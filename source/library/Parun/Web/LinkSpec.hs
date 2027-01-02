{-# LANGUAGE Safe #-}

module Parun.Web.LinkSpec where

import qualified Data.Foldable as Foldable
import qualified Data.Functor.Identity as Identity
import qualified Data.List.NonEmpty as NonEmpty
import qualified Data.Map.Strict as Map
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.PlayerViewSpec as PlayerViewSpec
import qualified Parun.Play.Series as Series
import qualified Parun.Play.Wording as Wording
import qualified Parun.Spec as Spec
import qualified Parun.Types.AttackOption as AttackOption
import qualified Parun.Types.Color as Color
import qualified Parun.Types.Difficulty as Difficulty
import qualified Parun.Types.EventGroup as EventGroup
import qualified Parun.Types.GameSettings as GameSettings
import qualified Parun.Types.Key as Key.Type
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.Persona as Persona
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.Question as Question
import qualified Parun.Types.Reply as R
import qualified Parun.Types.Request as Request
import qualified Parun.Types.Viewpoint as Viewpoint
import qualified Parun.Web.Change as Change
import qualified Parun.Web.Clock as Clock
import qualified Parun.Web.Ending as Ending
import qualified Parun.Web.Link as Link
import qualified Parun.Web.Log as Log
import qualified Parun.Web.Name as Name
import qualified Parun.Web.Replay as Replay

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s =
  let key = Key.Type.UnsafeKey (Seq.fromList [1, 2, 3, 4, 5, 6, 7, 0xdeadbeef])
   in Spec.describe s "Parun.Web.Link" $ do
        Spec.describe s "encode" $ do
          Spec.it s "reads back every message as it was sent" $ do
            let request = Request.MkRequest Nothing (Question.MkQuestion (PlayerId.MkPlayerId 1) (Text.pack "PlayOrDraw") (R.Array [R.Text (Text.pack "Play"), R.Text (Text.pack "Draw")]) Nothing Nothing) (Just (Text.pack "expected Play or Draw")) 0
                messages =
                  [ Link.MkHello (Just (Text.pack "Maya")) (Just (Text.pack "Format: constructed\n24 Forest\n36 Llanowar Elves\n")),
                    Link.MkHello Nothing Nothing,
                    Link.MkMatchup [Link.MkPlace (Just (Text.pack "Maya")) False (Just (0, True)) Link.MkChosen (Just True) False (Set.fromList [Color.Green, Color.White]), Link.MkPlace Nothing True (Just (1, False)) Link.MkChoosing (Just False) False Set.empty, Link.MkPlace (Just (Text.pack "Zoe")) False Nothing Link.MkRandom Nothing True Set.empty, Link.MkPlace Nothing False Nothing Link.MkChosen Nothing False Set.empty] [(Text.pack "Play for ante", Text.pack "Yes"), (Text.pack "Attacks", Text.pack "Attack left")],
                    Link.MkMatchup [] [],
                    Link.MkReady True [(Text.pack "Clock", Text.pack "Off")],
                    Link.MkReady False [],
                    Link.MkStart Viewpoint.Public Ending.unseen Nothing,
                    Link.MkStart Viewpoint.EverySeat Ending.unseen Nothing,
                    Link.MkStart Viewpoint.Everything Ending.unseen Nothing,
                    Link.MkEnd (Ending.MkEnding (Ending.MkWonBy (pure (PlayerId.MkPlayerId 1))) [] Text.empty Seq.empty Nothing False []) Nothing,
                    Link.MkStart (Viewpoint.Seat (PlayerId.MkPlayerId 2)) Ending.unseen Nothing,
                    Link.MkStart (Viewpoint.Seat (PlayerId.MkPlayerId 1)) (Ending.MkSeen (Map.fromList [((Just (PlayerId.MkPlayerId 1), 0), (3, (2, 40))), ((Nothing, 0), (1, (1, 7)))]) (Map.singleton (Just (PlayerId.MkPlayerId 1)) (Seq.fromList [Log.MkPregame, Log.MkTurn 3 (PlayerId.MkPlayerId 0), Log.MkEvent Log.MkMinor (Text.pack "Grizzly Bears enters.")])) (Seq.fromList [(1, [(PlayerId.MkPlayerId 0, 20), (PlayerId.MkPlayerId 1, 20)]), (3, [(PlayerId.MkPlayerId 0, 18), (PlayerId.MkPlayerId 1, 20)])]) Set.empty) Nothing,
                    Link.MkAsk request Map.empty,
                    Link.MkAsk request (Map.fromList [(PlayerId.MkPlayerId 0, 59.25), (PlayerId.MkPlayerId 1, 300)]),
                    Link.MkDeciding (PlayerId.MkPlayerId 2) PlayerViewSpec.testView 1 (Map.singleton (PlayerId.MkPlayerId 2) 0.5),
                    Link.MkAnswer (R.Object [(Text.pack "action", R.Text (Text.pack "Pass"))]),
                    Link.MkConcede,
                    Link.MkChanged (Change.MkBotSeated (PlayerId.MkPlayerId 2)),
                    Link.MkChanged (Change.MkPlayerSeated (PlayerId.MkPlayerId 2) (Just (Text.pack "Zoe")) (Just 3)),
                    Link.MkOffer (Just (PlayerId.MkPlayerId 1)),
                    Link.MkOffer Nothing,
                    Link.MkTakes (PlayerId.MkPlayerId 1) True,
                    Link.MkChanged (Change.MkHostSees Viewpoint.EverySeat),
                    Link.MkChanged (Change.MkSpectator 2 (Just (Text.pack "Zoe")) (Change.MkWatches Viewpoint.Public)),
                    Link.MkChanged (Change.MkSpectator 1 Nothing (Change.MkSees Viewpoint.Everything)),
                    Link.MkChanged (Change.MkSpectator 3 Nothing Change.MkLeft),
                    Link.MkChanged (Change.MkRepeated (PlayerId.MkPlayerId 0) [(PlayerId.MkPlayerId 0, Text.pack "activate Grizzly Bears"), (PlayerId.MkPlayerId 1, Text.pack "activate Llanowar Elves")] 3 Nothing),
                    Link.MkChanged (Change.MkRepeated (PlayerId.MkPlayerId 0) [] 1 Nothing),
                    Link.MkChanged (Change.MkRepeated (PlayerId.MkPlayerId 0) [(PlayerId.MkPlayerId 0, Text.pack "activate Grizzly Bears"), (PlayerId.MkPlayerId 1, Text.pack "activate Llanowar Elves")] 50 (Just (PlayerId.MkPlayerId 1, 2))),
                    Link.MkStart (Viewpoint.Seat (PlayerId.MkPlayerId 1)) (Ending.note Wording.unnamed (Change.MkBotSeated (PlayerId.MkPlayerId 2)) (Just (PlayerId.MkPlayerId 1)) Ending.unseen) Nothing,
                    Link.MkEnd (Ending.MkEnding Ending.MkLost [Text.pack "Player 1 wins."] (Text.pack "{}\n") (Seq.fromList [Log.MkTurn 1 (PlayerId.MkPlayerId 0), Log.MkMana (PlayerId.MkPlayerId 0) [Text.pack "Forest", Text.pack "Forest"], Log.MkEvent Log.MkMajor (Text.pack "Player 1 casts Grizzly Bears."), Log.MkEvent Log.MkMinor (Text.pack "Grizzly Bears enters."), Log.MkDeed (Log.MkResolution (ObjectId.MkObjectId 7)) (Text.pack "Player 1's Shock") [Log.MkEvent Log.MkMajor (Text.pack "Shock deals 2 damage to you.")], Log.MkDeed (Log.MkCombatDamage (EventGroup.MkEventGroup 9)) (Text.pack "Combat damage") []]) (Just (PlayerId.MkPlayerId 1)) False [(1, [(PlayerId.MkPlayerId 0, 20), (PlayerId.MkPlayerId 1, 20)]), (4, [(PlayerId.MkPlayerId 0, 20), (PlayerId.MkPlayerId 1, -2)])]) Nothing,
                    Link.MkEnd (Ending.MkEnding Ending.MkWon [] Text.empty Seq.empty (Just (PlayerId.MkPlayerId 2)) False []) Nothing,
                    Link.MkEnd (Ending.MkEnding (Ending.MkWonBy (pure (PlayerId.MkPlayerId 1))) [] Text.empty Seq.empty (Just (PlayerId.MkPlayerId 0)) True []) Nothing,
                    Link.MkEnd (Ending.MkEnding Ending.MkDrawn [] Text.empty Seq.empty (Just (PlayerId.MkPlayerId 1)) False []) Nothing,
                    Link.MkEnd (Ending.MkEnding Ending.MkStopped [Text.pack "The game stopped: a player's connection closed."] Text.empty Seq.empty (Just (PlayerId.MkPlayerId 1)) False []) Nothing
                  ]
                build = Text.pack "parun-0123456789abcdef.wasm"
                match = Series.told (Series.after Nothing (Series.MkWonBy (PlayerId.MkPlayerId 1)) (Series.new []))
                between =
                  [ Link.MkStart (Viewpoint.Seat (PlayerId.MkPlayerId 1)) Ending.unseen (Just match),
                    Link.MkEnd (Ending.endingOf Ending.MkDrawn [] Text.empty Nothing False Ending.unseen) (Just match),
                    Link.MkSideboards match (Just (Text.pack "20 Forest\n", Text.pack "19 Forest\n")),
                    Link.MkSideboards match Nothing,
                    Link.MkSideboarded (Text.pack "20 Forest\n"),
                    Link.MkRefused [Text.pack "3 Shock, and the match started with 4"],
                    Link.MkLeaves
                  ]
            Spec.assertEq s (fmap (Link.decode . Link.encode build) (messages <> between)) (fmap Right (messages <> between))

          Spec.it s "tells a guest the match's score and their own list, and neither the host's list nor a deck's name" $ do
            let build = Text.pack "b"
                named contents = Text.pack ("Name: Secret Brew\n" <> contents)
                match = Series.after Nothing (Series.MkWonBy (PlayerId.MkPlayerId 1)) (Series.new [named "20 Island\n", named "20 Forest\n"])
                sent = fmap (Link.encode build) [Link.MkStart Viewpoint.Public Ending.unseen (Just match), Link.MkSideboards match (Just (named "20 Forest\n", named "19 Forest\n")), Link.MkSideboarded (named "20 Forest\n")]
                doctored = Text.pack "{\"type\":\"sideboarded\",\"build\":\"b\",\"list\":\"Name: Secret Brew\\n20 Forest\\n\"}"
            Spec.assertEqWith s "no name and no list of the host's" (filter (\line -> Foldable.any (\word -> Text.isInfixOf (Text.pack word) line) ["Secret", "Island"]) sent) []
            Spec.assertEqWith s "none read" (Link.decode doctored) (Right (Link.MkSideboarded (Text.pack "20 Forest\n")))

          Spec.it s "sends and reads a guest's list without its name" $ do
            let sent = Link.encode (Text.pack "b") (Link.MkHello Nothing (Just (Text.pack "Name: Secret Brew\n20 Forest\n")))
                doctored = Text.pack "{\"type\":\"hello\",\"build\":\"b\",\"name\":\"Secret Brew\",\"list\":\"Name: Secret Brew\\n20 Forest\\n\"}"
            Spec.assertBool s (not (Text.isInfixOf (Text.pack "Secret") sent)) "none sent"
            Spec.assertEqWith s "none read" (Link.decode doctored) (Right (Link.MkHello Nothing (Just (Text.pack "20 Forest\n"))))

          Spec.it s "carries a seat's name only if it is on the list, sending or reading, from either side" $ do
            let build = Text.pack "b"
                hello name = Text.pack ("{\"type\":\"hello\",\"build\":\"b\",\"name\":" <> name <> ",\"list\":\"20 Forest\\n\"}")
                matchup who = Text.pack ("{\"type\":\"matchup\",\"build\":\"b\",\"seats\":[{\"who\":" <> who <> ",\"yours\":false,\"team\":null,\"deck\":\"MkChosen\",\"ready\":null,\"bot\":true,\"colours\":[]}],\"options\":[]}")
                guestNamed, hostNamed :: [Text.Text] -> [Maybe Text.Text]
                guestNamed =
                  fmap
                    ( \line -> case Link.decode line of
                        Right (Link.MkHello name _) -> name
                        _ -> Just (Text.pack "unread")
                    )
                hostNamed =
                  fmap
                    ( \line -> case Link.decode line of
                        Right (Link.MkMatchup [p] _) -> Link.who p
                        _ -> Just (Text.pack "unread")
                    )
                doctored = ["\"Maya\"", "\"maya\"", "\"Maya \"", "\"<b>Mallory</b>\"", "\"You\"", "7", "null"]
            Spec.assertEqWith s "a guest's, read by the host" (guestNamed (fmap hello doctored)) (Just (Text.pack "Maya") : replicate 6 Nothing)
            Spec.assertEqWith s "a seat's, read by a guest" (hostNamed (fmap matchup doctored)) (Just (Text.pack "Maya") : replicate 6 Nothing)
            Spec.assertBool s (not (Text.isInfixOf (Text.pack "Mallory") (Link.encode build (Link.MkHello (Just (Text.pack "Mallory")) Nothing)))) "a guest's typed name not sent"
            Spec.assertBool s (not (Text.isInfixOf (Text.pack "Mallory") (Link.encode build (Link.MkMatchup [Link.MkPlace (Just (Text.pack "Mallory")) False Nothing Link.MkChosen Nothing True Set.empty] [])))) "a seat's typed name not sent"
            Spec.assertEqWith s "a seat unnamed is called by its number" (Link.placeLabels [Link.MkPlace Nothing False Nothing Link.MkChosen Nothing True Set.empty, Link.MkPlace Nothing True Nothing Link.MkChosen Nothing False Set.empty]) [Text.pack "Player 1", Text.pack "You"]

          Spec.it s "puts each message on one line" $ do
            Spec.assertBool s (not (Text.any (== '\n') (Link.encode (Text.pack "b") (Link.MkHello Nothing (Just (Text.pack "1 Forest\n1 Island\n")))))) "one line"

        Spec.describe s "guest" $ do
          Spec.it s "gives the clocks a request comes with to the page answering it, and those a seat deciding comes with to the page shown it" $ do
            let request = Request.MkRequest Nothing (Question.MkQuestion (PlayerId.MkPlayerId 1) (Text.pack "PlayOrDraw") (R.Array [R.Text (Text.pack "Play"), R.Text (Text.pack "Draw")]) Nothing Nothing) Nothing 0
                banks = Map.fromList [(PlayerId.MkPlayerId 0, 59.25), (PlayerId.MkPlayerId 1, 300 :: Double)]
                -- The page answers with the time its own seat has left.
                local clocks _ = Identity.Identity (Just (Right (R.Number (round (Map.findWithDefault 0 (PlayerId.MkPlayerId 1) clocks)))))
            Spec.assertEqWith s "asked" (Identity.runIdentity (Link.guest local (Link.MkAsk request banks))) (Link.MkReply (Link.MkAnswer (R.Number 300)))
            Spec.assertEqWith s "deciding" (Identity.runIdentity (Link.guest local (Link.MkDeciding (PlayerId.MkPlayerId 0) PlayerViewSpec.testView 1 banks))) (Link.MkWaitingOn (PlayerId.MkPlayerId 0) PlayerViewSpec.testView 1 banks)

        Spec.describe s "drift" $ do
          Spec.it s "names the page running the older version, by its numbers and not its digits" $ do
            let said ours theirs = Link.drift (Text.pack ours) (Link.encode (Text.pack theirs) Link.MkConcede)
                older whose ours theirs = Just (Text.pack (whose <> " runs an older version of Parun (this page " <> ours <> ", the other " <> theirs <> "), so the game may go wrong. Reload that page to update it."))
            Spec.assertEqWith s "theirs" (said "0.2026.12.10/a.wasm" "0.2026.12.9/b.wasm") (older "The other player's page" "0.2026.12.10" "0.2026.12.9")
            Spec.assertEqWith s "this one" (said "0.2026.12.9/b.wasm" "0.2026.12.10/a.wasm") (older "This page" "0.2026.12.9" "0.2026.12.10")
            Spec.assertEqWith s "a build from before they named a version" (said "0.2026.12.9/b.wasm" "parun-0123456789abcdef.wasm") (older "The other player's page" "0.2026.12.9" "unknown")
            Spec.assertEqWith s "the same version" (said "0.2026.12.9/b.wasm" "0.2026.12.9/a.wasm") (Just (Text.pack "The other player's page runs another build of this version of Parun, so the game may go wrong."))

          Spec.it s "says nothing of this build, or of a line that names none" $ do
            Spec.assertEqWith s "this build" (Link.drift (Text.pack "0.1/a.wasm") (Link.encode (Text.pack "0.1/a.wasm") Link.MkConcede)) Nothing
            Spec.assertEqWith s "no build" (Link.drift (Text.pack "0.1/a.wasm") (Text.pack "{}")) Nothing

        Spec.describe s "decode" $ do
          Spec.it s "reads a message from another build" $ do
            Spec.assertEq s (Link.decode (Link.encode (Text.pack "0.2026.12.30/old.wasm") (Link.MkReady True []))) (Right (Link.MkReady True []))

          Spec.it s "refuses a type it does not know" $ do
            Spec.assertEq s (Link.decode (Text.pack "{\"type\":\"shout\",\"build\":\"b\"}")) (Left (Text.pack "not a message: shout"))

        Spec.describe s "saved" $ do
          Spec.it s "reads back a kept game, each bot's level and style by its slot, its options, its clock, a reply added as a line with the time banks then" $ do
            let game :: Link.Saved
                game = Link.MkSaved key (Link.MkLobby (Link.MkDealt (NonEmpty.fromList [(Text.pack "sets/a/one", Text.pack "Format: constructed\n24 Forest\n"), (Text.pack "Bot", Text.pack "20 Island\n"), (Text.pack "Here", Text.pack "20 Swamp\n"), (Text.pack "Yours", Text.pack "20 Plains\n")]) Nothing [Name.chosen (Text.pack "Morgan"), Name.listed (Text.pack "Lucas"), Nothing, Nothing] [0] (Map.fromList [(1, Link.MkHandedOver), (2, Link.MkYours)]) GameSettings.plain {GameSettings.ante = True, GameSettings.attackOption = Just AttackOption.Leftward} (Just 20) Nothing (Just 2))) (Map.fromList [(0, (Difficulty.MkEasy, Persona.MkAggro)), (3, (Difficulty.MkHard, Persona.MkControl))]) [(Link.MkReplied (R.Text (Text.pack "Keep")), Map.fromList [(PlayerId.MkPlayerId 0, 1195.5), (PlayerId.MkPlayerId 2, 1200)])] Nothing
                more :: (Link.Step, Link.Banks)
                more = (Link.MkReplied (R.Object [(Text.pack "action", R.Text (Text.pack "Pass"))]), Map.fromList [(PlayerId.MkPlayerId 0, 1195.5), (PlayerId.MkPlayerId 2, 1187.25)])
                build = Text.pack "b"
            Spec.assertEq s (Link.unsaved build (Link.saved build game <> Text.pack "\n" <> Link.savedStep more)) (Right game {Link.steps = Link.steps game <> [more]})

          Spec.it s "reads back a replay played on, by its source, position, host, seats' fillings, names and clock, a reply added as a line" $ do
            let build = Text.pack "b"
                more = (Link.MkReplied (R.Text (Text.pack "Pass")), Map.empty)
                fillings = Map.fromList [(PlayerId.MkPlayerId 0, Link.MkFilledByBot Difficulty.MkEasy Persona.MkControl), (PlayerId.MkPlayerId 2, Link.MkFilledHere Link.MkHandedOver), (PlayerId.MkPlayerId 3, Link.MkFilledHere Link.MkYours), (PlayerId.MkPlayerId 4, Link.MkFilledByGoldfish), (PlayerId.MkPlayerId 5, Link.MkFilledByInvite)]
            Foldable.for_ [Link.MkReplayed (Link.MkPlayedOn (Replay.MkScenario (Text.pack "rules/601 cast")) 7 (Link.MkPlaying (PlayerId.MkPlayerId 1)) fillings [Nothing, Name.listed (Text.pack "Maya"), Name.chosen (Text.pack "Jo")] (Just 10)), Link.MkReplayed (Link.playedOn (Replay.MkPlayed (Text.pack "abc")) 0 (PlayerId.MkPlayerId 0)), Link.MkReplayed (Link.playedOn (Replay.MkPuzzle (Text.pack "by-a-thread")) 0 (PlayerId.MkPlayerId 0))] $ \begun -> do
              let game = Link.MkSaved key begun (Map.fromList [(0, (Difficulty.MkHard, Persona.MkAggro))]) [(Link.MkReplied (R.Text (Text.pack "Keep")), Map.empty)] Nothing
              Spec.assertEq s (Link.unsaved build (Link.saved build game <> Text.pack "\n" <> Link.savedStep more)) (Right game {Link.steps = Link.steps game <> [more]})

          Spec.it s "reads back a kept game whose host has no seat, and the level it watches at, dealt or played on" $ do
            let build = Text.pack "b"
            Foldable.for_ [Viewpoint.Public, Viewpoint.EverySeat, Viewpoint.Everything] $ \level ->
              Foldable.for_
                [ Link.MkLobby (Link.MkDealt (NonEmpty.fromList [(Text.pack "one", Text.pack "20 Forest\n"), (Text.pack "two", Text.pack "20 Island\n")]) (Just level) [] [0] Map.empty GameSettings.plain Nothing Nothing Nothing),
                  Link.MkReplayed (Link.MkPlayedOn (Replay.MkScenario (Text.pack "rules/601 cast")) 7 (Link.MkWatching level) Map.empty [] Nothing)
                ]
                $ \begun -> do
                  let game = Link.MkSaved key begun Map.empty [(Link.MkReplied (R.Text (Text.pack "Keep")), Map.empty)] Nothing
                  Spec.assertEq s (Link.unsaved build (Link.saved build game)) (Right game)

          Spec.it s "reads back a match's kept game, one with no replies yet too: the games before it and who chooses next" $ do
            let build = Text.pack "b"
                seat = PlayerId.MkPlayerId
                lists = [Text.pack "60 Forest\n", Text.pack "60 Island\n"]
                match = Series.MkSeries (Seq.fromList [Just (seat 0), Nothing]) (Just (seat 1)) lists (drop 1 lists) True (Map.singleton (seat 1) 1) (Just (seat 0))
            Foldable.for_ [Series.new lists, match] $ \series ->
              Foldable.for_ [[], [(Link.MkReplied (R.Text (Text.pack "Keep")), Map.empty)]] $ \steps -> do
                let game = Link.MkSaved key (Link.MkLobby (Link.MkDealt (NonEmpty.fromList [(Text.pack "one", Text.pack "20 Forest\n"), (Text.pack "two", Text.pack "20 Island\n")]) Nothing [] [] Map.empty GameSettings.plain Nothing (Just series) Nothing)) Map.empty steps Nothing
                Spec.assertEq s (Link.unsaved build (Link.saved build game)) (Right game)

          Spec.it s "reads back a seat handed to a bot, and to someone new, and one leaving, in its place between the replies" $ do
            let build = Text.pack "b"
                game :: Link.Saved
                game = Link.MkSaved key (Link.MkLobby (Link.MkDealt (NonEmpty.fromList [(Text.pack "one", Text.pack "20 Forest\n")]) Nothing [] [0] Map.empty GameSettings.plain Nothing Nothing Nothing)) Map.empty [(Link.MkReplied (R.Text (Text.pack "Keep")), Map.empty), handover, (Link.MkReplied R.Null, Map.empty), (Link.MkLeft (PlayerId.MkPlayerId 2), Map.empty), taken (Name.chosen (Text.pack "Mallory")), taken Nothing] Nothing
                taken :: Maybe Name.Name -> (Link.Step, Link.Banks)
                taken name = (Link.MkHanded (PlayerId.MkPlayerId 1) (Link.MkPerson name), Map.empty)
                handover :: (Link.Step, Link.Banks)
                handover = (Link.MkHanded (PlayerId.MkPlayerId 1) (Link.MkBot (Difficulty.MkHard, Persona.MkBalanced)), Map.singleton (PlayerId.MkPlayerId 1) 12.5)
            Spec.assertEq s (Link.unsaved build (Link.saved build game)) (Right game)
            let steps = fmap fst (Link.steps game)
            Spec.assertEqWith s "whose seats are a bot's then, until someone new comes" (fmap (Set.toList . Link.botsAfter) [take 1 steps, take 4 steps, steps]) [[], [PlayerId.MkPlayerId 1], []]
            -- page.js keeps a handover's line, by this start, where a reply is
            -- taken back.
            Spec.assertBool s (Text.isPrefixOf (Text.pack "{\"handover\":") (Link.savedStep handover) && Text.isPrefixOf (Text.pack "{\"handover\":") (Link.savedStep (taken Nothing))) "the line's start"

          Spec.it s "a seat a bot took over is told as a bot's, and a guest reads which off the match-up told again, once" $ do
            let seat ready bot = Link.MkPlace Nothing False Nothing Link.MkChosen ready bot Set.empty
                before = [seat (Just True) False, seat (Just True) False, seat Nothing True]
                after = Link.changedBy (Change.MkBotSeated (PlayerId.MkPlayerId 1)) before
                changes = Link.changesTo after before
            Spec.assertEqWith s "a bot's" after [seat (Just True) False, seat Nothing True, seat Nothing True]
            Spec.assertEqWith s "the change" changes [Change.MkBotSeated (PlayerId.MkPlayerId 1)]
            Spec.assertEqWith s "none the next time" (Link.changesTo after (Foldable.foldr Link.changedBy before changes)) []

          Spec.it s "a guest reads off the match-up told again each seat someone new came to, and one that then went to a bot, once" $ do
            let seat name bot = Link.MkPlace (Text.pack <$> name) False Nothing Link.MkChosen Nothing bot Set.empty
                before = [seat Nothing False, seat (Just "Noah") True, seat (Just "Noah") True, seat (Just "Noah") False, seat (Just "Noah") False]
                after = [seat Nothing False, seat (Just "Zoe") False, seat (Just "Noah") False, seat (Just "Zoe") False, seat (Just "Zoe") True]
                changes = Link.changesTo after before
                seated n name = Change.MkPlayerSeated (PlayerId.MkPlayerId n) (Just (Text.pack name)) Nothing
            Spec.assertEqWith s "the changes" changes [seated 1 "Zoe", seated 2 "Noah", seated 3 "Zoe", seated 4 "Zoe", Change.MkBotSeated (PlayerId.MkPlayerId 4)]
            Spec.assertEqWith s "none the next time" (Link.changesTo after (Foldable.foldl' (flip Link.changedBy) before changes)) []

          Spec.it s "a game's log opens on what the host sees, for each seat and a spectator, where the host watches" $ do
            let read' seat host = Foldable.toList (Ending.loggedFor seat (Link.opening Wording.unnamed host seat))
            Foldable.for_ [Nothing, Just (PlayerId.MkPlayerId 1)] $ \seat ->
              Spec.assertEq s (fmap (read' seat) [[], [Change.MkHostSees Viewpoint.Public]]) [[], [Log.MkChanged (Text.pack "The host is watching and sees: Public information.")]]

          Spec.it s "carries a spectator's name only where it is on the list, whatever is sent" $ do
            let build = Text.pack "b"
                named name = Link.MkChanged (Change.MkSpectator 1 name Change.MkLeft)
                sent = Link.encode build (named (Just (Text.pack "Zoe")))
            Spec.assertEqWith s "as sent" (Link.encode build (named (Just (Text.pack "Mallory")))) (Link.encode build (named Nothing))
            Spec.assertEqWith s "as read" (Link.decode (Text.replace (Text.pack "Zoe") (Text.pack "Mallory") sent)) (Right (named Nothing))

          Spec.it s "reads a change off its line as news, and no other line, a guest's question given up for each of those" $ do
            let build = Text.pack "b"
                change = Change.MkHostSees Viewpoint.EverySeat
                others = [Link.MkMatchup [] [], Link.MkStart (Viewpoint.Seat (PlayerId.MkPlayerId 1)) Ending.unseen Nothing, Link.MkConcede]
            Spec.assertEqWith s "the change" (Link.newsIn (Link.encode build (Link.MkChanged change))) (Just change)
            Spec.assertEqWith s "no other" (fmap (Link.newsIn . Link.encode build) others) [Nothing, Nothing, Nothing]

          Spec.it s "fills each seat invited by the default bot once uninvited, keeping every other" $ do
            let game = Link.MkPlayedOn (Replay.MkScenario (Text.pack "rules/601 cast")) 7 (Link.MkPlaying (PlayerId.MkPlayerId 0)) (Map.fromList [(PlayerId.MkPlayerId 1, Link.MkFilledByInvite), (PlayerId.MkPlayerId 2, Link.MkFilledByGoldfish)]) [] Nothing
            Spec.assertEq s (fmap (Link.fillingAt (Link.uninvited game) . PlayerId.MkPlayerId) [1, 2]) [Link.defaultFilling, Link.MkFilledByGoldfish]
            Spec.assertEqWith s "one who came to a seat invited to it" (fmap (Link.fillingAt (Link.withGuests (Set.singleton (PlayerId.MkPlayerId 2)) (Link.uninvited game)) . PlayerId.MkPlayerId) [1, 2]) [Link.defaultFilling, Link.MkFilledByInvite]

          Spec.it s "reads back the clock running as the page was left, stamped or not, as the last line" $ do
            let game :: Link.Saved
                game = Link.MkSaved key (Link.MkLobby (Link.MkDealt (NonEmpty.fromList [(Text.pack "one", Text.pack "20 Forest\n")]) Nothing [] [] Map.empty GameSettings.plain (Just 5) Nothing Nothing)) Map.empty [(Link.MkReplied (R.Text (Text.pack "Keep")), Map.fromList [(PlayerId.MkPlayerId 0, 300)])] Nothing
                build = Text.pack "b"
                stamped = Clock.MkKept (PlayerId.MkPlayerId 0) 299.5 1000000 (Just 1012500)
            Foldable.for_ [stamped, stamped {Clock.leftAt = Nothing}] $ \ran ->
              Spec.assertEq s (Link.unsaved build (Link.saved build game {Link.running = Just ran})) (Right game {Link.running = Just ran})
            -- page.js drops a running clock's line by this start.
            Spec.assertBool s (Text.isPrefixOf (Text.pack "{\"running\":") (Link.savedRunning stamped)) "the line's start"

          Spec.it s "refuses a game another build played" $ do
            let game :: Link.Saved
                game = Link.MkSaved key (Link.MkLobby (Link.MkDealt (NonEmpty.fromList [(Text.pack "one", Text.pack "20 Forest\n")]) Nothing [] [] Map.empty GameSettings.plain Nothing Nothing Nothing)) Map.empty [] Nothing
            Spec.assertBool s (either (Text.isInfixOf (Text.pack "another build")) (const False) (Link.unsaved (Text.pack "new") (Link.saved (Text.pack "old") game))) "refused"
