{-# LANGUAGE Safe #-}

module Parun.Web.TableSpec where

import qualified Data.Map.Strict as Map
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Play.Wording as Wording
import qualified Parun.Spec as Spec
import qualified Parun.Types.Naming as Naming
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.Viewpoint as Viewpoint
import qualified Parun.Web.Change as Change
import qualified Parun.Web.Html as Html
import qualified Parun.Web.Link as Link
import qualified Parun.Web.Lobby as Lobby
import qualified Parun.Web.Name as Name
import qualified Parun.Web.Route as Route
import qualified Parun.Web.Seating as Seating
import qualified Parun.Web.Table as Table

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Web.Table" $ do
  let set event = Table.update (Table.MkInvites event) Text.empty
      -- Two the lobby invited, on links 1 and 4, the second connected.
      lobbied = Table.new 6 (Map.fromList [(1, (Lobby.newInvite 1) {Lobby.link = Just (Text.pack "https://example.test/#offer")}), (4, (Lobby.newInvite 4) {Lobby.connected = True, Lobby.sees = Viewpoint.EverySeat, Lobby.guestName = Name.listed (Text.pack "Zoe")})])
      hello name = Link.MkHello (Just (Text.pack name)) Nothing
      zoe = Change.MkSpectator 2 (Just (Text.pack "Zoe"))
      -- The host's page playing the first so many of the seats.
      seated n = Seating.new [] (Set.fromList (fmap PlayerId.MkPlayerId (take n [0 ..]))) Map.empty
      seats = Table.holders 5 (Map.fromList [(PlayerId.MkPlayerId 1, Link.MkHandedOver)]) (seated 2) {Seating.waiting = [(PlayerId.MkPlayerId 4, Link.MkPerson Nothing, Just 7)]} (Map.fromList [(PlayerId.MkPlayerId 2, True), (PlayerId.MkPlayerId 3, False)])
      text table = Html.toText (Table.view Wording.unnamed seats table)
      missing pieces page = filter (\piece -> not (Text.isInfixOf (Text.pack piece) page)) pieces

  Spec.it s "says who plays each seat: the host, another at its screen, a guest there or down, a bot" $ do
    Spec.assertEqWith s "each" (fmap snd seats) [Table.MkYou False, Table.MkHere, Table.MkGuest True, Table.MkGuest False, Table.MkArriving]
    Spec.assertEqWith s "a watching host has none" (fmap snd (Table.holders 2 Map.empty (seated 0) Map.empty)) [Table.MkBot, Table.MkBot]
    Spec.assertEqWith s "a second seat of the host's" (fmap snd (Table.holders 2 (Map.singleton (PlayerId.MkPlayerId 1) Link.MkYours) (seated 2) Map.empty)) [Table.MkYou False, Table.MkYou False]
    Spec.assertEqWith s "the host's alone" (fmap snd (Table.holders 2 Map.empty (seated 1) Map.empty)) [Table.MkYou True, Table.MkBot]
    Spec.assertEqWith s "on the screen" (missing ["Player 5", ">You<", "A player on this screen", "Playing from another browser<", "their connection down", "A bot"] (text lobbied)) []

  Spec.it s "lists each spectator, connected or not, with what they see, and the way back to the game" $ do
    Spec.assertEqWith s "shown" (missing ["Spectator 1<", "Zoe (Spectator 2)", "id=\"sees-1\"", "id=\"sees-4\"", "id=\"invite-reply-spectator-1\"", "Every player's hand", "Invite a spectator", "Back to the game"] (text lobbied)) []

  Spec.it s "invites one on a link no other had, numbered after every other, and lets a link go with its invite" $ do
    let (added, asks) = set Lobby.MkAddSpectator lobbied
        (dropped, gone) = set (Lobby.MkDropSpectator 6) added
        (again, _) = set Lobby.MkAddSpectator dropped
    Spec.assertEqWith s "asks for its link" asks [Table.MkOffers 6 Route.MkSpectating]
    Spec.assertEqWith s "sees the least" (fmap Lobby.sees (Map.lookup 6 (Table.spectators added))) (Just Viewpoint.Public)
    Spec.assertEqWith s "dropped, no one told" gone [Table.MkCloses 6]
    Spec.assertEqWith s "the next" (Map.keys (Table.spectators again), fst (Table.called 7 again)) ([1, 4, 7], 4)

  Spec.it s "connects one with the code pasted for them, trimmed" $ do
    let pasted = fst (Table.update (Table.MkInvites (Lobby.MkReplyCode (Lobby.MkSpectator 1))) (Text.pack " code\n") lobbied)
    Spec.assertEq s (snd (set (Lobby.MkConnect (Lobby.MkSpectator 1)) pasted)) [Table.MkConnects 1 (Text.pack "code")]

  Spec.it s "lets one watch at their page's first word, under a listed name, and heeds nothing it says after" $ do
    let (joined, asks) = Table.heard 1 (hello "Sam") lobbied
    Spec.assertEqWith s "told, then let in" asks [Table.MkTells (Change.MkSpectator 1 (Just (Text.pack "Sam")) (Change.MkWatches Viewpoint.Public)), Table.MkAdmits 1]
    Spec.assertEqWith s "watching" (Table.watching joined) (Map.fromList [(1, Viewpoint.Public), (4, Viewpoint.EverySeat)])
    Spec.assertEqWith s "after" (fmap (\message -> Table.heard 1 message joined) [hello "Zoe", Link.MkConcede, Link.MkReady True []]) (replicate 3 (joined, []))
    Spec.assertEqWith s "no listed name" (Table.called 1 (fst (Table.heard 1 (hello "Mallory") lobbied))) (1, Nothing)
    Spec.assertEqWith s "nothing but a hello first" (Table.heard 1 Link.MkConcede lobbied) (lobbied, [])

  Spec.it s "tells everyone of a level only once one watching has another" $ do
    let sees n value = snd (Table.update (Table.MkInvites (Lobby.MkSees n)) (Text.pack value) lobbied)
    Spec.assertEqWith s "changed" (sees 4 "public") [Table.MkShows 4 Viewpoint.EverySeat, Table.MkTells (zoe (Change.MkSees Viewpoint.Public))]
    Spec.assertEqWith s "the same, nonsense, and one not connected" [sees 4 "hands", sees 4 "nonsense", sees 1 "everything"] [[], [], []]

  Spec.it s "ends the watching of one removed, and offers one whose connection closed a new link, telling everyone of each" $ do
    Spec.assertEqWith s "removed" (snd (set (Lobby.MkDropSpectator 4) lobbied)) [Table.MkEnds 4, Table.MkTells (zoe Change.MkLeft)]
    let (lost, asks) = Table.dropped 4 (Text.pack "Gone.") lobbied
    Spec.assertEqWith s "lost" asks [Table.MkOffers 4 Route.MkSpectating, Table.MkTells (zoe Change.MkLeft)]
    Spec.assertEqWith s "no longer watching, what they saw kept" (Table.watching lost, fmap Lobby.sees (Map.lookup 4 (Table.spectators lost))) (Map.empty, Just Viewpoint.EverySeat)
    Spec.assertEqWith s "one never connected, or gone" (fmap (\n -> snd (Table.dropped n (Text.pack "Gone.") lobbied)) [1, 9]) [[Table.MkOffers 1 Route.MkSpectating], []]

  Spec.it s "words each change by the spectator's name and number" $ do
    Spec.assertEq s (fmap (Change.sentence Wording.unnamed) [zoe (Change.MkWatches Viewpoint.Public), zoe (Change.MkSees Viewpoint.Everything), Change.MkSpectator 1 Nothing Change.MkLeft]) (fmap Text.pack ["Zoe (Spectator 2) is watching and sees: Public information.", "Zoe (Spectator 2) now sees: Everything.", "Spectator 1 stopped watching."])

  Spec.it s "gives a guest's seat to a bot once the host says so when asked, and no seat of another at the host's screen or one out of the game" $ do
    let did event = Table.update event Text.empty
        seat = PlayerId.MkPlayerId
        asked = fst (did (Table.MkAsksBot (seat 2)) lobbied)
        tapped label table = Html.labelled (Text.pack "button") (Text.pack label) (Table.view Wording.unnamed seats table) >>= \path -> Html.handler (Text.pack "click") path (Table.view Wording.unnamed seats table)
    Spec.assertEqWith s "asked first" (snd (did (Table.MkAsksBot (seat 2)) lobbied), snd (did (Table.MkGivesBot (seat 2)) lobbied)) ([], [])
    Spec.assertEqWith s "offered, then confirmed or not" (tapped "Let a bot play this seat" lobbied, tapped "Let a bot play" asked, tapped "Cancel" asked) (Just (Table.MkAsksBot (seat 2)), Just (Table.MkGivesBot (seat 2)), Just Table.MkKeeps)
    Spec.assertEqWith s "says what it does" (missing ["Let a bot play Player 3's seat? The game ends for them"] (text asked)) []
    Spec.assertEqWith s "given" (did (Table.MkGivesBot (seat 2)) asked) (lobbied, [Table.MkGives (seat 2)])
    Spec.assertEqWith s "kept" (did Table.MkKeeps asked) (lobbied, [])
    let gone = fst (Table.departed (Set.fromList [seat 2, seat 3]) asked)
        offered = Text.count (Text.pack ">Let a bot play this seat<") . text
    Spec.assertEqWith s "the guests' two alone, asked of the one, then none" (fmap offered [lobbied, asked, gone]) [2, 1, 0]
    Spec.assertEqWith s "why" (Text.count (Text.pack "Out of the game") (text gone), Table.asking gone) (2, Nothing)

  Spec.it s "gives the host's own seat to a bot once the host says so when asked, told it is for good, only where no other seat is played on this screen" $ do
    let host = PlayerId.MkPlayerId 0
        did event = Table.update event Text.empty
        drawn n sitting = Table.view Wording.unnamed (Table.holders 3 sitting (seated n) Map.empty)
        tapped label shown = Html.labelled (Text.pack "button") (Text.pack label) shown >>= \path -> Html.handler (Text.pack "click") path shown
        mine = "Let a bot play my seat"
        asked = fst (did (Table.MkAsksBot host) lobbied)
        beside = Map.singleton (PlayerId.MkPlayerId 1)
    Spec.assertEqWith s "offered" (tapped mine (drawn 1 Map.empty lobbied)) (Just (Table.MkAsksBot host))
    Spec.assertEqWith s "not beside another player, or a second seat of the host's, nor to a host who watches" (fmap (tapped mine) [drawn 2 (beside Link.MkHandedOver) lobbied, drawn 2 (beside Link.MkYours) lobbied, drawn 0 Map.empty lobbied]) [Nothing, Nothing, Nothing]
    Spec.assertEqWith s "says what it does" (missing ["Let a bot play your seat? This can't be undone", "closing it stops the game for everyone"] (Html.toText (drawn 1 Map.empty asked))) []
    Spec.assertEqWith s "asked, then confirmed or not" (tapped mine (drawn 1 Map.empty asked), tapped "Let a bot play" (drawn 1 Map.empty asked)) (Nothing, Just (Table.MkGivesBot host))
    Spec.assertEqWith s "given" (did (Table.MkGivesBot host) asked) (lobbied, [Table.MkGives host])

  Spec.it s "invites a player to a bot's seat over a link of their own, and has them play it at their page's first word, under a listed name" $ do
    let did event = Table.update event Text.empty
        seat = PlayerId.MkPlayerId 1
        bots = Table.holders 2 Map.empty (seated 1) Map.empty
        shown table = Html.toText (Table.view Wording.unnamed bots table)
        (offered, asks) = did (Table.MkOffersSeat seat) lobbied
        linked = Table.offered 6 (Text.pack "https://example.test/#seat") offered
        pasted = fst (Table.update (Table.MkInvites (Lobby.MkReplyCode (Lobby.MkPlayer 1))) (Text.pack " code\n") linked)
    Spec.assertEqWith s "offered" (missing ["Invite a player<"] (shown lobbied)) []
    Spec.assertEqWith s "their link, joining a game under way" (asks, Table.nextLink offered) ([Table.MkOffers 6 Route.MkUnderWay], 7)
    Spec.assertEqWith s "one invite a seat" (did (Table.MkOffersSeat seat) offered) (offered, [])
    Spec.assertEqWith s "shown" (missing ["https://example.test/#seat", "id=\"invite-reply-1\"", "Take the invite back"] (shown linked)) []
    Spec.assertEqWith s "connects them" (snd (did (Table.MkInvites (Lobby.MkConnect (Lobby.MkPlayer 1))) pasted)) [Table.MkConnects 6 (Text.pack "code")]
    Spec.assertEqWith s "theirs to hear until then" (fmap (Table.invites 6) [lobbied, linked]) [False, True]
    Spec.assertEqWith s "seated" (Table.heard 6 (hello "Zoe") linked) (lobbied {Table.nextLink = 7}, [Table.MkSits 6 seat (Name.listed (Text.pack "Zoe"))])
    Spec.assertEqWith s "no listed name" (snd (Table.heard 6 (hello "Mallory") linked)) [Table.MkSits 6 seat Nothing]
    Spec.assertEqWith s "nothing but a hello first" (Table.heard 6 Link.MkConcede linked) (linked, [])
    let (again, renews) = Table.dropped 6 (Text.pack "Gone.") linked
    Spec.assertEqWith s "a code that does not connect, a new link, no one told" (renews, Table.seatOffered 6 again) ([Table.MkOffers 6 Route.MkUnderWay], Just seat)
    Spec.assertEqWith s "taken back" (did (Table.MkWithdraws seat) linked) (lobbied {Table.nextLink = 7}, [Table.MkCloses 6])
    -- CR 800.4a: the seat left the game.
    let (left, closes) = Table.departed (Set.singleton seat) linked
    Spec.assertEqWith s "gone with the seat" (closes, Table.offers left, did (Table.MkOffersSeat seat) left) ([Table.MkCloses 6], Map.empty, (left, []))

  Spec.it s "offers a bot's seat to a spectator who has only ever seen public information, one offer a seat and one a spectator, and has them play it once they say yes" $ do
    let did event = Table.update event Text.empty
        seat = PlayerId.MkPlayerId 1
        other = PlayerId.MkPlayerId 2
        -- Spectator 1 on link 1, at public.
        joined = fst (Table.heard 1 (hello "Sam") lobbied)
        bots = Table.holders 3 Map.empty (seated 1) Map.empty
        drawn = Table.view Wording.unnamed bots
        tapped label table = Html.labelled (Text.pack "button") (Text.pack label) (drawn table) >>= \path -> Html.handler (Text.pack "click") path (drawn table)
        (offered, asks) = did (Table.MkProposesSeat seat 1) joined
        takes yes = Table.heard 1 (Link.MkTakes seat yes)
        shows' value = Table.update (Table.MkInvites (Lobby.MkSees 1)) (Text.pack value)
    Spec.assertEqWith s "a button for the one it may be offered to" (tapped "Offer it to Sam (Spectator 1)" joined, tapped "Offer it to Zoe (Spectator 2)" joined) (Just (Table.MkProposesSeat seat 1), Nothing)
    Spec.assertEqWith s "said" (missing ["Once you show them more, they can't be offered a seat", "Can't be offered a seat: they have seen more than public information."] (Html.toText (drawn joined))) []
    Spec.assertEqWith s "tells them" asks [Table.MkProposes 1 (Just seat)]
    Spec.assertEqWith s "shown" (missing ["Offered to Sam (Spectator 1).", "Showing them more takes back the seat you offered"] (Html.toText (drawn offered)), tapped "Take the offer back" offered) ([], Just (Table.MkWithdraws seat))
    Spec.assertEqWith s "one a seat, invites among them, and one a spectator" (fmap (\event -> did event offered) [Table.MkProposesSeat seat 1, Table.MkOffersSeat seat, Table.MkProposesSeat other 1]) (replicate 3 (offered, []))
    Spec.assertEqWith s "never one shown more, or not connected" (did (Table.MkProposesSeat seat 4) joined, did (Table.MkProposesSeat seat 1) lobbied) ((joined, []), (lobbied, []))
    let (sat, sits) = takes True offered
    Spec.assertEqWith s "yes" (sits, Map.keys (Table.spectators sat), Table.invites 1 sat, Table.proposed sat) ([Table.MkSits 1 seat (Name.listed (Text.pack "Sam"))], [4], False, Map.empty)
    Spec.assertEqWith s "yes again, unoffered, or to another seat" [takes True sat, takes True joined, Table.heard 1 (Link.MkTakes other True) offered, Table.heard 4 (Link.MkTakes seat True) offered] [(sat, []), (joined, []), (offered, []), (offered, [])]
    let (refused, none) = takes False offered
    Spec.assertEqWith s "no" (none, Table.proposed refused, missing ["Sam (Spectator 1) said no thanks."] (Html.toText (drawn refused))) ([], Map.empty, [])
    Spec.assertEqWith s "taken back" (did (Table.MkWithdraws seat) offered) (joined, [Table.MkProposes 1 Nothing])
    Spec.assertEqWith s "gone with the seat (CR 800.4a), and none after" (snd (Table.departed (Set.singleton seat) offered), snd (did (Table.MkProposesSeat seat 1) (fst (Table.departed (Set.singleton seat) offered)))) ([Table.MkProposes 1 Nothing], [])
    Spec.assertEqWith s "gone with them" (fmap Table.proposed [fst (set (Lobby.MkDropSpectator 1) offered), fst (Table.dropped 1 (Text.pack "Gone.") offered)]) [Map.empty, Map.empty]
    -- Shown more, then less again: by what this page keeps, not its buttons.
    let (raised, more) = shows' "hands" offered
        lowered = fst (shows' "public" raised)
        rejoined = fst (Table.heard 1 (hello "Sam") (fst (Table.dropped 1 (Text.pack "Gone.") lowered)))
    Spec.assertEqWith s "ends as they see more, told first" more [Table.MkProposes 1 Nothing, Table.MkShows 1 Viewpoint.Public, Table.MkTells (Change.MkSpectator 1 (Just (Text.pack "Sam")) (Change.MkSees Viewpoint.EverySeat))]
    Spec.assertEqWith s "and is gone" (Table.proposed raised) Map.empty
    Spec.assertEqWith s "refused from then on" (fmap (\table -> (snd (did (Table.MkProposesSeat seat 1) table), snd (takes True table), snd (takes True table {Table.proposed = Map.singleton seat 1}))) [raised, lowered, rejoined]) (replicate 3 ([], [], []))

  Spec.it s "words each seat's change by who plays it, and the name it had" $ do
    let called = Naming.MkNaming (Map.singleton (PlayerId.MkPlayerId 1) (Text.pack "Noah"))
    Spec.assertEq s (fmap (Change.sentence called) [Change.MkBotSeated (PlayerId.MkPlayerId 1), Change.MkPlayerSeated (PlayerId.MkPlayerId 1) (Just (Text.pack "Zoe")) Nothing, Change.MkPlayerSeated (PlayerId.MkPlayerId 1) Nothing Nothing, Change.MkPlayerSeated (PlayerId.MkPlayerId 1) (Just (Text.pack "Zoe")) (Just 2)]) (fmap Text.pack ["A bot now plays Noah's seat.", "Zoe now plays Noah's seat.", "Someone new now plays Noah's seat.", "Zoe (Spectator 2) now plays Noah's seat."])
