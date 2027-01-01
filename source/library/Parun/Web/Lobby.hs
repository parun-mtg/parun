{-# LANGUAGE Safe #-}

-- | The web client's lobby (#9421): the seats at the table, each on a team
-- where the variant has teams, the seat being chosen for, which a tap on a
-- seat or a seat added changes, the game's options, and Start at their foot;
-- the decks that seat may play, filtered by what is typed, by colour, by set
-- and by whether they are saved; and the chosen deck's detail. Or a game to
-- play on from a replay's position (PlayOn): its seats, how each is filled
-- and the clock.
module Parun.Web.Lobby where

import qualified Control.Monad as Monad
import qualified Control.Monad.Trans.Class as Trans
import qualified Control.Monad.Trans.State.Strict as State
import qualified Data.Char as Char
import qualified Data.Containers.ListUtils as ListUtils
import qualified Data.Either as Either
import qualified Data.Foldable as Foldable
import qualified Data.List as List
import Data.List.NonEmpty (NonEmpty ((:|)))
import qualified Data.List.NonEmpty as NonEmpty
import qualified Data.Map.Lazy as LazyMap
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified Data.Traversable as Traversable
import qualified Numeric.Natural as Natural.Type
import qualified Parun.DeckList as DeckList
import qualified Parun.Engine.AlternatingTeams as AlternatingTeams
import qualified Parun.Engine.Card as EngineCard
import qualified Parun.Engine.Emperor as Emperor
import qualified Parun.Engine.GrandMelee as GrandMelee
import qualified Parun.Engine.Quantity as Quantity
import qualified Parun.Engine.RuleFamily as RuleFamily.Engine
import qualified Parun.Engine.Seating as Seating
import qualified Parun.Engine.Setup as Setup
import qualified Parun.Extra.Int as Int
import qualified Parun.Extra.Integer as Integer
import qualified Parun.Extra.Natural as Natural
import qualified Parun.Extra.Text as Text.Extra
import qualified Parun.Play.CardColors as CardColors
import qualified Parun.Play.Command as Command
import qualified Parun.Play.Generator as Generator
import qualified Parun.Play.Opponent as Opponent
import qualified Parun.Play.Tournament as Tournament
import qualified Parun.Play.Wording as Wording
import qualified Parun.Registry as Registry
import qualified Parun.Types.AttackOption as AttackOption
import qualified Parun.Types.Card as Card
import qualified Parun.Types.CardName as CardName
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.Color as Color
import qualified Parun.Types.Difficulty as Difficulty
import qualified Parun.Types.Emperors as Emperors
import qualified Parun.Types.Face as Face
import qualified Parun.Types.GameSettings as GameSettings
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.Key as Key
import qualified Parun.Types.MatchScope as MatchScope
import qualified Parun.Types.Naming as Naming
import qualified Parun.Types.Persona as Persona
import qualified Parun.Types.PlayOptions as PlayOptions
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.RangeOfInfluence as RangeOfInfluence
import qualified Parun.Types.RuleFamily as RuleFamily
import qualified Parun.Types.SideDeck as SideDeck
import qualified Parun.Types.TeamId as TeamId
import qualified Parun.Types.Teams as Teams
import qualified Parun.Types.TypeLine as TypeLine
import qualified Parun.Types.Viewpoint as Viewpoint
import qualified Parun.Web.BotSettings as BotSettings
import qualified Parun.Web.Clock as Clock
import qualified Parun.Web.DeckBrowser as DeckBrowser
import qualified Parun.Web.Element as Element
import qualified Parun.Web.Html as Html
import qualified Parun.Web.Icon as Icon
import qualified Parun.Web.Level as Level
import qualified Parun.Web.Link as Link
import qualified Parun.Web.Name as Name
import qualified Parun.Web.Route as Route
import qualified Parun.Web.Tournament as Web.Tournament
import qualified Text.Read as Read

data Lobby = MkLobby
  { -- | The decks, what is read of them, and what they are filtered by.
    browser :: DeckBrowser.DeckBrowser,
    -- | The player's deck, once chosen.
    mine :: Maybe Text.Text,
    -- | Each other seat's deck, in seat order, once chosen; a random one
    -- otherwise. There are at most 'mostOthers' such seats beside yours, and
    -- none is a game of yours alone (goldfish); every seat while the host
    -- watches a new game.
    theirs :: [Maybe Text.Text],
    -- | The level the host watches a new game at, playing no seat of it
    -- (Parun.Web.Level); Nothing where the host plays, or in a game played on,
    -- which says itself (Link.host, 'hostSees').
    watching :: Maybe Viewpoint.Viewpoint,
    -- | Your name, kept while you watch, since no seat holds it.
    nameKept :: Maybe Name.Name,
    -- | The seat a tapped deck goes to, which a tap on a seat or a seat
    -- added changes, never a pick.
    choosing :: Slot,
    -- | Each seat taken by a player invited from another browser, by its
    -- place in 'theirs', or in a game played on by its place at the table
    -- (Parun.Web.Link).
    invites :: Map.Map Int Invite,
    -- | Each spectator invited, in no seat, by its link's number: they bring
    -- no deck, are never waited on, and are shown public information only.
    spectators :: Map.Map Int Invite,
    -- | The link number the next invite, a player's or a spectator's, takes, never one an invite took
    -- before, so a closed link's late word reaches no other.
    nextLink :: Int,
    -- | Each seat played on this screen, by its place in 'theirs', which
    -- holds its deck, and how it is played there; a bot plays every seat in
    -- neither map.
    locals :: Map.Map Int Link.Sitting,
    ready :: Bool,
    -- | How strongly each bot plays and what it values in a position
    -- (Parun.Play.Opponent), by its place in 'theirs'; 'BotSettings.defaultBot' in a
    -- place absent ('botAt').
    bots :: Map.Map Int (Difficulty.Difficulty, Persona.Persona),
    -- | Each seat's name (Parun.Web.Name) by its place at the table, yours
    -- at 'yourPlace', if you play: yours, each played on this screen, and each bot's,
    -- drawn ('botsNamed'); an invited player's is its invite's
    -- ('guestName'). In a game played on, a name follows the host taking a
    -- seat, and goes with its seat's filling ('renamed').
    naming :: Map.Map Int Name.Name,
    -- | Whether a game is in progress, set aside for this lobby, which
    -- starting another abandons.
    paused :: Bool,
    -- | What was tapped that abandons the game in progress, and the value
    -- typed with it, asked about first.
    abandoning :: Maybe (Event, Text.Text),
    options :: Options,
    -- | The team each seat chose (CR 808.1), by its place at the table,
    -- yours first; 'defaultTeam' in a place absent ('teamAt').
    teams :: Map.Map Int Natural.Type.Natural,
    -- | The place at the table each team chose for its emperor (CR 809.2),
    -- yours first, by team; 'emperorOf' where absent.
    emperors :: Map.Map Natural.Type.Natural Int,
    -- | Why Start last refused the seats' lists ('planarDealt',
    -- 'schemeDealt'), until the match-up changes.
    refusal :: Maybe Text.Text,
    -- | The game to play on from a replay's position, which seats as the
    -- replay does; Nothing for a new game.
    playingOn :: Maybe PlayOn,
    -- | What a new game's lobby shows: this, or events ('tournament').
    side :: Side,
    -- | The event in progress, or one to start.
    tournament :: Web.Tournament.Screen
  }
  deriving (Eq, Show)

-- | What the lobby is for.
data Side
  = -- | A game, or a match of a few.
    MkGames
  | -- | An event (Parun.Web.Tournament).
    MkEvents
  deriving (Eq, Show)

-- | A game to play on from a replay's position: its seats as the
-- replay has them, each seat's deck fixed and its options the replay's
-- (Parun.Scenario.branch), and how it is seated, every seat a person plays
-- given the lobby's clock ('playedOn').
data PlayOn = MkPlayOn
  { begun :: Link.PlayedOn,
    -- | Each seat's deck as the replay names it, in seating order.
    places :: [Text.Text]
  }
  deriving (Eq, Show)

-- | A lobby to play on from a replay's position, seated so, each seat's
-- deck as `named` names it, each seat filled by an invite given one
-- ('invitedFor'), and each seat named as it was, an invited one until its
-- player says otherwise, by a listed name only.
playingOnFrom :: Link.PlayedOn -> [Text.Text] -> Lobby
playingOnFrom seated named =
  let invitedAt place = Link.fillingAt seated (PlayerId.MkPlayerId (Int.toNaturalSaturating place)) == Link.MkFilledByInvite
      called =
        Map.fromList
          ( do
              (place, Just name) <- zip [0 :: Int ..] (Link.seatNames seated)
              pure (place, name)
          )
      (theirNames, ours) = Map.partitionWithKey (\place _ -> invitedAt place) called
      lobby = invitedFor new {playingOn = Just (MkPlayOn seated {Link.seatNames = []} named), naming = ours}
   in lobby {invites = Map.mapWithKey (\place invite -> invite {guestName = Map.lookup place theirNames >>= Name.wired}) (invites lobby)}

-- | A game played on with an invite for each seat but the host's that one
-- fills, a new one taking 'nextLink' onward, and none for any other seat;
-- a new game as it is.
invitedFor :: Lobby -> Lobby
invitedFor lobby = case playingOn lobby of
  Nothing -> lobby
  Just table ->
    let game = begun table
        wanted = do
          place <- [0 .. Foldable.length (places table) - 1]
          let pid = PlayerId.MkPlayerId (Int.toNaturalSaturating place)
          Monad.guard (Just pid /= Link.hostSeat (Link.host game))
          Monad.guard (Link.fillingAt game pid == Link.MkFilledByInvite)
          pure place
        kept = Map.restrictKeys (invites lobby) (Set.fromList wanted)
        added = filter (\x -> Map.notMember x kept) wanted
     in lobby {invites = kept <> Map.fromList (zip added (fmap newInvite [nextLink lobby ..])), nextLink = nextLink lobby + Foldable.length added}

-- | The game to play on, with the lobby's names and clock; Nothing for a
-- new game.
playedOn :: Lobby -> Maybe Link.PlayedOn
playedOn lobby = (\table -> (begun table) {Link.seatNames = seatNames lobby, Link.minutes = clock (options lobby)}) <$> playingOn lobby

hostSees :: Lobby -> Maybe Viewpoint.Viewpoint
hostSees lobby = maybe (watching lobby) (Link.hostSees . Link.host . begun) (playingOn lobby)

-- | The place at the table of your seat, if you play: the first in a new
-- game, the host's in a game played on.
yourPlace :: Lobby -> Maybe Int
yourPlace lobby = case playingOn lobby of
  Nothing -> maybe (Just 0) (const Nothing) (watching lobby)
  Just table -> placeIn <$> Link.hostSeat (Link.host (begun table))

-- | A seat's place at the table, from zero.
placeIn :: PlayerId.PlayerId -> Int
placeIn = Natural.toIntSaturating . PlayerId.unwrap

yourName :: Lobby -> Maybe Name.Name
yourName lobby = maybe (nameKept lobby) (\place -> Map.lookup place (naming lobby)) (yourPlace lobby)

-- | The lobby with this your name, if any, unless you have one.
withYourName :: Maybe Name.Name -> Lobby -> Lobby
withYourName name lobby = case yourPlace lobby of
  Nothing -> lobby {nameKept = Foldable.asum [nameKept lobby, name]}
  Just place -> lobby {naming = Map.alter (\current -> Foldable.asum [current, name]) place (naming lobby)}

-- | The place at the table of place `i` in 'theirs', in a game the host
-- watches if `level` says so: yours comes before them all, if you play.
placeAt :: Maybe a -> Int -> Int
placeAt level i = maybe (i + 1) (const i) level

-- | The place at the table of a new game's slot.
placeOf :: Lobby -> Slot -> Int
placeOf lobby slot = case slot of
  MkMine -> 0
  MkTheirs i -> placeAt (watching lobby) i

-- | The slot of a new game at this place at the table ('placeOf').
slotAt :: Lobby -> Int -> Slot
slotAt lobby place
  | Maybe.isJust (watching lobby) = MkTheirs place
  | place == 0 = MkMine
  | otherwise = MkTheirs (place - 1)

-- | The host playing no seat from now on, but watching at this level. In a
-- new game the table keeps its seats, yours a bot's with your deck, and each
-- other seat its deck, team and name; in a game played on, yours is the
-- default bot's. A seat played on this screen is a bot's too, since the page
-- would show its hand, and drawn a name like one ('botsNamed').
watch :: Viewpoint.Viewpoint -> Lobby -> Lobby
watch level lobby =
  let playedHere filling = case filling of
        Link.MkFilledHere _ -> True
        _ -> False
      isHere place = case playingOn lobby of
        Nothing -> Map.member (place - 1) (locals lobby)
        Just table -> playedHere (Link.fillingAt (begun table) (PlayerId.MkPlayerId (Int.toNaturalSaturating place)))
      after = lobby {nameKept = yourName lobby, naming = Map.filterWithKey (\place _ -> not (Just place == yourPlace lobby || isHere place)) (naming lobby)}
   in case playingOn lobby of
        Just table -> after {playingOn = Just table {begun = (begun table) {Link.host = Link.MkWatching level, Link.fillings = Map.filter (not . playedHere) (Link.fillings (begun table))}}}
        Nothing ->
          after
            { watching = Just level,
              mine = Nothing,
              theirs = mine lobby : theirs lobby,
              choosing = MkTheirs (placeOf lobby (choosing lobby)),
              invites = Map.mapKeys (placeOf lobby . MkTheirs) (invites lobby),
              bots = Map.mapKeys (placeOf lobby . MkTheirs) (bots lobby),
              locals = Map.empty
            }

-- | The host playing the table's first seat again, under your name and in a
-- new game with that seat's deck, whoever had it: 'watch' undone, but for the
-- seats played on this screen.
retake :: Lobby -> Lobby
retake lobby =
  let named = lobby {naming = Map.alter (const (nameKept lobby)) 0 (naming lobby)}
      first = PlayerId.MkPlayerId 0
      later :: Map.Map Int a -> Map.Map Int a
      later = Map.mapKeys (subtract 1) . Map.delete 0
   in case playingOn lobby of
        Just table -> invitedFor named {playingOn = Just table {begun = (begun table) {Link.host = Link.MkPlaying first, Link.fillings = Map.delete first (Link.fillings (begun table))}}}
        Nothing ->
          named
            { watching = Nothing,
              mine = chosen lobby (MkTheirs 0),
              theirs = drop 1 (theirs lobby),
              choosing = case choosing lobby of
                MkTheirs i | i > 0 -> MkTheirs (i - 1)
                _ -> MkMine,
              invites = later (invites lobby),
              bots = later (bots lobby)
            }

-- | The lobby with the watching host seeing this level instead.
seeing :: Viewpoint.Viewpoint -> Lobby -> Lobby
seeing level lobby = case playingOn lobby of
  Just table -> lobby {playingOn = Just table {begun = (begun table) {Link.host = Link.MkWatching level}}}
  Nothing -> lobby {watching = Just level}

-- | The names of a game played on whose seating went from `before` to
-- `after`: each following the host to the seat it takes, the one there
-- moving with its filling to the seat the host leaves; and one dropped
-- where its seat's filling changes kind ('sameKind').
renamed :: Link.PlayedOn -> Link.PlayedOn -> Map.Map Int Name.Name -> Map.Map Int Name.Name
renamed before after =
  let seat place = PlayerId.MkPlayerId (Int.toNaturalSaturating place)
      hostOf = fmap placeIn . Link.hostSeat . Link.host
      (left, taken) = (hostOf before, hostOf after)
      moved place
        | Just place == left = Maybe.fromMaybe place taken
        | Just place == taken = Maybe.fromMaybe place left
        | otherwise = place
      kept place _ = Just place == taken || sameKind (Link.fillingAt before (seat (moved place))) (Link.fillingAt after (seat place))
   in Map.filterWithKey kept . Map.mapKeys moved

-- | The ways a seat but the host's of a game played on may be filled, each
-- with its value and its label, a bot as the lobby's default one; none on
-- this screen where the host watches, whose page would show its hand.
fillingChoices :: Link.Host -> [(Link.Filling, (String, String))]
fillingChoices at =
  [(Link.defaultFilling, ("bot", "Bot"))]
    <> ( do
           Monad.guard (Maybe.isJust (Link.hostSeat at))
           [(Link.MkFilledHere Link.MkHandedOver, ("here", "Player here")), (Link.MkFilledHere Link.MkYours, ("yours", "Yourself"))]
       )
    <> [ (Link.MkFilledByGoldfish, ("goldfish", "Goldfish (only passes)")),
         (Link.MkFilledByInvite, ("invited", "Invite a player"))
       ]

-- | Whether two fillings are of one kind, whatever a bot's settings.
sameKind :: Link.Filling -> Link.Filling -> Bool
sameKind one two = case (one, two) of
  (Link.MkFilledByBot {}, Link.MkFilledByBot {}) -> True
  _ -> one == two

-- | The game to play on after an event; any other than these changes
-- nothing: a seat but the host's filled as the value chosen names, its
-- bot's difficulty or persona chosen, or the host taking it, the seat the
-- host leaves filled as that one was, but one an invited player fills,
-- whose link is that seat's.
seatedOn :: Event -> Text.Text -> PlayOn -> PlayOn
seatedOn event typed table =
  let game = begun table
      seat place = PlayerId.MkPlayerId (Int.toNaturalSaturating place)
      filled place f = table {begun = game {Link.fillings = Map.insert (seat place) f (Link.fillings game)}}
      other place = place >= 0 && place < Foldable.length (places table) && Just (seat place) /= Link.hostSeat (Link.host game)
      named nameOf = Opponent.named nameOf (Text.unpack typed)
      picked =
        Maybe.listToMaybe
          ( do
              (f, (value, _)) <- fillingChoices (Link.host game)
              Monad.guard (value == Text.unpack typed)
              pure f
          )
   in case event of
        MkFill place
          | other place,
            Just f <- picked,
            not (sameKind f (Link.fillingAt game (seat place))) ->
              filled place f
        MkDifficulty place
          | other place,
            Link.MkFilledByBot _ style <- Link.fillingAt game (seat place),
            Just level <- named Opponent.difficultyName ->
              filled place (Link.MkFilledByBot level style)
        MkPersona place
          | other place,
            Link.MkFilledByBot level _ <- Link.fillingAt game (seat place),
            Just style <- named Opponent.personaName ->
              filled place (Link.MkFilledByBot level style)
        MkTakeSeat place
          | other place,
            Just left <- Link.hostSeat (Link.host game),
            Link.fillingAt game (seat place) /= Link.MkFilledByInvite ->
              let taken = seat place
               in table {begun = game {Link.host = Link.MkPlaying taken, Link.fillings = Map.insert left (Link.fillingAt game taken) (Map.delete taken (Link.fillings game))}}
        _ -> table

-- | The options of CR 800.2, and the variants' (CR 407, 901, 904), a game started
-- here is played with ('settings').
data Options = MkOptions
  { -- | CR 800.2: the multiplayer variant, the one a game may use.
    variant :: Variant,
    -- | CR 407.1: whether the game is played for ante.
    ante :: Bool,
    -- | CR 901: whether the game is a Planechase game, each seat whose list
    -- brings no planar deck dealt one ('planarDealt').
    planechase :: Bool,
    -- | CR 901.15: whether a Planechase game uses one communal planar deck.
    singlePlanarDeck :: Bool,
    -- | CR 904.2a: the archenemy's place at the table, yours first, in an
    -- Archenemy game ('schemeDealt'); none in any other.
    archenemy :: Maybe Int,
    -- | CR 806.2b: the attack option a game of three or more seats uses.
    attackOption :: AttackOption.AttackOption,
    -- | CR 806.2a: every player's range of influence in a game of three or
    -- more seats, in seats; unlimited where absent (CR 801.1).
    rangeOfInfluence :: Maybe Natural.Type.Natural,
    -- | CR 804.1: whether a game between teams uses the deploy creatures
    -- option ('deployOffered').
    deployCreatures :: Bool,
    -- | CR 805.1: whether a Team vs. Team or Emperor game uses the shared
    -- team turns option ('sharedTurnsOffered').
    sharedTeamTurns :: Bool,
    -- | The minutes each seat a person plays has on its clock
    -- (Parun.Web.Clock), which no rule sets; untimed where absent.
    clock :: Maybe Natural.Type.Natural,
    -- | CR 100.6a: how long a two-player match is ('playsSeries').
    match :: Match
  }
  deriving (Eq, Show)

-- | How many games a match is.
data Match
  = MkSingleGame
  | MkBestOfThree
  deriving (Eq, Show)

-- | The matches offered, each with its value and its label.
matches :: [(Match, (String, String))]
matches = [(MkSingleGame, ("single", "Single game")), (MkBestOfThree, ("best-of-three", "Best of three"))]

-- | Whether the game may be one of a match: two seats (CR 100.6a), at most
-- one of them an invited player's, and no archenemy, who would always play
-- first (CR 103.1b).
seriesOffered :: Lobby -> Bool
seriesOffered lobby = seatCount lobby == 2 && Map.size (invites lobby) <= 1 && not (archenemyGame lobby)

-- | Whether Start starts a best-of-three match.
playsSeries :: Lobby -> Bool
playsSeries lobby = seriesOffered lobby && match (options lobby) == MkBestOfThree

-- | No option in use: CR 802's attack multiple players, which needs no
-- seating agreed ('GameSettings.plain').
noOptions :: Options
noOptions = MkOptions {variant = MkFreeForAll, ante = False, planechase = False, singlePlanarDeck = False, archenemy = Nothing, attackOption = AttackOption.MultiplePlayers, rangeOfInfluence = Nothing, deployCreatures = False, sharedTeamTurns = False, clock = Nothing, match = MkSingleGame}

-- | A multiplayer variant a game started here may use (CR 800.2).
data Variant
  = -- | CR 806.
    MkFreeForAll
  | -- | CR 808.
    MkTeamVsTeam
  | -- | CR 810.
    MkTwoHeadedGiant
  | -- | CR 811.
    MkAlternatingTeams
  | -- | CR 809.
    MkEmperor
  | -- | CR 807.
    MkGrandMelee
  deriving (Eq, Show)

-- | The variants a game may choose, each with its value and its label.
variants :: [(Variant, (String, String))]
variants =
  [ (MkFreeForAll, ("free-for-all", "Free-for-All")),
    (MkTeamVsTeam, ("team-vs-team", "Team vs. Team")),
    (MkTwoHeadedGiant, ("two-headed-giant", "Two-Headed Giant")),
    (MkAlternatingTeams, ("alternating-teams", "Alternating Teams")),
    (MkEmperor, ("emperor", "Emperor")),
    (MkGrandMelee, ("grand-melee", "Grand Melee"))
  ]

-- | The variant the game is played as: the one chosen at three seats or
-- more, and Free-for-All at two, a game that is not multiplayer (CR 800.1),
-- or in an Archenemy game, whose teams Parun.Engine.Archenemy.setUp makes
-- (CR 904.2).
variantOf :: Lobby -> Variant
variantOf lobby = if multiplayer (seatCount lobby) && not (archenemyGame lobby) then variant (options lobby) else MkFreeForAll

archenemyGame :: Lobby -> Bool
archenemyGame = Maybe.isJust . archenemy . options

-- | Whether the game is played between teams (CR 808.1), so each seat
-- chooses one: every variant but Free-for-All and Grand Melee (CR 807.1).
teamed :: Lobby -> Bool
teamed lobby = Foldable.notElem (variantOf lobby) [MkFreeForAll, MkGrandMelee]

-- | Whether the game may choose the deploy creatures option: it is played
-- between teams, and not as Emperor, which always uses it (CR 804.1).
deployOffered :: Lobby -> Bool
deployOffered lobby = teamed lobby && variantOf lobby /= MkEmperor

-- | Whether the game may choose the shared team turns option: it is Team vs.
-- Team or Emperor, whose teams sit together (CR 805.1, 808.2, 809.2).
-- Two-Headed Giant always uses it (CR 810.2), and Alternating Teams seats no
-- teammates together (CR 811.3).
sharedTurnsOffered :: Lobby -> Bool
sharedTurnsOffered lobby = Foldable.elem (variantOf lobby) [MkTeamVsTeam, MkEmperor]

-- | Whether the game uses the shared team turns option ('sharedTurnsOffered').
sharesTurns :: Lobby -> Bool
sharesTurns lobby = sharedTurnsOffered lobby && sharedTeamTurns (options lobby)

-- | How many teams a seat may choose among: CR 810.1's two, else as many
-- as there are seats.
teamChoices :: Lobby -> Natural.Type.Natural
teamChoices lobby = if variantOf lobby == MkTwoHeadedGiant then 2 else seatCount lobby

-- | The team a seat at this place at the table is on until it chooses, of
-- so many: the table halved, yours and the seats after it first, a team
-- sitting together (CR 808.2, 810.3), or in Emperor split into teams of
-- three where it seats two or more (CR 809.1); or, in Alternating Teams,
-- the teams taking turns round the table (CR 811.3), two where the table
-- splits evenly and one seat each otherwise.
defaultTeam :: Variant -> Natural.Type.Natural -> Int -> Natural.Type.Natural
defaultTeam variant' count place = case variant' of
  MkAlternatingTeams -> mod (Int.toNaturalSaturating place) (if even count then 2 else count)
  MkEmperor -> div (Int.toNaturalSaturating place * max 2 (div count 3)) (max 1 count)
  _ -> div (Int.toNaturalSaturating place * 2) (max 1 count)

-- | The team the seat at this place at the table is on, yours first.
teamAt :: Lobby -> Int -> Natural.Type.Natural
teamAt lobby place = Map.findWithDefault (defaultTeam (variantOf lobby) (seatCount lobby) place) place (teams lobby)

-- | The places at the table on this team, yours first.
membersOf :: Lobby -> Natural.Type.Natural -> [Int]
membersOf lobby team = filter ((== team) . teamAt lobby) [0 .. Natural.toIntSaturating (seatCount lobby) - 1]

-- | The place at the table of this team's emperor (CR 809.2): the one it
-- chose while that seat is still on it, else its middle seat, the later of
-- the two for a team of even size; none for a team nobody is on.
emperorOf :: Lobby -> Natural.Type.Natural -> Maybe Int
emperorOf lobby team =
  let members = membersOf lobby team
   in Foldable.asum [Monad.mfilter (\x -> Foldable.elem x members) (Map.lookup team (emperors lobby)), Maybe.listToMaybe (drop (div (Foldable.length members) 2) members)]

-- | The teams some seat is on, in order.
teamsSeated :: Lobby -> [Natural.Type.Natural]
teamsSeated lobby = ListUtils.nubOrd (List.sort (fmap (teamAt lobby) [0 .. Natural.toIntSaturating (seatCount lobby) - 1]))

-- | Each team's emperor (CR 809.2), none outside the Emperor variant.
seatEmperors :: Lobby -> Emperors.Emperors
seatEmperors lobby
  | variantOf lobby == MkEmperor =
      Emperors.MkEmperors
        ( Map.fromList
            ( do
                team <- teamsSeated lobby
                Just place <- [emperorOf lobby team]
                pure (TeamId.MkTeamId team, Command.idOf (Int.toNaturalSaturating place + 1))
            )
        )
  | otherwise = Emperors.none

-- | Each seat's team (CR 808.1), none where the game has no teams.
seatTeams :: Lobby -> Teams.Teams
seatTeams lobby
  | teamed lobby = Teams.MkTeams (Map.fromList (fmap (\place -> (Command.idOf (Int.toNaturalSaturating place + 1), TeamId.MkTeamId (teamAt lobby place))) [0 .. Natural.toIntSaturating (seatCount lobby) - 1]))
  | otherwise = Teams.none

-- | The attack options a game may choose (CR 806.2b), each with its value
-- and its label; CR 809.3c's is the Emperor variant's.
attackOptions :: [(AttackOption.AttackOption, (String, String))]
attackOptions =
  [ (AttackOption.MultiplePlayers, ("multiple", "Attack any opponents")),
    (AttackOption.Leftward, ("left", "Attack left")),
    (AttackOption.Rightward, ("right", "Attack right"))
  ]

-- | The limited ranges of influence offered (CR 801.2a's commonest), each
-- with its value and label, after an unlimited one.
ranges :: [(Maybe Natural.Type.Natural, (String, String))]
ranges = (Nothing, ("unlimited", "Unlimited")) : fmap (\n -> (Just n, (show n, show n <> (if n == 1 then " seat" else " seats")))) [1, 2]

-- | Whether a game of so many seats is multiplayer, and so chooses CR 806.2's
-- options (CR 800.1).
multiplayer :: Natural.Type.Natural -> Bool
multiplayer count = count >= 3

-- | Whether the game chooses CR 806.2's attack option and range of
-- influence: at three seats or more, but in Two-Headed Giant, whose teams
-- attack as CR 805.10 has it, in Emperor and Grand Melee, which use their
-- own (CR 809.3, 807.2), and in an Archenemy game, which uses no option but
-- CR 904.2's.
chosesAttacks :: Lobby -> Bool
chosesAttacks lobby = multiplayer (seatCount lobby) && Foldable.notElem (variantOf lobby) [MkTwoHeadedGiant, MkEmperor, MkGrandMelee] && not (archenemyGame lobby)

-- | How many seats the game has: yours, if you play, and each other.
seatCount :: Lobby -> Natural.Type.Natural
seatCount lobby = Int.toNaturalSaturating (placeAt (watching lobby) (Foldable.length (theirs lobby)))

-- | The options the game is started with (CR 800.2), its format aside, which
-- the lists' headers name: the lobby's, CR 806.2's at three seats or more only,
-- a range of influence being every seat's (CR 806.2a); and the variant's over
-- each seat's team. Or why the table can't play the variant: what
-- Parun.Engine.Seating.misseated, Parun.Engine.AlternatingTeams.setUp or
-- Parun.Engine.Emperor.setUp refuses, fewer than two teams (CR 808.1), or teams
-- that are not Two-Headed Giant's two of two (CR 810.1). An Archenemy game
-- needs a seat against the archenemy (CR 904.2).
settings :: Lobby -> Either String GameSettings.GameSettings
settings lobby =
  let chosen' = options lobby
      count = seatCount lobby
      everyone n = RangeOfInfluence.MkRangeOfInfluence (Map.fromList (fmap (\k -> (Command.idOf k, n)) [1 .. count]))
      plain =
        GameSettings.plain
          { GameSettings.ante = ante chosen',
            GameSettings.singlePlanarDeck = planechase chosen' && singlePlanarDeck chosen',
            GameSettings.deployCreatures = deployOffered lobby && deployCreatures chosen'
          }
      free =
        plain
          { GameSettings.attackOption = if multiplayer count then Just (attackOption chosen') else GameSettings.attackOption GameSettings.plain,
            GameSettings.rangeOfInfluence = if multiplayer count then maybe RangeOfInfluence.unlimited everyone (rangeOfInfluence chosen') else RangeOfInfluence.unlimited
          }
      teams' = seatTeams lobby
      sizes = Map.elems (Map.fromListWith (+) (fmap (\team -> (team, 1 :: Int)) (Map.elems (Teams.unwrap teams'))))
      seats = Command.idOf 1 :| fmap Command.idOf [2 .. count]
      together' settings'
        | Foldable.length sizes < 2 = Left "Put the seats on two teams or more."
        | Maybe.isJust (Seating.misseated (Setup.gameWith settings' seats)) = Left "Seat each team together: teammates side by side."
        | otherwise = Right settings'
   in if archenemyGame lobby
        then if count < 2 then Left "Archenemy needs a seat against the archenemy: add one." else Right plain
        else case variantOf lobby of
          MkFreeForAll -> Right free
          MkTeamVsTeam
            -- CR 805.10, 805.10a: the team attacks as a group under combat
            -- rules of its own, not CR 803's attack left or right.
            | sharesTurns lobby -> together' free {GameSettings.teams = teams', GameSettings.sharedTeamTurns = True, GameSettings.attackOption = Just AttackOption.MultiplePlayers}
            | otherwise -> together' free {GameSettings.teams = teams'}
          MkTwoHeadedGiant
            | sizes /= [2, 2] -> Left "Two-Headed Giant is two teams of two: four seats, two on each team."
            | otherwise -> together' plain {GameSettings.teams = teams', GameSettings.twoHeadedGiant = True, GameSettings.sharedTeamTurns = True, GameSettings.sharedTeamLife = True}
          MkAlternatingTeams -> maybe (Left "Alternating Teams is teams of equal size, no one beside a teammate.") (Right . MatchScope.settings . GameState.match) (AlternatingTeams.setUp teams' (Setup.gameWith free seats))
          MkEmperor
            | Foldable.length sizes < 2 -> Left "Put the seats on two teams or more."
            | otherwise -> maybe (Left "Emperor is teams of equal size, each sitting together with its emperor in the middle, no emperor within another's reach.") (Right . MatchScope.settings . GameState.match) (Emperor.setUp teams' (seatEmperors lobby) (Setup.gameWith plain {GameSettings.sharedTeamTurns = sharesTurns lobby} seats))
          MkGrandMelee -> Right (MatchScope.settings (GameState.match (GrandMelee.setUp (Setup.gameWith plain seats))))

-- | A player from another browser, who takes a slot, or a spectator.
data Invite = MkInvite
  { -- | The page's number for its link (Parun.Browser.linkHost), its own
    -- rather than its seat's, so unseating a seat before it keeps it.
    linkNumber :: Int,
    -- | The link to send them, once made.
    link :: Maybe Text.Text,
    -- | The reply code they sent back, as typed.
    replyCode :: Text.Text,
    -- | Whether their page is connected.
    connected :: Bool,
    -- | Their deck's list, once they chose one, its name not sent
    -- (Link.MkHello); none for a spectator.
    guestDeck :: Maybe Text.Text,
    -- | Their name, if it is on the list (Link.MkHello).
    guestName :: Maybe Name.Name,
    -- | Whether they are ready to start; never said of a spectator.
    guestReady :: Bool,
    -- | What a spectator is shown (Level.levels); never read of a player, who
    -- is shown their seat's view.
    sees :: Viewpoint.Viewpoint,
    -- | Why the connection failed or ended.
    inviteProblem :: Maybe Text.Text
  }
  deriving (Eq, Show)

-- | Whose invite one is.
data Invitee
  = -- | The player's invited to this seat, as 'invites' keys it.
    MkPlayer Int
  | -- | The spectator's of this link number.
    MkSpectator Int
  deriving (Eq, Show)

-- | The stage an invite's link names: a spectator's its own; in a game
-- played on, its decks fixed, so the guest brings none; else still gathering.
inviteStage :: Lobby -> Invitee -> Route.Stage
inviteStage lobby invitee = case invitee of
  MkSpectator _ -> Route.MkSpectating
  MkPlayer _
    | Maybe.isJust (playingOn lobby) -> Route.MkSeated
    | otherwise -> Route.MkGathering

-- | An invite just made over link number `n`: no link yet, nothing typed, a
-- spectator shown public information.
newInvite :: Int -> Invite
newInvite n = MkInvite n Nothing Text.empty False Nothing Nothing False Viewpoint.Public Nothing

-- | An invite made afresh, saying why, under its own number and with what a
-- spectator is shown still as the host chose.
renewed :: Text.Text -> Invite -> Invite
renewed problem invite = (newInvite (linkNumber invite)) {sees = sees invite, inviteProblem = Just problem}

-- | Every invite, by its link's number, and whose it is.
invitees :: Lobby -> Map.Map Int (Invitee, Invite)
invitees lobby =
  Map.fromList
    (fmap (\(i, invite) -> (linkNumber invite, (MkPlayer i, invite))) (Map.toList (invites lobby)))
    <> Map.mapWithKey (\n invite -> (MkSpectator n, invite)) (spectators lobby)

-- | This invitee's invite, if there is one.
inviteOf :: Invitee -> Lobby -> Maybe Invite
inviteOf invitee lobby = case invitee of
  MkPlayer i -> Map.lookup i (invites lobby)
  MkSpectator n -> Map.lookup n (spectators lobby)

-- | The slot this invitee takes, as 'placesFor' reads it: none for a
-- spectator.
slotOf :: Invitee -> Maybe Int
slotOf invitee = case invitee of
  MkPlayer i -> Just i
  MkSpectator _ -> Nothing

-- | The lobby with this invitee's invite changed.
reinvited :: Invitee -> (Invite -> Invite) -> Lobby -> Lobby
reinvited invitee f lobby = case invitee of
  MkPlayer i -> lobby {invites = Map.adjust f i (invites lobby)}
  MkSpectator n -> lobby {spectators = Map.adjust f n (spectators lobby)}

-- | A side of the match-up.
data Slot
  = MkMine
  | -- | The seat at this place in 'theirs', from zero.
    MkTheirs Int
  deriving (Eq, Show)

-- | Who plays a seat other than yours, chosen as it is added.
data Occupant
  = -- | The search bot (Parun.Play.Opponent).
    MkBot
  | -- | A player invited from another browser (Parun.Web.Link).
    MkInvited
  | -- | A seat played on this screen, as the sitting says.
    MkHere Link.Sitting
  deriving (Eq, Show)

-- | What a tap or a keystroke on the lobby does.
data Event
  = -- | Makes this deck the chosen slot's.
    MkPick Text.Text
  | -- | Chooses a deck for this slot next.
    MkChoose Slot
  | -- | Something done in the deck browser.
    MkBrowse DeckBrowser.Event
  | -- | A random deck of those shown, for the slot being chosen; the shell
    -- picks it.
    MkRandom
  | -- | Adds a seat past the last, up to 'mostOthers', played by this
    -- occupant, with a random deck, and chooses for it unless it is
    -- invited; the shell makes an invite's link, numbered 'nextLink'.
    MkAdd Occupant
  | -- | Unseats the seat at this place in 'theirs', those after it moving
    -- up; the shell closes an invite's link.
    MkDrop Int
  | -- | Invites a spectator; the shell makes their link, numbered
    -- 'nextLink'.
    MkAddSpectator
  | -- | Uninvites the spectator of this link number; the shell closes the
    -- link.
    MkDropSpectator Int
  | -- | Shows the spectator of this link number the level whose value is
    -- chosen (Level.levels).
    MkSees Int
  | -- | The host watches from no seat where so, at everything, else plays
    -- ('watch', 'retake').
    MkWatch Bool
  | -- | Shows the watching host the level whose value is chosen
    -- (Level.levels).
    MkHostSees
  | -- | Starts the game.
    MkStart
  | -- | Opens the deck builder; the shell does it.
    MkOpenBuilder
  | -- | Opens this deck in the builder, a saved one to save over, any other
    -- as a copy; the shell does it.
    MkEdit Text.Text
  | -- | The reply code typed for this invitee.
    MkReplyCode Invitee
  | -- | Connects this invitee with the reply code typed; the shell does it.
    MkConnect Invitee
  | -- | Toggles whether you are ready to start with the players invited.
    MkReady
  | -- | Sets the difficulty of the bot at this place in 'theirs', or in a
    -- game played on at this place at the table, to the one whose name is
    -- chosen.
    MkDifficulty Int
  | -- | Sets the persona of the bot at this place in 'theirs', or in a game
    -- played on at this place at the table, to the one whose name is
    -- chosen.
    MkPersona Int
  | -- | Names the seat at this place at the table as the value typed or
    -- picked gives it (Parun.Web.Name.chosen), or unnames it: yours, or one
    -- played on this screen ('nameable').
    MkName Int
  | -- | In a game played on, fills the seat at this place at the table as
    -- the value chosen names ('fillingChoices').
    MkFill Int
  | -- | In a game played on, the host takes the seat at this place at the
    -- table.
    MkTakeSeat Int
  | -- | Abandons the game in progress for what was asked about; the shell
    -- does it.
    MkAbandon
  | -- | Returns to the game in progress; the shell does it.
    MkResume
  | -- | Keeps the game in progress, and this lobby.
    MkCancel
  | -- | Toggles whether the game is played for ante (CR 407.1).
    MkAnte
  | -- | Toggles whether the game is a Planechase game (CR 901).
    MkPlanechase
  | -- | Toggles whether a Planechase game uses one planar deck (CR 901.15).
    MkSinglePlanarDeck
  | -- | Toggles whether the game is an Archenemy game (CR 904), yours the
    -- archenemy's seat.
    MkArchenemy
  | -- | Sets the archenemy's seat to the place at the table whose number is
    -- chosen, yours first, from zero (CR 904.2a).
    MkArchenemySeat
  | -- | Sets the attack option to the one whose value is chosen
    -- ('attackOptions').
    MkAttackOption
  | -- | Sets the range of influence to the one whose value is chosen
    -- ('ranges').
    MkRangeOfInfluence
  | -- | Toggles whether a game between teams uses the deploy creatures
    -- option (CR 804.1).
    MkDeployCreatures
  | -- | Toggles whether a Team vs. Team or Emperor game uses the shared
    -- team turns option (CR 805.1).
    MkSharedTeamTurns
  | -- | Sets each seat's time to the one whose value is chosen
    -- (Clock.choices).
    MkClock
  | -- | Sets how long the match is to the one whose value is chosen
    -- ('matches').
    MkMatch
  | -- | Sets the variant to the one whose value is chosen ('variants'),
    -- each seat back on its 'defaultTeam'.
    MkVariant
  | -- | Puts the seat at this place at the table, yours first, on the team
    -- whose number is chosen, from zero.
    MkTeam Int
  | -- | Makes the seat at the place at the table whose number is chosen,
    -- yours first, from zero, this team's emperor (CR 809.2).
    MkEmperorSeat Natural.Type.Natural
  | -- | Shows the lobby's other side.
    MkSide Side
  | -- | Something done about an event.
    MkTournament Web.Tournament.Event
  deriving (Eq, Show)

-- | A lobby whose decks are still to read, nothing chosen yet, your seat
-- alone, and any bot added playing as `parun play`'s does unless told
-- otherwise.
new :: Lobby
new =
  MkLobby
    { browser = DeckBrowser.new,
      mine = Nothing,
      theirs = [],
      watching = Nothing,
      nameKept = Nothing,
      choosing = MkMine,
      invites = Map.empty,
      spectators = Map.empty,
      nextLink = 0,
      locals = Map.empty,
      ready = False,
      bots = Map.empty,
      naming = Map.empty,
      paused = False,
      abandoning = Nothing,
      options = noOptions,
      teams = Map.empty,
      emperors = Map.empty,
      refusal = Nothing,
      playingOn = Nothing,
      side = MkGames,
      tournament = Web.Tournament.new
    }

-- | A new lobby with this deck yours, on the shelf it is on.
holding :: Text.Text -> Lobby
holding name = browsed (\b -> b {DeckBrowser.shelf = DeckBrowser.shelfOf name}) new {mine = Just name}

-- | The lobby with a bot seated against you, your own deck still the one to
-- choose.
againstBot :: Lobby -> Lobby
againstBot lobby = (update (MkAdd MkBot) Text.empty lobby) {choosing = choosing lobby}

-- | The lobby on its side for events, the deck chosen for one yours unless
-- one was already.
forEvents :: Lobby -> Lobby
forEvents lobby = lobby {side = MkEvents, tournament = (tournament lobby) {Web.Tournament.entering = Monad.mplus (Web.Tournament.entering (tournament lobby)) (mine lobby)}}

-- | The lobby with this the event in progress or finished, if any.
withEvent :: Maybe Tournament.Tournament -> Lobby -> Lobby
withEvent running lobby = lobby {tournament = (tournament lobby) {Web.Tournament.running = running, Web.Tournament.leaving = False, Web.Tournament.missing = Nothing}}

-- | The lobby as it opens: on its side for events while there are matches of
-- one to play.
opened :: Lobby -> Lobby
opened lobby = if Web.Tournament.inProgress (tournament lobby) then forEvents lobby else lobby

-- | Whether the lobby shows its side for events, which a game played on has
-- none of.
eventful :: Lobby -> Bool
eventful lobby = side lobby == MkEvents && Maybe.isNothing (playingOn lobby)

-- | The deck to start an event with chosen as yours is for a game alone:
-- what the event's side shows of the decks.
entering :: Lobby -> Lobby
entering lobby =
  new
    { browser = browser lobby,
      mine = Web.Tournament.entering (tournament lobby),
      naming = foldMap (Map.singleton 0) (yourName lobby)
    }

-- | Whether an event may start as the lobby has it: with the deck chosen, or
-- the set.
enterable :: Lobby -> Bool
enterable lobby =
  let screen = tournament lobby
   in Maybe.isNothing (Web.Tournament.running screen) && case Web.Tournament.source screen of
        Web.Tournament.MkConstructed -> pressable (entering lobby)
        _ -> Maybe.isNothing (Web.Tournament.unready screen)

-- | The lobby as its decks are chosen from on the side it shows.
choosingDecks :: Lobby -> Lobby
choosingDecks lobby = if eventful lobby then entering lobby else lobby

-- | How the bot at this place in 'theirs' plays, of these 'bots'.
botAt :: Int -> Map.Map Int (Difficulty.Difficulty, Persona.Persona) -> (Difficulty.Difficulty, Persona.Persona)
botAt = Map.findWithDefault BotSettings.defaultBot

-- | The lobby with its deck browser changed.
browsed :: (DeckBrowser.DeckBrowser -> DeckBrowser.DeckBrowser) -> Lobby -> Lobby
browsed f lobby = lobby {browser = f (browser lobby)}

-- | Every deck.
decks :: Lobby -> Seq.Seq Text.Text
decks = DeckBrowser.decks . browser

-- | Whether a deck is one to play: not a set's whole card list.
playable :: Text.Text -> Bool
playable name = DeckBrowser.isSaved name || not (Text.isSuffixOf (Text.pack "/all") name)

-- | The decks to play among these files under this deck root, by name.
playableIn :: FilePath -> [FilePath] -> Map.Map Text.Text FilePath
playableIn deckRoot paths =
  Map.fromList
    ( do
        path <- paths
        let name = deckName deckRoot path
        Monad.guard (playable name)
        pure (name, path)
    )

-- | The lobby once this deck is imported: the panel closed, the saved decks
-- shown, and the deck the seat's being chosen for, or, where that bot may
-- not play it, yours, if you play, your seat then chosen so the chip shows
-- where it went.
imported :: Text.Text -> Lobby -> Lobby
imported name lobby =
  let picked = update (MkPick name) Text.empty lobby
      seated = if Maybe.isJust (watching lobby) || chosen picked (choosing picked) == Just name then picked else update (MkPick name) Text.empty lobby {choosing = MkMine}
   in browsed DeckBrowser.imported seated

-- | The lobby without this deck, every seat holding it emptied.
deleted :: Text.Text -> Lobby -> Lobby
deleted name lobby =
  let emptied :: Maybe Text.Text -> Maybe Text.Text
      emptied = Monad.mfilter (/= name)
   in browsed (DeckBrowser.deleted name) lobby {mine = emptied (mine lobby), theirs = fmap emptied (theirs lobby), tournament = (tournament lobby) {Web.Tournament.entering = emptied (Web.Tournament.entering (tournament lobby))}}

-- | The lobby holding these decks under these formats and these names, what
-- was chosen and typed kept.
withDecks :: Seq.Seq Text.Text -> Map.Map Text.Text Text.Text -> Map.Map Text.Text Text.Text -> Lobby -> Lobby
withDecks names named titled = browsed (DeckBrowser.withDecks names named titled)

-- | The most seats a game has besides yours: a table of twelve, room for
-- Grand Melee's ten or more (CR 807.1) and four Emperor teams of three
-- (CR 809.1).
mostOthers :: Int
mostOthers = 11

-- | Of so many seats, the player's (`you`) and each in `people` speak the
-- line protocol; the search bot plays every other, at the difficulty and
-- persona (Parun.Play.Opponent) its place in 'theirs' has in `styles`
-- ('botAt'), the seats but the player's, if any, taking the places in seating
-- order.
playOptions :: Map.Map Int (Difficulty.Difficulty, Persona.Persona) -> Natural.Type.Natural -> Maybe PlayerId.PlayerId -> Set.Set PlayerId.PlayerId -> PlayOptions.PlayOptions
playOptions styles count you people =
  let seatPlay place = BotSettings.botPlay (botAt place styles)
      others = filter ((/= you) . Just . Command.idOf) [1 .. count]
   in PlayOptions.none
        { PlayOptions.json = True,
          PlayOptions.bots =
            Map.fromList
              (fmap (\(place, n) -> (n, seatPlay place)) (filter (\(_, n) -> Set.notMember (Command.idOf n) people) (zip [0 ..] others)))
        }

-- | Whether two decks are under one format, and so may meet: the game's
-- format is the one their headers name (Parun.Play.Command.settle).
together :: Lobby -> Text.Text -> Text.Text -> Bool
together lobby one two =
  let limited = Text.pack "limited"
      bigEnough name = maybe True (>= RuleFamily.Engine.minimumDeckSize RuleFamily.Limited) (Map.lookup name (DeckBrowser.sizes (browser lobby)))
   in case (Map.lookup one (DeckBrowser.formats (browser lobby)), Map.lookup two (DeckBrowser.formats (browser lobby))) of
        -- A Limited deck meets a deck naming no format that a Limited game takes,
        -- since the game is then Limited (Parun.Play.Command.gameFormat): the
        -- client's reading, so a sealed deck has opponents. A deck not yet
        -- counted is offered, and Start refuses it if it is too small.
        (Just named, Nothing) | named == limited -> bigEnough two
        (Nothing, Just named) | named == limited -> bigEnough one
        (mine', theirs') -> mine' == theirs'

-- | The slot whose deck the bots' others must meet ('together'): yours, or
-- where the host watches, the first bot's with one chosen, if any.
leading :: Lobby -> Maybe Slot
leading lobby
  | Maybe.isNothing (watching lobby) = Just MkMine
  | otherwise =
      Maybe.listToMaybe
        ( do
            (i, Just _) <- zip [0 ..] (theirs lobby)
            Monad.guard (Map.notMember i (invites lobby))
            pure (MkTheirs i)
        )

-- | The decks a bot may play against the 'leading' one: every deck, until
-- that is chosen.
opponents :: Lobby -> Seq.Seq Text.Text
opponents lobby = maybe (decks lobby) (\one -> Seq.filter (together lobby one) (decks lobby)) (leading lobby >>= chosen lobby)

-- | The fewest cards a bot's random deck holds against your deck of this
-- many: as many, up to Limited's minimum, so a demo deck meets only its like.
fewestDealt :: Natural.Type.Natural -> Natural.Type.Natural
fewestDealt yours = min yours (RuleFamily.Engine.minimumDeckSize RuleFamily.Limited)

-- | A bot's deck dealt at random from these, `roll` picking one: one that
-- `keeps` refuses is dropped and the rest rolled again; nothing once none
-- is left.
dealt :: (Monad m) => (Seq.Seq Text.Text -> m (Maybe Text.Text)) -> (Text.Text -> m Bool) -> Seq.Seq Text.Text -> m (Maybe Text.Text)
dealt roll keeps among =
  let next name = keeps name >>= \kept -> if kept then pure (Just name) else dealt roll keeps (Seq.filter (/= name) among)
   in roll among >>= maybe (pure Nothing) next

-- | The bots of an event started with your deck, each with a listed name no
-- other holds and a deck drawn from the 'opponents' of yours ('dealt'), none
-- twice until every one is, all drawn from this key; none where no deck may
-- meet yours.
botsDrawn :: (Monad m) => Key.Key -> (Text.Text -> m Bool) -> Lobby -> m [(Name.Name, Text.Text)]
botsDrawn key keeps lobby =
  let among = opponents lobby
      roll left
        | Seq.null left = pure Nothing
        | otherwise = (\i -> Seq.lookup (Natural.toIntSaturating i) left) <$> Generator.between 0 (Int.toNaturalSaturating (Seq.length left) - 1)
      deckFrom = dealt roll (Trans.lift . keeps)
      go held left n
        | n <= 0 = pure []
        | otherwise = do
            first <- deckFrom left
            drawn <- maybe (deckFrom among) (pure . Just) first
            named <- roll (Seq.fromList (Name.free held))
            case (,) <$> (named >>= Name.listed) <*> drawn of
              Nothing -> pure []
              Just (name, deck) -> ((name, deck) :) <$> go (Just name : held) (Seq.filter (/= deck) (if Maybe.isNothing first then among else left)) (n - 1)
   in State.evalStateT (go [yourName lobby] among (Tournament.size - 1)) (Generator.fromKey (Tournament.drawing key Tournament.MkField))

-- | The names of an event's bots who bring no decks, each listed and no
-- other's, drawn from this key.
botsNamedFor :: Key.Key -> Maybe Name.Name -> [Name.Name]
botsNamedFor key you = take (Tournament.size - 1) (Maybe.mapMaybe Name.listed (Tournament.drawn (Tournament.drawing key Tournament.MkField) (Generator.shuffle (Name.free [you]))))

-- | A card a planar deck may hold (CR 901.3): its name and whether it is a
-- phenomenon card; nothing for any other card, or a synthetic one.
planarCardOf :: Card.Card -> Maybe (CardName.CardName, Bool)
planarCardOf c =
  let face = EngineCard.combined c
      types = TypeLine.types (Face.typeLine face)
      phenomenon = Set.member CardType.Phenomenon types
   in if not (Card.synthetic c) && (phenomenon || Set.member CardType.Plane types) then Just (Face.name face, phenomenon) else Nothing

-- | These, in an order `pick` makes: `pick n` names one of the first `n`
-- left, from zero.
shuffledBy :: (Monad m) => (Int -> m Int) -> [a] -> m [a]
shuffledBy pick among = case among of
  [] -> pure []
  _ -> do
    i <- pick (Foldable.length among)
    case splitAt i among of
      (before, chosen' : after) -> (chosen' :) <$> shuffledBy pick (before <> after)
      (before, []) -> pure before

-- | CR 901.3: the cards of a planar deck dealt from these, in order: the
-- first ten, a phenomenon past the second passed over; and the cards left,
-- in order. Nothing where too few are.
planarHand :: [(CardName.CardName, Bool)] -> Maybe ([CardName.CardName], [(CardName.CardName, Bool)])
planarHand =
  let go hand phenomena passed rest
        | Foldable.length hand == 10 = Just (reverse hand, reverse passed <> rest)
        | otherwise = case rest of
            [] -> Nothing
            card@(name, phenomenon) : more
              | phenomenon && phenomena >= 2 -> go hand phenomena (card : passed) more
              | otherwise -> go (name : hand) (if phenomenon then phenomena + 1 else phenomena) passed more
   in go [] (0 :: Int) []

-- | The names of the supplementary deck of this kind a deck list brings,
-- one per card.
sideNames :: SideDeck.SideDeck -> Text.Text -> [CardName.CardName]
sideNames kind contents = do
  (DeckList.Supplementary kind', n, card) <- sectioned contents
  Monad.guard (kind' == kind)
  _ <- [1 .. n]
  pure card

-- | A seat's list with a supplementary deck of this kind added: these
-- cards, one line each.
withSide :: SideDeck.SideDeck -> [CardName.CardName] -> (Text.Text, Text.Text) -> (Text.Text, Text.Text)
withSide kind cards (name, contents) = (name, Text.unlines (Text.stripEnd contents : Text.empty : DeckList.heading (DeckList.Supplementary kind) : fmap (\card -> Text.pack "1 " <> CardName.unwrap card) cards))

-- | A seat's deck as Start's refusals name it.
seatLabel :: (Text.Text, Text.Text) -> Text.Text
seatLabel seat@(name, _) = DeckBrowser.label (DeckBrowser.titleIn seat) name

-- | The seats' lists, each a deck's name and its list, as Start deals them.
-- With Planechase off, refused where one brings a planar deck.
-- With it on, each list bringing none given a planar deck (planarHand) from
-- `pool` in the order `shuffle` puts it: its own shuffle each, or, under CR
-- 901.15a's single planar deck, one shuffle shared, of the names no list
-- brings, so the communal deck repeats none. Refused, saying why, where the
-- pool runs short.
planarDealt :: (Monad m) => ([(CardName.CardName, Bool)] -> m [(CardName.CardName, Bool)]) -> Options -> [(CardName.CardName, Bool)] -> NonEmpty.NonEmpty (Text.Text, Text.Text) -> m (Either Text.Text (NonEmpty.NonEmpty (Text.Text, Text.Text)))
planarDealt shuffle chosen' pool seats =
  let brings = not . Foldable.null . sideNames SideDeck.Planar . snd
      short = Text.pack ("The pool's " <> show (Foldable.length pool) <> " planes and phenomena can't deal " <> (if singlePlanarDeck chosen' then "one planar deck for " <> show (Foldable.length seats) <> " players" else "every seat a planar deck") <> ": turn the single planar deck off, or seat fewer players.")
   in if not (planechase chosen')
        then pure $ case filter brings (NonEmpty.toList seats) of
          seat : _ -> Left (Text.concat [Text.pack "Planechase is off, but ", seatLabel seat, Text.pack " brings a planar deck: turn Planechase on, or drop its Planar Deck section."])
          [] -> Right seats
        else
          if singlePlanarDeck chosen'
            then do
              let brought = Set.fromList (foldMap (sideNames SideDeck.Planar . snd) seats)
                  step left seat
                    | brings seat = (left, Right seat)
                    | otherwise = maybe (left, Left short) (\(hand, rest) -> (rest, Right (withSide SideDeck.Planar hand seat))) (planarHand left)
              order <-
                shuffle
                  ( do
                      card@(name, _) <- pool
                      Monad.guard (Set.notMember name brought)
                      pure card
                  )
              pure (sequenceA (snd (Traversable.mapAccumL step order seats)))
            else sequenceA <$> traverse (\seat -> if brings seat then pure (Right seat) else maybe (Left short) (\(hand, _) -> Right (withSide SideDeck.Planar hand seat)) . planarHand <$> shuffle pool) seats

-- | A card a scheme deck may hold (CR 904.3): its name; nothing for any
-- other card, or a synthetic one.
schemeCardOf :: Card.Card -> Maybe CardName.CardName
schemeCardOf c =
  let face = EngineCard.combined c
   in if not (Card.synthetic c) && Set.member CardType.Scheme (TypeLine.types (Face.typeLine face)) then Just (Face.name face) else Nothing

-- | CR 904.3: how many cards a dealt scheme deck holds, at most two of a
-- name.
schemeDeckSize :: Int
schemeDeckSize = 20

-- | The seats' lists, each a deck's name and its list, as Start deals them.
-- Refused where a seat but the archenemy's brings a scheme deck, since the
-- engine makes an archenemy of the one player bringing one
-- (Parun.Engine.Archenemy.sole). An archenemy's list bringing none is given the
-- first 'schemeDeckSize' of two of each name in `pool`, in the order `shuffle`
-- puts them (CR 904.3), or refused where the pool runs short.
schemeDealt :: (Monad m) => ([CardName.CardName] -> m [CardName.CardName]) -> Options -> [CardName.CardName] -> NonEmpty.NonEmpty (Text.Text, Text.Text) -> m (Either Text.Text (NonEmpty.NonEmpty (Text.Text, Text.Text)))
schemeDealt shuffle chosen' pool seats =
  let names = ListUtils.nubOrd pool
      brings = not . Foldable.null . sideNames SideDeck.Scheme . snd
      short = Text.pack ("The pool's " <> show (Foldable.length names) <> " schemes can't deal a scheme deck of " <> show schemeDeckSize <> ", two of a name at most: bring one in the archenemy's list.")
   in case archenemy chosen' of
        Nothing -> pure $ case filter brings (NonEmpty.toList seats) of
          seat : _ -> Left (Text.concat [Text.pack "Archenemy is off, but ", seatLabel seat, Text.pack " brings a scheme deck: turn Archenemy on, or drop its Scheme Deck section."])
          [] -> Right seats
        Just place -> case ( do
                               (i, seat) <- zip [0 ..] (NonEmpty.toList seats)
                               Monad.guard (i /= place)
                               Monad.guard (brings seat)
                               pure seat
                           ) of
          seat : _ -> pure (Left (Text.concat [Text.pack "Only the archenemy plays a scheme deck, but ", seatLabel seat, Text.pack " brings one: make it the archenemy, or drop its Scheme Deck section."]))
          [] -> do
            order <- shuffle (names <> names)
            let deck = take schemeDeckSize order
                deal i seat
                  | i /= place || brings seat = Right seat
                  | Foldable.length deck < schemeDeckSize = Left short
                  | otherwise = Right (withSide SideDeck.Scheme deck seat)
            pure (traverse (uncurry deal) (NonEmpty.zip (0 :| [1 ..]) seats))

-- | A deck list's colours: those of each card a line names, by `colours`.
deckColours :: (CardName.CardName -> Set.Set Color.Color) -> Text.Text -> Set.Set Color.Color
deckColours colours contents = foldMap colours (Set.fromList (fmap snd (entries contents)))

-- | How many cards a deck list's main deck holds: its lines before any
-- other section's header, and those under the main deck's.
mainCount :: Text.Text -> Natural.Type.Natural
mainCount = Foldable.sum . fmap fst . mainEntries

-- | A deck list's main deck ('entries'): its lines before any other
-- section's header, and those under the main deck's.
mainEntries :: Text.Text -> [(Natural.Type.Natural, CardName.CardName)]
mainEntries contents = do
  (DeckList.Main, n, card) <- sectioned contents
  pure (n, card)

-- | A deck list's 'entries', each with the section the headers before it
-- name: the main deck before any.
sectioned :: Text.Text -> [(DeckList.Section, Natural.Type.Natural, CardName.CardName)]
sectioned contents =
  let step (section, kept) line = case DeckList.sectionNamed (Text.strip line) of
        Just next -> (next, kept)
        Nothing -> (section, kept <> fmap (\(n, card) -> (section, n, card)) (entries line))
   in snd (Foldable.foldl' step (DeckList.Main, []) (Text.lines contents))

-- | A deck list's lines that name a card ("4 Forest", "1 Shock (M19) 156"),
-- each as its count and the card; other lines skipped.
entries :: Text.Text -> [(Natural.Type.Natural, CardName.CardName)]
entries contents =
  let entry line = do
        let (count, rest) = Text.span Char.isDigit (Text.strip line)
        n <- Read.readMaybe (Text.unpack count)
        pure (n, CardName.MkCardName (Text.strip (fst (Text.Extra.breakOn (Text.pack " (") rest))))
   in Maybe.mapMaybe entry (Text.lines contents)

-- | A deck file's name beneath the root, less ".txt"; the path as given
-- where the root does not prefix it.
deckName :: FilePath -> FilePath -> Text.Text
deckName root path =
  let relative = Maybe.fromMaybe path $ List.stripPrefix (root <> "/") path
      name = Text.pack relative
   in Maybe.fromMaybe name $ Text.stripSuffix (Text.pack ".txt") name

-- | The lobby after an event, the value typed being `typed`. A pick goes to
-- the seat being chosen for and never moves it on; picking your deck drops
-- each bot's deck under another format, and a bot is offered only its
-- 'opponents'.
update :: Event -> Text.Text -> Lobby -> Lobby
update event typed lobby
  | paused lobby && abandons event typed lobby = lobby {abandoning = Just (event, typed)}
  | otherwise = settled lobby (updated event typed lobby)

-- | Whether this event, the value typed being `typed`, done, abandons a game
-- in progress: starting a game, or inviting a player or a spectator, whose
-- link needs the data channels the game set aside holds (Parun.Browser.aside).
abandons :: Event -> Text.Text -> Lobby -> Bool
abandons event typed lobby = case event of
  MkStart -> Maybe.isJust (playingOn lobby) || Either.isRight (startable lobby)
  MkTournament Web.Tournament.MkPlay -> not (Web.Tournament.underway (tournament lobby))
  _ -> nextLink (updated event typed lobby) /= nextLink lobby

-- | The lobby once the game in progress is abandoned, and the event asked
-- about and its value typed, to do next; nothing where none was asked
-- about.
abandoned :: Lobby -> Maybe (Lobby, (Event, Text.Text))
abandoned lobby = (,) (letGo lobby) <$> abandoning lobby

-- | The lobby with no game set aside, or asked about.
letGo :: Lobby -> Lobby
letGo lobby = lobby {paused = False, abandoning = Nothing, tournament = (tournament lobby) {Web.Tournament.underway = False}}

-- | The lobby shown with a game set aside, one of the event's where so.
setAside :: Bool -> Lobby -> Lobby
setAside entered lobby = lobby {paused = True, tournament = (tournament lobby) {Web.Tournament.underway = entered}}

-- | 'updated' on the lobby's side for events, where the decks are chosen from
-- for one.
eventUpdated :: Event -> Text.Text -> Lobby -> Lobby
eventUpdated event typed lobby =
  let chose =
        let after = newGameUpdated event typed (entering lobby)
         in lobby {browser = browser after, tournament = (tournament lobby) {Web.Tournament.entering = mine after}}
   in case event of
        MkPick _ -> chose
        MkBrowse _ -> chose
        MkCancel -> newGameUpdated event typed lobby
        MkSide _ -> newGameUpdated event typed lobby
        MkTournament _ -> newGameUpdated event typed lobby
        _ -> lobby

-- | 'update' before any ready flag is cleared; a game played on changes
-- only as 'seatedOn' has it, each invite following it ('invitedFor'), by
-- its clock, its spectators, an invite's reply code, you being ready, and the
-- host playing or watching.
updated :: Event -> Text.Text -> Lobby -> Lobby
updated event typed lobby =
  let fresh = newGameUpdated event typed lobby
   in case playingOn lobby of
        Just table -> case event of
          MkClock -> fresh
          MkCancel -> fresh
          MkReplyCode _ -> fresh
          MkAddSpectator -> fresh
          MkDropSpectator _ -> fresh
          MkSees _ -> fresh
          MkWatch _ -> fresh
          MkHostSees -> fresh
          MkReady -> fresh
          MkName _ -> fresh
          _ ->
            let seated = seatedOn event typed table
             in invitedFor lobby {playingOn = Just seated, naming = renamed (begun table) (begun seated) (naming lobby)}
        Nothing -> if eventful lobby then eventUpdated event typed lobby else fresh

-- | The option whose value was chosen, among these, each with its value and
-- its label.
valuedAs :: Text.Text -> [(a, (String, String))] -> Maybe a
valuedAs typed among =
  Maybe.listToMaybe
    ( do
        (option, (value, _)) <- among
        Monad.guard (value == Text.unpack typed)
        pure option
    )

-- | The spectators invited, by link number, and the number the next invite
-- takes, after an event about them: here, and in a game under way
-- (Parun.Web.Table).
onlooked :: Event -> Text.Text -> Int -> Map.Map Int Invite -> (Int, Map.Map Int Invite)
onlooked event typed next among = case event of
  MkAddSpectator -> (next + 1, Map.insert next (newInvite next) among)
  MkDropSpectator n -> (next, Map.delete n among)
  MkSees n -> (next, maybe among (\level -> Map.adjust (\invite -> invite {sees = level}) n among) (valuedAs typed Level.levels))
  MkReplyCode (MkSpectator n) -> (next, Map.adjust (\invite -> invite {replyCode = typed}) n among)
  _ -> (next, among)

-- | 'updated' for a new game.
newGameUpdated :: Event -> Text.Text -> Lobby -> Lobby
newGameUpdated event typed lobby =
  let optioned f = lobby {options = f (options lobby)}
      onlooked' = let (next, after) = onlooked event typed (nextLink lobby) (spectators lobby) in lobby {spectators = after, nextLink = next}
      valued :: [(a, (String, String))] -> Maybe a
      valued = valuedAs typed
      styled i f
        | seatedAt lobby i = lobby {bots = Map.insert i (f (botAt i (bots lobby))) (bots lobby)}
        | otherwise = lobby
   in case event of
        MkPick name
          | Foldable.notElem name (decks lobby) -> lobby
          | MkTheirs i <- choosing lobby ->
              if Map.member i (invites lobby) || Foldable.notElem name (offered lobby)
                then lobby
                else lobby {theirs = fmap (\(j, deck) -> if j == i then Just name else if leading lobby == Just (choosing lobby) then Monad.mfilter (together lobby name) deck else deck) (zip [0 ..] (theirs lobby))}
          | otherwise -> lobby {mine = Just name, theirs = fmap (Monad.mfilter (together lobby name)) (theirs lobby)}
        MkChoose slot
          | MkTheirs i <- slot, Map.member i (invites lobby) -> lobby
          | MkMine <- slot, Maybe.isJust (watching lobby) -> lobby
          | otherwise -> lobby {choosing = slot}
        MkBrowse e -> browsed (DeckBrowser.update e typed) lobby
        MkRandom -> lobby
        MkAdd occupant ->
          let i = Foldable.length (theirs lobby)
              offeredHere = case occupant of
                MkHere _ -> Maybe.isNothing (watching lobby)
                _ -> True
           in if roomy lobby && offeredHere
                then
                  let added = lobby {theirs = theirs lobby <> [Nothing], choosing = MkTheirs i}
                   in case occupant of
                        MkBot -> added
                        MkInvited -> added {choosing = choosing lobby, invites = Map.insert i (newInvite (nextLink lobby)) (invites lobby), nextLink = nextLink lobby + 1}
                        MkHere sitting -> added {locals = Map.insert i sitting (locals lobby)}
                else lobby
        MkDrop i
          | removable lobby i ->
              let moved j = if j > i then j - 1 else j
                  gone = placeOf lobby (MkTheirs i)
                  placed place = if place > gone then place - 1 else place
                  dropped = Map.mapKeys moved (Map.delete i (invites lobby))
               in lobby
                    { theirs = do
                        (j, deck) <- zip [0 ..] (theirs lobby)
                        Monad.guard (j /= i)
                        pure deck,
                      choosing = case choosing lobby of
                        MkTheirs j
                          | j /= i -> MkTheirs (moved j)
                          | Maybe.isNothing (watching lobby) -> MkMine
                          | otherwise -> MkTheirs (Maybe.fromMaybe 0 (Foldable.find (\k -> Map.notMember k dropped) [0 .. Foldable.length (theirs lobby) - 2]))
                        MkMine -> MkMine,
                      invites = dropped,
                      locals = Map.mapKeys moved (Map.delete i (locals lobby)),
                      bots = Map.mapKeys moved (Map.delete i (bots lobby)),
                      naming = Map.mapKeys placed (Map.delete gone (naming lobby)),
                      teams = Map.mapKeys placed (Map.delete gone (teams lobby)),
                      emperors = placed <$> Map.filter (/= gone) (emperors lobby),
                      -- The archenemy unseated, the first is the archenemy's seat.
                      options = (options lobby) {archenemy = (\place -> if place == gone then 0 else placed place) <$> archenemy (options lobby)}
                    }
          | otherwise -> lobby
        MkStart -> lobby
        MkOpenBuilder -> lobby
        MkEdit _ -> lobby
        MkAddSpectator -> onlooked'
        MkDropSpectator _ -> onlooked'
        MkSees _ -> onlooked'
        MkReplyCode (MkSpectator _) -> onlooked'
        MkReplyCode invitee -> reinvited invitee (\invite -> invite {replyCode = typed}) lobby
        MkConnect _ -> lobby
        MkReady -> if Maybe.isJust (hostSees lobby) then lobby else lobby {ready = not (ready lobby)}
        MkWatch on
          | on == Maybe.isJust (hostSees lobby) -> lobby
          | on -> watch Viewpoint.Everything lobby
          | otherwise -> retake lobby
        MkHostSees -> maybe lobby (\level -> if Maybe.isJust (hostSees lobby) then seeing level lobby else lobby) (valued Level.levels)
        MkName place
          | nameable lobby place -> lobby {naming = Map.alter (const (Name.chosen typed)) place (naming lobby)}
          | otherwise -> lobby
        MkFill _ -> lobby
        MkTakeSeat _ -> lobby
        MkDifficulty i -> styled i (BotSettings.levelled typed)
        MkPersona i -> styled i (BotSettings.styled typed)
        MkAbandon -> lobby
        MkResume -> lobby
        MkCancel -> lobby {abandoning = Nothing}
        MkAnte -> optioned (\o -> o {ante = not (ante o)})
        MkPlanechase -> optioned (\o -> o {planechase = not (planechase o)})
        MkSinglePlanarDeck -> optioned (\o -> o {singlePlanarDeck = not (singlePlanarDeck o)})
        MkArchenemy -> optioned (\o -> o {archenemy = maybe (Just 0) (const Nothing) (archenemy o)})
        MkArchenemySeat
          | archenemyGame lobby, Just place <- Read.readMaybe (Text.unpack typed), place >= 0, Int.toNaturalSaturating place < seatCount lobby -> optioned (\o -> o {archenemy = Just place})
          | otherwise -> lobby
        MkAttackOption -> maybe lobby (\a -> optioned (\o -> o {attackOption = a})) (valued attackOptions)
        MkRangeOfInfluence -> maybe lobby (\r -> optioned (\o -> o {rangeOfInfluence = r})) (valued ranges)
        MkDeployCreatures -> optioned (\o -> o {deployCreatures = not (deployCreatures o)})
        MkSharedTeamTurns -> optioned (\o -> o {sharedTeamTurns = not (sharedTeamTurns o)})
        MkClock -> maybe lobby (\c -> optioned (\o -> o {clock = c})) (valued Clock.choices)
        MkMatch -> maybe lobby (\m -> optioned (\o -> o {match = m})) (valued matches)
        MkVariant -> maybe lobby (\v -> (optioned (\o -> o {variant = v})) {teams = Map.empty, emperors = Map.empty}) (valued variants)
        MkTeam place
          | place >= 0 && Int.toNaturalSaturating place < seatCount lobby, Just n <- Read.readMaybe (Text.unpack typed), Just team <- Integer.toNatural n, team < teamChoices lobby -> lobby {teams = Map.insert place team (teams lobby)}
          | otherwise -> lobby
        MkSide MkEvents -> forEvents lobby
        MkSide MkGames -> lobby {side = MkGames}
        MkTournament event' -> lobby {tournament = Web.Tournament.update event' typed (tournament lobby)}
        MkEmperorSeat team
          | variantOf lobby == MkEmperor, Just place <- Read.readMaybe (Text.unpack typed), Foldable.elem place (membersOf lobby team) -> lobby {emperors = Map.insert team place (emperors lobby)}
          | otherwise -> lobby

-- | Whether the table has room for another seat ('mostOthers').
roomy :: Lobby -> Bool
roomy lobby = placeAt (watching lobby) (Foldable.length (theirs lobby)) <= mostOthers

-- | Whether the seat at this place at the table is named here: yours
-- ('yourPlace'), or one played on this screen.
nameable :: Lobby -> Int -> Bool
nameable lobby place =
  let isHere filling = case filling of
        Link.MkFilledHere _ -> True
        _ -> False
   in case playingOn lobby of
        Nothing -> Just place == yourPlace lobby || Map.member (place - 1) (locals lobby)
        Just table -> Just place == yourPlace lobby || (inTable table place && isHere (Link.fillingAt (begun table) (PlayerId.MkPlayerId (Int.toNaturalSaturating place))))

-- | Whether a game played on has a seat at this place at the table.
inTable :: PlayOn -> Int -> Bool
inTable table place = place >= 0 && place < Foldable.length (places table)

-- | Each bot's seat named, or the goldfish's in a game played on, that has
-- no name, each drawn by `draw`, given how many there are to draw from, of
-- the listed names no other seat holds (Parun.Web.Name.drawn).
botsNamed :: (Monad m) => (Int -> m Int) -> Lobby -> m Lobby
botsNamed draw lobby =
  let botPlaces = case playingOn lobby of
        Nothing -> fmap (placeOf lobby . MkTheirs) (filter (\i -> Map.notMember i (invites lobby) && Map.notMember i (locals lobby)) [0 .. Foldable.length (theirs lobby) - 1])
        Just table ->
          do
            place <- [0 .. Foldable.length (places table) - 1]
            Monad.guard (Just place /= yourPlace lobby)
            Monad.guard
              ( case Link.fillingAt (begun table) (PlayerId.MkPlayerId (Int.toNaturalSaturating place)) of
                  Link.MkFilledByBot {} -> True
                  Link.MkFilledByGoldfish -> True
                  Link.MkFilledHere _ -> False
                  Link.MkFilledByInvite -> False
              )
            pure place
      name current place = do
        let held = seatNames current
        r <- draw (Foldable.length (Name.free held))
        pure (maybe current (\named -> current {naming = Map.insert place named (naming current)}) (Name.drawn r held))
   in Foldable.foldlM name lobby (filter (\x -> Map.notMember x (naming lobby)) botPlaces)

-- | Each seat's name, by its place at the table: an invited player's their
-- invite's, every other's 'naming'.
seatNames :: Lobby -> [Maybe Name.Name]
seatNames lobby = case playingOn lobby of
  Nothing ->
    fmap
      ( \slot ->
          let named = Map.lookup (placeOf lobby slot) (naming lobby)
           in case slot of
                MkMine -> named
                MkTheirs i -> maybe named guestName (Map.lookup i (invites lobby))
      )
      (slots lobby)
  Just table -> fmap (\place -> maybe (Map.lookup place (naming lobby)) guestName (Map.lookup place (invites lobby))) [0 .. Foldable.length (places table) - 1]

-- | A new game's slots, in seat order.
slots :: Lobby -> [Slot]
slots lobby = fmap (slotAt lobby) [0 .. Natural.toIntSaturating (seatCount lobby) - 1]

-- | Each seat's label as the lobby shows it, by its place at the table: its
-- name (Parun.Web.Name.labels), else its 'seatName', or in a game played on
-- its number (Parun.Play.Wording.player).
seatLabels :: Lobby -> [Text.Text]
seatLabels lobby =
  let fallbacks = case playingOn lobby of
        Nothing -> fmap (Text.pack . seatName lobby) (slots lobby)
        Just table -> fmap (Wording.player Wording.unnamed . PlayerId.MkPlayerId . Int.toNaturalSaturating) [0 .. Foldable.length (places table) - 1]
   in Name.labels (zip fallbacks (seatNames lobby))

-- | The label of the seat at this place at the table ('seatLabels').
placeLabel :: Lobby -> Int -> Text.Text
placeLabel lobby place = Maybe.fromMaybe (Wording.player Wording.unnamed (PlayerId.MkPlayerId (Int.toNaturalSaturating place))) (Maybe.listToMaybe (drop place (seatLabels lobby)))

-- | A seat of a new game's label as the lobby shows it ('seatLabels').
slotLabel :: Lobby -> Slot -> String
slotLabel lobby slot = maybe (seatName lobby slot) Text.unpack (Maybe.listToMaybe (drop (placeOf lobby slot) (seatLabels lobby)))

-- | Whether there is a seat at this place in 'theirs'.
seatedAt :: Lobby -> Int -> Bool
seatedAt lobby i = i >= 0 && i < Foldable.length (theirs lobby)

-- | Whether the seat at this place in 'theirs' may be unseated: it is
-- seated, and not the table's last.
removable :: Lobby -> Int -> Bool
removable lobby i = seatedAt lobby i && seatCount lobby > 1

-- | The lobby once this invitee's page said this (Parun.Web.Link): their
-- name, and a player's deck, but in a game played on, whose decks are fixed,
-- and whether they are ready, unless it is under other options than they are
-- now 'told'. A spectator says nothing but their name.
heard :: Invitee -> Link.Message -> Lobby -> Lobby
heard invitee message lobby =
  let adjust f = reinvited invitee f lobby
      playing = case invitee of
        MkPlayer _ -> True
        MkSpectator _ -> False
   in settled lobby $ case message of
        Link.MkHello name contents -> adjust (\invite -> invite {guestName = name >>= Name.listed, guestDeck = if playing && Maybe.isNothing (playingOn lobby) then Foldable.asum [contents, guestDeck invite] else guestDeck invite})
        Link.MkReady on options' | playing, not on || options' == told invitee lobby -> adjust (\invite -> invite {guestReady = on})
        _ -> lobby

-- | An invitee's link made, connected, or ended, saying why.
linked :: Invitee -> (Invite -> Invite) -> Lobby -> Lobby
linked invitee f lobby = settled lobby (reinvited invitee f lobby)

-- | The lobby after a change, every ready flag and Start's refusal cleared
-- where the match-up changed: a deck, a seat, an invite, an option, or a
-- spectator invited, uninvited or shown another level, but not one
-- connecting or dropping.
settled :: Lobby -> Lobby -> Lobby
settled before after =
  let matchupOf l = (side l, hostSees l, mine l, theirs l, locals l, options l, teams l, emperors l, playingOn l, fmap (\invite -> (connected invite, guestDeck invite)) (invites l), fmap sees (spectators l))
   in if matchupOf before == matchupOf after
        then after
        else (unready after) {refusal = Nothing}

-- | The lobby with every ready flag cleared.
unready :: Lobby -> Lobby
unready lobby = lobby {ready = False, invites = fmap (\invite -> invite {guestReady = False}) (invites lobby)}

-- | The lobby a Rematch of a game with players invited returns to: the decks
-- played, your own first but where the host watches at `level`, each bot's slot
-- in `invited` held by its player over the link the game used (its number
-- there), each in `here` played on this screen as it was, `onlookers` its
-- spectators, `next` the first link number the game used for none, and nobody
-- ready; each of them in `handed`, whose seat a bot took over, a bot's with a
-- random deck, since this browser holds no deck of its player's.
rematch :: Maybe Viewpoint.Viewpoint -> NonEmpty.NonEmpty (Text.Text, Text.Text) -> Map.Map Int Int -> Set.Set Int -> Set.Set Int -> Map.Map Int Link.Sitting -> (Int, Map.Map Int Invite) -> Lobby
rematch level seats invited handed came here (next, onlookers) =
  let (yours, rest) = case (level, seats) of
        (Nothing, first :| others) -> (Just first, others)
        (Just _, _) -> (Nothing, NonEmpty.toList seats)
   in new
        { mine = fst <$> yours,
          watching = level,
          choosing = maybe (MkTheirs (Maybe.fromMaybe 0 (Foldable.find (\i -> Map.notMember i (Map.withoutKeys invited handed)) [0 .. Foldable.length rest - 1]))) (const MkMine) yours,
          theirs = do
            (i, (name, _)) <- zip [0 ..] rest
            pure (if Map.member i invited then Nothing else Just name),
          invites =
            Map.fromList
              ( do
                  (i, seat) <- zip [0 ..] rest
                  Just n <- [Map.lookup i (Map.withoutKeys invited handed)]
                  pure (i, (newInvite n) {connected = True, guestDeck = snd seat <$ Monad.guard (Set.notMember i came)})
              ),
          spectators = onlookers,
          nextLink = Foldable.foldr (max . (+ 1)) next (Foldable.toList invited <> Map.keys onlookers),
          locals = Map.withoutKeys here (Map.keysSet invited),
          -- Your deck's and each bot's name, as their lists give them, until
          -- the decks are read again.
          browser =
            (browser new)
              { DeckBrowser.titles =
                  foldMap
                    DeckBrowser.titleIn
                    (Maybe.maybeToList yours <> fmap snd (filter (\(i, _) -> Map.notMember i invited) (zip [0 ..] rest)))
              }
        }

-- | Whether a game with the players invited starts by itself: there is one,
-- the host plays, who taps Start otherwise ('startsOnTap'), the table can
-- play the variant ('settings'), your deck is chosen, but in a game played
-- on, whose decks are fixed, and every player is ready ('guestsReady').
starts :: Lobby -> Bool
starts lobby =
  not (Map.null (invites lobby))
    && not (eventful lobby)
    && Maybe.isNothing (hostSees lobby)
    && Either.isRight (settings lobby)
    && ready lobby
    && (Maybe.isJust (mine lobby) || Maybe.isJust (playingOn lobby))
    && guestsReady lobby

-- | Whether Start starts the game: nothing stops it, and no player is waited
-- on, one invited being ready with the host where it plays ('starts').
startsOnTap :: Lobby -> Bool
startsOnTap lobby = Maybe.isNothing (waiting lobby) && (Map.null (invites lobby) || Maybe.isJust (hostSees lobby))

-- | Whether every player invited is connected, with a deck ('guestDecked'),
-- and ready, so that you being ready starts the game.
guestsReady :: Lobby -> Bool
guestsReady lobby = Foldable.all (\invite -> connected invite && guestDecked lobby invite && guestReady invite) (invites lobby)

-- | Whether this invited player has the deck they play: one they chose, or
-- in a game played on, whose decks are fixed, the seat's own.
guestDecked :: Lobby -> Invite -> Bool
guestDecked lobby invite = Maybe.isJust (playingOn lobby) || Maybe.isJust (guestDeck invite)

-- | The match-up as the player invited to this slot is shown it, or a
-- spectator where there is none, none of the seats theirs: each seat
-- with its name where it is on the list, theirs marked, and its team where
-- the game has teams (CR 808.1), each deck coloured by its name (`named`)
-- or, a guest's, by its list (`listed`); in a game played on,
-- 'playOnPlaces'.
placesFor :: (Text.Text -> Set.Set Color.Color) -> (Text.Text -> Set.Set Color.Color) -> Maybe Int -> Lobby -> [Link.Place]
placesFor named listed i lobby
  | Just table <- playingOn lobby = playOnPlaces i lobby table
  | otherwise = newGamePlaces named listed i lobby

-- | A game played on as the player invited to the seat at place `i` at the
-- table, or a spectator, is shown it: each seat with its name where it is on the list, its
-- deck chosen, uncoloured; whether the host and each player invited is
-- ready; and each seat a bot or the goldfish plays marked a bot's.
playOnPlaces :: Maybe Int -> Lobby -> PlayOn -> [Link.Place]
playOnPlaces i lobby table =
  do
    place <- [0 .. Foldable.length (places table) - 1]
    let pid = PlayerId.MkPlayerId (Int.toNaturalSaturating place)
        hosting = Just place == yourPlace lobby
        readiness = if hosting then Just (ready lobby) else guestReady <$> Map.lookup place (invites lobby)
        botted =
          not hosting && case Link.fillingAt (begun table) pid of
            Link.MkFilledByBot {} -> True
            Link.MkFilledByGoldfish -> True
            Link.MkFilledHere _ -> False
            Link.MkFilledByInvite -> False
    pure (Link.MkPlace (wiredName lobby place) (Just place == i) Nothing Link.MkChosen readiness botted Set.empty)

-- | 'placesFor' a new game.
newGamePlaces :: (Text.Text -> Set.Set Color.Color) -> (Text.Text -> Set.Set Color.Color) -> Maybe Int -> Lobby -> [Link.Place]
newGamePlaces named listed i lobby =
  let onTeam place
        | teamed lobby = Just (teamAt lobby place, crowned place)
        | otherwise = Nothing
      crowned place = Emperors.isEmperor (seatEmperors lobby) (Command.idOf (Int.toNaturalSaturating place + 1))
      seat slot =
        let place = placeOf lobby slot
            held = chosen lobby slot
         in case slot of
              MkMine -> Link.MkPlace (wiredName lobby place) False (onTeam place) (maybe Link.MkChoosing (const Link.MkChosen) held) (Just (ready lobby)) False (foldMap named held)
              MkTheirs j -> case Map.lookup j (invites lobby) of
                Just invite -> Link.MkPlace (wiredName lobby place) (Just j == i) (onTeam place) (maybe Link.MkChoosing (const Link.MkChosen) (guestDeck invite)) (Just (guestReady invite)) False (foldMap listed (guestDeck invite))
                Nothing -> Link.MkPlace (wiredName lobby place) False (onTeam place) (maybe Link.MkRandom (const Link.MkChosen) held) Nothing (Map.notMember j (locals lobby)) (foldMap named held)
   in fmap seat (slots lobby)

-- | The name of the seat at this place at the table as an invited player
-- is told it: only one on the list, a typed one staying here.
wiredName :: Lobby -> Int -> Maybe Text.Text
wiredName lobby place = Monad.join (Maybe.listToMaybe (drop place (seatNames lobby))) >>= Name.onWire

-- | The game's options as an invited player or a spectator is told them,
-- each a label and its value as 'optionsView' shows them, in a game played on
-- the clock, its only option; then, where the host watches, that it does and
-- what it sees, and where there are any, each spectator and what they see,
-- and a spectator what they see themselves.
told :: Invitee -> Lobby -> [(Text.Text, Text.Text)]
told invitee lobby =
  let timed = (Text.pack "Clock", labelIn Clock.choices (clock chosen'))
      chosen' = options lobby
      yesNo on = Text.pack (if on then "Yes" else "No")
      labelIn :: (Eq a) => [(a, (String, String))] -> a -> Text.Text
      labelIn choices option = Text.pack (maybe "" snd (List.lookup option choices))
      watched = Monad.guard (not (Map.null (spectators lobby))) *> [(Text.pack "Spectators", Text.intercalate (Text.pack "; ") (zipWith (\label invite -> label <> Text.pack ": " <> Level.name (sees invite)) (spectatorLabels lobby) (Map.elems (spectators lobby))))]
      own = case invitee of
        MkPlayer _ -> []
        MkSpectator n -> foldMap (\invite -> [(Text.pack "You see", Level.name (sees invite))]) (Map.lookup n (spectators lobby))
   in ( if Maybe.isJust (playingOn lobby)
          then [timed]
          else
            (Monad.guard (multiplayer (seatCount lobby) && not (archenemyGame lobby)) *> [(Text.pack "Variant", labelIn variants (variantOf lobby))])
              <> [(Text.pack "Play for ante", yesNo (ante chosen')), (Text.pack "Planechase", yesNo (planechase chosen'))]
              <> ( do
                     Monad.guard (planechase chosen')
                     [(Text.pack "Single planar deck", yesNo (singlePlanarDeck chosen'))]
                 )
              <> [(Text.pack "Archenemy", maybe (Text.pack "No") (\place -> Text.pack ("Player " <> show (place + 1))) (archenemy chosen'))]
              <> [timed]
              <> (Monad.guard (seriesOffered lobby) *> [(Text.pack "Match", labelIn matches (match chosen'))])
              <> ( do
                     Monad.guard (deployOffered lobby)
                     [(Text.pack "Deploy creatures", yesNo (deployCreatures chosen'))]
                 )
              <> ( do
                     Monad.guard (sharedTurnsOffered lobby)
                     [(Text.pack "Shared team turns", yesNo (sharedTeamTurns chosen'))]
                 )
              <> ( do
                     Monad.guard (chosesAttacks lobby)
                     Monad.guard (not (sharesTurns lobby))
                     [(Text.pack "Attacks", labelIn attackOptions (attackOption chosen'))]
                 )
              <> (Monad.guard (chosesAttacks lobby) *> [(Text.pack "Range of influence", labelIn ranges (rangeOfInfluence chosen'))])
      )
        <> foldMap (\level -> [(Text.pack "Host", Text.pack "Watching; sees: " <> Level.name level)]) (hostSees lobby)
        <> watched
        <> own

-- | Whether your deck may start a game, if you play; or why it may not: the
-- problems a check found with it, or none while there is no deck.
startable :: Lobby -> Either [Text.Text] ()
startable lobby = case mine lobby of
  Nothing -> if Maybe.isJust (watching lobby) then Right () else Left []
  Just name -> maybe (Right ()) Left (Map.lookup name (DeckBrowser.illegal (browser lobby)))

-- | The deck chosen for a slot, if any.
chosen :: Lobby -> Slot -> Maybe Text.Text
chosen lobby slot = case slot of
  MkMine -> mine lobby
  MkTheirs i -> Monad.join (Maybe.listToMaybe (drop i (theirs lobby)))

-- | The decks the seat being chosen for may play: every deck for the
-- 'leading' one, its 'opponents' for any other.
offered :: Lobby -> Seq.Seq Text.Text
offered lobby = if Just (choosing lobby) == leading lobby then decks lobby else opponents lobby

-- | The decks shown to the seat being chosen for (DeckBrowser.shown).
shown :: Lobby -> [Text.Text]
shown lobby = DeckBrowser.shown (offered lobby) (browser lobby)

-- | A seat's name, as the game calls an unnamed one
-- (Parun.Play.Wording.player): "You", else "Player 2" by its seat, whoever
-- plays it.
seatName :: Lobby -> Slot -> String
seatName lobby slot = case slot of
  MkMine -> "You"
  MkTheirs _ -> "Player " <> show (placeOf lobby slot + 1)

-- | What stops Start, or Ready with players invited: the decks unread, your
-- deck unchosen or breaking its format, or a table the variant refuses
-- ('settings'), or one seat alone to watch; nothing for a game played on, its
-- decks the replay's. A bot always has a deck to draw, since the 'leading'
-- deck is among its 'opponents'.
blocking :: Lobby -> Maybe String
blocking lobby
  | Maybe.isJust (playingOn lobby) = Nothing
  | DeckBrowser.reading (browser lobby) = Just "Reading the decks\x2026"
  | Maybe.isJust (watching lobby), seatCount lobby < 2 = Just "Add a seat: a game to watch needs two."
  | Maybe.isNothing (watching lobby), Maybe.isNothing (mine lobby) = Just "Choose your deck to start."
  | Left (_ : _) <- startable lobby = Just "Your deck breaks its format:"
  | Left why <- settings lobby = Just why
  | otherwise = Nothing

-- | Why the game may not start yet: what is 'blocking', else who invited
-- is still to connect, choose or be ready, which Ready does not wait on.
waiting :: Lobby -> Maybe String
waiting lobby = case blocking lobby of
  Just why -> Just why
  Nothing -> case filter (\(_, invite) -> not (connected invite && guestDecked lobby invite && guestReady invite)) (Map.toList (invites lobby)) of
    (i, invite) : _
      | not (connected invite) -> Just (invitedName lobby i <> " is still to connect.")
      | not (guestDecked lobby invite) -> Just (invitedName lobby i <> " is choosing a deck.")
      | otherwise -> Just (invitedName lobby i <> " is not ready yet.")
    [] -> Nothing

-- | The label of the seat invite `i` takes: by its place in 'theirs'
-- ('slotLabel'), or in a game played on by its place at the table
-- ('placeLabel').
invitedName :: Lobby -> Int -> String
invitedName lobby i
  | Maybe.isJust (playingOn lobby) = Text.unpack (placeLabel lobby i)
  | otherwise = slotLabel lobby (MkTheirs i)

-- | Whether Start, or Ready with players invited, may be pressed.
pressable :: Lobby -> Bool
pressable = Maybe.isNothing . blocking

view :: Lobby -> Html.Html Event
view lobby = maybe (if eventful lobby then eventView lobby else newGameView lobby) (playOnView lobby) (playingOn lobby)

-- | The switch between the lobby's sides.
sidesView :: Lobby -> Html.Html Event
sidesView lobby =
  let tab which title =
        let on = side lobby == which
         in Element.el "button" (Monad.guard on *> ["on"]) [Element.attr "type" (Text.pack "button"), Element.attr "aria-pressed" (Text.pack (if on then "true" else "false")), Element.on "click" (MkSide which)] [Element.string title]
   in Element.el "div" ["segmented", "sides"] [Element.attr "role" (Text.pack "group"), Element.attr "aria-label" (Text.pack "What to play")] [tab MkGames "Game", tab MkEvents "Event"]

-- | The lobby's side for events: the one in progress or finished, else
-- starting one, its deck chosen as a game's is.
eventView :: Lobby -> Html.Html Event
eventView lobby =
  let screen = tournament lobby
      chooser = entering lobby
      name = mine chooser
      held =
        Element.el
          "div"
          ["lobby-seat", "on"]
          []
          [ Element.el
              "div"
              ["seat-pick"]
              []
              [ Element.el "span" ["seat-deck"] [] $ case name of
                  Just deck -> [DeckBrowser.pips (Map.findWithDefault Set.empty deck (DeckBrowser.palette (browser lobby))), Element.el "span" ["seat-deck-name"] [] [Element.text (snd (DeckBrowser.describe (DeckBrowser.titles (browser lobby)) deck))]]
                  Nothing -> [Element.el "span" ["seat-deck-name"] [] [Element.string "No deck yet"]],
                Element.el "span" ["seat-note", "muted"] [] [Element.string (maybe "Choose one to start" (DeckBrowser.counted (browser lobby)) name)]
              ]
          ]
   in case Web.Tournament.running screen of
        Just running ->
          Element.el "main" ["lobby", "event"] [] $
            sidesView lobby : foldMap (pure . abandoningView lobby) (abandoning lobby) <> fmap (fmap MkTournament) (Web.Tournament.view sectionsOf screen running)
        Nothing
          | Web.Tournament.listing screen ->
              Element.keyed
                "main"
                ["lobby", "new-game", "new-event", "choosing-set"]
                []
                [ (Text.pack "seats", Element.el "section" ["seats"] [Element.attr "aria-label" (Text.pack "Event")] (sidesView lobby : fmap (fmap MkTournament) (Web.Tournament.entry screen (Element.el "div" ["lobby-seat", "on"] [] [Element.el "div" ["seat-pick"] [] (Web.Tournament.setView screen)]) (Web.Tournament.unready screen) []))),
                  (Text.pack "browser", Element.keyed "section" ["browser"] [Element.attr "aria-label" (Text.pack "Sets")] (fmap (fmap (fmap MkTournament)) (Web.Tournament.setsView screen)))
                ]
        Nothing ->
          Element.keyed
            "main"
            ["lobby", "new-game", "new-event"]
            []
            [ (Text.pack "seats", Element.el "section" ["seats"] [Element.attr "aria-label" (Text.pack "Event")] (sidesView lobby : fmap (fmap MkTournament) (Web.Tournament.entry screen held (blocking chooser) (Either.fromLeft [] (startable chooser))))),
              (Text.pack "browser", browserView chooser),
              (Text.pack "detail", detailView chooser)
            ]

-- | A deck list's cards under each section it has, as the page titles it.
sectionsOf :: Text.Text -> [(String, [(Natural.Type.Natural, Text.Text)])]
sectionsOf contents = do
  among <- NonEmpty.groupAllWith (\(section, _, _) -> section) (sectioned contents)
  let (section, _, _) = NonEmpty.head among
  pure (Text.unpack (DeckList.heading section), fmap (\(_, n, card) -> (n, CardName.unwrap card)) (NonEmpty.toList among))

-- | The lobby of a new game: the seats, the decks and the deck chosen.
newGameView :: Lobby -> Html.Html Event
newGameView lobby =
  Element.keyed
    "main"
    ["lobby", "new-game"]
    []
    [ (Text.pack "seats", seatsView lobby),
      (Text.pack "browser", browserView lobby),
      (Text.pack "detail", detailView lobby)
    ]

-- | The lobby of a game played on: each seat the replay has, by its label
-- ('placeLabel'), with its deck and what fills it; the choice to play or watch;
-- the clock, its only option, the others being the replay's; and Start, or
-- Ready with players invited, at the foot. A seat can't be taken from an
-- invited player, or while the host watches.
playOnView :: Lobby -> PlayOn -> Html.Html Event
playOnView lobby table =
  let game = begun table
      seat :: Int -> Text.Text -> Html.Html Event
      seat place deck =
        let pid = PlayerId.MkPlayerId (Int.toNaturalSaturating place)
            yours = Just place == yourPlace lobby
            filling = Link.fillingAt game pid
            field = Text.pack ("play-on-" <> show place)
            avatar = maybe unnamed (Element.text . Name.initial) (Monad.join (Maybe.listToMaybe (drop place (seatNames lobby))))
            unnamed
              | yours = Element.string "Y"
              | otherwise = case filling of
                  Link.MkFilledByBot {} -> Icon.icon [] Icon.MkBot
                  Link.MkFilledHere Link.MkYours -> Element.string "Y"
                  Link.MkFilledHere Link.MkHandedOver -> Element.string (show (place + 1))
                  Link.MkFilledByGoldfish -> Element.string "G"
                  Link.MkFilledByInvite -> Element.string (show (place + 1))
            invited = Map.lookup place (invites lobby)
         in Element.el
              "div"
              (["lobby-seat", "play-on-seat"] <> (Monad.guard yours *> ["on"]))
              []
              $ Element.el
                "div"
                ["seat-pick"]
                []
                [ Element.el
                    "span"
                    ["seat-head"]
                    []
                    ( [Element.el "span" ["avatar"] [] [avatar], Element.el "strong" ["seat-name"] [] [Element.text (placeLabel lobby place)]]
                        <> ( do
                               Monad.guard yours
                               [Element.el "span" ["chip", "choosing"] [] [Element.string "You"]]
                           )
                        <> do
                          Just invite <- [invited]
                          Monad.guard (connected invite)
                          pure (Element.el "span" ["chip"] [] [Element.string (if guestReady invite then "Ready \x2713" else "Not ready")])
                    ),
                  Element.el "span" ["seat-deck"] [] [Element.el "span" ["seat-deck-name"] [] [Element.text deck]]
                ]
                : ( do
                      Monad.guard (nameable lobby place)
                      [seatNameField ("seat-name-" <> show place) (MkName place) (Map.lookup place (naming lobby))]
                  )
                  <> if yours
                    then []
                    else
                      [ Element.el
                          "div"
                          ["seat-filling"]
                          []
                          [ Element.el "label" [] [Element.attr "for" field] [Element.string "Played by"],
                            Element.el
                              "select"
                              ["deck-menu"]
                              [Element.attr "id" field, Element.on "change" (MkFill place)]
                              ( do
                                  (kind, (value, label)) <- fillingChoices (Link.host game)
                                  pure
                                    ( Element.el
                                        "option"
                                        []
                                        ([Element.attr "value" (Text.pack value)] <> (Monad.guard (sameKind kind filling) *> [Element.attr "selected" Text.empty]))
                                        [Element.string label]
                                    )
                              )
                          ]
                      ]
                        <> ( do
                               Link.MkFilledByBot level style <- [filling]
                               pure (BotSettings.botView ("play-on-" <> show place) (MkDifficulty place) (MkPersona place) (level, style))
                           )
                        <> foldMap (inviteSteps (MkPlayer place)) invited
                        <> (Monad.guard (Maybe.isNothing invited && Maybe.isNothing (hostSees lobby)) *> [Element.el "div" ["seat-actions"] [] [Element.el "button" ["quiet", "take-seat"] [Element.attr "type" (Text.pack "button"), Element.on "click" (MkTakeSeat place), Element.attr "aria-label" (Text.pack "Take " <> placeLabel lobby place)] [Element.string "Take this seat"]]])
   in Element.el "main" ["lobby", "new-game", "play-on"] [] . pure . Element.el "section" ["seats"] [Element.attr "aria-label" (Text.pack "Seats")] $
        [ Element.el "h1" [] [] [Element.string "Play on"],
          Element.el "p" ["muted"] [] [Element.string "From the replay's position, each seat with the deck it had there."],
          hostView lobby,
          Element.el "span" ["eyebrow"] [] [Element.string "At the table"]
        ]
          <> List.intersperse (Element.el "span" ["eyebrow", "versus"] [] [Element.string "versus"]) (zipWith seat [0 ..] (places table))
          <> [ spectatorsView (const Nothing) (labelled lobby),
               Element.el "fieldset" ["game-options"] [] [Element.el "legend" ["eyebrow"] [] [Element.string "Game options"], clockMenu lobby],
               startView lobby
             ]

-- | The menu of each seat's time on its clock (Clock.choices).
clockMenu :: Lobby -> Html.Html Event
clockMenu lobby =
  optionMenu
    "option-clock"
    MkClock
    "Clock"
    ( do
        (option, (value, label)) <- Clock.choices
        pure (value, label, option == clock (options lobby))
    )

-- | A game option's menu: its field's id, the event its change sends, its
-- label, and each choice's value, label and whether it is chosen.
optionMenu :: String -> Event -> String -> [(String, String, Bool)] -> Html.Html Event
optionMenu field event label choices =
  Element.el
    "div"
    ["game-option"]
    []
    [ Element.el "label" [] [Element.attr "for" (Text.pack field)] [Element.string label],
      Element.el
        "select"
        ["deck-menu"]
        [Element.attr "id" (Text.pack field), Element.on "change" event]
        (fmap (\(value, text, on) -> Element.el "option" [] ([Element.attr "value" (Text.pack value)] <> (Monad.guard on *> [Element.attr "selected" Text.empty])) [Element.string text]) choices)
    ]

-- | Whether the host plays or watches, and while it watches, the level it
-- sees the game at, which every other page is told ('told').
hostView :: Lobby -> Html.Html Event
hostView lobby =
  let watches = Maybe.isJust (hostSees lobby)
      choice on label = Element.el "button" (Monad.guard (on == watches) *> ["on"]) [Element.attr "type" (Text.pack "button"), Element.attr "aria-pressed" (Text.pack (if on == watches then "true" else "false")), Element.on "click" (MkWatch on)] [Element.string label]
   in Element.el "div" ["lobby-host"] [] $
        Element.el "div" ["segmented"] [Element.attr "role" (Text.pack "group"), Element.attr "aria-label" (Text.pack "Whether you play")] [choice False "I'm playing", choice True "I'm watching"]
          : foldMap (levelMenu "host-sees" MkHostSees "You see") (hostSees lobby)

-- | The menu of the levels someone watching may see (Level.levels), under
-- this label, and what the one chosen holds.
levelMenu :: String -> Event -> String -> Viewpoint.Viewpoint -> [Html.Html Event]
levelMenu field event label current =
  [ optionMenu field event label (fmap (\(level, (value, name)) -> (value, name, level == current)) Level.levels),
    Element.el "p" ["level-note", "muted"] [] [Element.text (Level.note current)]
  ]

-- | The seats: yours, if you play, then each bot's, invited player's,
-- player's here or one you play too, each with its team where the game has
-- teams, and the way to unseat each that is 'removable'; Start at the foot,
-- saying what it waits on; and between, folded away: a seat to add, by who
-- fills it, while there is room; the spectators; and the choice to play or
-- watch, with the game's options. A seat's name and how a bot plays are
-- folded away on its card.
seatsView :: Lobby -> Html.Html Event
seatsView lobby =
  let -- A named seat's initial, else `unnamed`, by its place at the table.
      avatarOf place unnamed = maybe unnamed (Element.text . Name.initial) (Monad.join (Maybe.listToMaybe (drop place (seatNames lobby))))
      nameField place = Element.fold ["seat-more"] (maybe "Choose a name" (const "Change the name") (Map.lookup place (naming lobby))) [seatNameField ("seat-name-" <> show place) (MkName place) (Map.lookup place (naming lobby))]
      -- The seat's team where the game has teams, by its place at the table.
      teamMenu place =
        do
          Monad.guard (teamed lobby)
          List.singleton
            ( Element.el
                "div"
                ["seat-team"]
                []
                [ Element.el "label" [] [Element.attr "for" (Text.pack ("team-" <> show place))] [Element.string "Team"],
                  Element.el
                    "select"
                    ["deck-menu"]
                    [Element.attr "id" (Text.pack ("team-" <> show place)), Element.on "change" (MkTeam place)]
                    (fmap (\n -> Element.el "option" [] ([Element.attr "value" (Text.pack (show n))] <> (Monad.guard (n == teamAt lobby place) *> [Element.attr "selected" Text.empty])) [Element.text (Wording.team (TeamId.MkTeamId n))]) [0 .. teamChoices lobby - 1])
                ]
            )
      remove i = Monad.guard (removable lobby i) *> [Element.el "button" ["quiet", "drop-seat"] [Element.attr "type" (Text.pack "button"), Element.on "click" (MkDrop i), Element.attr "aria-label" (Text.pack ("Remove " <> slotLabel lobby (MkTheirs i)))] [Element.string "Remove"]]
      seat which avatar held below extra =
        let on = choosing lobby == which
         in Element.el
              "div"
              (["lobby-seat"] <> (Monad.guard on *> ["on"]))
              []
              $ Element.el
                "button"
                ["seat-pick"]
                [Element.attr "type" (Text.pack "button"), Element.on "click" (MkChoose which), Element.attr "aria-pressed" (Text.pack (if on then "true" else "false"))]
                [ Element.el
                    "span"
                    ["seat-head"]
                    []
                    ( [Element.el "span" ["avatar"] [] [avatar], Element.el "strong" ["seat-name"] [] [Element.string (slotLabel lobby which)]]
                        <> ( do
                               MkTheirs i <- [which]
                               Monad.guard (Map.notMember i (locals lobby))
                               pure (Element.el "span" ["chip", "bot"] [] [Element.string "Bot"])
                           )
                        <> (Monad.guard (on && Maybe.isNothing held) *> [Element.el "span" ["chip", "choosing"] [] [Element.string "Choosing a deck"]])
                    ),
                  Element.el "span" ["seat-deck"] [] $ case held of
                    Just name -> [DeckBrowser.pips (Map.findWithDefault Set.empty name (DeckBrowser.palette (browser lobby))), Element.el "span" ["seat-deck-name"] [] [Element.text (snd (DeckBrowser.describe (DeckBrowser.titles (browser lobby)) name))]]
                    Nothing -> [Element.el "span" ["seat-deck-name"] [] [Element.string (if which == MkMine then "No deck yet" else "Random deck")]],
                  Element.el "span" ["seat-note", "muted"] [] [Element.string (maybe (if which == MkMine then "Choose one to start" else "Drawn when the game starts") (DeckBrowser.counted (browser lobby)) held)]
                ]
                : below
                  <> (Monad.guard (not (Foldable.null extra)) *> [Element.el "div" ["seat-actions"] [] extra])
      seated which =
        let place = placeOf lobby which
            held = chosen lobby which
            number = Element.string (show (place + 1))
         in case which of
              MkMine -> seat which (avatarOf place (Element.string "Y")) held (teamMenu place <> [nameField place]) []
              MkTheirs i -> case (Map.lookup i (invites lobby), Map.lookup i (locals lobby)) of
                (Just invite, _) -> inviteView (Name.naming (seatNames lobby)) i place (Text.pack (slotLabel lobby which)) (avatarOf place number) invite (teamMenu place <> remove i)
                (_, Just sitting) -> seat which (avatarOf place (if sitting == Link.MkYours then Element.string "Y" else number)) held (teamMenu place <> [nameField place]) (remove i)
                _ -> seat which (avatarOf place (Icon.icon [] Icon.MkBot)) held (teamMenu place <> [Element.fold ["seat-more"] (BotSettings.summary (botAt i (bots lobby))) [BotSettings.botView (show i) (MkDifficulty i) (MkPersona i) (botAt i (bots lobby))]]) (remove i)
      plays = Maybe.isNothing (watching lobby)
      versus which = (Text.pack ("versus-" <> show (placeOf lobby which)), Element.el "span" ["eyebrow", "versus"] [] [Element.string "versus"])
   in -- Keyed, so what is folded open stays so as a seat comes or goes.
      Element.keyed "section" ["seats"] [Element.attr "aria-label" (Text.pack "Seats")] $
        [ (Text.pack "sides", sidesView lobby),
          (Text.pack "title", Element.el "h1" [] [] [Element.string "New game"])
        ]
          <> drop 1 (foldMap (\which -> [versus which, (Text.pack ("seat-" <> show (placeOf lobby which)), seated which)]) (slots lobby))
          <> ( do
                 Monad.guard (roomy lobby)
                 List.singleton
                   ( (,) (Text.pack "add") $
                       Element.fold
                         ["seat-tools"]
                         "Add or invite a player"
                         [ Element.el
                             "div"
                             ["seat-choices"]
                             []
                             ( [Element.button ["add-bot"] (MkAdd MkBot) [Element.string "Bot"]]
                                 <> (Monad.guard plays *> [Element.button ["add-here"] (MkAdd (MkHere Link.MkHandedOver)) [Element.string "Player here"]])
                                 <> [Element.button ["add-invite"] (MkAdd MkInvited) [Element.string "Invite a player"]]
                                 <> (Monad.guard plays *> [Element.button ["add-yours"] (MkAdd (MkHere Link.MkYours)) [Element.string "Yourself"]])
                             )
                         ]
                   )
             )
          <> [ (,) (Text.pack "spectators") $ Element.fold [] (Element.counting "Spectators" (Map.size (spectators lobby))) [spectatorsView (const Nothing) (labelled lobby)],
               (,) (Text.pack "options") $ Element.fold [] (Element.counting "Game options" (optionsChanged lobby)) [hostView lobby, optionsView lobby],
               (Text.pack "start", startView lobby)
             ]

-- | Each spectator's label, in link-number order: their name, else their number
-- among them, counting from one.
spectatorLabels :: Lobby -> [Text.Text]
spectatorLabels lobby = Name.labels (zipWith (\n invite -> (Text.pack ("Spectator " <> show n), guestName invite)) [1 :: Int ..] (Map.elems (spectators lobby)))

-- | Each spectator, in link-number order, under its label.
labelled :: Lobby -> [(Text.Text, (Int, Invite))]
labelled lobby = zip (spectatorLabels lobby) (Map.toList (spectators lobby))

-- | The spectators invited, each by the label given, what `noted` says of the
-- one of a link number, how to connect them and the way to uninvite them; and
-- the way to invite another. None is waited on.
spectatorsView :: (Int -> Maybe String) -> [(Text.Text, (Int, Invite))] -> Html.Html Event
spectatorsView noted invited =
  let spectator (label, (n, invite)) =
        ( Text.pack (show n),
          Element.el
            "div"
            ["lobby-seat", "invite"]
            [Element.attr "aria-label" label]
            $ [ Element.el
                  "div"
                  ["seat-pick", "invited"]
                  []
                  [ Element.el "span" ["seat-head"] [] [Element.el "span" ["avatar"] [] [maybe (Icon.icon [] Icon.MkSeen) (Element.text . Name.initial) (guestName invite)], Element.el "strong" ["seat-name"] [] [Element.text label]],
                    Element.el "span" ["seat-note", "muted"] [] [Element.string (if connected invite then "Connected" else "Not connected")]
                  ]
              ]
              <> levelMenu ("sees-" <> show n) (MkSees n) "Sees" (sees invite)
              <> foldMap (\t -> [Element.el "p" ["level-note", "muted"] [] [Element.string t]]) (noted n)
              <> inviteSteps (MkSpectator n) invite
              <> [Element.el "div" ["seat-actions"] [] [Element.el "button" ["quiet", "drop-seat"] [Element.attr "type" (Text.pack "button"), Element.on "click" (MkDropSpectator n), Element.attr "aria-label" (Text.pack "Remove " <> label)] [Element.string "Remove"]]]
        )
   in Element.el
        "div"
        ["lobby-spectators"]
        [Element.attr "role" (Text.pack "group"), Element.attr "aria-labelledby" (Text.pack "spectators")]
        [ Element.el "span" ["eyebrow"] [Element.attr "id" (Text.pack "spectators")] [Element.string "Spectators"],
          Element.keyed "div" ["spectator-list"] [] (fmap spectator invited),
          Element.el "div" ["seat-choices"] [] [Element.button ["add-spectator"] MkAddSpectator [Element.string "Invite a spectator"]]
        ]

-- | How many of the game's options, watching it among them, differ from a
-- new game's, each counted only where it is in use.
optionsChanged :: Lobby -> Int
optionsChanged lobby =
  let chosen' = options lobby
   in Foldable.length . filter id $
        [ Maybe.isJust (hostSees lobby),
          playsSeries lobby,
          variantOf lobby /= variant noOptions,
          ante chosen',
          planechase chosen',
          planechase chosen' && singlePlanarDeck chosen',
          archenemyGame lobby,
          Maybe.isJust (clock chosen'),
          deployOffered lobby && deployCreatures chosen',
          sharesTurns lobby,
          chosesAttacks lobby && not (sharesTurns lobby) && attackOption chosen' /= attackOption noOptions,
          chosesAttacks lobby && Maybe.isJust (rangeOfInfluence chosen')
        ]

-- | The game's options, each shown only where it can be chosen: the variant at
-- three seats or more but in an Archenemy game; CR 804's deploy creatures
-- ('deployOffered') and CR 805's shared team turns ('sharedTurnsOffered'); and
-- CR 806.2's attack option where the game chooses one ('chosesAttacks'), but
-- under shared team turns (CR 805.10a).
optionsView :: Lobby -> Html.Html Event
optionsView lobby =
  let chosen' = options lobby
      toggle :: String -> Event -> Bool -> String -> String -> Html.Html Event
      toggle field event on label note =
        Element.el
          "div"
          ["game-option"]
          []
          [ Element.el
              "input"
              []
              ([Element.attr "id" (Text.pack field), Element.attr "type" (Text.pack "checkbox"), Element.attr "aria-describedby" (Text.pack (field <> "-note")), Element.on "change" event] <> (Monad.guard on *> [Element.attr "checked" Text.empty]))
              [],
            Element.el "label" [] [Element.attr "for" (Text.pack field)] [Element.string label],
            Element.el "p" ["muted"] [Element.attr "id" (Text.pack (field <> "-note"))] [Element.string note]
          ]
   in Element.el "fieldset" ["game-options"] [] $
        [Element.el "legend" ["sr-only"] [] [Element.string "Game options"]]
          <> ( do
                 Monad.guard (seriesOffered lobby)
                 List.singleton
                   ( optionMenu
                       "option-match"
                       MkMatch
                       "Match"
                       ( do
                           (option, (value, label)) <- matches
                           pure (value, label, option == match chosen')
                       )
                   )
             )
          <> ( do
                 Monad.guard (multiplayer (seatCount lobby))
                 Monad.guard (not (archenemyGame lobby))
                 List.singleton
                   ( optionMenu
                       "option-variant"
                       MkVariant
                       "Variant"
                       ( do
                           (option, (value, label)) <- variants
                           pure (value, label, option == variant chosen')
                       )
                   )
             )
          <> ( do
                 Monad.guard (variantOf lobby == MkEmperor)
                 team <- teamsSeated lobby
                 pure (optionMenu ("emperor-" <> show team) (MkEmperorSeat team) (Text.unpack (Wording.team (TeamId.MkTeamId team)) <> "'s emperor") (fmap (\place -> (show place, slotLabel lobby (slotAt lobby place), Just place == emperorOf lobby team)) (membersOf lobby team)))
             )
          <> [ toggle "option-ante" MkAnte (ante chosen') "Play for ante" "Each player antes a random card from their library; the winner owns them all.",
               toggle "option-planechase" MkPlanechase (planechase chosen') "Planechase" "Each seat plays its list's planar deck, or one dealt from the planes and phenomena."
             ]
          <> ( do
                 Monad.guard (planechase chosen')
                 [toggle "option-single-planar-deck" MkSinglePlanarDeck (singlePlanarDeck chosen') "Single planar deck" "Every seat's planar deck is shuffled into one."]
             )
          <> [toggle "option-archenemy" MkArchenemy (archenemyGame lobby) "Archenemy" "One seat, the archenemy, plays its list's scheme deck, or one dealt from the schemes, against every other."]
          <> ( do
                 Monad.guard (archenemyGame lobby)
                 [optionMenu "option-archenemy-seat" MkArchenemySeat "The archenemy" (fmap (\place -> (show place, slotLabel lobby (slotAt lobby place), Just place == archenemy chosen')) [0 .. Natural.toIntSaturating (seatCount lobby) - 1])]
             )
          <> [clockMenu lobby]
          <> ( do
                 Monad.guard (deployOffered lobby)
                 [toggle "option-deploy-creatures" MkDeployCreatures (deployCreatures chosen') "Deploy creatures" "Each creature can tap to give itself to a teammate, as a sorcery."]
             )
          <> ( do
                 Monad.guard (sharedTurnsOffered lobby)
                 [toggle "option-shared-team-turns" MkSharedTeamTurns (sharedTeamTurns chosen') "Shared team turns" "Each team takes its turns together, attacking and blocking as one."]
             )
          <> ( do
                 Monad.guard (chosesAttacks lobby)
                 Monad.guard (not (sharesTurns lobby))
                 List.singleton
                   ( optionMenu
                       "option-attack"
                       MkAttackOption
                       "Attacks"
                       ( do
                           (option, (value, label)) <- attackOptions
                           pure (value, label, option == attackOption chosen')
                       )
                   )
             )
          <> do
            Monad.guard (chosesAttacks lobby)
            List.singleton
              ( optionMenu
                  "option-range"
                  MkRangeOfInfluence
                  "Range of influence"
                  ( do
                      (option, (value, label)) <- ranges
                      pure (value, label, option == rangeOfInfluence chosen')
                  )
              )

-- | Start, or Ready with players invited, and what it waits on; else,
-- asked about, whether to abandon the game in progress.
startView :: Lobby -> Html.Html Event
startView lobby = maybe (starting lobby) (abandoningView lobby) (abandoning lobby)

-- | Whether to abandon the game in progress for this event, asked.
abandoningView :: Lobby -> (Event, Text.Text) -> Html.Html Event
abandoningView lobby asked =
  let kept
        | Web.Tournament.underway (tournament lobby) = "Starting a new game abandons the one in progress. Your event stays: that game is dealt again when you go back to it."
        | otherwise = "Starting a new game abandons the one in progress, which Replays won't keep."
   in Element.el
        "section"
        ["panel", "confirm"]
        [Element.attr "role" (Text.pack "alertdialog"), Element.attr "aria-label" (Text.pack "Abandon the game in progress?")]
        [ Element.el "p" [] [] [Element.string kept],
          Element.el
            "div"
            ["choices"]
            []
            [ Element.button ["primary", "resume"] MkResume [Element.string "Resume"],
              Element.button [] MkAbandon [Element.string (if Foldable.elem (fst asked) [MkStart, MkTournament Web.Tournament.MkPlay] then "Abandon and play" else "Abandon and invite")],
              Element.button [] MkCancel [Element.string "Cancel"]
            ]
        ]

-- | Start, or Ready with players invited to a game the host plays, and what
-- it waits on.
starting :: Lobby -> Html.Html Event
starting lobby =
  let ready'
        | Maybe.isJust (playingOn lobby) = "Every seat is filled. Ready to play on."
        | Foldable.null (theirs lobby) = "Just you: a goldfish game. Ready to start."
        | otherwise = "Every seat has a deck. Ready to start."
   in Element.el "div" ["lobby-start"] [] $
        [ if Map.null (invites lobby) || Maybe.isJust (hostSees lobby)
            then
              Element.el
                "button"
                ["primary", "start"]
                ([Element.attr "type" (Text.pack "button"), Element.on "click" MkStart, Element.attr "aria-describedby" (Text.pack "start-note")] <> (Monad.guard (not (startsOnTap lobby)) *> [Element.attr "disabled" Text.empty]))
                [Element.string "Start game", Element.el "kbd" ["keys-only"] [Element.attr "aria-hidden" (Text.pack "true")] [Element.string "\x21b5"]]
            else
              -- The game starts once every player is ready.
              Element.el
                "button"
                (["primary", "start", "ready"] <> (Monad.guard (ready lobby) *> ["is-ready"]))
                ([Element.attr "type" (Text.pack "button"), Element.attr "aria-pressed" (Text.pack (if ready lobby then "true" else "false")), Element.on "click" MkReady, Element.attr "aria-describedby" (Text.pack "start-note")] <> (Monad.guard (not (pressable lobby)) *> [Element.attr "disabled" Text.empty]))
                [Element.string (if ready lobby then "Ready \x2713 \x00b7 waiting for every player" else if guestsReady lobby then "Start game" else "Ready")],
          Element.el "p" ["start-note", "muted"] [Element.attr "id" (Text.pack "start-note"), Element.attr "aria-live" (Text.pack "polite")] [Element.string (Maybe.fromMaybe ready' (waiting lobby))]
        ]
          <> ( do
                 Left problems@(_ : _) <- [startable lobby]
                 pure (Element.el "ul" ["problems", "refusal"] [] (fmap (\p -> Element.el "li" [] [] [Element.text p]) problems))
             )
          <> fmap (\why -> Element.el "p" ["problem", "deal-refusal"] [Element.attr "role" (Text.pack "alert")] [Element.text why]) (Maybe.maybeToList (refusal lobby))

-- | The decks the seat being chosen for may play: the ways to add one, the
-- shelves, the filters, and the decks shown as tiles.
browserView :: Lobby -> Html.Html Event
browserView lobby =
  let browsing = browser lobby
      held = chosen lobby (choosing lobby)
   in Element.keyed "section" ["browser"] [Element.attr "aria-label" (Text.pack "Decks")] . (if allInvited lobby then const [(Text.pack "head", Element.el "div" ["browser-head"] [] [Element.el "h2" [] [] [Element.string "Every player brings their own deck"]])] else id) $
        [ ( Text.pack "head",
            Element.el
              "div"
              ["browser-head"]
              []
              [ Element.el "h2" [] [] [Element.string ("Deck for " <> slotLabel lobby (choosing lobby))],
                Element.button ["open-import"] (MkBrowse DeckBrowser.MkOpenImport) [Element.string "Import a deck"],
                Element.button ["open-builder"] MkOpenBuilder [Element.string "Build a deck"]
              ]
          )
        ]
          <> foldMap (pure . (,) (Text.pack "import") . fmap MkBrowse . DeckBrowser.importView) (DeckBrowser.importing browsing)
          <> [ (Text.pack "shelves", fmap MkBrowse (DeckBrowser.shelvesView browsing)),
               (Text.pack "filters", DeckBrowser.filtersView MkBrowse [Element.button ["random"] MkRandom [Element.string "Surprise me"]] browsing),
               (Text.pack "decks", DeckBrowser.resultsView MkBrowse MkPick ((== held) . Just) [Element.el "p" ["empty"] [] [Element.string "No saved decks yet: build or import one."]] (offered lobby) browsing)
             ]

-- | Whether every seat is an invited player's, so there is no deck to choose:
-- only while the host watches.
allInvited :: Lobby -> Bool
allInvited lobby = Maybe.isNothing (playingOn lobby) && Maybe.isJust (watching lobby) && Map.size (invites lobby) == Foldable.length (theirs lobby)

-- | The deck of the seat being chosen for: its detail (DeckBrowser.detailBody),
-- and the ways to edit it, and a saved one's to copy it out and delete it.
detailView :: Lobby -> Html.Html Event
detailView lobby =
  Element.el "aside" ["detail"] [Element.attr "aria-label" (Text.pack "Deck chosen")] . (if allInvited lobby then const [Element.el "p" ["muted"] [] [Element.string "The game starts when you press Start, once every player is ready."]] else id) $
    Element.el "span" ["eyebrow"] [] [Element.string (if choosing lobby == MkMine then "Your deck" else slotLabel lobby (choosing lobby) <> "'s deck")]
      : case chosen lobby (choosing lobby) of
        Nothing ->
          [ Element.el "h2" [] [] [Element.string (if choosing lobby == MkMine then "No deck yet" else "Random deck")],
            Element.el "p" ["muted"] [] [Element.string (if choosing lobby == MkMine then "Pick one of the decks to see it here." else "A deck sharing " <> (if Maybe.isJust (watching lobby) then "the other bots'" else "your deck's") <> " format, drawn when the game starts. Pick one to choose it.")]
          ]
        Just name ->
          DeckBrowser.detailHead (browser lobby) name
            <> DeckBrowser.detailBody (browser lobby) name
            <> [ Element.el "div" ["saved-tools"] [] $
                   if DeckBrowser.isSaved name
                     then [Element.button ["edit"] (MkEdit name) [Element.string "Edit"], Element.button ["export-deck"] (MkBrowse (DeckBrowser.MkExport name)) [Element.string "Export"], Element.button ["delete"] (MkBrowse (DeckBrowser.MkDelete name)) [Element.string "Delete"]]
                     else [Element.button ["edit"] (MkEdit name) [Element.string "Edit a copy"]]
               ]
            <> fmap (fmap MkBrowse) (DeckBrowser.exportedView (browser lobby) name)

-- | Slot `i`, at this place at the table, which a player from another
-- browser takes, under this label and avatar: the link to send them, the box
-- their reply code goes in, and once connected their deck, by the seat as
-- `called'` names it, and whether they are ready; the warning that the host sees every card; and `extra`, the
-- way to unseat it where there is one.
inviteView :: Naming.Naming -> Int -> Int -> Text.Text -> Html.Html Event -> Invite -> [Html.Html Event] -> Html.Html Event
inviteView called' i place label avatar invite extra =
  Element.el
    "div"
    ["lobby-seat", "invite"]
    [Element.attr "aria-label" (Text.pack ("Invited player, seat " <> show (place + 1)))]
    $ [ Element.el
          "div"
          ["seat-pick", "invited"]
          []
          [ Element.el
              "span"
              ["seat-head"]
              []
              ( [Element.el "span" ["avatar"] [] [avatar], Element.el "strong" ["seat-name"] [] [Element.text label]]
                  <> (Monad.guard (connected invite) *> [Element.el "span" ["chip"] [] [Element.string (if guestReady invite then "Ready \x2713" else "Not ready")]])
              ),
            Element.el "span" ["seat-deck"] [] [Element.el "span" ["seat-deck-name"] [] [Element.text (maybe (Text.pack (if connected invite then "Choosing a deck\x2026" else "Not connected")) (const (Link.seatDeck called' (PlayerId.MkPlayerId (Int.toNaturalSaturating place)))) (guestDeck invite))]],
            Element.el "span" ["seat-note", "muted"] [] [Element.string (if connected invite then "Chooses their own deck" else "Invited from another browser")]
          ]
      ]
      <> inviteSteps (MkPlayer i) invite
      <> (Monad.guard (not (Foldable.null extra)) *> [Element.el "div" ["seat-actions"] [] extra])

-- | A seat's name field: a menu of the names it may pick
-- (Parun.Web.Name.roster) and, below it, a box for one typed, which shows
-- only on this device; its id, the event either's change sends and the name
-- it holds.
seatNameField :: String -> msg -> Maybe Name.Name -> Html.Html msg
seatNameField field event current =
  let picked = case current of
        Just (Name.MkListed t) -> Just t
        _ -> Nothing
      typed = case current of
        Just (Name.MkTyped t) -> t
        _ -> Text.empty
      option value label = Element.el "option" [] ([Element.attr "value" value] <> (Monad.guard (picked == Just value || (Maybe.isNothing picked && Text.null value)) *> [Element.attr "selected" Text.empty])) [Element.text label]
   in Element.el
        "div"
        ["seat-name-field"]
        []
        [ Element.el "label" [] [Element.attr "for" (Text.pack field)] [Element.string "Name"],
          Element.el
            "select"
            ["seat-name-menu"]
            [Element.attr "id" (Text.pack field), Element.on "change" event]
            (option Text.empty (Text.pack (if Text.null typed then "Choose a name" else "Typed name")) : fmap (\name -> option name name) Name.roster),
          Element.el
            "input"
            ["seat-name-input"]
            [ Element.attr "id" (Text.pack (field <> "-typed")),
              Element.attr "type" (Text.pack "text"),
              Element.attr "aria-label" (Text.pack "Or type a name, shown only on this device"),
              Element.attr "autocomplete" (Text.pack "off"),
              Element.attr "spellcheck" (Text.pack "false"),
              Element.attr "maxlength" (Text.pack (show Name.longest)),
              Element.attr "placeholder" (Text.pack "Or type one (this device only)"),
              Element.attr "value" typed,
              Element.on "change" event
            ]
            []
        ]

-- | How this invitee connects, until they do: the link to send, the box the
-- reply code goes in, and Connect; why the connection failed or ended; and
-- the warning that the host sees every card of a player's, or what a
-- spectator is shown.
inviteSteps :: Invitee -> Invite -> [Html.Html Event]
inviteSteps invitee invite =
  let field :: String -> Text.Text
      field name = Text.pack (name <> "-" <> token)
      (token, warning) = case invitee of
        MkPlayer i -> (show i, [Element.el "p" ["invite-warning"] [] [Element.string "Your browser runs the game, so you could see their hidden cards: invite only friends."]])
        MkSpectator n -> ("spectator-" <> show n, [])
   in ( if connected invite
          then []
          else case link invite of
            Nothing -> [Element.el "p" ["invite-step"] [] [Element.string "Making the link\x2026"]]
            Just url ->
              [ Element.el "label" [] [Element.attr "for" (field "invite-link")] [Element.string "1. Send them this link"],
                Element.copyable ("invite-link-" <> token) url,
                Element.el "label" [] [Element.attr "for" (field "invite-reply")] [Element.string "2. Paste the code they send back"],
                Element.el "input" ["invite-reply"] [Element.attr "id" (field "invite-reply"), Element.attr "type" (Text.pack "text"), Element.attr "autocomplete" (Text.pack "off"), Element.attr "spellcheck" (Text.pack "false"), Element.on "input" (MkReplyCode invitee)] [],
                Element.el
                  "button"
                  ["connect"]
                  ([Element.attr "type" (Text.pack "button"), Element.on "click" (MkConnect invitee)] <> (Monad.guard (Text.null (Text.strip (replyCode invite))) *> [Element.attr "disabled" Text.empty]))
                  [Element.string "Connect"]
              ]
      )
        <> fmap (\p -> Element.el "p" ["problem"] [Element.attr "role" (Text.pack "alert")] [Element.text p]) (Maybe.maybeToList (inviteProblem invite))
        <> warning

-- | The seat of place `i` in 'theirs', in a game the host watches if `level`
-- says so ('placeAt').
seatOf :: Maybe a -> Int -> PlayerId.PlayerId
seatOf level = PlayerId.MkPlayerId . Int.toNaturalSaturating . placeAt level

-- | The deck of the player invited to this seat as the host deals it, a
-- name and its list: keyed by the seat's number (Link.seatDeck), its list
-- headed so, since its own name never reached this browser.
guestSeat :: PlayerId.PlayerId -> Text.Text -> (Text.Text, Text.Text)
guestSeat seat contents = let named = Link.seatDeck Wording.unnamed seat in (named, DeckList.withName named contents)

-- | A problem as a sentence begins.
capitalised :: Text.Text -> Text.Text
capitalised t = maybe t (\(c, rest) -> Text.cons (Char.toUpper c) rest) (Text.uncons t)

-- | A card's colours, of the cards read; none for a card not read.
colourIn :: FilePath -> LazyMap.Map FilePath (Either Text.Text Card.Card) -> CardName.CardName -> Set.Set Color.Color
colourIn root byFile name = case LazyMap.lookup (Registry.cardPath root (Registry.slugFor name)) byFile of
  Just (Right card) -> CardColors.cardColors card
  _ -> Set.empty

-- | A card of a deck's list, as the lobby previews it.
lineOf :: FilePath -> LazyMap.Map FilePath (Either Text.Text Card.Card) -> Natural.Type.Natural -> CardName.CardName -> DeckBrowser.Line
lineOf root byFile n name = case LazyMap.lookup (Registry.cardPath root (Registry.slugFor name)) byFile of
  Just (Right c)
    | face <- NonEmpty.head (Card.faces c) ->
        let types = TypeLine.types (Face.typeLine face)
            kind
              | Set.member CardType.Land types = DeckBrowser.MkLand
              | Set.member CardType.Creature types = DeckBrowser.MkCreature
              | otherwise = DeckBrowser.MkSpell
         in -- CR 709.4b: a split card's cost and mana value are its halves'.
            DeckBrowser.MkLine n name (Face.manaCost (EngineCard.combined c)) (Quantity.manaValueOf (EngineCard.combined c)) kind
  _ -> DeckBrowser.MkLine n name Nothing 0 DeckBrowser.MkSpell
