{-# LANGUAGE Safe #-}

-- | The host's side of a game's spectators, and of a player who comes to a
-- seat during it (#13303): what each has been sent and has seen, and all that is
-- sent them, each over its own channel and at
-- the level the host chose for it, never more (CR 400.2). The channels are
-- Parun.Browser.Shell's.
module Parun.Web.Onlookers where

import qualified Data.Bifunctor as Bifunctor
import qualified Data.Foldable as Foldable
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Numeric.Natural as Natural
import qualified Parun.Play.Series as Series
import qualified Parun.Types.Naming as Naming
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.Viewpoint as Viewpoint
import qualified Parun.Web.Change as Change
import qualified Parun.Web.Ending as Ending
import qualified Parun.Web.Link as Link
import qualified Parun.Web.Table as Table

data Onlookers = MkOnlookers
  { table :: Table.Table,
    -- | What each spectator let in has been shown, by its link's number: its
    -- log, and its ending's.
    seen :: !(Map.Map Int Ending.Seen),
    -- | What each who took the seat offered has seen, until the seat is
    -- theirs ('welcome').
    coming :: !(Map.Map Int Ending.Seen),
    -- | What each spectator and guest was last told (Link.telling), by link
    -- number.
    told :: !(Map.Map Int Link.Told),
    -- | The game as it last stood, if it has been told yet.
    standing :: Maybe Link.Standing,
    -- | What the host sees, where it watches from no seat.
    hostSees :: Maybe Viewpoint.Viewpoint,
    -- | The match the game is one of, if any.
    match :: Maybe Series.Series
  }

-- | As a game starts, every spectator connected let in, told in the lobby
-- who else watches, so that its log opens as a player's does.
new :: Naming.Naming -> Maybe Viewpoint.Viewpoint -> Maybe Series.Series -> Table.Table -> Onlookers
new naming host match' table' = MkOnlookers table' (Link.opening naming (foldMap (pure . Change.MkHostSees) host) Nothing <$ Table.watching table') Map.empty Map.empty Nothing host match'

-- | Who watches now and what they see, the host among them.
present :: Onlookers -> [Change.Change]
present state = foldMap (pure . Change.MkHostSees) (hostSees state) <> Table.present (table state)

-- | The spectators let in, each with what it sees.
watching :: Onlookers -> Map.Map Int Viewpoint.Viewpoint
watching state = Map.intersection (Table.watching (table state)) (seen state)

-- | The spectators come to this table (Table.update), and what it asks sent
-- them, over the channel each number has: the one removed its ending, the
-- one shown another level the game there, the one let in the match-up
-- (`places`) and the game, with the time banks `clocks`; the one offered a
-- seat, or no longer, that; and every other
-- each change told.
act :: (Monad m) => Naming.Naming -> (Int -> Link.Channel m) -> [Link.Place] -> Link.Banks -> (Table.Table, [Table.Ask]) -> Onlookers -> m Onlookers
act naming channelOf places clocks (after, asks) before = do
  let stands = stoodWith clocks before
      levelOf n = Map.lookup n (Table.watching after)
      kept = Map.intersection (seen before) (Table.watching after)
      gone = Map.difference (seen before) kept
      shift n level saw state = do
        (now, seen') <- Link.showing naming (channelOf n) (match before) level stands saw
        pure state {told = Map.alter (const now) n (told state), seen = Map.insert n seen' (seen state)}
      step state ask = case ask of
        Table.MkShows n from
          | Just level <- levelOf n, Just saw <- Map.lookup n (seen state) -> shift n level (Link.relevelled naming (present state) from level stands saw) state
        Table.MkAdmits n | Just level <- levelOf n -> do
          Link.send (channelOf n) (Link.MkMatchup places [])
          shift n level (Link.joining naming (present state) level stands) state
        Table.MkTells change -> tell naming channelOf change state
        Table.MkProposes n seat -> state <$ Link.send (channelOf n) (Link.MkOffer seat)
        Table.MkSits n _ _ -> pure state {coming = maybe id (Map.insert n) (Map.lookup n (seen before)) (coming state)}
        _ -> pure state
  Foldable.for_ asks $ \ask -> case ask of
    Table.MkEnds n -> Link.send (channelOf n) (Link.MkEnd (Link.removed Nothing (Map.findWithDefault Ending.unseen n (seen before))) Nothing)
    _ -> pure ()
  Foldable.foldlM step before {table = after, seen = kept, told = Map.difference (told before) gone} asks

-- | The game as it last stood, with these time banks.
stoodWith :: Link.Banks -> Onlookers -> Maybe Link.Standing
stoodWith clocks = fmap (\(seat, gs, depth, _) -> (seat, gs, depth, clocks)) . standing

-- | The number in the game of the one of this link number, and what they have
-- seen, where they watched until they took the seat offered.
formerly :: Int -> Onlookers -> Maybe (Natural.Natural, Ending.Seen)
formerly n state = (,) <$> Map.lookup n (Table.numbers (table state)) <*> Map.lookup n (coming state)

-- | The new player of this seat, over the channel of this number, sent the
-- match-up (`places`) and that seat's view of the game as it stands, having
-- seen this (Link.joining), as a spectator let in is.
welcome :: (Monad m) => Naming.Naming -> (Int -> Link.Channel m) -> [Link.Place] -> Link.Banks -> PlayerId.PlayerId -> Int -> Ending.Seen -> Onlookers -> m Onlookers
welcome naming channelOf places clocks seat n seen' state = do
  Link.send (channelOf n) (Link.MkMatchup places [])
  (now, _) <- Link.showing naming (channelOf n) (match state) (Viewpoint.Seat seat) (stoodWith clocks state) seen'
  pure state {told = Map.alter (const now) n (told state), coming = Map.delete n (coming state)}

-- | Every spectator let in told of a change, and its log holding it, as that
-- of one on their way to a seat does.
tell :: (Monad m) => Naming.Naming -> (Int -> Link.Channel m) -> Change.Change -> Onlookers -> m Onlookers
tell naming channelOf change state = do
  Foldable.for_ (Map.keys (watching state)) $ \n -> Link.send (channelOf n) (Link.MkChanged change)
  pure
    state
      { seen = fmap (Ending.note naming change Nothing) (seen state),
        coming = fmap (Ending.note naming change Nothing) (coming state),
        hostSees = case change of
          Change.MkHostSees level -> Just level
          _ -> hostSees state
      }

-- | The game come to a decision, told to each guest, by its link's number,
-- and to each spectator let in (Link.telling).
stand :: (Monad m) => Naming.Naming -> (Int -> Link.Channel m) -> Map.Map Int (PlayerId.PlayerId, Link.Channel m) -> Link.Standing -> Onlookers -> m Onlookers
stand naming channelOf guests now@(seat, gs, depth, clocks) state = do
  let shown = Map.mapWithKey (\n level -> (level, channelOf n)) (watching state)
  told' <- Link.telling (fmap (Bifunctor.first Viewpoint.Seat) guests <> shown) seat gs depth clocks (told state)
  pure state {told = told', seen = Link.witnessing naming (Map.intersection told' shown) (seen state), standing = Just now}

-- | Each spectator let in told how the game ended, as `ending` has it from
-- what it sees and has seen, and each who took a seat it ended before giving
-- them, with the match so far where it is one of `match'`.
end :: (Monad m) => (Int -> Link.Channel m) -> Maybe Series.Series -> (Viewpoint.Viewpoint -> Ending.Seen -> Ending.Ending) -> Onlookers -> m ()
end channelOf match' ending state =
  Foldable.for_ (Map.toList (watching state <> (Viewpoint.Public <$ coming state))) $ \(n, level) ->
    let told' = ending level (Maybe.fromMaybe Ending.unseen (Map.lookup n (seen state <> coming state)))
     in Link.send (channelOf n) (Link.MkEnd told' (Ending.counted match' told'))
