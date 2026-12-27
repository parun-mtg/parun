{-# LANGUAGE Safe #-}

-- | The screen of who is at the table of a game under way (#13303), which its
-- host opens from the game's menu: every seat and who plays it, and the
-- spectators, each to invite, show another level, or remove, as the lobby has
-- them (Parun.Web.Lobby). It says what to do about each spectator ('Ask') and
-- knows of no channel: Parun.Browser.Shell does it.
module Parun.Web.Table where

import qualified Control.Monad as Monad
import qualified Data.Foldable as Foldable
import qualified Data.Map.Strict as Map
import qualified Data.Text as Text
import qualified Numeric.Natural as Natural
import qualified Parun.Extra.Natural as Natural.Extra
import qualified Parun.Play.Wording as Wording
import qualified Parun.Types.Naming as Naming
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.Viewpoint as Viewpoint
import qualified Parun.Web.Change as Change
import qualified Parun.Web.Element as Element
import qualified Parun.Web.Html as Html
import qualified Parun.Web.Icon as Icon
import qualified Parun.Web.Link as Link
import qualified Parun.Web.Lobby as Lobby
import qualified Parun.Web.Name as Name

-- | The spectators of a game, by their links' numbers.
data Table = MkTable
  { -- | Each still invited, or connected and watching.
    spectators :: Map.Map Int Lobby.Invite,
    -- | What number each is called by in the game, from one, never another's
    -- once it goes (Change.spectator).
    numbers :: Map.Map Int Natural.Natural,
    -- | The link number the next one takes, which none took before.
    nextLink :: Int
  }
  deriving (Eq, Show)

data Event
  = -- | Something done about a spectator, as in the lobby.
    MkInvites Lobby.Event
  | -- | Back to the game.
    MkClose
  deriving (Eq, Show)

-- | What the host's page does about the spectator of a link number.
data Ask
  = -- | Makes their link.
    MkOffers Int
  | -- | Connects them with this reply code.
    MkConnects Int Text.Text
  | -- | Lets go the link of one not watching yet.
    MkCloses Int
  | -- | Tells one watching that they no longer do, and lets their link go.
    MkEnds Int
  | -- | Shows one watching another level than this one.
    MkShows Int Viewpoint.Viewpoint
  | -- | Lets one just connected watch.
    MkAdmits Int
  | -- | Tells every player and spectator of this, one not let in yet aside.
    MkTells Change.Change
  deriving (Eq, Show)

-- | Who plays a seat.
data Holder
  = -- | The host.
    MkYou
  | -- | Another player at the host's screen.
    MkHere
  | -- | A guest, whether connected or not.
    MkGuest Bool
  | MkBot
  deriving (Eq, Show)

-- | A game's spectators as it starts, those the lobby invited, `next` the
-- number its next invite would take.
new :: Int -> Map.Map Int Lobby.Invite -> Table
new next invited = MkTable invited (Map.fromList (zip (Map.keys invited) [1 ..])) next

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

-- | The spectators after an event, the value typed or chosen being `typed`,
-- and what to do about them.
update :: Lobby.Event -> Text.Text -> Table -> (Table, [Ask])
update event typed table =
  let (next, after) = Lobby.onlooked event typed (nextLink table) (spectators table)
      named = Foldable.foldl' (\ns n -> Map.insert n (Natural.Extra.length ns + 1) ns) (numbers table) (Map.keys (Map.difference after (numbers table)))
      asks = case event of
        Lobby.MkAddSpectator -> [MkOffers (nextLink table)]
        Lobby.MkDropSpectator n -> foldMap (\invite -> if Lobby.connected invite then [MkEnds n, MkTells (attends n table Change.MkLeft)] else [MkCloses n]) (Map.lookup n (spectators table))
        Lobby.MkSees n -> do
          Just before <- [Map.lookup n (watching table)]
          Just level <- [Lobby.sees <$> Map.lookup n after]
          Monad.guard (level /= before)
          [MkShows n before, MkTells (attends n table (Change.MkSees level))]
        Lobby.MkConnect (Lobby.MkSpectator n) -> foldMap (\invite -> [MkConnects n (Text.strip (Lobby.replyCode invite))]) (Map.lookup n (spectators table))
        _ -> []
   in (MkTable after named next, asks)

-- | The spectators with this one's link made.
offered :: Int -> Text.Text -> Table -> Table
offered n url = adjust n (\invite -> invite {Lobby.link = Just url})

-- | The spectators once the page of this one said this: its first Hello lets
-- them watch, under the name it gives; whatever it says after changes
-- nothing.
heard :: Int -> Link.Message -> Table -> (Table, [Ask])
heard n message table = case (message, Map.lookup n (spectators table)) of
  (Link.MkHello name _, Just invite)
    | not (Lobby.connected invite) ->
        let after = adjust n (\i -> i {Lobby.connected = True, Lobby.guestName = name >>= Name.listed, Lobby.inviteProblem = Nothing}) table
         in (after, [MkTells (attends n after (Change.MkWatches (Lobby.sees invite))), MkAdmits n])
  _ -> (table, [])

-- | The spectators once this one's channel closed, or said what does not
-- read, saying why: a new link to send, under the same number.
dropped :: Int -> Text.Text -> Table -> (Table, [Ask])
dropped n why table = case Map.lookup n (spectators table) of
  Just invite -> (adjust n (Lobby.renewed why) table, MkOffers n : (Monad.guard (Lobby.connected invite) *> [MkTells (attends n table Change.MkLeft)]))
  Nothing -> (table, [])

adjust :: Int -> (Lobby.Invite -> Lobby.Invite) -> Table -> Table
adjust n f table = table {spectators = Map.adjust f n (spectators table)}

-- | Who plays each of this many seats: the host its own, if any, and any
-- other of theirs at their screen (Link.Sitting), each guest's by whether it
-- is connected, and a bot the rest.
holders :: Natural.Natural -> Maybe PlayerId.PlayerId -> Map.Map PlayerId.PlayerId Link.Sitting -> Map.Map PlayerId.PlayerId Bool -> [(PlayerId.PlayerId, Holder)]
holders count host here guests =
  let holder seat
        | Just seat == host = MkYou
        | otherwise = case (Map.lookup seat here, Map.lookup seat guests) of
            (Just Link.MkYours, _) -> MkYou
            (Just Link.MkHandedOver, _) -> MkHere
            (_, Just connected) -> MkGuest connected
            _ -> MkBot
   in fmap (\seat -> (seat, holder seat)) (take (Natural.Extra.toIntSaturating count) (fmap PlayerId.MkPlayerId [0 ..]))

-- | The screen, the seats called as `naming` names them.
view :: Naming.Naming -> [(PlayerId.PlayerId, Holder)] -> Table -> Html.Html Event
view naming seats table =
  let row (seat, holder) =
        let who = Wording.player naming seat
            (face, plays) = case holder of
              MkYou -> (Element.string "Y", "You")
              MkHere -> (numbered seat, "A player on this screen")
              MkGuest True -> (numbered seat, "Playing from another browser")
              MkGuest False -> (numbered seat, "Playing from another browser, their connection down")
              MkBot -> (Icon.icon [] Icon.MkBot, "A bot")
         in ( Text.pack (show (PlayerId.unwrap seat)),
              Element.el
                "div"
                ["lobby-seat"]
                [Element.attr "aria-label" who]
                [ Element.el
                    "div"
                    ["seat-pick"]
                    []
                    [ Element.el "span" ["seat-head"] [] [Element.el "span" ["avatar"] [] [face], Element.el "strong" ["seat-name"] [] [Element.text who]],
                      Element.el "span" ["seat-note", "muted"] [] [Element.string plays]
                    ]
                ]
            )
      numbered seat = Element.string (show (PlayerId.unwrap seat + 1))
      labels = do
        (n, invite) <- Map.toList (spectators table)
        pure (uncurry Change.spectator (called n table), (n, invite))
   in Element.el
        "main"
        ["lobby", "table-screen"]
        []
        [ Element.el "div" ["table-top"] [] [Element.el "h1" [] [] [Element.string "Table"], Element.button ["primary", "close-table"] MkClose [Element.string "Back to the game"]],
          Element.el "p" ["muted"] [] [Element.string "The game waits while this is open, any clock still running. Every player is told who watches and what they see."],
          Element.el "span" ["eyebrow"] [Element.attr "id" (Text.pack "table-seats")] [Element.string "Seats"],
          Element.keyed "div" ["table-seats"] [Element.attr "role" (Text.pack "group"), Element.attr "aria-labelledby" (Text.pack "table-seats")] (fmap row seats),
          fmap MkInvites (Lobby.spectatorsView labels)
        ]
