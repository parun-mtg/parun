{-# LANGUAGE Safe #-}

module Parun.Types.PendingReplacementEffect where

import qualified Data.Map as Map
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Numeric.Natural as Natural
import qualified Parun.Types.CandidateId as CandidateId
import qualified Parun.Types.Card as Card
import qualified Parun.Types.Cause as Cause
import qualified Parun.Types.Effect as Effect
import qualified Parun.Types.GrantedAbility as GrantedAbility
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.PendingOrigin as PendingOrigin
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.Recipient as Recipient
import qualified Parun.Types.SlotName as SlotName

-- | CR 614.1a: the effects a replacement ran in an event's place and has not
-- run yet -- Kill-Suit Cultist's "destroy that creature instead"
-- (DamageRewrite.RunEffects), Kalitas, Traitor of Ghet's Zombie
-- (ZoneChangeR.riders), Lich's Mirror's reset (GameLossR), Forbidden
-- Crypt's loss of the game (DrawRewrite.FromGraveyardOrLose) and Island
-- Sanctuary's restriction (DrawRewrite.RunEffects), Time Vault's untap
-- (PhaseRewrite.MaySkipFor, StoredEffects.pendingSkipEffects), and Sephiroth,
-- One-Winged Angel's emblem (TransformRewrite.RunEffects, CR 701.27i).
-- Parun.Types.PendingEntryEffect's twin one event class over, and queued for the
-- same reason: the module that applies a replacement (Parun.Engine.Event.Core) is
-- below the module that can run a card's effects.
--
-- A program plus the environment it must resolve in, kept together because the
-- environment cannot be re-derived at the drain: the installing spell or ability
-- is long gone (CR 400.7), so neither the slots it named nor CR 109.5's "you"
-- survive on the board. The same posture Parun.Types.PreventionRider takes, and
-- for the same reason.
--
-- `targets` is Parun.Types.ActiveReplacement.slots, which is what makes "that
-- creature" nameable turns later; `controller` is who performs the effects,
-- which is the ROW's controller and not the event's source; `source` is CR
-- 113.7's source of the effect that created the replacement.
data PendingReplacementEffect = MkPendingReplacementEffect
  { effects :: Seq.Seq (Effect.Effect Card.Card (GrantedAbility.GrantedAbility Card.Card)),
    -- | CR 118.3 / 118.12: run in place of `effects` where they cannot be
    -- carried out in full (DamageRewrite.RunEffects' second sequence); empty
    -- where the replacement prints no "If you can't".
    ifCant :: Seq.Seq (Effect.Effect Card.Card (GrantedAbility.GrantedAbility Card.Card)),
    targets :: Map.Map SlotName.SlotName (Set.Set Recipient.Recipient),
    controller :: PlayerId.PlayerId,
    source :: ObjectId.ObjectId,
    -- | Which kind of replacement queued the row, for what the drain does
    -- besides running the effects.
    origin :: PendingOrigin.PendingOrigin,
    -- | CR 609.1 / 614.1a: the cause of the event the row replaced
    -- (Scratch.causing or Scratch.payingFor as it was proposed), which a life
    -- gain, loss or draw the effects make takes, and umbra armor's destruction of its Aura
    -- (Parun.Engine.Resolve.Effect.runDamageRewriteEffect). See
    -- docs/decisions/which-spell-or-ability-causes-a-gain-or-a-draw-a-replacement-substitutes.md.
    replaced :: Maybe Cause.Cause,
    -- | CR 614.6: the replaced event's amount, all of what a damage row's run
    -- covers (Parun.Engine.Replacement.joinInsteads), read as
    -- Binding.eventAmount while the effects run (Soul-Scar Mage's "that many"); Nothing where the queuer
    -- supplies none.
    amount :: Maybe Natural.Natural,
    -- | CR 614.5: the rows that had their opportunity at the replaced event,
    -- this one included, never offered an event the effects make
    -- (Scratch.spentReplacements). Blood Scrivener's two draws are the proof.
    spent :: Set.Set CandidateId.CandidateId
  }
  deriving (Eq, Ord, Show)
