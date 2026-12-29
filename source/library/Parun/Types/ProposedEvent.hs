{-# LANGUAGE Safe #-}

module Parun.Types.ProposedEvent where

import qualified Data.Map.Strict as Map
import qualified Data.Sequence as Seq
import qualified Numeric.Natural as Natural
import qualified Parun.Types.Cause as Cause
import qualified Parun.Types.Cost as Cost
import qualified Parun.Types.CounterCause as CounterCause
import qualified Parun.Types.CounterKind as CounterKind
import qualified Parun.Types.Countering as Countering
import qualified Parun.Types.DamageEvent as DamageEvent
import qualified Parun.Types.DestructionCause as DestructionCause
import qualified Parun.Types.DiscardCause as DiscardCause
import qualified Parun.Types.DrawKind as DrawKind
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.LibraryPosition as LibraryPosition
import qualified Parun.Types.LifeLossCause as LifeLossCause
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.PlaneswalkCause as PlaneswalkCause
import qualified Parun.Types.PlayerCounterKind as PlayerCounterKind
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.PlayerInstruction as PlayerInstruction
import qualified Parun.Types.Regenerability as Regenerability
import qualified Parun.Types.SkipWindow as SkipWindow
import qualified Parun.Types.Throw as Throw
import qualified Parun.Types.TokenLot as TokenLot
import qualified Parun.Types.TurnUpProcedure as TurnUpProcedure
import qualified Parun.Types.ZoneChange as ZoneChange

-- | CR 614.6: an event as it WOULD happen, which a replacement effect rewrites.
-- Parun.Types.GameEvent is HISTORY, existing only after the fact; a
-- ProposedEvent exists only while it is being replaced, and the one that
-- survives the CR 616.1 loop is the one that happens.
--
-- WouldEnter is raised only for BATTLEFIELD entries (CR 614.1c-d apply nowhere
-- else) and is NESTED inside whatever caused the entry, CR 616.1g's containment
-- expressed as call nesting.
--
-- It carries an ObjectId and NOTHING ELSE, because the engine materializes the
-- entering permanent before the loop runs (CR 614.12). Every property a
-- replacement can modify lives on the OBJECT, CR 110.2's default controller
-- among them, and each rewrite writes there, so the loop's next iteration
-- re-collects against a board that already shows the change (CR 616.2).
--
-- WouldBeginPhase's PlayerId is the active player (for a turn, the player who
-- would begin it), and so CR 616.1's "affected player".
--
-- WouldTurnFaceUp likewise carries the object (CR 708.11):
-- Parun.Engine.Event.Core.performTurnFaceUp has already written the face-up
-- status by the time it raises this.
--
-- It carries the PROCEDURE and the COST paid beside it because CR 702.37b's
-- rewrite asks which cost was paid, where CR 701.40c turns a manifested
-- megamorph card over without its megamorph cost, and nothing on the object
-- records either. The procedure is Nothing for an Effect.TurnFaceUp, which pays
-- nothing.
data ProposedEvent
  = -- | CR 400.7. The DiscardCause is CR 701.9a's, Nothing for a move that is
    -- not a discard; it gates which redirects are offered, DestructionCause's
    -- posture below. The LibraryPosition is CR 401.2's end, which a redirect
    -- into a library may restate (Library of Leng's "on top"). The Bool is CR
    -- 608.2n's: True only for a spell's move as the last step of its own
    -- resolution (Moved.duringResolution's door).
    WouldChangeZone ZoneChange.ZoneChange (Maybe DiscardCause.DiscardCause) LibraryPosition.LibraryPosition Bool
  | WouldEnter ObjectId.ObjectId
  | WouldDealDamage DamageEvent.DamageEvent
  | -- | CR 701.8 / 701.19c: a permanent would be destroyed. The Regenerability
    -- is the destruction's own, not the permanent's: whether a CR 701.19a
    -- regeneration shield may be applied to THIS destruction. CR 701.19c's
    -- lasting prohibition (Hurr Jackal) reaches the same field, folded in by
    -- Event.resolveDestruction before the event is proposed.
    --
    -- The DestructionCause is there because CR 122.1c's replacement reaches
    -- only a destruction by an EFFECT, where regeneration reaches CR 704.5g's
    -- too.
    WouldBeDestroyed ObjectId.ObjectId Regenerability.Regenerability DestructionCause.DestructionCause
  | -- | CR 122.6: counters would be put on a PERMANENT. The CounterCause is who
    -- is putting them and whether an effect is doing it, which CR 614.16 and
    -- Vorinclex, Monstrous Raider narrow by.
    --
    -- Every kind the one instruction puts there is this one event (CR 608.2f),
    -- so a row gets one opportunity over all of them (CR 614.5). Each player's
    -- share is under its own cause, teammates' infect damage putting counters
    -- together (CR 510.2).
    WouldPutCounters ObjectId.ObjectId (Map.Map CounterCause.CounterCause (Map.Map (CounterKind.CounterKind Keyword.Keyword) Natural.Natural))
  | -- | CR 122.1 / 122.6: counters would be put on a PLAYER.
    --
    -- A separate arm from WouldPutCounters rather than one arm over a recipient
    -- sum, because the two recipients take disjoint kinds: CR 122.1's object
    -- kinds and its player ones share no constructor, which is why
    -- Parun.Types.PlayerCounterKind is its own type. One arm would have to admit
    -- a +1/+1 counter on a player.
    WouldPutPlayerCounters PlayerId.PlayerId (Map.Map CounterCause.CounterCause (Map.Map PlayerCounterKind.PlayerCounterKind Natural.Natural))
  | -- | CR 111.1 / 111.2: the first player would create these tokens, lot by
    -- lot, under the second's control (Parun.Types.TokenR.underYourControl). A
    -- sequence of lots rather than one card and a count so that a CR 614.1a
    -- append (Parun.Types.TokenR.plus) stays inside the ONE event a later row scales.
    WouldCreateTokens PlayerId.PlayerId PlayerId.PlayerId (Seq.Seq TokenLot.TokenLot)
  | -- | CR 500.11 / 614.10: a step, phase or turn would begin, on this player's
    -- turn. Raised before anything about it is observable, CR 614.10 stopping
    -- one being skipped once it has started.
    --
    -- A SkipWindow, not a Phase, because CR 500.11 lets a skip name a whole
    -- PHASE and some phases are more than one schedule entry. Engine.runStep
    -- therefore raises this TWICE at the first step of such a phase, once for
    -- the phase and once for the step.
    WouldBeginPhase SkipWindow.SkipWindow PlayerId.PlayerId
  | -- | CR 614.1e / 708.11: a face-down permanent is being turned face up.
    -- Raised by Parun.Engine.Event.Core.performTurnFaceUp, the only place in the
    -- engine that turns anything face up -- the one funnel CR 116.2b's special
    -- action, Effect.TurnFaceUp and Illusionary Mask's replacement all go
    -- through.
    WouldTurnFaceUp ObjectId.ObjectId (Maybe (TurnUpProcedure.TurnUpProcedure, Cost.Cost Keyword.Keyword))
  | -- | CR 701.3a: a permanent is becoming attached to an object or player.
    -- Raised by Parun.Engine.Event.Core.attach, the CR 701.3 move's one funnel, once
    -- the attachment is written; nothing replaces the move itself.
    WouldBecomeAttached ObjectId.ObjectId
  | -- | CR 701.27i: a permanent is transforming. Raised by
    -- Parun.Engine.Event.Core.transformed, which every road that turns a permanent
    -- over goes through, once the face is written; nothing replaces the turn
    -- itself.
    WouldTransform ObjectId.ObjectId
  | -- | CR 701.32b: a scheme is being set in motion. Raised by
    -- Parun.Engine.Archenemy.setOne once the scheme is face up; nothing
    -- replaces setting it in motion itself.
    WouldSetInMotion ObjectId.ObjectId
  | -- | CR 701.26b / 122.1d: a permanent would become untapped. Raised by
    -- Parun.Engine.Event.Propose.proposeUntap, whose guard keeps it from being
    -- proposed for an already-untapped permanent, so a stun counter is never
    -- spent on one.
    WouldUntap ObjectId.ObjectId
  | -- | CR 119.3 / 120.4c: a player would lose life, by damage's results or by
    -- an effect. The LifeLossCause is which, because Worship's ruling splits on
    -- it ("loss of life bypasses Worship").
    --
    -- The Natural is the life that WOULD be lost, never the resulting total: a
    -- rewrite that states a total (LifeLossRewrite's LeaveAtLeast) answers in
    -- this field's currency, so CR 616.2's next iteration sees a smaller loss.
    WouldLoseLife LifeLossCause.LifeLossCause PlayerId.PlayerId Natural.Natural
  | -- | CR 120.3c / 120.3h / 120.4c: damage would remove this many counters of
    -- this kind from a permanent, the whole batch's removal summed. Raised by
    -- Parun.Engine.Damage.processDamage alone: no other removal is a damage
    -- result.
    WouldLoseCountersToDamage ObjectId.ObjectId (CounterKind.CounterKind Keyword.Keyword) Natural.Natural
  | -- | CR 119.3 / 119.10: a player would gain life. Raised by
    -- Parun.Engine.Event.Propose.resolveLifeGain, the one funnel every gain
    -- goes through.
    --
    -- The Cause is CR 609.1's spell or ability whose effect causes the gain,
    -- which Rain of Gore reads; Nothing where none does, as for combat damage's
    -- lifelink gain. The Natural is the life that WOULD be gained, never the
    -- resulting total.
    WouldGainLife (Maybe Cause.Cause) PlayerId.PlayerId Natural.Natural
  | -- | CR 121.1 / 614.11: a player would draw a card. Raised by
    -- Parun.Engine.Event.Core.drawCardSpentReturning, the one funnel every draw
    -- goes through, and BEFORE the library is looked at, rule 614.11 applying
    -- even to an empty one.
    --
    -- ONE draw and no count (CR 121.2): the INSTRUCTION to draw several is
    -- WouldPerform's DrawCards below, a different event class that CR 616.1g
    -- settles first.
    WouldDraw PlayerId.PlayerId DrawKind.DrawKind
  | -- | CR 614.1a: this player would be instructed to carry out this
    -- Parun.Types.PlayerInstruction this many times.
    --
    -- The count is the number the instruction NAMES, never a library's size or
    -- a hand's, so a row that resizes it answers in the same currency (CR
    -- 616.2).
    --
    -- The ObjectId is the permanent carrying the instruction out for its
    -- player, where one is (CR 701.50a's conniver): CR 801.13a's affected
    -- object, and what ReplacementEffect's PerformerR judges.
    WouldPerform PlayerInstruction.PlayerInstruction (Maybe ObjectId.ObjectId) PlayerId.PlayerId Natural.Natural
  | -- | CR 705.1 / 706.1 / 614.1a: this player would be instructed to flip
    -- coins or roll dice, as Parun.Types.Throw describes.
    --
    -- ONE event for a whole roll INSTRUCTION, Pixie Guide's sentence being
    -- scoped to it ("if you would roll ONE OR MORE dice"), where a flip of
    -- several coins raises one per coin, Krark's Thumb's ruling scoping it to
    -- each individual flip. An instruction that rolls NO dice raises nothing.
    WouldThrow Throw.Throw
  | -- | CR 104.3 / 614.1a: this player would lose the game, for every reason
    -- at once. Raised by Parun.Engine.Departure.leaveTogether, the one funnel
    -- every loss goes through; a concession (CR 104.3a) is not one.
    WouldLoseGame PlayerId.PlayerId
  | -- | CR 701.6a / 614.1a: a spell would be countered, as this record
    -- describes it. Raised by Parun.Engine.Event.Counterspell.counterOne, the one
    -- funnel every countering goes through, on its SPELL branch alone and only
    -- once every can't-be-countered gate has passed: a spell that can't be
    -- countered would not be (Guile's ruling of 2007-10-01).
    WouldCounter Countering.Countering
  | -- | CR 701.31b / 614.1a: this player would planeswalk, for this reason.
    -- Raised by Parun.Engine.Planechase.planeswalk.
    WouldPlaneswalk PlayerId.PlayerId PlaneswalkCause.PlaneswalkCause
  deriving (Eq, Ord, Show)
