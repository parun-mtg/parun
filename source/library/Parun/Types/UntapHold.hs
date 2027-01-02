{-# LANGUAGE Safe #-}

module Parun.Types.UntapHold where

import qualified Data.List.NonEmpty as NonEmpty
import qualified Numeric.Natural as Natural
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.CounterKind as CounterKind
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.PlayerRelation as PlayerRelation

-- | CR 502.3: how an untap rule bears on the untap step's untap of the
-- permanents it names. Never alone reaches past the untap step, to every untap
-- (CR 701.26b).
data UntapHold
  = -- | CR 101.2, CR 502.3: it doesn't untap.
    Forbidden
  | -- | CR 502.3: its controller may leave it tapped.
    --
    -- Given a kind, leaving it so puts one such counter on it, then costs its
    -- controller 1 life for each it has (Grand Marshal Macie).
    Elective (Maybe (CounterKind.CounterKind Keyword.Keyword))
  | -- | CR 101.2, CR 502.3: no more than this many of them untap, the active player choosing which.
    AtMost Natural.Natural
  | -- | CR 502.3, 613.11: it untaps in the steps of players so related to its source's controller.
    DuringOthersSteps PlayerRelation.PlayerRelation
  | -- | CR 101.2, 205.2a, 502.3: only those of the listed type the active player chooses untap.
    OfChosenType (NonEmpty.NonEmpty CardType.CardType)
  | -- | CR 101.2, 614.17, 701.26b: it can't become untapped at all.
    Never
  deriving (Eq, Ord, Show)
