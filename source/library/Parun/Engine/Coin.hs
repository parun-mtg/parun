{-# LANGUAGE Safe #-}

-- CR 705.3's stated results, and the only place they are applied. Its own module
-- because an effect, an entry replacement and a cost each flip coins, in three
-- modules.
--
-- The FLIP itself is Parun.Engine.Event.Core.proposeFlips, because CR 614's
-- loop lives there and that module imports this one. CR 705.2's COMPARISON of
-- the call against the face belongs to the effect that asked for a call.
module Parun.Engine.Coin where

import qualified Control.Monad.Trans.State.Strict as State
import qualified Data.Foldable as Foldable
import qualified Data.Maybe as Maybe
import qualified Parun.Engine.PlayerEffect as PlayerEffect
import qualified Parun.Engine.Turn as Turn
import qualified Parun.Types.CoinFace as CoinFace
import qualified Parun.Types.CoinFlipped as CoinFlipped
import qualified Parun.Types.Game as Game
import qualified Parun.Types.GameEvent as GameEvent
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.LoggedEvent as LoggedEvent
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.StatedFlip as StatedFlip

-- | The CR 705.3 statements in force for one INSTRUCTION's worth of flips, read
-- once and NOT per coin: Edgar, King of Figaro's "the first time you flip one
-- or more coins each turn" is spent on the first INSTRUCTION (its ruling;
-- data/scenarios/coin/cr-705-3-a-statement-spent-on-an-instruction-reaches-every-coin-of-it.json).
-- A flip repeated until it is lost reads them per flip instead
-- (docs/decisions/which-of-mirror-marchs-flips-edgars-statement-reaches.md).
statementsFor :: Maybe PlayerId.PlayerId -> Game.Game [StatedFlip.StatedFlip]
statementsFor mFlipper = do
  gs <- State.get
  pure (foldMap (\pid -> statedFor pid gs) mFlipper)

-- | The CR 705.3 statements that apply to the flips `pid` is about to make, less
-- the ones already spent on the first flips this turn.
--
-- Read BEFORE any of the instruction's flips is recorded, so that the count
-- below is of the flips that came earlier in the turn.
statedFor :: PlayerId.PlayerId -> GameState.GameState -> [StatedFlip.StatedFlip]
statedFor pid gs =
  let spent = flipsThisTurn pid gs > 0
   in filter (\statement -> not (spent && StatedFlip.firstEachTurn statement)) (PlayerEffect.statedFlips pid gs)

-- | CR 705.3's stated result: the LAST one in the timestamp order
-- Parun.Engine.PlayerEffect.statedFlips returns, by analogy with CR 613.7,
-- since rule 705.3 gives no order.
--
-- UNPROVEN by any board: two Edgars state the same face, and no other card
-- states one.
statedFace :: [StatedFlip.StatedFlip] -> Maybe CoinFace.CoinFace
statedFace = Maybe.listToMaybe . reverse . Maybe.mapMaybe StatedFlip.face

-- | How many CR 705.1 flips `pid` has already made this turn, whether an effect,
-- an entry replacement or a cost flipped them.
flipsThisTurn :: PlayerId.PlayerId -> GameState.GameState -> Int
flipsThisTurn pid gs =
  let flipped logged = case LoggedEvent.event logged of
        GameEvent.CoinFlipped flipped_ -> CoinFlipped.flipper flipped_ == pid
        _ -> False
   in Foldable.length (filter flipped (Foldable.toList (Turn.eventsThisTurn gs)))
