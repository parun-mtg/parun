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
import qualified Parun.Types.Cause as Cause
import qualified Parun.Types.Game as Game.Type
import qualified Parun.Types.GameEvent as GameEvent
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.LifeChange as LifeChange
import qualified Parun.Types.LifeDirection as LifeDirection
import qualified Parun.Types.LifeLossCause as LifeLossCause
import qualified Parun.Types.LoggedEvent as LoggedEvent
import qualified Parun.Types.Player as Player
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.Scratch as Scratch

-- The GameEvent for a gain or loss recorded next, stamped with whether the log
-- holds an earlier one of the player's in that direction. Stamped here because the
-- trigger scan runs after a whole resolution or cast, when the log no longer says
-- which of two came first. Of those dealt together only the first recorded is
-- stamped, so they fire once (Intermediate Chirography's and Vanguard Seraph's
-- rulings, "your first life-losing event", "your first life-gaining event"). The
-- log's clearing at turn handoff makes it "of the turn".
--
-- A loss carries its cause (Parun.Types.LifeLossCause); a gain carries none.
-- Either carries the spell or ability causing it (CR 609.1, lifeCause),
-- which Firesong and Sunspeaker's "a white instant or sorcery spell causes you
-- to gain life" reads, the instruction's gain (CR 119.3) and a lifelink
-- source's (CR 120.3f) alike.
lifeLost :: LifeLossCause.LifeLossCause -> PlayerId.PlayerId -> Natural.Type.Natural -> GameState.GameState -> GameEvent.GameEvent
lifeLost cause = lifeChanged LifeDirection.Lost (Just cause)

-- `lifeLost`'s other direction.
lifeGained :: PlayerId.PlayerId -> Natural.Type.Natural -> GameState.GameState -> GameEvent.GameEvent
lifeGained = lifeChanged LifeDirection.Gained Nothing

lifeChanged :: LifeDirection.LifeDirection -> Maybe LifeLossCause.LifeLossCause -> PlayerId.PlayerId -> Natural.Type.Natural -> GameState.GameState -> GameEvent.GameEvent
lifeChanged direction cause pid amount gs =
  lifeChangeEvent direction (LifeChange.MkLifeChange {LifeChange.player = pid, LifeChange.amount = amount, LifeChange.first = firstLifeChange direction pid (Turn.eventsThisTurn gs), LifeChange.cause = cause, LifeChange.causedBy = lifeCause gs})

-- CR 609.1 / 614.1a: the cause of a life gain or loss being made: the spell or
-- ability whose effect is being performed (Scratch.causing), or for one a
-- replacement's queued effects make, the cause of the event they substitute for
-- (Scratch.substituting), so The Darkness Crystal's gain in place of a death
-- Wrath of God causes is Wrath of God's. See
-- docs/decisions/which-spell-or-ability-causes-a-gain-or-a-draw-a-replacement-substitutes.md.
lifeCause :: GameState.GameState -> Maybe Cause.Cause
lifeCause gs =
  let scratch = GameState.scratch gs
   in case Scratch.causing scratch of
        Just causing | Just replaced <- Map.lookup (Cause.source causing) (Scratch.substituting scratch) -> Just replaced
        causing -> causing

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

-- CR 119.4: a player may pay an amount of life greater than 0 only if their life
-- total is at least that amount.
--
-- Lives HERE, beside recordEvent, and not in Parun.Engine.Mana or
-- Parun.Engine.Cost, because paying life is a recorded game event and this module
-- owns those. All three readers of CR 119.4 then share one reading of it: CR
-- 107.4f's Phyrexian symbol and CR 119.4's own PayLife cost component through
-- Parun.Engine.Mana and Parun.Engine.Cost, which import this module, and CR
-- 614.1c's as-enters "you may pay N life" in `Core.apply`, which could not
-- import Parun.Engine.Mana at all -- that module imports this one.
--
-- CR 119.4b is answered BEFORE the lookup, not by the `>=` that would usually
-- absorb it: players can ALWAYS pay 0 life, whatever their total and even where
-- an effect says they can't pay life. So a player the map does not hold must not
-- turn a zero payment into an unpayable one -- and a cost with no Phyrexian
-- symbol and no PayLife component asks Parun.Engine.Mana.payableResolutions' life
-- clause about 0 and nothing else, so that clause cannot change any answer such a
-- cost used to give.
--
-- CR 119.8's last sentence rides here rather than at the three call sites: a cost
-- that involves having a player who can't lose life pay life can't be paid, and
-- every reader of CR 119.4 already comes through this one door. Platinum
-- Emperion's own reminder text is that reading in as many words, and the
-- scenario cr-119-8-alice-s-platinum-emperion-makes-greed-s-cost-unpayable is the
-- proof.
--
-- CR 119.7's matching clause -- a cost that involves having a player GAIN life
-- can't be paid -- has no site: Parun.Types.CostComponent has no life-gain
-- component for one to be written with.
canPayLife :: PlayerId.PlayerId -> Natural.Type.Natural -> GameState.GameState -> Bool
canPayLife pid n gs = lifePayable pid gs n

-- The same question with the amount last, so a caller asking it of many amounts
-- walks the player effects once: a partial application shares `most`.
lifePayable :: PlayerId.PlayerId -> GameState.GameState -> Natural.Type.Natural -> Bool
lifePayable pid gs =
  let most = mostLifePayable pid gs
   in (<= most)

-- CR 119.4 / 119.8: the most life `pid` may pay -- their life total, or only
-- CR 119.4b's 0 where that is not positive or they can't lose life.
mostLifePayable :: PlayerId.PlayerId -> GameState.GameState -> Natural.Type.Natural
mostLifePayable pid gs
  | PlayerEffect.prohibitsLosingLife LifeLossCause.ByPayment pid gs = 0
  | otherwise = maybe 0 (Integer.toNaturalSaturating . Player.life) (Map.lookup pid (GameState.players gs))

-- CR 119.3: lower one player's life total by this much, and record the CR
-- 608.2i loss carrying its cause (CR 119.4's ByPayment is what Font of Agonies'
-- "whenever you pay life" reads). The write LoseLife, ExchangeLifeTotals and
-- payLife share; the total itself moves in Game.adjustLife, which every life
-- write goes through for CR 810.9's shared team total.
--
-- In this module rather than beside those opcodes because a REPLACEMENT loses
-- and gains life too -- Words of Worship's DrawRewrite.GainLife -- and
-- Parun.Engine.Resolve is above this one, so an arm of `apply` could not have
-- called it there.
--
-- Zero writes nothing at all: CR 119.9 says so for the gain side, and the loss
-- side takes the same posture.
loseLifeTotal :: LifeLossCause.LifeLossCause -> PlayerId.PlayerId -> Natural.Type.Natural -> Game.Type.Game ()
loseLifeTotal cause pid n =
  Monad.when (n /= 0) . State.modify' $ \gs ->
    Record.recordEvent (lifeLost cause pid n gs) (Game.adjustLife pid (negate (toInteger n)) gs)

-- CR 119.3: loseLifeTotal's other direction, a gain.
gainLifeTotal :: PlayerId.PlayerId -> Natural.Type.Natural -> Game.Type.Game ()
gainLifeTotal pid n =
  Monad.when (n /= 0) . State.modify' $ \gs ->
    Record.recordEvent (lifeGained pid n gs) (Game.adjustLife pid (toInteger n) gs)
