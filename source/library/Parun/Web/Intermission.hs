{-# LANGUAGE Safe #-}

-- | Between two games of a match with a guest, on the host's page: what the
-- guest is asked, what they answer, and the next game once every player has
-- sideboarded (Parun.Play.Sideboarding).
module Parun.Web.Intermission where

import qualified Control.Monad as Monad
import qualified Data.Foldable as Foldable
import qualified Data.List.NonEmpty as NonEmpty
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified Parun.Extra.Natural as Natural
import qualified Parun.Play.Banked as Banked
import qualified Parun.Play.Removed as Removed
import qualified Parun.Play.Series as Series
import qualified Parun.Types.CardName as CardName
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Web.Link as Link
import qualified Parun.Web.Lobby as Lobby

data Intermission = MkIntermission
  { -- | The next game, as the last was dealt.
    next :: Link.Dealt,
    -- | The lists of the players done sideboarding.
    lists :: Map.Map PlayerId.PlayerId Text.Text
  }
  deriving (Eq, Show)

-- | What a guest said, once heeded.
data Heard
  = -- | Something to carry on past, these to send back.
    MkAnswered Intermission [Link.Message]
  | -- | They left the match, which ends it.
    MkLeft
  deriving (Eq, Show)

-- | No one is done yet.
new :: Link.Dealt -> Intermission
new dealt = MkIntermission dealt Map.empty

-- | The list this seat started the match with, less the cards removed from the
-- match, and the one it last played, less them too ('without').
listsOf :: PlayerId.PlayerId -> Link.Dealt -> Maybe (Text.Text, Text.Text)
listsOf seat dealt = do
  at <- Natural.toInt (PlayerId.unwrap seat)
  (_, current) <- Maybe.listToMaybe (drop at (NonEmpty.toList (Link.seats dealt)))
  pure (Maybe.fromMaybe current (Maybe.listToMaybe (drop at (foldMap Series.started (Link.series dealt)))), current)

-- | The match's next game with the cards a game banked in its lists' Banked
-- sections, each name's card's names read by `named`.
banking :: (CardName.CardName -> Set.Set CardName.CardName) -> Map.Map PlayerId.PlayerId [Removed.Taken] -> Link.Dealt -> Link.Dealt
banking named cards = overLists (\pid -> Banked.into named pid cards)

-- | The match's next game with what this one, as it ended and came out, did to
-- the match: its cards banked, those it removed from the match gone, and what
-- it decided (Series.noting). A stopped game is played again as it was.
following :: (CardName.CardName -> Set.Set CardName.CardName) -> Series.Outcome -> GameState.GameState -> Link.Dealt -> Link.Dealt
following named outcome gs dealt
  | outcome == Series.MkStopped = dealt
  | otherwise =
      let after = without named (Removed.fromGame gs) (banking named (Banked.fromGame gs) dealt)
       in after {Link.series = fmap (Series.noting (GameState.match gs) outcome) (Link.series after)}

-- | The match's next game without the cards a game removed from the match,
-- each name's card's names read by `named`.
without :: (CardName.CardName -> Set.Set CardName.CardName) -> Removed.Removed -> Link.Dealt -> Link.Dealt
without named removed = overLists (\pid -> Removed.without named pid removed)

-- | Each seat's list, last played and started the match with, changed.
overLists :: (PlayerId.PlayerId -> Text.Text -> Text.Text) -> Link.Dealt -> Link.Dealt
overLists change dealt =
  let changed = change . PlayerId.MkPlayerId
   in dealt
        { Link.seats = NonEmpty.zipWith (\i (name, contents) -> (name, changed i contents)) (NonEmpty.iterate (+ 1) 0) (Link.seats dealt),
          Link.series = fmap (\match -> match {Series.started = zipWith changed [0 ..] (Series.started match)}) (Link.series dealt)
        }

-- | What the guest of this seat is asked: their list, unless it is here.
request :: PlayerId.PlayerId -> Intermission -> [Link.Message]
request seat state = do
  match <- Maybe.maybeToList (Link.series (next state))
  pure (Link.MkSideboards match (Monad.guard (Map.notMember seat (lists state)) *> listsOf seat (next state)))

-- | What a guest rejoining at this seat is sent, whose page may have
-- reloaded: the match-up, then the match so far and what they are asked.
rejoined :: [Link.Place] -> PlayerId.PlayerId -> Intermission -> [Link.Message]
rejoined places seat state = Link.MkMatchup places [] : request seat state

-- | The intermission once the guest of this seat says this, `judge` giving
-- the list they may go on with or why not (Parun.Play.Sideboarding.judged).
heard :: (Monad m) => (Text.Text -> m (Either [Text.Text] Text.Text)) -> PlayerId.PlayerId -> Link.Message -> Intermission -> m Heard
heard judge seat message state = case message of
  Link.MkSideboarded sent -> do
    judged <- judge sent
    pure $ case judged of
      Left why -> MkAnswered state [Link.MkRefused why]
      Right contents -> MkAnswered (done seat contents state) []
  Link.MkLeaves -> pure MkLeft
  _ -> pure (MkAnswered state [])

-- | This seat goes on with this list.
done :: PlayerId.PlayerId -> Text.Text -> Intermission -> Intermission
done seat contents state = state {lists = Map.insert seat contents (lists state)}

-- | A bot plays this seat from here on, with the list its guest had finished
-- or else last played.
handedOver :: PlayerId.PlayerId -> Intermission -> Intermission
handedOver seat state =
  let dealt = next state
   in state
        { next = dealt {Link.invited = filter ((/= seat) . Lobby.seatOf (Link.watching dealt)) (Link.invited dealt)},
          lists = Map.union (lists state) (foldMap (Map.singleton seat . snd) (listsOf seat dealt))
        }

-- | The next game, once each of these seats is done.
ready :: Set.Set PlayerId.PlayerId -> Intermission -> Maybe Link.Dealt
ready seats state = Monad.guard (Foldable.all (\seat -> Map.member seat (lists state)) seats) *> Just (Link.sideboarded (lists state) (next state))
