{-# LANGUAGE Safe #-}

-- Life gained, lost and paid as events (CR 119), below the loop that settles
-- how much.
module Parun.Engine.Event.Life where

import qualified Control.Monad as Monad
import qualified Control.Monad.Trans.State.Strict as State
import qualified Data.Foldable as Foldable
import qualified Data.Map.Strict as Map
import qualified Data.Sequence as Seq
import qualified Numeric.Natural as Natural.Type
import qualified Parun.Engine.Event.Record as Record
import qualified Parun.Engine.Game as Game
import qualified Parun.Engine.PlayerEffect as PlayerEffect
import qualified Parun.Engine.Turn as Turn
import qualified Parun.Extra.Integer as Integer
import qualified Parun.Types.Game as Game.Type
import qualified Parun.Types.GameEvent as GameEvent
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.LifeChange as LifeChange
import qualified Parun.Types.LifeDirection as LifeDirection
import qualified Parun.Types.LifeLossCause as LifeLossCause
import qualified Parun.Types.LoggedEvent as LoggedEvent
import qualified Parun.Types.Player as Player
import qualified Parun.Types.PlayerId as PlayerId

-- The GameEvent for a gain or loss recorded next, stamped with whether it is the
-- player's first in that direction this turn. Stamped here because the trigger
-- scan runs after a whole resolution or cast, when the log no longer says which
-- of two came first. Of those dealt together only the first recorded is stamped,
-- so they fire once (Intermediate Chirography's and Vanguard Seraph's rulings).
--
-- Either direction carries the spell or ability causing it (CR 609.1), the
-- instruction's gain (CR 119.3) and a lifelink source's (CR 120.3f) alike.
lifeLost :: LifeLossCause.LifeLossCause -> PlayerId.PlayerId -> Natural.Type.Natural -> GameState.GameState -> GameEvent.GameEvent
lifeLost cause = lifeChanged LifeDirection.Lost (Just cause)

-- `lifeLost`'s other direction.
lifeGained :: PlayerId.PlayerId -> Natural.Type.Natural -> GameState.GameState -> GameEvent.GameEvent
lifeGained = lifeChanged LifeDirection.Gained Nothing

lifeChanged :: LifeDirection.LifeDirection -> Maybe LifeLossCause.LifeLossCause -> PlayerId.PlayerId -> Natural.Type.Natural -> GameState.GameState -> GameEvent.GameEvent
lifeChanged direction cause pid amount gs =
  lifeChangeEvent direction (LifeChange.MkLifeChange {LifeChange.player = pid, LifeChange.amount = amount, LifeChange.first = firstLifeChange direction pid (Turn.eventsThisTurn gs), LifeChange.cause = cause, LifeChange.causedBy = Game.gainOrDrawCause gs})

lifeChangeEvent :: LifeDirection.LifeDirection -> LifeChange.LifeChange -> GameEvent.GameEvent
lifeChangeEvent direction = case direction of
  LifeDirection.Gained -> GameEvent.LifeGained
  LifeDirection.Lost -> GameEvent.LifeLost

-- Whether a change of the player's after `earlier` is their first that way in the log.
firstLifeChange :: LifeDirection.LifeDirection -> PlayerId.PlayerId -> Seq.Seq LoggedEvent.LoggedEvent -> Bool
firstLifeChange direction pid earlier =
  let spent logged = fmap fst (Game.lifeChangeOf direction (LoggedEvent.event logged)) == Just pid
   in not (Foldable.any spent earlier)

-- CR 734.1: `lifeChanged`'s stamps over a log with an undone stretch cut out of it,
-- which can leave a later change the first (Parun.Engine.Reversal.withoutAnnouncement).
restampLifeChanges :: Seq.Seq LoggedEvent.LoggedEvent -> Seq.Seq LoggedEvent.LoggedEvent
restampLifeChanges logged =
  let restamp index entry =
        let again direction change =
              entry {LoggedEvent.event = lifeChangeEvent direction change {LifeChange.first = firstLifeChange direction (LifeChange.player change) (Seq.take index logged)}}
         in case LoggedEvent.event entry of
              GameEvent.LifeLost change -> again LifeDirection.Lost change
              GameEvent.LifeGained change -> again LifeDirection.Gained change
              _ -> entry
   in Seq.mapWithIndex restamp logged

-- CR 119.4. CR 119.4b is answered BEFORE the lookup, so a player the map does
-- not hold can still pay zero.
--
-- CR 119.8's bar on paying rides here, the one door every payment comes through
-- (cr-119-8-alice-s-platinum-emperion-makes-greed-s-cost-unpayable). CR 119.7
-- has no site: Parun.Types.CostComponent has no life-gain component.
canPayLife :: PlayerId.PlayerId -> Natural.Type.Natural -> GameState.GameState -> Bool
canPayLife pid n gs = lifePayable pid gs n

-- The same question with the amount last: a partial application shares `most`,
-- so asking it of many amounts walks the player effects once.
lifePayable :: PlayerId.PlayerId -> GameState.GameState -> Natural.Type.Natural -> Bool
lifePayable pid gs =
  let most = mostLifePayable pid gs
   in (<= most)

-- CR 119.4 / 119.8: the most life `pid` may pay, CR 119.4b's 0 at least.
mostLifePayable :: PlayerId.PlayerId -> GameState.GameState -> Natural.Type.Natural
mostLifePayable pid gs
  | PlayerEffect.prohibitsLosingLife LifeLossCause.ByPayment pid gs = 0
  | otherwise = maybe 0 (Integer.toNaturalSaturating . Player.life) (Map.lookup pid (GameState.players gs))

-- CR 119.3: lower one player's life total by this much, and record the CR
-- 608.2i loss carrying its cause. Game.adjustLife moves the total, for CR
-- 810.9's shared team total. Zero writes nothing, as CR 119.9 says for a gain.
loseLifeTotal :: LifeLossCause.LifeLossCause -> PlayerId.PlayerId -> Natural.Type.Natural -> Game.Type.Game ()
loseLifeTotal cause pid n =
  Monad.when (n /= 0) . State.modify' $ \gs ->
    Record.recordEvent (lifeLost cause pid n gs) (Game.adjustLife pid (negate (toInteger n)) gs)

-- CR 119.3: loseLifeTotal's other direction, a gain.
gainLifeTotal :: PlayerId.PlayerId -> Natural.Type.Natural -> Game.Type.Game ()
gainLifeTotal pid n =
  Monad.when (n /= 0) . State.modify' $ \gs ->
    Record.recordEvent (lifeGained pid n gs) (Game.adjustLife pid (toInteger n) gs)
