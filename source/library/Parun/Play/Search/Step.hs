{-# LANGUAGE Safe #-}

-- | The answers the search bot (Parun.Play.Search) keeps for the prompts a
-- priority action leads to.
module Parun.Play.Search.Step where

import qualified Data.List.NonEmpty as NonEmpty
import qualified Data.Map.Strict as Map
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Numeric.Natural as Natural.Type
import qualified Parun.Types.BuybackDecision as BuybackDecision
import qualified Parun.Types.CandidateCost as CandidateCost
import qualified Parun.Types.EntwineDecision as EntwineDecision
import qualified Parun.Types.KeywordInstance as KeywordInstance
import qualified Parun.Types.KickerDecision as KickerDecision
import qualified Parun.Types.ModeIndex as ModeIndex
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.OptionalCostSource as OptionalCostSource
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.Recipient as Recipient
import qualified Parun.Types.SlotName as SlotName

-- | What a choice of targets takes: each slot's targets (CR 601.2c).
type Targets = Map.Map SlotName.SlotName (Set.Set Recipient.Recipient)

-- | An answer the search bot keeps for a prompt its priority action leads to.
data Step
  = -- | The modes chosen (CR 601.2b, 700.2).
    Moded (Seq.Seq ModeIndex.ModeIndex)
  | -- | The cost the spell is cast for (CR 601.2b, 118.9a).
    Costed CandidateCost.CandidateCost
  | -- | The times an optional additional cost of that keyword's instance is
    -- paid (CR 601.2b, 702.33a).
    Kicked OptionalCostSource.OptionalCostSource (Maybe KeywordInstance.KeywordInstance) KickerDecision.KickerDecision
  | -- | Whether the entwine cost is paid (CR 601.2b, 702.42a).
    Entwined EntwineDecision.EntwineDecision
  | -- | Whether the buyback cost is paid (CR 601.2b, 702.27a).
    BoughtBack BuybackDecision.BuybackDecision
  | -- | The cards spliced onto the spell, in order (CR 601.2b, 702.47a).
    Spliced [ObjectId.ObjectId]
  | -- | The player asked to assist, if any (CR 601.2g, 702.132a).
    Assisted (Maybe PlayerId.PlayerId)
  | -- | The value announced for that variable (CR 601.2b, 107.3a).
    Valued SlotName.SlotName Natural.Type.Natural
  | -- | Each slot's announced number of targets (CR 601.2c).
    Announced (Map.Map SlotName.SlotName Natural.Type.Natural)
  | -- | The targets chosen (CR 601.2c).
    Targeted Targets
  deriving (Eq, Ord, Show)

-- | The answers kept for the prompts a priority action leads to, in order.
type Line = NonEmpty.NonEmpty Step
