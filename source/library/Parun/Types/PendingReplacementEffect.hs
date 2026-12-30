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
-- run yet. Queued because the module that applies a replacement
-- (Parun.Engine.Event.Core) is below the module that can run a card's effects.
--
-- The environment is stored because it cannot be re-derived at the drain: the
-- installing spell or ability is long gone (CR 400.7).
--
-- `targets` is Parun.Types.ActiveReplacement.slots; `controller`, who performs
-- the effects, is the ROW's controller and not the event's source; `source` is
-- CR 113.7's source of the effect that created the replacement.
data PendingReplacementEffect = MkPendingReplacementEffect
  { effects :: Seq.Seq (Effect.Effect Card.Card (GrantedAbility.GrantedAbility Card.Card)),
    -- | CR 118.3 / 118.12: run where `effects` can't be done in full; empty with no "If you can't".
    ifCant :: Seq.Seq (Effect.Effect Card.Card (GrantedAbility.GrantedAbility Card.Card)),
    targets :: Map.Map SlotName.SlotName (Set.Set Recipient.Recipient),
    controller :: PlayerId.PlayerId,
    source :: ObjectId.ObjectId,
    -- | Which kind of replacement queued the row, for what the drain does besides.
    origin :: PendingOrigin.PendingOrigin,
    -- | CR 609.1 / 614.1a: the cause of the replaced event (Scratch.causing or Scratch.payingFor).
    --
    -- Taken by a life gain, loss or draw the effects make
    -- (docs/decisions/which-spell-or-ability-causes-a-gain-or-a-draw-a-replacement-substitutes.md),
    -- and by umbra armor's destruction of its Aura.
    replaced :: Maybe Cause.Cause,
    -- | CR 614.6: the replaced event's amount, read as Binding.eventAmount; Nothing if it has none.
    amount :: Maybe Natural.Natural,
    -- | CR 614.5: the rows, this one included, never offered an event the effects make.
    spent :: Set.Set CandidateId.CandidateId
  }
  deriving (Eq, Ord, Show)
