{-# LANGUAGE Safe #-}

-- | The screen of who is at the table of a game under way (#13303), which its
-- host opens from the game's menu: every seat and who plays it, a guest's or
-- the host's own to give to a bot and a bot's to invite a player to; and the
-- spectators, each to invite, show another level, or remove, as the lobby has
-- them (Parun.Web.Lobby). A bot's seat may be offered to a spectator who has
-- only ever been shown public information, who says yes or no. It says what to do about each ('Ask') and
-- knows of no channel: Parun.Browser.Shell does it.
module Parun.Web.Table where

import qualified Control.Monad as Monad
import qualified Data.Foldable as Foldable
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified Numeric.Natural as Natural
import qualified Parun.Extra.Int as Int
import qualified Parun.Extra.Natural as Natural.Extra
import qualified Parun.Play.Wording as Wording
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.Naming as Naming
import qualified Parun.Types.Player as Player
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.Status as Status
import qualified Parun.Types.Viewpoint as Viewpoint
import qualified Parun.Web.Change as Change
import qualified Parun.Web.Element as Element
import qualified Parun.Web.Html as Html
import qualified Parun.Web.Icon as Icon
import qualified Parun.Web.Link as Link
import qualified Parun.Web.Lobby as Lobby
import qualified Parun.Web.Name as Name
import qualified Parun.Web.Route as Route
import qualified Parun.Web.Seating as Seating

-- | The spectators of a game and those invited to its seats, by their links'
-- numbers.
data Table = MkTable
  { -- | Each still invited, or connected and watching.
    spectators :: Map.Map Int Lobby.Invite,
    -- | What number each is called by in the game, from one, never another's
    -- once it goes (Change.spectator).
    numbers :: Map.Map Int Natural.Natural,
    -- | Each bot's seat a player is invited to, with their invite, until they
    -- connect.
    offers :: Map.Map PlayerId.PlayerId Lobby.Invite,
    -- | Each bot's seat offered to a spectator, by their link's number, until
    -- they answer; none of 'offers', and one a spectator at most.
    proposed :: Map.Map PlayerId.PlayerId Int,
    -- | The spectator who last said no to each seat.
    declined :: Map.Map PlayerId.PlayerId Int,
    -- | Every link number ever shown more than public information in this game
    -- ('unspoiled').
    spoiled :: Set.Set Int,
    -- | The seat, a guest's or the host's own, the host is asked whether to
    -- give to a bot.
    asking :: Maybe PlayerId.PlayerId,
    -- | The seats that left the game (CR 800.4a), which no one takes over.
    out :: Set.Set PlayerId.PlayerId,
    -- | The link number the next one takes, which none took before.
    nextLink :: Int
  }
  deriving (Eq, Show)

data Event
  = -- | Something done about a spectator, or the invite to the seat at a
    -- place, as in the lobby.
    MkInvites Lobby.Event
  | -- | Asks whether to give this seat to a bot.
    MkAsksBot PlayerId.PlayerId
  | -- | Gives it.
    MkGivesBot PlayerId.PlayerId
  | -- | Leaves the seat asked about to its player.
    MkKeeps
  | -- | Invites a player to this seat.
    MkOffersSeat PlayerId.PlayerId
  | -- | Offers this seat to the spectator of this link number.
    MkProposesSeat PlayerId.PlayerId Int
  | -- | Takes that invite, or offer, back.
    MkWithdraws PlayerId.PlayerId
  | -- | Back to the game.
    MkClose
  deriving (Eq, Show)

-- | What the host's page does about the one a link number is for.
data Ask
  = -- | Makes their link, to the join screen of this stage.
    MkOffers Int Route.Stage
  | -- | Connects them with this reply code.
    MkConnects Int Text.Text
  | -- | Lets go the link of one not connected yet.
    MkCloses Int
  | -- | Tells one watching that they no longer do, and lets their link go.
    MkEnds Int
  | -- | Shows one watching another level than this one.
    MkShows Int Viewpoint.Viewpoint
  | -- | Lets one just connected watch.
    MkAdmits Int
  | -- | Tells every player and spectator of this, one not let in yet aside.
    MkTells Change.Change
  | -- | Tells one watching that this seat is offered them, or none any longer.
    MkProposes Int (Maybe PlayerId.PlayerId)
  | -- | Has the one just connected, or watching until now, play this seat,
    -- under this name, if any.
    MkSits Int PlayerId.PlayerId (Maybe Name.Name)
  | -- | Has a bot play this seat.
    MkGives PlayerId.PlayerId
  deriving (Eq, Show)

-- | Who plays a seat.
data Holder
  = -- | The host, and whether that is the only seat played on this screen.
    MkYou Bool
  | -- | Another player at the host's screen.
    MkHere
  | -- | A guest, whether connected or not.
    MkGuest Bool
  | MkBot
  | -- | A bot, the player invited connected and to play it once it has decided
    -- the question it was asked.
    MkArriving
  deriving (Eq, Show)

-- | A game's spectators as it starts, those the lobby invited, `next` the
-- number its next invite would take.
new :: Int -> Map.Map Int Lobby.Invite -> Table
new next invited = noting (MkTable invited (Map.fromList (zip (Map.keys invited) [1 ..])) Map.empty Map.empty Map.empty Set.empty Nothing Set.empty next)

-- | The table with each spectator who now sees more than public information
-- noted as having.
noting :: Table -> Table
noting table = table {spoiled = spoiled table <> Map.keysSet (Map.filter (/= Viewpoint.Public) (watching table))}

-- | Whether the one of this link number watches and has seen nothing but
-- public information, so that they may play a seat (CR 400.2).
unspoiled :: Int -> Table -> Bool
unspoiled n table = Map.lookup n (watching table) == Just Viewpoint.Public && Set.notMember n (spoiled table)

-- | A spectator's number and name, as a change told of them has them
-- (Change.MkSpectator): only a name on the list.
called :: Int -> Table -> (Natural.Natural, Maybe Text.Text)
called n table = (Map.findWithDefault 0 n (numbers table), Map.lookup n (spectators table) >>= Lobby.guestName >>= Name.onWire)

-- | The change that this spectator now watches so.
attends :: Int -> Table -> Change.Attending -> Change.Change
attends n table = uncurry Change.MkSpectator (called n table)

-- | What each spectator watching sees.
watching :: Table -> Map.Map Int Viewpoint.Viewpoint
watching = fmap Lobby.sees . Map.filter Lobby.connected . spectators

-- | Who watches now, as everyone is told it.
present :: Table -> [Change.Change]
present table = do
  (n, level) <- Map.toList (watching table)
  pure (attends n table (Change.MkWatches level))

-- | The table after an event, the value typed or chosen being `typed`, and
-- what to do about it.
update :: Event -> Text.Text -> Table -> (Table, [Ask])
update event typed table = case event of
  MkInvites (Lobby.MkReplyCode (Lobby.MkPlayer i)) -> (offering (seatAt i) (\invite -> invite {Lobby.replyCode = typed}) table, [])
  MkInvites (Lobby.MkConnect (Lobby.MkPlayer i)) -> (table, foldMap (\invite -> [MkConnects (Lobby.linkNumber invite) (Text.strip (Lobby.replyCode invite))]) (Map.lookup (seatAt i) (offers table)))
  MkInvites watching' -> onlooked watching' typed table
  MkAsksBot seat -> (table {asking = Just seat}, [])
  MkGivesBot seat
    | asking table == Just seat -> (table {asking = Nothing}, [MkGives seat])
    | otherwise -> (table, [])
  MkKeeps -> (table {asking = Nothing}, [])
  MkOffersSeat seat
    | taken seat table -> (table, [])
    | otherwise -> (table {offers = Map.insert seat (Lobby.newInvite (nextLink table)) (offers table), nextLink = nextLink table + 1}, [MkOffers (nextLink table) Route.MkUnderWay])
  MkProposesSeat seat n
    | taken seat table || Foldable.elem n (proposed table) || not (unspoiled n table) -> (table, [])
    | otherwise -> (table {proposed = Map.insert seat n (proposed table), declined = Map.delete seat (declined table)}, [MkProposes n (Just seat)])
  MkWithdraws seat -> withdrawn (Set.singleton seat) table
  MkClose -> (table {asking = Nothing}, [])

-- | The seat at this place at the table.
seatAt :: Int -> PlayerId.PlayerId
seatAt = PlayerId.MkPlayerId . Int.toNaturalSaturating

-- | Whether a player is invited to this seat, or a spectator offered it, or
-- it is out of the game.
taken :: PlayerId.PlayerId -> Table -> Bool
taken seat table = Map.member seat (offers table) || Map.member seat (proposed table) || Set.member seat (out table)

-- | The table with the invites to these seats, and offers of them, taken back.
withdrawn :: Set.Set PlayerId.PlayerId -> Table -> (Table, [Ask])
withdrawn seats table =
  let (gone, kept) = Map.partitionWithKey (\seat _ -> Set.member seat seats) (offers table)
      (over, standing) = Map.partitionWithKey (\seat _ -> Set.member seat seats) (proposed table)
   in (table {offers = kept, proposed = standing}, fmap (MkCloses . Lobby.linkNumber) (Map.elems gone) <> fmap (\n -> MkProposes n Nothing) (Map.elems over))

-- | The table with no seat offered to the one of this link number.
unoffered :: Int -> Table -> Table
unoffered n table = table {proposed = Map.filter (/= n) (proposed table)}

-- | The table once these seats have left the game, no invite to one standing.
departed :: Set.Set PlayerId.PlayerId -> Table -> (Table, [Ask])
departed seats table = withdrawn seats table {out = seats, asking = Monad.mfilter (\seat -> Set.notMember seat seats) (asking table)}

-- | The seats whose players have left this game (CR 800.4a).
departures :: GameState.GameState -> Set.Set PlayerId.PlayerId
departures = Map.keysSet . Map.filter ((/= Status.Playing) . Player.status) . GameState.players

-- | 'update' of the spectators.
onlooked :: Lobby.Event -> Text.Text -> Table -> (Table, [Ask])
onlooked event typed table =
  let (next, after) = Lobby.onlooked event typed (nextLink table) (spectators table)
      named = Foldable.foldl' (\ns n -> Map.insert n (Natural.Extra.length ns + 1) ns) (numbers table) (Map.keys (Map.difference after (numbers table)))
      asks = case event of
        Lobby.MkAddSpectator -> [MkOffers (nextLink table) Route.MkSpectating]
        Lobby.MkDropSpectator n -> foldMap (\invite -> if Lobby.connected invite then [MkEnds n, MkTells (attends n table Change.MkLeft)] else [MkCloses n]) (Map.lookup n (spectators table))
        Lobby.MkSees n -> do
          Just before <- [Map.lookup n (watching table)]
          Just level <- [Lobby.sees <$> Map.lookup n after]
          Monad.guard (level /= before)
          (MkProposes n Nothing <$ Monad.guard (level /= Viewpoint.Public && Foldable.elem n (proposed table)))
            <> [MkShows n before, MkTells (attends n table (Change.MkSees level))]
        Lobby.MkConnect (Lobby.MkSpectator n) -> foldMap (\invite -> [MkConnects n (Text.strip (Lobby.replyCode invite))]) (Map.lookup n (spectators table))
        _ -> []
      -- An offer ends as they go or see more.
      standing = Map.filter (\n -> maybe False ((== Viewpoint.Public) . Lobby.sees) (Map.lookup n after)) (proposed table)
   in (noting table {spectators = after, numbers = named, proposed = standing, nextLink = next}, asks)

-- | The seat the one of this link number is invited to, if any.
seatOffered :: Int -> Table -> Maybe PlayerId.PlayerId
seatOffered n = Maybe.listToMaybe . Map.keys . Map.filter ((== n) . Lobby.linkNumber) . offers

-- | Whether this link number is a spectator's, or that of one invited to a
-- seat and not yet its player.
invites :: Int -> Table -> Bool
invites n table = Map.member n (spectators table) || Maybe.isJust (seatOffered n table)

-- | The table with this one's link made.
offered :: Int -> Text.Text -> Table -> Table
offered n url = adjust n (\invite -> invite {Lobby.link = Just url})

-- | The table once the page of this one said this: its first Hello lets
-- them watch, or play the seat they were invited to, under the name it
-- gives; what a spectator says after changes nothing, but their answer to the
-- seat offered them as it stands: yes makes them its player, no spectator any
-- longer.
heard :: Int -> Link.Message -> Table -> (Table, [Ask])
heard n message table = case (message, Map.lookup n (spectators table)) of
  (Link.MkHello name _, Nothing)
    | Just seat <- seatOffered n table -> (table {offers = Map.delete seat (offers table)}, [MkSits n seat (name >>= Name.listed)])
  (Link.MkHello name _, Just invite)
    | not (Lobby.connected invite) ->
        let after = adjust n (\i -> i {Lobby.connected = True, Lobby.guestName = name >>= Name.listed, Lobby.inviteProblem = Nothing}) table
         in (noting after, [MkTells (attends n after (Change.MkWatches (Lobby.sees invite))), MkAdmits n])
  (Link.MkTakes seat yes, Just invite)
    | Map.lookup seat (proposed table) == Just n ->
        let after = unoffered n table
         in if yes && unspoiled n table
              then (after {spectators = Map.delete n (spectators table)}, [MkSits n seat (Lobby.guestName invite)])
              else (after {declined = Map.insert seat n (declined after)}, [])
  _ -> (table, [])

-- | The table once this one's channel closed, or said what does not
-- read, saying why: a new link to send, under the same number.
dropped :: Int -> Text.Text -> Table -> (Table, [Ask])
dropped n why table = case Map.lookup n (spectators table) of
  Just invite -> (unoffered n (adjust n (Lobby.renewed why) table), MkOffers n Route.MkSpectating : (Monad.guard (Lobby.connected invite) *> [MkTells (attends n table Change.MkLeft)]))
  Nothing
    | Maybe.isJust (seatOffered n table) -> (adjust n (Lobby.renewed why) table, [MkOffers n Route.MkUnderWay])
    | otherwise -> (table, [])

-- | The table with the invite of this link number, a spectator's or one to a
-- seat, changed so.
adjust :: Int -> (Lobby.Invite -> Lobby.Invite) -> Table -> Table
adjust n f table = maybe id (\seat -> offering seat f) (seatOffered n table) table {spectators = Map.adjust f n (spectators table)}

-- | The table with the invite to this seat changed so.
offering :: PlayerId.PlayerId -> (Lobby.Invite -> Lobby.Invite) -> Table -> Table
offering seat f table = table {offers = Map.adjust f seat (offers table)}

-- | Who plays each of this many seats, seated so: those here the host's but
-- where another sits at their screen (Link.Sitting), each guest's by whether
-- it is connected, and a bot the rest, one whose seat someone is to take over
-- so.
holders :: Natural.Natural -> Map.Map PlayerId.PlayerId Link.Sitting -> Seating.Seating -> Map.Map PlayerId.PlayerId Bool -> [(PlayerId.PlayerId, Holder)]
holders count sitting seating guests =
  let here = Seating.here seating
      holder seat
        | Set.member seat here = if Map.lookup seat sitting == Just Link.MkHandedOver then MkHere else MkYou (Set.size here == 1)
        | Just connected <- Map.lookup seat guests = MkGuest connected
        | Seating.expected seating seat = MkArriving
        | otherwise = MkBot
   in fmap (\seat -> (seat, holder seat)) (take (Natural.Extra.toIntSaturating count) (fmap PlayerId.MkPlayerId [0 ..]))

-- | The screen, the seats called as `naming` names them.
view :: Naming.Naming -> [(PlayerId.PlayerId, Holder)] -> Table -> Html.Html Event
view naming seats table =
  let row (seat, holder) =
        let who = Wording.player naming seat
            (face, plays) = case holder of
              MkYou _ -> (Element.string "Y", "You")
              MkHere -> (numbered seat, "A player on this screen")
              MkGuest True -> (numbered seat, "Playing from another browser")
              MkGuest False -> (numbered seat, "Playing from another browser, their connection down")
              MkBot -> (Icon.icon [] Icon.MkBot, "A bot")
              MkArriving -> (Icon.icon [] Icon.MkBot, "A bot, until it answers the question it was asked: then the player who takes it over")
            place = Natural.Extra.toIntSaturating (PlayerId.unwrap seat)
            gone = Set.member seat (out table)
            offer = Map.lookup seat (offers table)
            -- What the button and the question asked next say.
            (giving, warned) = case holder of
              MkYou _ -> ("Let a bot play my seat", Text.pack "Let a bot play your seat? This can't be undone: you can't play any seat again in this game. You watch it instead, seeing everything, and every player is told. Your page still runs the game, so closing it stops the game for everyone.")
              _ -> ("Let a bot play this seat", Text.pack "Let a bot play " <> who <> Text.pack "'s seat? The game ends for them, and their page says you gave the seat to a bot. You can invite a player to it later.")
            gives = [Element.button ["give-bot"] (MkAsksBot seat) [Element.string giving]]
            acts = case holder of
              _ | gone || asking table == Just seat -> []
              MkGuest _ -> gives
              MkBot -> case offer of
                Nothing
                  | Map.member seat (proposed table) -> [Element.button ["withdraw-seat"] (MkWithdraws seat) [Element.string "Take the offer back"]]
                  | otherwise ->
                      Element.button ["offer-seat"] (MkOffersSeat seat) [Element.string "Invite a player"]
                        : fmap (\n -> Element.button ["propose-seat"] (MkProposesSeat seat n) [Element.text (Text.pack "Offer it to " <> watcher n)]) (filter (\n -> unspoiled n table && Foldable.notElem n (proposed table)) (Map.keys (spectators table)))
                Just _ -> [Element.button ["withdraw-seat"] (MkWithdraws seat) [Element.string "Take the invite back"]]
              MkYou sole -> Monad.guard sole *> gives
              MkHere -> []
              MkArriving -> []
            confirming =
              Monad.guard (asking table == Just seat && not gone)
                *> [ Element.el
                       "div"
                       ["confirm", "confirm-bot"]
                       [Element.attr "role" (Text.pack "group"), Element.attr "aria-label" (Text.pack giving)]
                       [ Element.el "p" [] [] [Element.text warned],
                         Element.el "div" ["choices"] [] [Element.button ["primary", "confirm-give"] (MkGivesBot seat) [Element.string "Let a bot play"], Element.button ["keep-seat"] MkKeeps [Element.string "Cancel"]]
                       ]
                   ]
         in ( Text.pack (show (PlayerId.unwrap seat)),
              Element.el
                "div"
                (["lobby-seat"] <> (Monad.guard (Maybe.isJust offer) *> ["invite"]))
                [Element.attr "aria-label" who]
                $ [ Element.el
                      "div"
                      ["seat-pick"]
                      []
                      [ Element.el "span" ["seat-head"] [] [Element.el "span" ["avatar"] [] [face], Element.el "strong" ["seat-name"] [] [Element.text who]],
                        Element.el "span" ["seat-note", "muted"] [] [Element.string (if gone then "Out of the game" else plays)]
                      ]
                  ]
                  <> foldMap (\t -> [Element.el "p" ["seat-offered", "muted"] [] [Element.text t]]) (Monad.guard (holder == MkBot && not gone) *> answered seat)
                  <> foldMap (fmap (fmap MkInvites) . Lobby.inviteSteps (Lobby.MkPlayer place)) offer
                  <> confirming
                  <> (Monad.guard (not (Foldable.null acts)) *> [Element.el "div" ["seat-actions"] [] acts])
            )
      numbered seat = Element.string (show (PlayerId.unwrap seat + 1))
      watcher n = uncurry Change.spectator (called n table)
      -- What became of offering this seat.
      answered seat = case (Map.lookup seat (proposed table), Map.lookup seat (declined table)) of
        (Just n, _) -> Just (Text.pack "Offered to " <> watcher n <> Text.pack ". The bot plays on until they take it.")
        (_, Just n) -> Just (watcher n <> Text.pack " said no thanks.")
        _ -> Nothing
      labels = do
        (n, invite) <- Map.toList (spectators table)
        pure (watcher n, (n, invite))
      -- Whether a seat may be offered them, said before they are shown more.
      may n
        | Set.member n (spoiled table) = Just "Can't be offered a seat: they have seen more than public information."
        | unspoiled n table = Just (if Foldable.elem n (proposed table) then "Showing them more takes back the seat you offered, and they can't be offered one again." else "Once you show them more, they can't be offered a seat in this game.")
        | otherwise = Nothing
   in Element.el
        "main"
        ["lobby", "table-screen"]
        []
        [ Element.el "div" ["table-top"] [] [Element.el "h1" [] [] [Element.string "Table"], Element.button ["primary", "close-table"] MkClose [Element.string "Back to the game"]],
          Element.el "p" ["muted"] [] [Element.string "The game waits while this is open, any clock still running. Every player is told who plays each seat, who watches and what they see."],
          Element.el "span" ["eyebrow"] [Element.attr "id" (Text.pack "table-seats")] [Element.string "Seats"],
          Element.keyed "div" ["table-seats"] [Element.attr "role" (Text.pack "group"), Element.attr "aria-labelledby" (Text.pack "table-seats")] (fmap row seats),
          fmap MkInvites (Lobby.spectatorsView may labels)
        ]
