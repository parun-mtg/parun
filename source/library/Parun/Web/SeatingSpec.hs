{-# LANGUAGE Safe #-}

module Parun.Web.SeatingSpec where

import qualified Data.Foldable as Foldable
import qualified Data.Map.Strict as Map
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Play.Wording as Wording
import qualified Parun.Spec as Spec
import qualified Parun.Types.PlayOptions as PlayOptions
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Web.BotSettings as BotSettings
import qualified Parun.Web.Link as Link
import qualified Parun.Web.Name as Name
import qualified Parun.Web.Seating as Seating

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Web.Seating" $ do
  let seat = PlayerId.MkPlayerId
      listed = Name.listed . Text.pack
      -- The host, two guests over links 1 and 4, a bot and the goldfish.
      started = Seating.new [Name.chosen (Text.pack "Mallory"), listed "Noah"] (Set.singleton (seat 0)) (Map.fromList [(seat 1, 1), (seat 2, 4)])
      bot = Link.MkBot BotSettings.defaultBot
      play = BotSettings.botPlay BotSettings.defaultBot
      options = PlayOptions.none {PlayOptions.bots = Map.singleton 4 play, PlayOptions.goldfish = Set.singleton 5}
      handed = Seating.handed (seat 1) bot Nothing started
      back = Seating.handed (seat 1) (Link.MkPerson (listed "Zoe")) (Just 7) handed
      plays seating = let now = Seating.options options seating in (Map.keys (PlayOptions.bots now), Set.toList (PlayOptions.goldfish now))

  Spec.it s "has a seat handed to a bot played by it, until someone new comes to it over their own link" $ do
    Spec.assertEqWith s "the bots and the goldfish" (fmap plays [started, handed, back]) [([4], [5]), ([2, 4], [5]), ([4], [5])]
    Spec.assertEqWith s "the links" (fmap (Map.elems . Seating.remote) [started, handed, back]) [[1, 4], [4], [7, 4]]
    Spec.assertEqWith s "who came during the game" (Set.toList (Seating.newcomers (Seating.remote started) back)) [seat 1]

  Spec.it s "has any bot's seat taken, one the game started with or the goldfish's" $ do
    let took n = Seating.handed (seat n) (Link.MkPerson Nothing) (Just 7) started
    Spec.assertEq s (fmap (plays . took) [3, 4]) [([], [5]), ([4], [])]

  Spec.it s "has the host's own seat given to a bot, and someone new come to it, the host playing none after" $ do
    let given = Seating.handed (seat 0) bot Nothing started
        came = Seating.handed (seat 0) (Link.MkPerson (listed "Zoe")) (Just 7) given
    Spec.assertEqWith s "the host's" (fmap (Set.toList . Seating.here) [started, handed, given, came]) [[seat 0], [seat 0], [], []]
    Spec.assertEqWith s "the bots" (fmap (fst . plays) [given, came]) [[1, 4], [4]]

  Spec.it s "names a seat for who plays it where they give a name, else as it was, no name typed told to another browser" $ do
    let named n name = Seating.handed (seat n) (Link.MkPerson name) (Just 7) started
        called naming seating = fmap (Wording.player (naming seating) . seat) [0 .. 3]
    Spec.assertEqWith s "taken over, given a name, and none" (fmap (called Seating.naming) [back, named 1 Nothing, named 3 (listed "Zoe")]) (fmap (fmap Text.pack) [["Mallory", "Zoe", "Player 3", "Player 4"], ["Mallory", "Noah", "Player 3", "Player 4"], ["Mallory", "Noah", "Player 3", "Zoe"]])
    Spec.assertEqWith s "told" (called Seating.wiredNaming back) (fmap Text.pack ["Player 1", "Zoe", "Player 3", "Player 4"])

  Spec.it s "tells the match-up as the seats are now held, one of them the reader's" $ do
    let place = Link.MkPlace Nothing False Nothing Link.MkChosen (Just True) False Set.empty
        told theirs seating = fmap (\p -> (Link.yours p, Link.bot p, Link.ready p)) (Seating.places theirs seating (replicate 5 place))
        bots = [(False, True, Nothing), (False, True, Nothing)]
        person = (False, False, Just True)
    Spec.assertEqWith s "to no one seated" (told Nothing handed) ([person, (False, True, Nothing), person] <> bots)
    Spec.assertEqWith s "to the one who came" (told (Just (seat 1)) back) ([person, (True, False, Just True), person] <> bots)
    Spec.assertEqWith s "the names" (fmap Link.who (Seating.places Nothing back (replicate 3 place))) [Nothing, Just (Text.pack "Zoe"), Nothing]

  Spec.it s "leaves a bot the question it is deciding, and no person theirs" $ do
    Spec.assertEq s (fmap (\(pending, asked) -> Seating.deciding (seat <$> pending) (seat asked) started) [(Just 3, 3), (Just 3, 4), (Just 1, 1), (Nothing, 3)]) [True, False, False, False]

  Spec.it s "expects who waits for a seat until the seat is handed" $ do
    let waits = started {Seating.waiting = [(seat 3, Link.MkPerson Nothing, Just 7)]}
    Spec.assertEq s (fmap (\seating -> Seating.expected seating (seat 3)) [started, waits, Foldable.foldl' (\to (who, taker, link) -> Seating.handed who taker link to) waits (Seating.waiting waits)]) [False, True, False]
