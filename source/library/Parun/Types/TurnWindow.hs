{-# LANGUAGE Safe #-}

module Parun.Types.TurnWindow where

import qualified Numeric.Natural as Natural
import qualified Parun.Types.EventGroup as EventGroup
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.Timestamp as Timestamp

-- | CR 603.7a: WHICH TURNS a stored delayed triggered ability may fire on. The
-- runtime counterpart of the printed Parun.Types.Onset, which cannot name the
-- turn that turns out to be; only Parun.Engine.Event.Delayed.armOnset makes
-- one, and it never appears in card JSON.
--
-- The arms are one LIFE CYCLE that only ever narrows: AnyTurn stands still, an
-- onset-gated entry goes NextTurnOf or OnExtraTurn -> OnTurn n -> gone or
-- InCombatPhase -> gone, and either live window goes Lapsed -> gone as CR 514.2
-- ends a stated duration.
data TurnWindow
  = -- | Onset.Immediately: no turn restriction at all, which is CR 603.7a's floor
    -- and the common case. The
    -- floor itself is the event scan's watermark, not this type's business.
    AnyTurn
  | -- | Onset.FromNextTurnOf, before that player's next turn has arrived: the
    -- entry watches for nothing yet, whatever its condition matches. The player
    -- is read once, at arming; Nothing waits for the next turn to begin,
    -- whoever's it is.
    --
    -- No turn number: an extra turn (CR 500.7) moves it, and a seat whose turn
    -- never begins (CR 800.4k) does not supply it.
    NextTurnOf (Maybe PlayerId.PlayerId)
  | -- | The same onset once that turn has begun: the number
    -- Parun.Engine.Event.Delayed.settleOnsets read off TurnRegisters.turnNumber
    -- as it did, and NO other turn.
    --
    -- Closed at both ends: the printed phrase names ONE turn, so if that turn's
    -- trigger event never happens (Stonehorn Dignitary taking the combat phase
    -- away) the ability does not fire on the next one (CR 603.7a, 614.10a). It
    -- is the TURN that waits for one not skipped, not a step inside it.
    --
    -- An entry whose turn has passed is dropped.
    OnTurn Natural.Natural
  | -- | Onset.FromThatExtraTurn before that turn has begun: waiting for the
    -- extra turn whose ExtraTurn.createdAt this is, and settled to OnTurn as it
    -- begins. Dropped once that turn is no longer pending without having begun
    -- (CR 800.4k).
    OnExtraTurn Timestamp.Timestamp
  | -- | Onset.FromThatCombatPhase: this turn's combat phase with this many
    -- combat phases behind it in the schedule (Parun.Engine.Turn.addedCombatPhase),
    -- and no other. Dropped as that phase is skipped
    -- (Parun.Engine.Event.Delayed.reachCombatPhase), and as the next turn begins.
    InCombatPhase Natural.Natural
  | -- | CR 514.2: a stated duration ended in this event group, whose events it still sees.
    Lapsed EventGroup.EventGroup
  deriving (Eq, Ord, Show)
