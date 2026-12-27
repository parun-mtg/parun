{-# LANGUAGE Safe #-}

module Parun.Web.TableSpec where

import qualified Data.Map.Strict as Map
import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Play.Wording as Wording
import qualified Parun.Spec as Spec
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.Viewpoint as Viewpoint
import qualified Parun.Web.Change as Change
import qualified Parun.Web.Html as Html
import qualified Parun.Web.Link as Link
import qualified Parun.Web.Lobby as Lobby
import qualified Parun.Web.Name as Name
import qualified Parun.Web.Table as Table

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Web.Table" $ do
  let set event = Table.update event Text.empty
      -- Two the lobby invited, on links 1 and 4, the second connected.
      lobbied = Table.new 6 (Map.fromList [(1, (Lobby.newInvite 1) {Lobby.link = Just (Text.pack "https://example.test/#offer")}), (4, (Lobby.newInvite 4) {Lobby.connected = True, Lobby.sees = Viewpoint.EverySeat, Lobby.guestName = Name.listed (Text.pack "Zoe")})])
      hello name = Link.MkHello (Just (Text.pack name)) Nothing
      zoe = Change.MkSpectator 2 (Just (Text.pack "Zoe"))
      seats = Table.holders 5 (Just (PlayerId.MkPlayerId 0)) (Map.fromList [(PlayerId.MkPlayerId 1, Link.MkHandedOver)]) (Map.fromList [(PlayerId.MkPlayerId 2, True), (PlayerId.MkPlayerId 3, False)])
      text table = Html.toText (Table.view Wording.unnamed seats table)
      missing pieces page = filter (\piece -> not (Text.isInfixOf (Text.pack piece) page)) pieces

  Spec.it s "says who plays each seat: the host, another at its screen, a guest there or down, a bot" $ do
    Spec.assertEqWith s "each" (fmap snd seats) [Table.MkYou, Table.MkHere, Table.MkGuest True, Table.MkGuest False, Table.MkBot]
    Spec.assertEqWith s "a watching host has none" (fmap snd (Table.holders 2 Nothing Map.empty Map.empty)) [Table.MkBot, Table.MkBot]
    Spec.assertEqWith s "a second seat of the host's" (fmap snd (Table.holders 2 (Just (PlayerId.MkPlayerId 0)) (Map.singleton (PlayerId.MkPlayerId 1) Link.MkYours) Map.empty)) [Table.MkYou, Table.MkYou]
    Spec.assertEqWith s "on the screen" (missing ["Player 5", ">You<", "A player on this screen", "Playing from another browser<", "their connection down", "A bot"] (text lobbied)) []

  Spec.it s "lists each spectator, connected or not, with what they see, and the way back to the game" $ do
    Spec.assertEqWith s "shown" (missing ["Spectator 1<", "Zoe (Spectator 2)", "id=\"sees-1\"", "id=\"sees-4\"", "id=\"invite-reply-spectator-1\"", "Every player's hand", "Invite a spectator", "Back to the game"] (text lobbied)) []

  Spec.it s "invites one on a link no other had, numbered after every other, and lets a link go with its invite" $ do
    let (added, asks) = set Lobby.MkAddSpectator lobbied
        (dropped, gone) = set (Lobby.MkDropSpectator 6) added
        (again, _) = set Lobby.MkAddSpectator dropped
    Spec.assertEqWith s "asks for its link" asks [Table.MkOffers 6]
    Spec.assertEqWith s "sees the least" (fmap Lobby.sees (Map.lookup 6 (Table.spectators added))) (Just Viewpoint.Public)
    Spec.assertEqWith s "dropped, no one told" gone [Table.MkCloses 6]
    Spec.assertEqWith s "the next" (Map.keys (Table.spectators again), fst (Table.called 7 again)) ([1, 4, 7], 4)

  Spec.it s "connects one with the code pasted for them, trimmed" $ do
    let pasted = fst (Table.update (Lobby.MkReplyCode (Lobby.MkSpectator 1)) (Text.pack " code\n") lobbied)
    Spec.assertEq s (snd (set (Lobby.MkConnect (Lobby.MkSpectator 1)) pasted)) [Table.MkConnects 1 (Text.pack "code")]

  Spec.it s "lets one watch at their page's first word, under a listed name, and heeds nothing it says after" $ do
    let (joined, asks) = Table.heard 1 (hello "Sam") lobbied
    Spec.assertEqWith s "told, then let in" asks [Table.MkTells (Change.MkSpectator 1 (Just (Text.pack "Sam")) (Change.MkWatches Viewpoint.Public)), Table.MkAdmits 1]
    Spec.assertEqWith s "watching" (Table.watching joined) (Map.fromList [(1, Viewpoint.Public), (4, Viewpoint.EverySeat)])
    Spec.assertEqWith s "after" (fmap (\message -> Table.heard 1 message joined) [hello "Zoe", Link.MkConcede, Link.MkReady True []]) (replicate 3 (joined, []))
    Spec.assertEqWith s "no listed name" (Table.called 1 (fst (Table.heard 1 (hello "Mallory") lobbied))) (1, Nothing)
    Spec.assertEqWith s "nothing but a hello first" (Table.heard 1 Link.MkConcede lobbied) (lobbied, [])

  Spec.it s "tells everyone of a level only once one watching has another" $ do
    let sees n value = snd (Table.update (Lobby.MkSees n) (Text.pack value) lobbied)
    Spec.assertEqWith s "changed" (sees 4 "public") [Table.MkShows 4 Viewpoint.EverySeat, Table.MkTells (zoe (Change.MkSees Viewpoint.Public))]
    Spec.assertEqWith s "the same, nonsense, and one not connected" [sees 4 "hands", sees 4 "nonsense", sees 1 "everything"] [[], [], []]

  Spec.it s "ends the watching of one removed, and offers one whose connection closed a new link, telling everyone of each" $ do
    Spec.assertEqWith s "removed" (snd (set (Lobby.MkDropSpectator 4) lobbied)) [Table.MkEnds 4, Table.MkTells (zoe Change.MkLeft)]
    let (lost, asks) = Table.dropped 4 (Text.pack "Gone.") lobbied
    Spec.assertEqWith s "lost" asks [Table.MkOffers 4, Table.MkTells (zoe Change.MkLeft)]
    Spec.assertEqWith s "no longer watching, what they saw kept" (Table.watching lost, fmap Lobby.sees (Map.lookup 4 (Table.spectators lost))) (Map.empty, Just Viewpoint.EverySeat)
    Spec.assertEqWith s "one never connected, or gone" (fmap (\n -> snd (Table.dropped n (Text.pack "Gone.") lobbied)) [1, 9]) [[Table.MkOffers 1], []]

  Spec.it s "words each change by the spectator's name and number" $ do
    Spec.assertEq s (fmap (Change.sentence Wording.unnamed) [zoe (Change.MkWatches Viewpoint.Public), zoe (Change.MkSees Viewpoint.Everything), Change.MkSpectator 1 Nothing Change.MkLeft]) (fmap Text.pack ["Zoe (Spectator 2) is watching and sees: Public information.", "Zoe (Spectator 2) now sees: Everything.", "Spectator 1 stopped watching."])
