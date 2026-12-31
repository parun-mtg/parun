{-# LANGUAGE Safe #-}
{-# OPTIONS_GHC -O0 #-}

-- Covers Parun.Web.Spectator.
module Parun.WebSpectatorSpec where

import qualified Control.Monad as Monad
import qualified Data.Foldable as Foldable
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Sequence as Seq
import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Engine.Game as Game
import qualified Parun.Engine.PlayerView as PlayerView.Engine
import qualified Parun.Engine.Projection as Projection
import qualified Parun.Play.Wording as Wording
import qualified Parun.PlayerViewSpec as PlayerViewSpec
import qualified Parun.Registry as Registry
import qualified Parun.Spec as Spec
import qualified Parun.Support as S
import qualified Parun.Types.CardName as CardName
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.Object as Object
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.PlayerView as PlayerView
import qualified Parun.Types.Printing as Printing
import qualified Parun.Types.SeatView as SeatView
import qualified Parun.Types.Viewpoint as Viewpoint
import qualified Parun.Types.Zone as Zone
import qualified Parun.Web.Board as Board
import qualified Parun.Web.Card as Card
import qualified Parun.Web.Catalog as Catalog
import qualified Parun.Web.Change as Change
import qualified Parun.Web.Clock as Clock
import qualified Parun.Web.Ending as Ending
import qualified Parun.Web.Html as Html
import qualified Parun.Web.Level as Level
import qualified Parun.Web.Log as Log
import qualified Parun.Web.Printed as Printed
import qualified Parun.Web.Question as Web.Question
import qualified Parun.Web.Seat as Seat
import qualified Parun.Web.Spectator as Spectator
import qualified Parun.Web.Stops as Stops

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
spec s registry = Spec.describe s "WebSpectator" $ do
  let shown = PlayerView.Engine.viewFor Viewpoint.Public S.threePlayerGame
      fresh = Spectator.new Wording.unnamed Viewpoint.Public False Ending.unseen
      watching = Spectator.moved S.bob shown 0 Clock.none fresh
      reading _ which pinned = Just (Card.MkReading which [] pinned Nothing)
      update = Spectator.update reading
      drawn = Spectator.view Map.empty []
      has text state = Text.isInfixOf (Text.pack text) (Html.toText (drawn state))
      card = ObjectId.MkObjectId 1

  Spec.it s "names every seat, none as You, says whom the game waits on, and offers Home but never to concede" $ do
    Spec.assertEqWith s "each seat and the decider" (filter (\text -> not (has text watching)) ["Player 1", "Player 2", "Player 3", "Waiting for Player 2 to decide", "data-home"]) []
    Spec.assertEqWith s "neither" (filter (\text -> has text watching) ["data-concede", ">You<", "Your "]) []
    Spec.assertBool s (has "The game is starting" fresh) "before the host first sends the table"

  Spec.it s "puts the seat chosen at the foot, each other after it in turn order, and keeps it there as the game moves on" $ do
    let seats = fmap (fmap SeatView.player . PlayerView.seats) . Spectator.table
        carol = update (Spectator.MkFoot S.carol) watching
    Spec.assertEqWith s "the first at first" (seats watching) (Just [S.alice, S.bob, S.carol])
    -- The board lists its seats from the active player's.
    Spec.assertEqWith s "the first still on another's turn" (seats (Spectator.moved S.bob (Board.turned S.bob shown) 0 Clock.none fresh)) (Just [S.alice, S.bob, S.carol])
    Spec.assertEqWith s "carol's" (seats carol) (Just [S.carol, S.alice, S.bob])
    Spec.assertEqWith s "still, the view itself as sent" (seats (Spectator.moved S.alice shown 0 Clock.none carol), fmap (fmap SeatView.player . PlayerView.seats) (Spectator.board carol)) (Just [S.carol, S.alice, S.bob], Just [S.alice, S.bob, S.carol])
    Spec.assertEqWith s "the button tapped" (Html.labelled (Text.pack "button") (Text.pack "Player 3") (drawn watching) >>= \path -> Html.handler (Text.pack "click") path (drawn watching)) (Just (Spectator.MkFoot S.carol))

  Spec.it s "reads a card tapped, a preview never replacing it, until it is closed" $ do
    let table = update . Spectator.MkTable
        pinned = fmap Card.pinned . Spectator.reading
        read' = table (Web.Question.MkRead card) watching
    Spec.assertEqWith s "previewed, then not" (fmap pinned [table (Web.Question.MkPeek card) watching, table Web.Question.MkUnpeek (table (Web.Question.MkPeek card) watching)]) [Just False, Nothing]
    Spec.assertEqWith s "tapped, kept over a preview, closed" (fmap pinned [read', table (Web.Question.MkPeek card) read', table Web.Question.MkClose read']) [Just True, Just True, Nothing]

  Spec.it s "answers and concedes nothing, whatever is tapped" $ do
    let same event = fmap Card.pinned (Spectator.reading (update (Spectator.MkTable event) watching))
    Spec.assertBool s (Foldable.all ((== Nothing) . same) [Web.Question.MkSubmit, Web.Question.MkConcede, Web.Question.MkAuto]) "nothing read"

  Spec.it s "logs a seat handed to a bot, under no seat" $ do
    let change = Change.MkBotSeated S.bob
    Spec.assertEq s (Foldable.elem (Log.MkChanged (Change.sentence Wording.unnamed change)) (Ending.loggedFor Nothing (Spectator.seen (Spectator.noted change watching)))) True

  Spec.it s "shows the seat the host offers, answered once, and what it waits on after a yes" $ do
    let offered = Spectator.offering (Just S.bob) (Spectator.new Wording.unnamed Viewpoint.Public False Ending.unseen)
        said yes = Spectator.update (\_ _ _ -> Nothing) (Spectator.MkAnswers yes)
        text = Html.toText . Spectator.view Map.empty []
        tapped label state = Html.labelled (Text.pack "button") (Text.pack label) (Spectator.view Map.empty [] state) >>= \path -> Html.handler (Text.pack "click") path (Spectator.view Map.empty [] state)
    Spec.assertBool s (Text.isInfixOf (Text.pack "The host offers you <strong>Player 2's seat</strong>") (text offered)) "offered"
    Spec.assertEqWith s "the two answers" (tapped "Take it" offered, tapped "No thanks" offered) (Just (Spectator.MkAnswers True), Just (Spectator.MkAnswers False))
    Spec.assertEqWith s "answers it, once" (fmap Spectator.answering [offered, said True offered, said False offered]) [Just S.bob, Nothing, Nothing]
    Spec.assertEqWith s "after a yes, then" (Text.isInfixOf (Text.pack "You take <strong>Player 2's seat</strong> as soon as") (text (said True offered)), tapped "Take it" (said True offered)) (True, Nothing)
    Spec.assertEqWith s "none after a no, or once taken back" (fmap Spectator.offered [said False offered, Spectator.offering Nothing (said True offered)]) [Nothing, Nothing]

  Spec.it s "watches on at everything, from the seat the host's page gave to a bot, its log going on under no seat and nothing in it twice" $ do
    gs <- PlayerViewSpec.started s registry
    let from = PlayerView.Engine.viewFor (Viewpoint.Seat S.bob) gs
        -- The game moved on since the seat last read its log.
        playing = Seat.stand S.bob from 0 (Seat.newSeat Wording.unnamed (Just S.bob) (Ending.note Wording.unnamed (Change.MkBotSeated S.carol) (Just S.bob) Ending.unseen) Stops.standard)
        read' = Ending.loggedFor (Just S.bob) (Seat.sighted (Seat.witness from playing))
        now = Spectator.unseated S.bob playing
        whole = PlayerView.Engine.viewFor Viewpoint.Everything gs
        after = Spectator.moved S.alice whole 0 Clock.none now {Spectator.seen = Ending.caughtUp Wording.unnamed whole (Spectator.seen now)}
    Spec.assertBool s (Foldable.length read' > 1) "setup: something read"
    Spec.assertEqWith s "the log it had" (Ending.loggedFor Nothing (Spectator.seen now), Ending.loggedFor (Just S.bob) (Spectator.seen now)) (read', Seq.empty)
    Spec.assertEqWith s "nothing again" (Ending.loggedFor Nothing (Spectator.seen after)) read'
    Spec.assertEqWith s "at everything, choosing its level" (Spectator.level now, Spectator.hosting now) (Viewpoint.Everything, True)
    Spec.assertEqWith s "the table still from there" (fmap (fmap SeatView.player . PlayerView.seats) (Spectator.table after)) (Just [S.bob, S.alice])

  Spec.it s "titles the foot seat's hand by how many cards it holds, though it is shown none" $ do
    let holding = shown {PlayerView.seats = fmap (\seat -> seat {SeatView.handSize = 7}) (PlayerView.seats shown)}
    Spec.assertBool s (has "Hand \x00b7 7" (Spectator.moved S.bob holding 0 Clock.none fresh)) "seven"

  Spec.it s "says what the host shows this page, and what that leaves out" $ do
    let at level = Spectator.moved S.bob shown 0 Clock.none (Spectator.new Wording.unnamed level False Ending.unseen)
    Spec.assertEqWith s "each level's name and note" (fmap (\(level, words') -> filter (\text -> not (has text (at level))) words') [(Viewpoint.Public, ["Public information", "No player's hand"]), (Viewpoint.EverySeat, ["Every player's hand", "No library in order"]), (Viewpoint.Everything, ["Everything", "Includes libraries in order"])]) [[], [], []]

  Spec.it s "offers the host's own page each level, the one it is at pressed, and no other page any" $ do
    let own = Spectator.moved S.bob shown 0 Clock.none (Spectator.new Wording.unnamed Viewpoint.Public True Ending.unseen)
        tapped label state = Html.labelled (Text.pack "button") (Text.pack label) (drawn state) >>= \path -> Html.handler (Text.pack "click") path (drawn state)
        pressed state = fmap Html.spoken (filter (Text.isInfixOf (Text.pack "aria-pressed=\"true\"") . Html.toText) (Html.elements (Text.pack "button") (drawn state)))
        names = fmap (snd . snd) Level.levels
    Spec.assertEqWith s "each a tap" (fmap (\label -> tapped label own) names) (fmap (Just . Spectator.MkLevel . fst) Level.levels)
    Spec.assertEqWith s "none to a spectator" (fmap (\label -> tapped label watching) names) [Nothing, Nothing, Nothing]
    Spec.assertBool s (Foldable.elem (Text.pack "Public information") (pressed own)) "the level it is at"
    -- page.js says by this whether the game waits for a player who leaves.
    Spec.assertEqWith s "marked the host's" (fmap (has "class=\"game spectating hosting\"") [own, watching]) [True, False]
    Spec.assertEqWith s "chosen, by the host alone" (fmap (Spectator.level . update (Spectator.MkLevel Viewpoint.EverySeat)) [own, watching]) [Viewpoint.EverySeat, Viewpoint.Public]
    Spec.assertBool s (Foldable.elem (Log.MkChanged (Change.sentence Wording.unnamed (Change.MkHostSees Viewpoint.EverySeat))) (Ending.loggedFor Nothing (Spectator.seen (Spectator.noted (Change.MkHostSees Viewpoint.EverySeat) watching)))) "logged for another who watches"

  Spec.it s "shows every seat's hand card by card, both open in a game of two, to a page that sees them, and none to one that sees public information" $ do
    gs <- PlayerViewSpec.started s registry
    let page level = Html.toText (drawn (Spectator.moved S.alice (PlayerView.Engine.viewFor level gs) 0 Clock.none (Spectator.new Wording.unnamed level False Ending.unseen)))
        handOf pid = Game.zoneMembers Zone.Hand pid gs
        tiles level pid = filter (\oid -> Text.isInfixOf (Text.pack ("data-object=\"" <> show (ObjectId.unwrap oid) <> "\"")) (page level)) (handOf pid)
        opened level = Text.count (Text.pack " open=\"") (page level)
    Spec.assertEqWith s "seven each" (fmap (Foldable.length . handOf) [S.alice, S.bob]) [7, 7]
    Spec.assertEqWith s "both hands" (fmap (tiles Viewpoint.EverySeat) [S.alice, S.bob]) (fmap handOf [S.alice, S.bob])
    Spec.assertEqWith s "neither" (fmap (tiles Viewpoint.Public) [S.alice, S.bob]) [[], []]
    -- The foot seat's is in the hand area, always shown.
    Spec.assertEqWith s "the other's open without a tap" (fmap opened [Viewpoint.EverySeat, Viewpoint.Public]) [1, 0]
    let board = PlayerView.Engine.viewFor Viewpoint.EverySeat gs
        three = board {PlayerView.seats = PlayerView.seats board <> fmap (\seat -> seat {SeatView.player = S.carol}) (take 1 (PlayerView.seats board))}
    Spec.assertEqWith s "closed among three, to leave the battlefields room" (Text.count (Text.pack " open=\"") (Html.toText (drawn (Spectator.moved S.alice three 0 Clock.none (Spectator.new Wording.unnamed Viewpoint.EverySeat False Ending.unseen))))) 0

  Spec.it s "lists each library in order, opened from its count, and reads a card tapped there by its name, only where the page sees everything" $ do
    begun <- PlayerViewSpec.started s registry
    land' <- S.printingOf s registry "Barkchannel Pathway"
    let (_, gs) = S.addObjectIn Zone.Library land' S.alice begun
        page level = Spectator.moved S.alice (PlayerView.Engine.viewFor level gs) 0 Clock.none (Spectator.new Wording.unnamed level False Ending.unseen)
        listed level = fmap Html.spoken (filter (Text.isPrefixOf (Text.pack "<button class=\"named-card\"") . Html.toText) (Html.elements (Text.pack "button") (drawn (page level))))
        libraryOf pid = zipWith (\n oid -> Text.pack (show n) <> foldMap CardName.unwrap (Projection.namesOf oid gs)) [1 :: Int ..] (Game.zoneMembers Zone.Library pid gs)
        pathway = CardName.MkCardName (Text.pack "Barkchannel Pathway")
        lookUp name = Right (Printing.card land' <$ Monad.guard (name == pathway))
        reading' = Spectator.readingOf Printed.MkComing Catalog.MkCatalog {Catalog.cardNamed = lookUp, Catalog.rarityOf = const Nothing}
        everything = page Viewpoint.Everything
        tapped = Html.search (\node -> Text.isPrefixOf (Text.pack "<button class=\"named-card\"") (Html.toText node) && Text.isSuffixOf (CardName.unwrap pathway) (Html.spoken node)) (drawn everything) >>= \path -> Html.handler (Text.pack "click") path (drawn everything)
        opened = Spectator.update reading' (Spectator.MkNamed pathway) everything
        lowered = Spectator.reread reading' (Spectator.moved S.alice (PlayerView.Engine.viewFor Viewpoint.Public gs) 0 Clock.none opened)
    Spec.assertEqWith s "both, top first" (listed Viewpoint.Everything) (Foldable.concatMap libraryOf [S.bob, S.alice])
    Spec.assertEqWith s "none below that" (fmap listed [Viewpoint.EverySeat, Viewpoint.Public]) [[], []]
    Spec.assertEqWith s "tapped" tapped (Just (Spectator.MkNamed pathway))
    Spec.assertEqWith s "its text, both faces as printed" (filter (\text -> not (has text opened)) ["Barkchannel Pathway</h2>", "Tidechannel Pathway</h2>", "As printed", "Close"]) []
    Spec.assertEqWith s "closed" (fmap (Maybe.isJust . Spectator.reading) [opened, Spectator.update reading' (Spectator.MkTable Web.Question.MkClose) opened, lowered]) [True, False, False]
    Spec.assertEqWith s "a name no library lists" (fmap Card.sides (reading' (PlayerView.Engine.viewFor Viewpoint.Public gs) (Left pathway) True)) Nothing

  Spec.it s "CR 708.5 names a face-down card where the page may see its face, without saying it is the page's to look at" $ do
    begun <- PlayerViewSpec.started s registry
    piker <- S.printingOf s registry "Goblin Piker"
    let (oid, g1) = S.addObjectIn Zone.Exile piker S.alice begun
        gs = g1 {GameState.objects = Map.adjust (\o -> o {Object.exiledFaceDown = True}) oid (GameState.objects g1)}
        page level = update (Spectator.MkTable (Web.Question.MkRead oid)) (Spectator.moved S.alice (PlayerView.Engine.viewFor level gs) 0 Clock.none (Spectator.new Wording.unnamed level False Ending.unseen))
    Spec.assertEqWith s "named" (fmap (has "Goblin Piker" . page) [Viewpoint.Everything, Viewpoint.EverySeat]) [True, False]
    Spec.assertEqWith s "on its sheet" (fmap (\text -> has text (page Viewpoint.Everything)) ["Face down: Goblin Piker", "you may look at it"]) [True, False]
