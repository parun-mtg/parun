{-# LANGUAGE Safe #-}
{-# OPTIONS_GHC -O0 #-}

-- Covers Parun.Web.Spectator.
module Parun.WebSpectatorSpec where

import qualified Data.Foldable as Foldable
import qualified Data.Map.Strict as Map
import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Engine.PlayerView as PlayerView.Engine
import qualified Parun.Play.Wording as Wording
import qualified Parun.Spec as Spec
import qualified Parun.Support as S
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.PlayerView as PlayerView
import qualified Parun.Types.SeatView as SeatView
import qualified Parun.Types.Viewpoint as Viewpoint
import qualified Parun.Web.Board as Board
import qualified Parun.Web.Card as Card
import qualified Parun.Web.Change as Change
import qualified Parun.Web.Clock as Clock
import qualified Parun.Web.Ending as Ending
import qualified Parun.Web.Html as Html
import qualified Parun.Web.Log as Log
import qualified Parun.Web.Question as Web.Question
import qualified Parun.Web.Spectator as Spectator

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "WebSpectator" $ do
  let shown = PlayerView.Engine.viewFor Viewpoint.Public S.threePlayerGame
      fresh = Spectator.new Wording.unnamed Ending.unseen
      watching = Spectator.moved S.bob shown 0 Clock.none fresh
      reading _ object pinned = Just (Card.MkReading object [] pinned Nothing)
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
    Spec.assertEq s (Foldable.elem (Log.MkChanged change) (Ending.loggedFor Nothing (Spectator.seen (Spectator.noted change watching)))) True

  Spec.it s "titles the foot seat's hand by how many cards it holds, though it is shown none" $ do
    let holding = shown {PlayerView.seats = fmap (\seat -> seat {SeatView.handSize = 7}) (PlayerView.seats shown)}
    Spec.assertBool s (has "Hand \x00b7 7" (Spectator.moved S.bob holding 0 Clock.none fresh)) "seven"
