{-# LANGUAGE Safe #-}

-- | Who plays each seat of a game its host's page runs, as it stands: the
-- seats that page plays, those played from other browsers, and the rest the
-- bots', any of which may change hands during the game (#13303). It knows of
-- no channel but by its link's number: Parun.Browser.Shell's.
module Parun.Web.Seating where

import qualified Data.Foldable as Foldable
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Set as Set
import qualified Parun.Extra.Natural as Natural
import qualified Parun.Types.Difficulty as Difficulty
import qualified Parun.Types.Naming as Naming
import qualified Parun.Types.Persona as Persona
import qualified Parun.Types.PlayOptions as PlayOptions
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Web.BotSettings as BotSettings
import qualified Parun.Web.Link as Link
import qualified Parun.Web.Name as Name

data Seating = MkSeating
  { -- | Each seat's name, by seat.
    names :: [Maybe Name.Name],
    -- | The seats the host's page plays.
    here :: Set.Set PlayerId.PlayerId,
    -- | The link number of each seat played from another browser.
    remote :: Map.Map PlayerId.PlayerId Int,
    -- | How each seat a bot took over is played.
    given :: Map.Map PlayerId.PlayerId (Difficulty.Difficulty, Persona.Persona),
    -- | Who is to take a seat over once its question pending is answered,
    -- in order, each with its link's number where it has one.
    waiting :: [(PlayerId.PlayerId, Link.Taker, Maybe Int)]
  }
  deriving (Eq, Show)

-- | A game as it starts, its seats called so, these the host's page's and
-- these played over the links of these numbers.
new :: [Maybe Name.Name] -> Set.Set PlayerId.PlayerId -> Map.Map PlayerId.PlayerId Int -> Seating
new called mine others = MkSeating called mine others Map.empty []

-- | The seats a person plays.
people :: Seating -> Set.Set PlayerId.PlayerId
people seating = here seating <> Map.keysSet (remote seating)

-- | What the host's page calls each seat.
naming :: Seating -> Naming.Naming
naming = Name.naming . names

-- | What another browser may be told each seat is called.
wiredNaming :: Seating -> Naming.Naming
wiredNaming = Name.wiredNaming . names

-- | The seating once this seat, a guest's, a bot's or the host's own, is taken
-- over, someone new playing it over the link of the number given, if any.
handed :: PlayerId.PlayerId -> Link.Taker -> Maybe Int -> Seating -> Seating
handed seat taker link seating =
  let settled = seating {waiting = filter (\(s, _, _) -> s /= seat) (waiting seating)}
   in case taker of
        Link.MkBot how -> settled {here = Set.delete seat (here seating), remote = Map.delete seat (remote seating), given = Map.insert seat how (given seating)}
        Link.MkPerson name ->
          settled
            { remote = Map.alter (const link) seat (remote seating),
              given = Map.delete seat (given seating),
              names = zipWith (\n was -> if PlayerId.MkPlayerId n == seat then Foldable.asum [name, was] else was) [0 ..] (padded (Natural.toIntSaturating (PlayerId.unwrap seat) + 1) (names seating))
            }

-- | Whether the question pending, this seat's if any, is this seat's bot's
-- to decide, and stays so whoever takes the seat over.
deciding :: Maybe PlayerId.PlayerId -> PlayerId.PlayerId -> Seating -> Bool
deciding pending seat seating = pending == Just seat && Set.notMember seat (people seating)

-- | The names with at least so many seats.
padded :: Int -> [Maybe Name.Name] -> [Maybe Name.Name]
padded count called = called <> replicate (count - Foldable.length called) Nothing

-- | The options as the seats now stand, from those the game started with: a
-- seat a person took over neither a bot's nor the goldfish's, and one a bot
-- took over that bot's.
options :: PlayOptions.PlayOptions -> Seating -> PlayOptions.PlayOptions
options started seating =
  let number = (+ 1) . PlayerId.unwrap
      persons = Set.map number (people seating)
      bots = Map.mapKeys number (fmap BotSettings.botPlay (given seating))
   in started
        { PlayOptions.bots = bots <> Map.withoutKeys (PlayOptions.bots started) persons,
          PlayOptions.goldfish = Set.difference (PlayOptions.goldfish started) (persons <> Map.keysSet bots)
        }

-- | The match-up as another browser is told it, from how its lobby had it:
-- each seat under its name now, a bot's unless a person plays it, and this
-- one, if any, theirs.
places :: Maybe PlayerId.PlayerId -> Seating -> [Link.Place] -> [Link.Place]
places theirs seating =
  let place n name p =
        let seat = PlayerId.MkPlayerId n
            bot = Set.notMember seat (people seating)
         in p {Link.who = name >>= Name.onWire, Link.yours = Just seat == theirs, Link.bot = bot, Link.ready = if bot then Nothing else Link.ready p}
   in \shown -> zipWith3 place [0 ..] (padded (Foldable.length shown) (names seating)) shown

-- | The seats someone new plays, of a game whose lobby invited players to
-- these over these links: those who came during it.
newcomers :: Map.Map PlayerId.PlayerId Int -> Seating -> Set.Set PlayerId.PlayerId
newcomers invited seating = Map.keysSet (Map.filterWithKey (\seat n -> Map.lookup seat invited /= Just n) (remote seating))

-- | Whether this seat is to be taken over once its question is answered.
expected :: Seating -> PlayerId.PlayerId -> Bool
expected seating seat = Maybe.isJust (Foldable.find (\(s, _, _) -> s == seat) (waiting seating))
