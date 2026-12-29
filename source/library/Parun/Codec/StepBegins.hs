{-# LANGUAGE Safe #-}

module Parun.Codec.StepBegins where

import qualified Numeric.Natural as Natural
import qualified Parun.Codec.Phase as Phase
import qualified Parun.Codec.TurnScope as TurnScope
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.StepBegins as StepBegins
import qualified Parun.Types.StepOrdinal as StepOrdinal

-- | Phase and scope are required: an unscoped trigger is a different card, not
-- a defaulted one. The @ordinal@ and @firstOfGame@ are defaulted to absent,
-- which is what every card that names its step rather than counting
-- occurrences says; the two are one field, so a card writes at most one.
codec :: Codec.Codec StepBegins.StepBegins
codec =
  Fields.object $
    (\phase nth first -> StepBegins.MkStepBegins phase (if first then Just StepOrdinal.FirstOfGame else fmap StepOrdinal.OfTurn nth))
      <$> Fields.required "phase" Phase.codec StepBegins.phase
      <*> Fields.defaulted "ordinal" Nothing (Common.maybe Common.natural) (nthOfTurn . StepBegins.ordinal)
      <*> Fields.defaulted "firstOfGame" False Common.boolean ((== Just StepOrdinal.FirstOfGame) . StepBegins.ordinal)
      <*> Fields.required "scope" TurnScope.codec StepBegins.scope

-- | The occurrence of the turn an ordinal counts, if it counts one.
nthOfTurn :: Maybe StepOrdinal.StepOrdinal -> Maybe Natural.Natural
nthOfTurn ordinal = case ordinal of
  Just (StepOrdinal.OfTurn n) -> Just n
  Just StepOrdinal.FirstOfGame -> Nothing
  Nothing -> Nothing
