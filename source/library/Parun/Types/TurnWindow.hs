{-# LANGUAGE Safe #-}

module Parun.Types.TurnWindow where

import qualified Numeric.Natural as Natural
import qualified Parun.Types.EventGroup as EventGroup
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.Timestamp as Timestamp

-- | CR 603.7a: which turns a stored delayed triggered ability may fire on, the
-- runtime counterpart of the printed Parun.Types.Onset. It only ever narrows,
-- and never appears in card JSON.
data TurnWindow
  = -- | Onset.Immediately: no turn restriction at all (CR 603.7a).
    AnyTurn
  | -- | Onset.FromNextTurnOf, before that turn has begun; Nothing waits for whoever's is next.
    --
    -- No turn number: an extra turn (CR 500.7) moves it, and a seat whose turn
    -- never begins (CR 800.4k) does not supply it.
    NextTurnOf (Maybe PlayerId.PlayerId)
  | -- | The same onset once that turn has begun, by its number, and no other turn (CR 614.10a).
    OnTurn Natural.Natural
  | -- | Onset.FromThatExtraTurn before that turn begins, by its ExtraTurn.createdAt.
    OnExtraTurn Timestamp.Timestamp
  | -- | Onset.FromThatCombatPhase: the one with this many combat phases scheduled behind it.
    InCombatPhase Natural.Natural
  | -- | CR 514.2: a stated duration ended in this event group, whose events it still sees.
    Lapsed EventGroup.EventGroup
  deriving (Eq, Ord, Show)
