{-# LANGUAGE Safe #-}

module Parun.Web.SeatSpec where

import qualified Data.Either as Either
import qualified Data.Foldable as Foldable
import qualified Data.Map.Strict as Map
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.ObjectViewSpec as ObjectViewSpec
import qualified Parun.Codec.PlayerViewSpec as PlayerViewSpec
import qualified Parun.Codec.TriggeredAbilitySourceSpec as TriggeredAbilitySourceSpec
import qualified Parun.Exceptions.InvalidCorpus as InvalidCorpus
import qualified Parun.Extra.EqSpec as EqSpec
import qualified Parun.Play.Wording as Wording
import qualified Parun.Spec as Spec
import qualified Parun.Types.Card as Card
import qualified Parun.Types.CardName as CardName
import qualified Parun.Types.EventGroup as EventGroup
import qualified Parun.Types.GameEvent as GameEvent
import qualified Parun.Types.LoggedEvent as LoggedEvent
import qualified Parun.Types.Naming as Naming
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.ObjectView as ObjectView
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.PlayerView as PlayerView
import qualified Parun.Types.Question as Question
import qualified Parun.Types.Reply as R
import qualified Parun.Types.Request as Request
import qualified Parun.Types.SeatView as SeatView
import qualified Parun.Types.StackedAbility as StackedAbility
import qualified Parun.Web.Card as Web.Card
import qualified Parun.Web.Catalog as Catalog
import qualified Parun.Web.Ending as Ending
import qualified Parun.Web.Log as Log
import qualified Parun.Web.Printed as Printed
import qualified Parun.Web.Question as Web.Question
import qualified Parun.Web.Seat as Seat
import qualified Parun.Web.Side as Side
import qualified Parun.Web.Stops as Stops
import qualified Parun.Web.Yields as Yields

-- | That a page's state, held for the whole game, holds on to no view it was
-- shown: each is read as it comes.
readingSpec :: (Stack.HasCallStack, Monad n) => Spec.Spec IO n -> n ()
readingSpec s = Spec.describe s "Parun.Web.Seat" . Spec.describe s "witness" $ do
  let shown = PlayerViewSpec.testView
      seat = Seat.newSeat (Naming.MkNaming (Map.singleton (PlayerId.MkPlayerId 1) (Text.pack "Maya"))) (Just (PlayerId.MkPlayerId 0)) Ending.unseen Stops.standard
      reads' :: (Stack.HasCallStack) => String -> PlayerView.PlayerView -> IO ()
      reads' part view = EqSpec.reaches (Seat.witness view seat) >>= \evaluated -> Spec.assertBool s evaluated part
  Spec.it s "keeps each request it is asked at once" $ do
    -- Read past those kept before, as no screen may ask for them.
    evaluated <- EqSpec.reaches (Seat.keepAsked (Request.MkRequest Nothing (Question.MkQuestion (PlayerId.MkPlayerId 0) Text.empty R.Null Nothing Nothing) Nothing 0) seat {Seat.latest = EqSpec.unread})
    Spec.assertBool s evaluated "the requests before"
  Spec.it s "carries what was typed on to the next request's screen at once" $ do
    let request = Request.MkRequest Nothing (Question.MkQuestion (PlayerId.MkPlayerId 0) Text.empty R.Null Nothing Nothing) Nothing EqSpec.unread
    evaluated <- EqSpec.reaches (Web.Question.replaced (Just request) request Web.Question.blank)
    Spec.assertBool s evaluated "whether it is asked again"
  Spec.it s "reads each seat's life at once" $
    reads' "life" shown {PlayerView.seats = fmap (\x -> x {SeatView.life = EqSpec.unread}) (PlayerView.seats shown)}
  Spec.it s "reads each entry of the log at once" $
    reads' "the entry" shown {PlayerView.witnessed = PlayerView.witnessed shown <> [LoggedEvent.MkLoggedEvent EventGroup.first (GameEvent.LostTheGame (PlayerId.MkPlayerId EqSpec.unread))]}

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Web.Seat" $ do
  let you = PlayerId.MkPlayerId 0
      them = PlayerId.MkPlayerId 1
      fresh = Seat.newSeat Wording.unnamed (Just you) Ending.unseen Stops.standard
      -- The view logs a heading for its turn, unread by a new seat.
      shown = PlayerViewSpec.testView
      -- An object only the board shows.
      object = ObjectId.MkObjectId 42
      permanent = ObjectViewSpec.hidden {ObjectView.object = object}
      board = shown {PlayerView.battlefield = [permanent]}
      asking seat view = Request.MkRequest view (Question.MkQuestion seat (Text.pack "Priority") R.Null Nothing Nothing) Nothing 0
      lookUp :: CardName.CardName -> Either InvalidCorpus.InvalidCorpus (Maybe Card.Card)
      lookUp = const (Right Nothing)
      catalog = Catalog.MkCatalog {Catalog.cardNamed = lookUp, Catalog.rarityOf = const Nothing}
      text = Either.fromRight [] (Web.Card.sidesOf Printed.MkComing catalog permanent)

  Spec.describe s "newSeat" $ do
    Spec.it s "faces and plays only its seat, at that level, untimed" $ do
      Spec.assertEqWith s "facing" (Seat.facing fresh) (Just you)
      Spec.assertEqWith s "yours" (Seat.yours fresh) (Set.singleton you)
      Spec.assertEqWith s "handed" (Seat.handed fresh) False
      Spec.assertEqWith s "level" (Seat.level fresh) Stops.standard
      Spec.assertEqWith s "current" (Seat.current fresh) Nothing

    Spec.it s "counts what was seen already as read" $ do
      let rejoined = Seat.newSeat Wording.unnamed (Just you) (Ending.see Wording.unnamed shown Ending.unseen) Stops.standard
      Spec.assertEqWith s "logged" (Seq.length (Seat.loggedFor you rejoined)) 1
      Spec.assertEqWith s "fresh" (Seat.freshOf you rejoined) 0

  Spec.describe s "witness" $ do
    Spec.it s "logs the view's unread entries for its seat, fresh since it last answered" $ do
      let seen = Seat.witness shown fresh
      Spec.assertEqWith s "logged" (Seat.loggedFor you seen) (Ending.loggedFor (Just you) (Ending.see Wording.unnamed shown Ending.unseen))
      Spec.assertEqWith s "fresh" (Seat.freshOf you seen) 1
      Spec.assertEqWith s "others" (Seat.freshOf them seen) 0

    Spec.it s "tells what it logs by the seats' names" $ do
      let lost = shown {PlayerView.witnessed = PlayerView.witnessed shown <> [LoggedEvent.MkLoggedEvent EventGroup.first (GameEvent.LostTheGame them)]}
          named = Seat.newSeat (Naming.MkNaming (Map.singleton them (Text.pack "Maya"))) (Just you) Ending.unseen Stops.standard
      Spec.assertBool s (Foldable.elem (Log.MkEvent Log.MkMajor (Text.pack "Maya loses the game.")) (Seat.loggedFor you (Seat.witness lost named))) "by name"

  Spec.describe s "current" $ do
    Spec.it s "shows the request last asked" $ do
      let request = asking you (Just shown)
      Spec.assertEq s (Seat.current (Seat.keepAsked request fresh)) (Just request)

    Spec.it s "shows the game as it stands since, asking nothing, at its depth" $ do
      let stood = Seat.stand you board 2 (Seat.keepAsked (asking you (Just shown)) fresh)
      Spec.assertEqWith s "view" (Seat.current stood >>= Request.view) (Just board)
      Spec.assertEqWith s "kind" (fmap (Question.kind . Request.question) (Seat.current stood)) (Just Text.empty)
      Spec.assertEqWith s "depth" (fmap Request.depth (Seat.current stood)) (Just 2)

    Spec.it s "shows a request asked after the game stood instead" $ do
      let request = asking you (Just shown)
      Spec.assertEq s (Seat.current (Seat.keepAsked request (Seat.stand you board 0 fresh))) (Just request)

    Spec.it s "shows nothing kept for another seat" $ do
      Spec.assertEq s (Seat.current (Seat.stand them board 0 (Seat.keepAsked (asking them (Just shown)) fresh))) Nothing

  Spec.describe s "left" $ do
    Spec.it s "neither faces a seat given to a bot nor keeps what it had set for itself, but keeps what it saw and the level" $ do
      let asked = Seat.keepAsked (asking you (Just shown)) fresh
          busy = (Seat.stand you board 0 (Seat.witness shown asked)) {Seat.paying = Map.singleton you (asking you Nothing), Seat.skipping = Map.singleton you Web.Question.MkStacked, Seat.conceding = Set.singleton you, Seat.level = Stops.auto, Seat.watched = Just shown, Seat.onScreen = Just (Nothing, Web.Question.blank)}
          gone = Seat.left you busy
      Spec.assertEqWith s "faced, played" (Seat.facing gone, Seat.yours gone, Seat.current gone) (Nothing, Set.empty, Nothing)
      Spec.assertEqWith s "auto's payment, the stop, the concession" (Map.keys (Seat.paying gone), Map.keys (Seat.skipping gone), Set.toList (Seat.conceding gone)) ([], [], [])
      Spec.assertEqWith s "drawn" (Seat.watched gone, Seat.onScreen gone) (Nothing, Nothing)
      Spec.assertEqWith s "kept" (Seat.sighted gone, Seat.level gone) (Seat.sighted busy, Stops.auto)

  Spec.describe s "seatNamed" $ do
    Spec.it s "names the seat only where the screen is handed or plays more than one" $ do
      Spec.assertEqWith s "alone" (Seat.seatNamed you fresh) False
      Spec.assertEqWith s "handed" (Seat.seatNamed you fresh {Seat.handed = True}) True
      Spec.assertEqWith s "two" (Seat.seatNamed you fresh {Seat.yours = Set.fromList [you, them]}) True
      Spec.assertEqWith s "not played here" (Seat.seatNamed them fresh {Seat.yours = Set.fromList [you, PlayerId.MkPlayerId 2]}) False

  Spec.describe s "readingOf" $ do
    Spec.it s "reads a card the request's board shows, pinned if tapped" $ do
      Spec.assertEqWith s "pinned" (Seat.readingOf Printed.MkComing catalog (asking you (Just board)) object True) (Just (Web.Card.MkReading object text True Nothing))
      Spec.assertEqWith s "previewed" (fmap Web.Card.pinned (Seat.readingOf Printed.MkComing catalog (asking you (Just board)) object False)) (Just False)

    Spec.it s "reads nothing the board does not show" $ do
      Spec.assertEqWith s "absent" (Seat.readingOf Printed.MkComing catalog (asking you (Just board)) (ObjectId.MkObjectId 99) True) Nothing
      Spec.assertEqWith s "no board" (Seat.readingOf Printed.MkComing catalog (asking you Nothing) object True) Nothing

  Spec.describe s "reread" $ do
    let reading = Web.Card.MkReading object text True Nothing
    Spec.it s "draws only the reading where nothing was drawn" $ do
      Spec.assertEq s (Seat.onScreen (Seat.reread (Just reading) fresh)) (Just (Nothing, Web.Question.blank {Web.Question.reading = Just reading}))

    Spec.it s "keeps the request and the rest of the screen drawn" $ do
      let request = asking you (Just board)
          drawn = fresh {Seat.onScreen = Just (Just request, Web.Question.blank {Web.Question.fresh = 3})}
      Spec.assertEq s (Seat.onScreen (Seat.reread (Just reading) drawn)) (Just (Just request, Web.Question.blank {Web.Question.fresh = 3, Web.Question.reading = Just reading}))

  Spec.describe s "readOn" $ do
    Spec.it s "reads on the card last drawn while the board still shows it" $ do
      let request = asking you (Just board)
          drawn = Seat.reread (Just (Web.Card.MkReading object [] True Nothing)) fresh {Seat.onScreen = Just (Just request, Web.Question.blank)}
      Spec.assertEqWith s "shown" (Seat.readOn Printed.MkComing catalog request drawn) (Just (Web.Card.MkReading object text True Nothing))
      Spec.assertEqWith s "gone" (Seat.readOn Printed.MkComing catalog (asking you (Just shown)) drawn) Nothing

    Spec.it s "keeps the view the reader picked" $ do
      let request = asking you (Just board)
          drawn = Seat.reread (Just (Web.Card.MkReading object [] True (Just Side.MkRendered))) fresh
      Spec.assertEq s (Seat.readOn Printed.MkComing catalog request drawn >>= Web.Card.choice) (Just Side.MkRendered)

    Spec.it s "reads nothing where nothing was drawn" $ do
      Spec.assertEq s (Seat.readOn Printed.MkComing catalog (asking you (Just board)) fresh) Nothing

  Spec.describe s "watchedScreen" $ do
    Spec.it s "shows the seat's log, its level and whether it is named" $ do
      let seen = (Seat.witness shown fresh) {Seat.level = Stops.auto, Seat.handed = True}
          screen = Seat.watchedScreen lookUp you seen [] board
      Spec.assertEqWith s "logged" (Web.Question.logged screen) (Seat.loggedFor you seen)
      Spec.assertEqWith s "fresh" (Web.Question.fresh screen) 1
      Spec.assertEqWith s "level" (Web.Question.level screen) Stops.auto
      Spec.assertEqWith s "seatNamed" (Web.Question.seatNamed screen) True
      Spec.assertEqWith s "written" (Web.Question.written screen) (Web.Card.written lookUp board)

  Spec.describe s "keepAsked" $ do
    Spec.it s "keeps the request each seat was last asked" $ do
      let mine = asking you (Just shown)
          theirs = asking them (Just board)
      Spec.assertEq s (Seat.latest (Seat.keepAsked theirs (Seat.keepAsked mine fresh))) (Map.fromList [(you, mine), (them, theirs)])

  Spec.describe s "heed" $ do
    let request = asking you (Just board)
        asked = Seat.keepAsked request fresh
        reading = Web.Card.MkReading object text True Nothing
    Spec.it s "shows a card tapped while watching on the question asked next, dropping a reply" $ do
      let (after, asks) = Seat.heed Printed.MkComing catalog [Web.Question.MkRead object, Web.Question.MkAnswer (R.Number 0)] asked
      Spec.assertEqWith s "shown" (Seat.readOn Printed.MkComing catalog request after) (Just reading)
      Spec.assertEqWith s "asks" asks []

    Spec.it s "closes the sheet, keeps the level and redraws the board, in the order tapped" $ do
      let (after, _) = Seat.heed Printed.MkComing catalog [Web.Question.MkRead object, Web.Question.MkClose, Web.Question.MkLevel Stops.auto] asked {Seat.watched = Just shown}
      Spec.assertEqWith s "closed" (Seat.readOn Printed.MkComing catalog request after) Nothing
      Spec.assertEqWith s "level" (Seat.level after) Stops.auto
      Spec.assertEqWith s "watched" (Seat.watched after) Nothing

    Spec.it s "keeps what a seat always passes for, each seat's its own, until it leaves" $ do
      let yields = Map.singleton (Yields.MkYield Set.empty (StackedAbility.Triggered TriggeredAbilitySourceSpec.ability)) (Text.pack "An ability")
          (after, _) = Seat.heed Printed.MkComing catalog [Web.Question.MkYielding you yields] asked {Seat.watched = Just shown}
      Spec.assertEqWith s "kept" (fmap (\seat -> Seat.yieldsOf seat after) [you, them]) [yields, Map.empty]
      Spec.assertEqWith s "watched" (Seat.watched after) Nothing
      Spec.assertEqWith s "left" (Seat.yieldsOf you (Seat.left you after)) Map.empty

    Spec.it s "switches the open sheet's view and redraws the board, closing it forgetting the view" $ do
      let choices events = Seat.readOn Printed.MkComing catalog request (fst (Seat.heed Printed.MkComing catalog events asked)) >>= Web.Card.choice
          (after, _) = Seat.heed Printed.MkComing catalog [Web.Question.MkRead object, Web.Question.MkSwitch Side.MkOracle] asked {Seat.watched = Just shown}
      Spec.assertEqWith s "switched" (choices [Web.Question.MkRead object, Web.Question.MkSwitch Side.MkOracle]) (Just Side.MkOracle)
      Spec.assertEqWith s "watched" (Seat.watched after) Nothing
      Spec.assertEqWith s "reopened" (choices [Web.Question.MkRead object, Web.Question.MkSwitch Side.MkOracle, Web.Question.MkClose, Web.Question.MkRead object]) Nothing

    Spec.it s "concedes for the seat the screen faces and leaves for home" $ do
      let (after, asks) = Seat.heed Printed.MkComing catalog [Web.Question.MkConcede, Web.Question.MkAway Web.Question.MkHome, Web.Question.MkAway Web.Question.MkTable] asked
      Spec.assertEqWith s "conceding" (Seat.conceding after) (Set.singleton you)
      Spec.assertEqWith s "asks" asks [Seat.MkConcedes you, Seat.MkGoes Web.Question.MkHome, Seat.MkGoes Web.Question.MkTable]

    Spec.it s "drops every other tap, leaving the board as watched" $ do
      let (after, asks) = Seat.heed Printed.MkComing catalog [Web.Question.MkAnswer (R.Number 0), Web.Question.MkSubmit, Web.Question.MkPeek object] asked {Seat.watched = Just shown}
      Spec.assertEqWith s "watched" (Seat.watched after) (Just shown)
      Spec.assertEqWith s "screen" (Seat.onScreen after) Nothing
      Spec.assertEqWith s "asks" asks []
