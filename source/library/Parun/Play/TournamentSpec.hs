{-# LANGUAGE Safe #-}

module Parun.Play.TournamentSpec where

import qualified Control.Monad as Monad
import qualified Data.Foldable as Foldable
import qualified Data.List as List
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import Data.Ratio ((%))
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified Data.Word as Word
import qualified GHC.Stack as Stack
import qualified Numeric.Natural as Natural
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Play.Draft as Draft
import qualified Parun.Play.Generator as Generator
import qualified Parun.Play.Series as Series
import qualified Parun.Play.Tournament as Tournament
import qualified Parun.Spec as Spec
import qualified Parun.Types.CardName as CardName
import qualified Parun.Types.Color as Color
import qualified Parun.Types.Difficulty as Difficulty
import qualified Parun.Types.DraftNote as DraftNote
import qualified Parun.Types.Key as Key
import qualified Parun.Types.Persona as Persona
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.PrintingIdentity as PrintingIdentity

-- | A key of its own for each number.
keyed :: Word.Word64 -> Key.Key
keyed = Generator.derive (Key.UnsafeKey (Seq.replicate 8 7))

-- | An event of eight under this key, nothing played.
begun :: Key.Key -> Tournament.Tournament
begun key =
  let entrant n = Tournament.MkEntrant (Text.pack ("Bot " <> show n) <$ Monad.guard (n > 0)) (Text.pack ("deck " <> show n)) (Text.pack ("list " <> show n)) [] Map.empty
   in Tournament.new key Tournament.MkConstructed (Difficulty.MkEasy, Persona.MkAggro) (fmap entrant [0 .. 7 :: Int])

-- | An event of eight under this key who build their decks, none built.
sealed :: Key.Key -> Tournament.Tournament
sealed key =
  let entrant n = Tournament.MkEntrant (Text.pack ("Bot " <> show n) <$ Monad.guard (n > 0)) (Text.pack "Foundations sealed") Text.empty [] Map.empty
   in Tournament.new key (Tournament.MkSealed (Text.pack "FDN")) (Difficulty.MkEasy, Persona.MkAggro) (fmap entrant [0 .. 7 :: Int])

-- | A draft event of eight under this key, its packs of two cards each
-- numbered by whose they are.
drafting :: Key.Key -> Tournament.Tournament
drafting key =
  let card n r c = PrintingIdentity.MkPrintingIdentity (Text.pack "FDN") (Text.pack (Foldable.concatMap show [n, r, c]))
      entrant n = Tournament.MkEntrant (Text.pack ("Bot " <> show n) <$ Monad.guard (n > 0)) (Text.pack "Foundations draft") Text.empty (fmap (\r -> fmap (card n r) [1, 2]) [1 .. 3]) Map.empty
   in Tournament.new key (Tournament.MkDraft (Text.pack "FDN")) (Difficulty.MkEasy, Persona.MkAggro) (fmap entrant [0 .. 7 :: Int])

-- | The event after the player's next game went to this seat.
won :: Natural.Natural -> Tournament.Tournament -> Tournament.Tournament
won seat event = case Tournament.current event of
  Nothing -> event
  Just (round', yours) -> Tournament.report round' (Tournament.series yours) Nothing (Series.MkWonBy (PlayerId.MkPlayerId seat)) (Tournament.lists yours) event

-- | The event after each of the player's matches went to these seats, two
-- games to none.
after :: [Natural.Natural] -> Tournament.Tournament -> Tournament.Tournament
after seats event = Foldable.foldl' (\e seat -> won seat (won seat e)) event seats

-- | An event whose rounds came out so: each pairing, and its games' winners,
-- 0 or 1, or 2 for a draw.
played :: [[(Int, Int, [Int])]] -> Tournament.Tournament
played results =
  let winner n = case n of
        0 -> Just (PlayerId.MkPlayerId 0)
        1 -> Just (PlayerId.MkPlayerId 1)
        _ -> Nothing
      pairing (one, two, games) = Tournament.MkPairing one two (Series.new []) {Series.winners = Seq.fromList (fmap winner games)} []
   in (begun (keyed 0)) {Tournament.rounds = fmap (fmap pairing) results}

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Play.Tournament" $ do
  let places event = fmap Tournament.entrant (Tournament.standings event)
      standing i event = Foldable.find ((== i) . Tournament.entrant) (Tournament.standings event)
      met pairing = (Tournament.one pairing, Tournament.two pairing)

  Spec.it s "pairs everyone once a round, nobody twice, and equal records with each other, whatever the seed and the results" $ do
    Foldable.for_ [0 .. 39] $ \n -> do
      let seats :: [Natural.Natural]
          seats = fmap (\k -> if odd (div n k) then 1 else 0) [1, 2, 4]
          event = after seats (begun (keyed n))
          rounds = Tournament.rounds event
          -- Each entrant's wins as the rounds before this one ended.
          winsBefore k i =
            Foldable.length
              ( do
                  pairing <- Foldable.concat (take k rounds)
                  pid <- Maybe.maybeToList (Series.winner (Tournament.series pairing))
                  Monad.guard ((if pid == PlayerId.MkPlayerId 0 then Tournament.one pairing else Tournament.two pairing) == i)
              )
      Spec.assertEqWith s "three rounds" (Foldable.length rounds) 3
      Spec.assertEqWith s "over" (Tournament.finished event) True
      Foldable.for_ (zip [0 ..] rounds) $ \(k, pairings) -> do
        Spec.assertEqWith s "everyone once" (List.sort (foldMap (\p -> [Tournament.one p, Tournament.two p]) pairings)) [0 .. 7]
        Spec.assertEqWith s "the player first" (fmap Tournament.one (take 1 pairings)) [0]
        Foldable.for_ pairings $ \p -> Spec.assertEqWith s ("equal records in round " <> show (k + 1)) (winsBefore k (Tournament.one p)) (winsBefore k (Tournament.two p))
      Spec.assertEqWith s "nobody twice" (Set.size (Set.fromList (foldMap (fmap met) rounds))) 12

  Spec.it s "pairs the first round differently under other seeds, every opponent met" $
    Spec.assertEq s (Set.fromList (fmap (fmap Tournament.two . take 1 . Foldable.concat . Tournament.rounds . begun . keyed) [0 .. 59])) (Set.fromList (fmap pure [1 .. 7]))

  Spec.it s "gives the same event from the same seed and results, and another from another seed" $ do
    let event n = after [0, 1, 0] (begun (keyed n))
    Spec.assertEqWith s "the same" (event 3) (event 3)
    Spec.assertBool s (Tournament.rounds (event 3) /= Tournament.rounds (event 4)) "another's"

  Spec.it s "draws the bots' matches as the player's ends, each to two wins, either bot winning some" $ do
    let one = won 0 (begun (keyed 1))
        bots event = fmap (Series.winner . Tournament.series) (drop 1 (Foldable.concat (take 1 (Tournament.rounds event))))
        winners = foldMap (Maybe.catMaybes . bots . after [0] . begun . keyed) [0 .. 19]
        lengths = Set.fromList (foldMap (fmap (Seq.length . Series.winners . Tournament.series) . drop 1 . Foldable.concat . take 1 . Tournament.rounds . after [0] . begun . keyed) [0 .. 19])
    Spec.assertEqWith s "none while it goes on" (bots one) [Nothing, Nothing, Nothing]
    Spec.assertEqWith s "one round paired" (Foldable.length (Tournament.rounds one)) 1
    Spec.assertEqWith s "all three then" (Foldable.length winners) 60
    Spec.assertBool s (Foldable.all (\pid -> Foldable.length (filter (== PlayerId.MkPlayerId pid) winners) > 15) [0, 1]) "either"
    Spec.assertEqWith s "two games or three" lengths (Set.fromList [2, 3])

  Spec.it s "counts a game reported twice once, and one of another round not at all" $ do
    let first = begun (keyed 2)
        lists = [Text.pack "a", Text.pack "b"]
        -- The match in its first game, and in its second.
        games = iterate (Series.after Nothing (Series.MkWonBy (PlayerId.MkPlayerId 0))) (Series.new []) {Series.started = [Text.pack "less"]}
        report round' game = Tournament.report round' (games !! (game - 1)) Nothing (Series.MkWonBy (PlayerId.MkPlayerId 0)) lists
        once = report 1 1 first
        score event = fmap (Series.wins (PlayerId.MkPlayerId 0) . Tournament.series . snd) (Tournament.current event)
    Spec.assertEqWith s "once" (score once, Tournament.awaits 1 2 once, Tournament.awaits 1 1 once) (Just 1, True, False)
    Spec.assertEqWith s "again" (report 1 1 once) once
    Spec.assertEqWith s "another round's" (report 2 2 once) once
    Spec.assertEqWith s "its last twice" (report 1 2 (report 1 2 once)) (report 1 2 once)
    Spec.assertEqWith s "the decks last played kept" (fmap (Tournament.lists . snd) (Tournament.current once)) (Just lists)
    Spec.assertEqWith s "what the match goes on from" (fmap (Series.started . Tournament.series . snd) (Tournament.current once)) (Just [Text.pack "less"])

  Spec.it s "deals a game again as another game, the match's score kept" $ do
    let one = won 1 (begun (keyed 5))
        (first, dealt) = Tournament.dealing one
        (second, again) = Tournament.dealing dealt
    Spec.assertBool s (first /= second) "another seed"
    Spec.assertEqWith s "the score" (Tournament.current again) (Tournament.current one)
    Spec.assertEqWith s "the same from the same event" (fst (Tournament.dealing one) == first) True

  Spec.it s "starts each match from the decks the entrants entered with" $ do
    let swapping event = maybe event (\(round', yours) -> Tournament.report round' (Tournament.series yours) Nothing (Series.MkWonBy (PlayerId.MkPlayerId 0)) [Text.pack "swapped", Text.pack "too"] event) (Tournament.current event)
        next = swapping (swapping (begun (keyed 6)))
    Spec.assertEq s (fmap (\(r, p) -> (r, Tournament.lists p, Series.began (Tournament.series p))) (Tournament.current next)) (fmap (\(_, p) -> let held = Tournament.listsOf next [0, Tournament.two p] in (2, held, held)) (Tournament.current next))

  Spec.describe s "standings" $ do
    Spec.it s "gives three points a match won, counting no match still going" $ do
      let event = played [[(0, 1, [0, 0]), (2, 3, [1, 0, 1]), (4, 5, [0]), (6, 7, [])]]
          record i = fmap (\x -> (Tournament.won x, Tournament.lost x, Tournament.points x)) (standing i event)
      Spec.assertEq s (fmap record [0, 1, 2, 3, 4, 5]) [Just (1, 0, 3), Just (0, 1, 0), Just (0, 1, 0), Just (1, 0, 3), Just (0, 0, 0), Just (0, 0, 0)]

    Spec.it s "takes each percentage as the Magic Tournament Rules do, none under a third" $ do
      -- 0 beats 1 2-0, and 2 with a game drawn; 1 beats 3; 2 beats 4 2-1.
      let event = played [[(0, 1, [0, 0]), (2, 4, [0, 1, 0])], [(0, 2, [0, 2, 1, 0]), (1, 3, [0, 0])]]
      Spec.assertEqWith s "match wins" (fmap (Tournament.matchWins event) [0, 1, 2, 3]) [1, 1 % 2, 1 % 2, 1 % 3]
      -- Of 0's six games: four won, one drawn, one lost.
      Spec.assertEqWith s "game wins" (fmap (Tournament.gameWins event) [0, 1, 2, 3, 4]) [13 % 18, 1 % 2, 10 % 21, 1 % 3, 1 % 3]
      Spec.assertEqWith s "the opponents'" (Tournament.tiebreakers <$> standing 0 event) (Just (1 % 2, 13 % 18, (1 % 2 + 10 % 21) / 2))
      Spec.assertEqWith s "with no match played" (Tournament.tiebreakers <$> standing 7 event) (Just (1 % 3, 1 % 3, 1 % 3))

    Spec.it s "breaks a tie by the opponents' match wins before the entrant's game wins" $ do
      -- 0 and 2 each win once: 0 in three games over 1, who wins their
      -- other; 2 in two over 3, who loses theirs.
      let event = played [[(0, 1, [0, 1, 0]), (2, 3, [0, 0])], [(1, 4, [0, 0]), (3, 5, [1, 1])]]
          among = filter (\i -> Foldable.elem i [0, 2]) (places event)
      Spec.assertBool s (Tournament.gameWins event 2 > Tournament.gameWins event 0) "2's game wins are more"
      Spec.assertEq s among [0, 2]

    Spec.it s "then by the entrant's game wins, before the opponents'" $ do
      let event = played [[(0, 1, [0, 1, 0]), (2, 3, [0, 0])]]
          among = filter (\i -> Foldable.elem i [0, 2]) (places event)
          tie i = fmap (\x -> let (a, _, c) = Tournament.tiebreakers x in (a, c)) (standing i event)
      Spec.assertEqWith s "the rest alike" (tie 0) (tie 2)
      Spec.assertEq s among [2, 0]
      -- Turned about, so no lot settles it.
      let turned = played [[(0, 1, [0, 0]), (2, 3, [0, 1, 0])]]
      Spec.assertEq s (filter (\i -> Foldable.elem i [0, 2]) (places turned)) [0, 2]

    Spec.it s "then by the opponents' game wins" $ do
      -- 0's and 2's opponents each lose once and win once, 1 in two games and
      -- 3 in three; each of 0 and 2 wins two to none.
      let event = played [[(0, 1, [0, 0]), (2, 3, [0, 0])], [(1, 4, [0, 0]), (3, 5, [0, 1, 0])]]
          among = filter (\i -> Foldable.elem i [0, 2]) (places event)
          tie i = fmap (\x -> let (a, b, _) = Tournament.tiebreakers x in (a, b)) (standing i event)
      Spec.assertEqWith s "the rest alike" (tie 0) (tie 2)
      Spec.assertEq s among [0, 2]
      -- Turned about, so no lot settles it.
      let turned = played [[(0, 1, [0, 0]), (2, 3, [0, 0])], [(1, 4, [0, 1, 0]), (3, 5, [0, 0])]]
      Spec.assertEq s (filter (\i -> Foldable.elem i [0, 2]) (places turned)) [2, 0]

    Spec.it s "then by lots drawn for the event, the same all through it" $ do
      let orders = fmap (places . begun . keyed) [0 .. 9]
      Spec.assertBool s (Set.size (Set.fromList orders) > 1) "each event its own"
      Spec.assertEq s (places (begun (keyed 1))) (places (won 0 (begun (keyed 1))))
      Spec.assertEqWith s "the places" (fmap Tournament.place (Tournament.standings (begun (keyed 1)))) [1 .. 8]

  Spec.describe s "with decks to build" $ do
    let bare = sealed (keyed 9)
        list = Text.pack "a deck"
        entered = Tournament.entered (Tournament.rebuilt list bare)
        lists event = fmap (Tournament.lists . snd) (Tournament.current event)
        opened = [[PrintingIdentity.MkPrintingIdentity (Text.pack "FDN") (Text.pack "7")]]
        bots event = fmap (\e -> (Tournament.packs e, Tournament.list e)) (drop 1 (Tournament.entrants event))
        bot = Tournament.unbuilt entered

    Spec.it s "pairs nobody until the player enters, with the deck as last built" $ do
      Spec.assertEqWith s "building" (Tournament.building bare, Tournament.current bare, Tournament.finished bare) (True, Nothing, False)
      Spec.assertEqWith s "the last" (fmap Tournament.list (Tournament.entrantAt (Tournament.rebuilt list (Tournament.rebuilt (Text.pack "half") bare)) 0)) (Just list)
      Spec.assertEqWith s "entered" (Tournament.building entered, Foldable.length (Tournament.rounds entered)) (False, 1)
      Spec.assertEqWith s "locked" (Tournament.rebuilt (Text.pack "another") entered) entered
      Spec.assertEqWith s "once" (Tournament.entered entered) entered

    Spec.it s "builds the deck of the bot the player meets alone, once, and starts their match with it" $ do
      let theirs = Text.pack "theirs"
          ready = Tournament.built opened theirs entered
      Spec.assertEqWith s "the bot met" bot (fmap (Tournament.two . snd) (Tournament.current entered))
      Spec.assertEqWith s "built" (Tournament.unbuilt ready) Nothing
      Spec.assertEqWith s "their match" (lists ready, fmap (Foldable.toList . Series.began . Tournament.series . snd) (Tournament.current ready)) (Just [list, theirs], Just [list, theirs])
      Spec.assertEqWith s "no other" (filter (/= ([], Text.empty)) (bots ready)) [(opened, theirs)]
      Spec.assertEqWith s "once" (Tournament.built [] (Text.pack "another") ready) ready
      Spec.assertEqWith s "the next to build" (Maybe.isJust (Tournament.unbuilt (after [0] ready)), Tournament.unbuilt (after [0] ready) /= bot) (True, True)

    Spec.it s "round-trips while building and after" $
      CommonSpec.assertValuesCodec s Tournament.codec [bare, Tournament.rebuilt list bare, entered, Tournament.built opened list entered]

  Spec.it s "keeps a draft as it goes, and makes each entrant's picks their pool once it is over" $ do
    let start = drafting (keyed 9)
        -- The first card of the player's pack picked, if any.
        next event = Maybe.fromMaybe event $ do
          now <- Tournament.draft event
          card <- Maybe.listToMaybe (Draft.seats now) >>= Maybe.listToMaybe . Draft.pack
          pure (Tournament.drafted (Draft.picking Map.empty card now) event)
        states = take 7 (iterate next start)
        done = Maybe.listToMaybe (reverse states)
        pools event = fmap Tournament.packs (Tournament.entrants event)
    Spec.assertEqWith s "picks" (fmap (fmap Draft.pickNumber . Tournament.draft) states) [Just 1, Just 2, Just 1, Just 2, Just 1, Just 2, Nothing]
    Spec.assertEqWith s "building" (fmap Tournament.building states) (replicate 6 False <> [True])
    Spec.assertEqWith s "nobody paired" (Tournament.entered start, Tournament.current start, Tournament.finished start) (start, Nothing, False)
    Spec.assertEqWith s "no pool until then" (pools start) (replicate 8 [])
    Spec.assertEqWith s "six cards each" (fmap (fmap (fmap Foldable.length) . pools) done) (Just (replicate 8 [6]))
    Spec.assertEqWith s "the same cards all through" (Set.fromList (fmap (List.sort . Tournament.cards) states)) (Set.singleton (List.sort (Tournament.cards start)))
    Spec.assertEqWith s "no draft to go on with" (fmap (\event -> maybe event (\now -> Tournament.drafted now event) (Tournament.draft start)) done) done
    CommonSpec.assertValuesCodec s Tournament.codec states

  Spec.it s "CR 905.2b lists a player noted for a Cogwork Tracker in a match against them alone" $ do
    let noted = Map.singleton (CardName.MkCardName (Text.pack "Cogwork Tracker")) (Seq.fromList (fmap (DraftNote.Player . PlayerId.MkPlayerId) [1, 2, 3]))
        event = Tournament.entered (Tournament.entrantChanged 0 (\you -> you {Tournament.notes = noted, Tournament.list = Text.pack "40 Forest\n"}) (sealed (keyed 8)))
        against n = Tournament.lists (Tournament.begun event (0, n))
    Spec.assertEqWith s "noted" (fmap Text.unpack (take 1 (against 2))) ["40 Forest\n\nDraft Notes\nCogwork Tracker {player: 2}\n"]
    Spec.assertEqWith s "not noted" (fmap Text.unpack (take 1 (against 5))) ["40 Forest\n"]
    Spec.assertEqWith s "every other note is in the list" (Map.keys (Tournament.notesListed (Map.insert (CardName.MkCardName (Text.pack "Regicide")) (Seq.singleton (DraftNote.Color Color.Red)) noted))) [CardName.MkCardName (Text.pack "Regicide")]

  Spec.it s "reads an event kept before events had kinds with sets or packs" $ do
    let start = begun (keyed 8)
        kept = Common.render (Codec.encode Tournament.codec start)
    Spec.assertBool s (Text.isInfixOf (Text.pack "\"kind\":\"MkConstructed\"") kept) "its kind a bare tag"
    Spec.assertBool s (not (Text.isInfixOf (Text.pack "packs") kept)) "no packs"

  Spec.it s "round-trips at each stage" $ do
    let start = begun (keyed 8)
    CommonSpec.assertValuesCodec s Tournament.codec [start, won 0 start, won 1 (won 0 start), after [0] start, after [0, 1] start, after [0, 1, 0] start, snd (Tournament.dealing start)]

  Spec.it s "draws each part of an event from a key of its own" $ do
    let parts = Tournament.MkField : Tournament.MkLots : Tournament.MkChance : foldMap (\n -> [Tournament.MkPairings n, Tournament.MkResults n, Tournament.MkDeal n, Tournament.MkPacks n]) [0 .. 4]
        keys = fmap (Foldable.toList . Key.unwrap . Tournament.drawing (keyed 0)) parts
    Spec.assertEq s (Map.size (Map.fromList (zip keys parts))) (Foldable.length parts)
