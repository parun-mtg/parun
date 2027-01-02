{-# LANGUAGE Safe #-}

-- | A match of several games between two players (CR 100.6a): the games so
-- far, who chooses who plays first in the next, and the score in words.
-- Parun.Types.MatchScope numbers something else, one game's subgames and
-- restarts.
module Parun.Play.Series where

import qualified Data.Foldable as Foldable
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import Data.Sequence ((|>))
import qualified Data.Sequence as Seq
import qualified Data.Text as Text
import qualified Numeric.Natural as Natural
import qualified Parun.Codec.PlayerId as Codec.PlayerId
import qualified Parun.Extra.Int as Int
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Play.Wording as Wording
import qualified Parun.Types.MatchScope as MatchScope
import qualified Parun.Types.Naming as Naming
import qualified Parun.Types.PlayerId as PlayerId

data Series = MkSeries
  { -- | Each game that counted, oldest first: its winner, or none for a
    -- drawn one.
    winners :: Seq.Seq (Maybe PlayerId.PlayerId),
    -- | Who chooses who plays first in the game under way, or the next
    -- (CR 103.1); drawn at random where absent, as in the first.
    chooser :: Maybe PlayerId.PlayerId,
    -- | Each seat's deck list as the match started, by seat order, which a
    -- rematch deals again.
    began :: [Text.Text],
    -- | Those lists less the cards removed from the match since (CR 100.6a,
    -- Parun.Play.Removed), which its players' sideboarding is held to.
    started :: [Text.Text],
    -- | Whether the players have yet to sideboard for the next game
    -- (Parun.Play.Sideboarding).
    sideboards :: Bool,
    -- | How many of its games each player has lost, finished subgames included
    -- (MatchScope.losses).
    losses :: Map.Map PlayerId.PlayerId Natural.Natural,
    -- | Who won the match by winning one game of it (Snap Judgment).
    decided :: Maybe PlayerId.PlayerId
  }
  deriving (Eq, Show)

-- | How a game of a match came out.
data Outcome
  = MkWonBy PlayerId.PlayerId
  | MkDrawn
  | -- | Stopped before it ended, so it is played again.
    MkStopped
  deriving (Eq, Show)

-- | A match with no game played, between these deck lists.
new :: [Text.Text] -> Series
new lists = MkSeries Seq.empty Nothing lists lists False Map.empty Nothing

-- | The match as another browser is told it: its games so far and who won it, and neither
-- player's deck nor who chooses next.
told :: Series -> Series
told series = (new []) {winners = winners series, decided = decided series}

codec :: Codec.Codec Series
codec =
  Fields.object $
    MkSeries
      <$> Fields.required "winners" (Common.seq (Common.maybe Codec.PlayerId.codec)) winners
      <*> Fields.required "chooser" (Common.maybe Codec.PlayerId.codec) chooser
      <*> Fields.required "began" (Common.list Common.text) began
      <*> Fields.required "started" (Common.list Common.text) started
      <*> Fields.required "sideboards" Common.boolean sideboards
      <*> Fields.required "losses" (Common.multiset Codec.PlayerId.codec) losses
      <*> Fields.required "decided" (Common.maybe Codec.PlayerId.codec) decided

-- | The games a match is won with (CR 100.6a).
needed :: Natural.Natural
needed = 2

-- | How many games this player has won.
wins :: PlayerId.PlayerId -> Series -> Natural.Natural
wins pid = Int.toNaturalSaturating . Foldable.length . Seq.filter (== Just pid) . winners

-- | Who has won the match, once someone has.
winner :: Series -> Maybe PlayerId.PlayerId
winner series = Foldable.asum [decided series, Foldable.find (\pid -> wins pid series >= needed) players]

-- | The game under way, or the next, from one.
number :: Series -> Natural.Natural
number series = Int.toNaturalSaturating (Seq.length (winners series)) + 1

-- | The match's two players.
players :: [PlayerId.PlayerId]
players = fmap PlayerId.MkPlayerId [0, 1]

-- | The other of the two.
opponent :: PlayerId.PlayerId -> PlayerId.PlayerId
opponent pid = PlayerId.MkPlayerId (if pid == PlayerId.MkPlayerId 0 then 1 else 0)

-- | The match after a game that came out so, `picked` the seat drawn to
-- choose who played first in it, if one was. CR 103.1: the loser chooses
-- next, or after a draw whoever chose in the drawn game. A stopped game
-- leaves its chooser. The players may sideboard before the next.
after :: Maybe PlayerId.PlayerId -> Outcome -> Series -> Series
after picked outcome series =
  let chose = Foldable.asum [chooser series, picked]
   in case outcome of
        MkWonBy pid -> series {winners = winners series |> Just pid, chooser = Just (opponent pid), sideboards = True, losses = Map.insertWith (+) (opponent pid) 1 (losses series)}
        MkDrawn -> series {winners = winners series |> Nothing, chooser = chose, sideboards = True}
        MkStopped -> series {chooser = chose, sideboards = True}

-- | The match with what the game under way, which came out so, did to it, before
-- `after` counts the game: the subgames lost in it, and whether it or one of
-- them decided the match. A stopped game did nothing, being played again.
noting :: MatchScope.MatchScope -> Outcome -> Series -> Series
noting scope outcome series =
  let noted = series {losses = MatchScope.losses scope, decided = Foldable.asum [decided series, MatchScope.wonBy scope]}
   in case outcome of
        MkWonBy pid | MatchScope.decides scope -> noted {decided = Foldable.asum [decided noted, Just pid]}
        MkWonBy _ -> noted
        MkDrawn -> noted
        MkStopped -> series

-- | The two scores, this player's first: "2-1".
tally :: PlayerId.PlayerId -> Series -> Text.Text
tally pid series = Text.pack (show (wins pid series) <> "-" <> show (wins (opponent pid) series))

-- | Who leads and by what, or who won, said to `reader` as "you", or to no
-- one in particular: "you lead 1-0", "Player 2 wins the match 2-1".
standing :: Naming.Naming -> Maybe PlayerId.PlayerId -> Series -> Text.Text
standing naming reader series =
  let one = PlayerId.MkPlayerId 0
      ahead = Foldable.find (\pid -> wins pid series > wins (opponent pid) series) players
      said pid you other = (if reader == Just pid then Text.pack ("you " <> you) else Wording.player naming pid <> Text.pack (" " <> other)) <> Text.pack " " <> tally pid series
   in case (winner series, ahead) of
        (Just pid, _) -> said pid "win the match" "wins the match"
        (Nothing, Just pid) -> said pid "lead" "leads"
        (Nothing, Nothing) -> Text.pack "tied " <> tally one series

-- | The game under way and the score so far: "Game 2, you lead 1-0".
heading :: Naming.Naming -> Maybe PlayerId.PlayerId -> Series -> Text.Text
heading naming reader series =
  Text.pack ("Game " <> show (number series) <> ", ")
    <> (if Seq.null (winners series) then Text.pack "best of three" else standing naming reader series)

-- | Whether the match goes on.
undecided :: Series -> Bool
undecided = Maybe.isNothing . winner
