{-# LANGUAGE Safe #-}

module Parun.Play.SideboardingSpec where

import qualified Data.Foldable as Foldable
import qualified Data.Functor.Identity as Identity
import qualified Data.Map.Strict as Map
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Legality as Legality
import qualified Parun.Play.Sideboarding as Sideboarding
import qualified Parun.Spec as Spec
import qualified Parun.Types.CardName as CardName
import qualified Parun.Types.Violation as Violation

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Play.Sideboarding" $ do
  let listed = Text.unlines . fmap Text.pack
      card = Text.pack
      named = CardName.MkCardName . Text.pack
      basics = Set.fromList (named "Snow-Covered Forest" : Sideboarding.offered)
      open list = Sideboarding.open basics list list
      deck = listed ["Format: constructed", "Name: Burn", "Event team: Cloudspire", "Commander", "1 Atraxa", "", "Deck", "4 Shock", "2 Lightning Bolt (M10) 146", "2 Lightning Bolt (M11) 149", "50 Mountain", "", "Sideboard", "1 Cryptic Spires {circled: U R}", "3 Shock", "", "Planar Deck", "1 Akoum"]
      limited = listed ["Format: limited", "3 Shock", "10 Mountain", "", "Sideboard", "1 Duress", "2 Forest (M10) 246"]
      total state = Foldable.sum (Foldable.foldMap' (\(Sideboarding.MkCounts a b c) -> [a, b, c]) (Map.elems (Sideboarding.counts state)))
      text = Sideboarding.listText

  Spec.it s "writes back an untouched list as it was" $ do
    Foldable.for_ [deck, limited, Text.pack "4 Shock\n0 Duress\n  4x Forest", Text.empty] $ \list ->
      Spec.assertEqWith s (Text.unpack list) (text (open list)) list

  Spec.it s "CR 100.4 moves one copy of one printing across, its line rewritten and every other as it was" $ do
    let moved = Sideboarding.out (card "Lightning Bolt (M11) 149") (open deck)
    Spec.assertEqWith s "the list" (text moved) (listed ["Format: constructed", "Name: Burn", "Event team: Cloudspire", "Commander", "1 Atraxa", "", "Deck", "4 Shock", "2 Lightning Bolt (M10) 146", "1 Lightning Bolt (M11) 149", "50 Mountain", "", "Sideboard", "1 Cryptic Spires {circled: U R}", "3 Shock", "1 Lightning Bolt (M11) 149", "", "Planar Deck", "1 Akoum"])
    Spec.assertEqWith s "the sizes" (Sideboarding.sizes moved) (57, 5)
    Spec.assertEqWith s "back again" (text (Sideboarding.into (card "Lightning Bolt (M11) 149") moved)) deck

  Spec.it s "moves a last copy, its line gone, and one making a choice with its choice (CR 207.5)" $ do
    let spires = card "Cryptic Spires {circled: U R}"
        moved = Sideboarding.into spires (open deck)
    Spec.assertEqWith s "the counts" (Sideboarding.countOf spires moved) (Sideboarding.MkCounts 1 0 0)
    Spec.assertEqWith s "the list" (drop 10 (Text.lines (text moved))) (fmap card ["50 Mountain", "1 Cryptic Spires {circled: U R}", "", "Sideboard", "3 Shock", "", "Planar Deck", "1 Akoum"])
    Spec.assertEqWith s "no more to move" (Sideboarding.into spires moved) moved

  Spec.it s "holds the same cards over any sequence of moves, read back the same" $ do
    let moves = Sideboarding.into (card "Forest") : foldMap (\written -> [Sideboarding.into written, Sideboarding.out written, Sideboarding.out written, Sideboarding.out written]) (Map.keys (Sideboarding.countsOf deck)) <> [Sideboarding.out (card "Nothing"), Sideboarding.into (card "Shock")]
        states = scanl (\state move -> move state) (open deck) moves
    Foldable.for_ states $ \state -> do
      Spec.assertEqWith s "the total" (total state) (total (open deck))
      Spec.assertEqWith s "read back" (Sideboarding.countsOf (text state)) (Sideboarding.counts state)

  Spec.it s "CR 100.2b a Limited deck adds and drops basic lands freely, its sideboard's own going back there, and a constructed one does not" $ do
    let forest = card "Forest"
        printed = card "Forest (M10) 246"
        mountain = card "Mountain"
    Spec.assertEqWith s "added" (Sideboarding.sizes (Sideboarding.into forest (open limited))) (14, 3)
    Spec.assertEqWith s "dropped" (Sideboarding.sizes (Sideboarding.out mountain (open limited))) (12, 3)
    Spec.assertEqWith s "the pool's, there and back" (Sideboarding.sizes (Sideboarding.out printed (Sideboarding.into printed (open limited)))) (13, 3)
    Spec.assertEqWith s "a snow one" (Sideboarding.sizes (Sideboarding.into (card "Snow-Covered Forest") (open limited))) (14, 3)
    Spec.assertEqWith s "no other card" (Sideboarding.sizes (Sideboarding.into (card "Island Sanctuary") (open limited))) (13, 3)
    Spec.assertEqWith s "none added in constructed" (Sideboarding.sizes (Sideboarding.into mountain (open deck))) (58, 4)
    Spec.assertEqWith s "one moved aside in constructed" (Sideboarding.sizes (Sideboarding.out mountain (open deck))) (57, 5)

  Spec.it s "CR 702.139a a companion stays one until it is moved in, and is one again once moved out" $ do
    let list = listed ["4 Shock", "Companion", "1 Lurrus of the Dream-Den", "Sideboard", "1 Duress"]
        lurrus = card "Lurrus of the Dream-Den"
        moved = Sideboarding.into lurrus (Sideboarding.into (card "Duress") (open list))
    Spec.assertEqWith s "left alone" (Text.lines (text (Sideboarding.into (card "Duress") (open list)))) (fmap card ["4 Shock", "1 Duress", "Companion", "1 Lurrus of the Dream-Den", "Sideboard"])
    Spec.assertEqWith s "moved in" (Sideboarding.sizes moved) (6, 0)
    Spec.assertEqWith s "a companion the game after" (Sideboarding.countOf lurrus (Sideboarding.out lurrus (Sideboarding.open basics list (text moved)))) (Sideboarding.MkCounts 0 0 1)

  Spec.it s "opens on the last game's list, and resets to the match's first" $ do
    let last' = text (Sideboarding.out (card "Shock") (open deck))
        state = Sideboarding.open basics deck last'
    Spec.assertEqWith s "opened" (text state) last'
    Spec.assertEqWith s "reset" (text (Sideboarding.reset (Sideboarding.out (card "Shock") state))) deck

  Spec.it s "CR 100.4 takes from another browser a list of the cards the match started with, whatever else it says, and says what is wrong with any other" $ do
    let swapped = text (Sideboarding.into (card "Shock") (Sideboarding.out (card "Mountain") (open deck)))
        sent from to = Text.replace (card from) (card to) swapped
        read' list = fmap text . Sideboarding.proposed (open list)
    Spec.assertEqWith s "swapped" (read' deck swapped) (Right swapped)
    Spec.assertEqWith s "its other lines not taken" (read' deck (sent "Name: Burn" "Name: Mallory")) (Right swapped)
    Spec.assertEqWith s "one more" (read' deck (sent "5 Shock" "6 Shock")) (Left [card "8 Shock, and the match started with 7"])
    Spec.assertEqWith s "one missing" (read' deck (sent "2 Shock" "1 Shock")) (Left [card "6 Shock, and the match started with 7"])
    Spec.assertEqWith s "a card it never had" (read' deck (sent "Sideboard" "Sideboard\n1 Black Lotus")) (Left [card "1 Black Lotus, and the match started with 0"])
    Spec.assertEqWith s "a new companion (CR 702.139a)" (read' deck (sent "2 Shock\n1 Mountain" "1 Shock\n1 Mountain\nCompanion\n1 Shock")) (Left [card "Shock did not start the match as your companion"])
    Spec.assertEqWith s "Limited's basic lands are free (CR 100.2b)" (fmap Text.lines (read' limited (Text.replace (card "10 Mountain") (card "12 Mountain") limited))) (Right (fmap card ["Format: limited", "3 Shock", "12 Mountain", "", "Sideboard", "1 Duress", "2 Forest (M10) 246"]))

  Spec.it s "takes from another browser only a list with nothing wrong that the match did not start with" $ do
    let small = Violation.TooFewCards Nothing 57 60
        check found = const (Identity.Identity (found, [small]))
        judged already found = Identity.runIdentity (Sideboarding.judged (check found) already (open deck) deck)
    Spec.assertEqWith s "too few cards" (judged ([], []) []) (Left [Legality.explain small])
    Spec.assertEqWith s "as few as it started with" (judged ([], [small]) []) (Right deck)
    Spec.assertEqWith s "a line that does not read" (judged ([], [small]) [card "line 7"]) (Left [card "line 7"])

  Spec.it s "has something to swap with a sideboard or in Limited, and nothing without" $ do
    let swaps = Sideboarding.swappable . listed
    Spec.assertEqWith s "a sideboard" (swaps ["60 Forest", "Sideboard", "1 Shock"]) True
    Spec.assertEqWith s "an empty one" (swaps ["Format: constructed", "60 Forest", "Sideboard"]) False
    Spec.assertEqWith s "none" (swaps ["60 Forest", "Planar Deck", "1 Akoum"]) False
    Spec.assertEqWith s "Limited" (swaps ["Format: limited", "40 Forest"]) True

  Spec.it s "CR 100.2a / 903.5a holds a list naming no format to constructed's sizes, or with a commander to Commander's" $
    Spec.assertEqWith s "the formats" (fmap (Sideboarding.formatOf . listed) [["Format: limited", "40 Forest"], ["60 Forest"], ["Commander", "1 Atraxa", "Deck", "99 Forest"], ["Commander", "Deck", "60 Forest"]]) (fmap Text.pack ["limited", "constructed", "commander", "constructed"])

  Spec.it s "holds a deck to what its starting list kept, and to a limit that broke no further" $ do
    let broken = Sideboarding.broken
        small n = Violation.TooFewCards Nothing n 60
        big n = Violation.SideboardTooLarge n 15
        banned = Violation.BannedCard (named "Shock")
    Spec.assertEqWith s "a legal deck cut to 59" (broken [] [small 59]) [small 59]
    Spec.assertEqWith s "a sideboard of 16" (broken [] [big 16]) [big 16]
    Spec.assertEqWith s "broken already" (broken [small 59, banned] [small 59, banned]) []
    Spec.assertEqWith s "and mended in part" (broken [big 17] [big 16]) []
    Spec.assertEqWith s "and made worse" (broken [small 59, big 16] [small 58, big 17]) [small 58, big 17]
