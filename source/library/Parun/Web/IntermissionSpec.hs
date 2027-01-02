{-# LANGUAGE Safe #-}

module Parun.Web.IntermissionSpec where

import qualified Data.Functor.Identity as Identity
import Data.List.NonEmpty (NonEmpty ((:|)))
import qualified Data.Map.Strict as Map
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Engine.Game as Game
import qualified Parun.Engine.Setup as Setup
import qualified Parun.Play.Removed as Removed
import qualified Parun.Play.Series as Series
import qualified Parun.Spec as Spec
import qualified Parun.Types.Banked as Banked
import qualified Parun.Types.CardIdentity as CardIdentity
import qualified Parun.Types.CardName as CardName
import qualified Parun.Types.GameSettings as GameSettings
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.MatchScope as MatchScope
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.Printing as Printing
import qualified Parun.Web.Intermission as Intermission
import qualified Parun.Web.Link as Link
import qualified Parun.Web.PacksSpec as PacksSpec

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Web.Intermission" $ do
  let host = PlayerId.MkPlayerId 0
      guest = PlayerId.MkPlayerId 1
      list = Text.pack
      match = Series.after Nothing (Series.MkWonBy guest) (Series.new [list "a", list "b"])
      dealt = Link.MkDealt ((list "Mine", list "a2") :| [(list "Theirs", list "b2")]) Nothing [] [0] Map.empty GameSettings.plain Nothing (Just match) Nothing
      fresh = Intermission.new dealt
      -- Every list but this one refused.
      judge sent = Identity.Identity (if sent == list "b3" then Right sent else Left [Text.pack "not that"])
      heard message = Identity.runIdentity . Intermission.heard judge guest message
      both = Set.fromList [host, guest]

  Spec.it s "asks a guest for the list they started the match with and last played" $
    Spec.assertEq s (Intermission.request guest fresh) [Link.MkSideboards match (Just (list "b", list "b2"))]

  Spec.it s "CR 100.6a holds the next game to the lists less what was removed from the match, and a rematch to those it began with" $ do
    let shocks n = Text.pack (show (n :: Int) <> " Shock\n")
        playing = dealt {Link.seats = (list "Mine", shocks 3) :| [(list "Theirs", shocks 2)], Link.series = Just (Series.new [shocks 3, shocks 2])}
        took = Removed.MkRemoved Set.empty (Map.singleton guest [Removed.MkTaken (Set.singleton (CardName.MkCardName (Text.pack "Shock"))) Nothing 1])
        less = Intermission.without Set.singleton took playing
    Spec.assertEqWith s "the guest's" (Intermission.listsOf guest less) (Just (shocks 1, shocks 1))
    Spec.assertEqWith s "the host's" (Intermission.listsOf host less) (Just (shocks 3, shocks 3))
    Spec.assertEqWith s "a rematch" (fmap snd (Link.seats (Link.afresh less))) (shocks 3 :| [shocks 2])

  Spec.it s "CR 100.6a has the next game begin with what the last one banked and decided, and a rematch with neither" $ do
    let playing = dealt {Link.seats = (list "Mine", list "2 Shock\n") :| [(list "Theirs", list "2 Shock\n")], Link.series = Just (Series.new [list "2 Shock\n", list "2 Shock\n"])}
        game = Setup.emptyGame (host :| [guest])
        shock = Printing.ofCard (PacksSpec.card "Shock")
        (printing, interned) = Game.intern shock game
        ended = interned {GameState.match = (GameState.match interned) {MatchScope.decides = True, MatchScope.banked = Map.singleton (CardIdentity.MkCardIdentity 1 guest) (Banked.MkBanked printing False)}}
        next outcome = Intermission.following Set.singleton outcome ended playing
        lists of' = fmap snd (Link.seats of')
        less = list "1 Shock\n\nBanked\n1 Shock\n"
    Spec.assertEqWith s "the guest's list" (lists (next (Series.MkWonBy host))) (list "2 Shock\n" :| [less])
    Spec.assertEqWith s "what sideboarding is held to" (Intermission.listsOf guest (next (Series.MkWonBy host))) (Just (less, less))
    Spec.assertEqWith s "the match is won" (Link.series (next (Series.MkWonBy host)) >>= Series.winner) (Just host)
    Spec.assertEqWith s "a stopped game did nothing" (next Series.MkStopped) playing
    Spec.assertEqWith s "a rematch" (lists (Link.afresh (next (Series.MkWonBy host)))) (list "2 Shock\n" :| [list "2 Shock\n"])

  Spec.it s "never starts on a list refused, and tells the guest why" $ do
    let refused = Intermission.done host (list "a3") fresh
    Spec.assertEqWith s "refused" (heard (Link.MkSideboarded (list "b9")) refused) (Intermission.MkAnswered refused [Link.MkRefused [Text.pack "not that"]])
    Spec.assertEqWith s "still waited for" (Intermission.ready both refused) Nothing

  Spec.it s "deals the next game once both are done, in either order, each with their own list" $ do
    let decks state = fmap Link.seats (Intermission.ready both state)
        next = Just ((list "Mine", list "a3") :| [(list "Theirs", list "b3")])
        answered state = case heard (Link.MkSideboarded (list "b3")) state of
          Intermission.MkAnswered after [] -> after
          _ -> state
    Spec.assertEqWith s "one done" (decks (answered fresh)) Nothing
    Spec.assertEqWith s "the guest first" (decks (Intermission.done host (list "a3") (answered fresh))) next
    Spec.assertEqWith s "the host first" (decks (answered (Intermission.done host (list "a3") fresh))) next

  Spec.it s "sends a guest who rejoins the match so far and the request again, or that it waits once they are done" $ do
    Spec.assertEqWith s "not done" (Intermission.rejoined [] guest fresh) [Link.MkMatchup [] [], Link.MkSideboards match (Just (list "b", list "b2"))]
    Spec.assertEqWith s "done" (Intermission.rejoined [] guest (Intermission.done guest (list "b3") fresh)) [Link.MkMatchup [] [], Link.MkSideboards match Nothing]

  Spec.it s "ends the match as the guest leaves it, and takes nothing else they say" $ do
    Spec.assertEqWith s "leaves" (heard Link.MkLeaves fresh) Intermission.MkLeft
    Spec.assertEqWith s "a hello, as a page reloaded says" (heard (Link.MkHello Nothing Nothing) fresh) (Intermission.MkAnswered fresh [])

  Spec.it s "has a bot go on with a guest's last deck, or the one they had finished" $ do
    let bot = Intermission.handedOver guest
        lists state = (Link.invited (Intermission.next state), Map.lookup guest (Intermission.lists state))
    Spec.assertEqWith s "not done" (lists (bot fresh)) ([], Just (list "b2"))
    Spec.assertEqWith s "done" (lists (bot (Intermission.done guest (list "b3") fresh))) ([], Just (list "b3"))
