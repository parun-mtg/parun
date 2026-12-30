{-# LANGUAGE Safe #-}

module Parun.Types.Throw where

import qualified Data.Sequence as Seq
import qualified Numeric.Natural as Natural
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.ThrowKind as ThrowKind

-- | The payload of Parun.Types.ProposedEvent's WouldThrow arm (CR 705.1 / 706.1
-- / 614.1a): a flip of coins or a roll of dice, as CR 614's loop settles it.
-- ONE type for both, because Pokey, the Scallywagg turns one into the other
-- inside the same CR 616.1 loop (CR 614.6), unit for unit, and keeps the rest
-- of the event.
--
-- `thrower` is the player the instruction is aimed at.
--
-- `units` has one entry per coin or die the INSTRUCTION names, and one per die
-- a row adds (Pixie Guide); each entry is how many are thrown for it, of which
-- one is kept by the thrower's choice (Krark's Thumb). A printed instruction's
-- entries are all 1.
--
-- `ignored` is CR 706.6's count of the lowest units then thrown away, or of
-- planar dice their roller picks: the instruction's own (what
-- Parun.Types.RollDie's `keep` leaves out), plus one for each Pixie Guide that
-- applies. A coin standing for a die is low on tails (Pokey's "tails is 1").
-- What is left is what the instruction reads.
--
-- `instead` marks a throw made INSTEAD of the other kind (CR 614.6, Pokey), so
-- the funnel that proposed it reads the result back as what it stands for.
data Throw = MkThrow
  { thrower :: PlayerId.PlayerId,
    kind :: ThrowKind.ThrowKind,
    units :: Seq.Seq Natural.Natural,
    ignored :: Natural.Natural,
    -- | CR 706.6: how many more are thrown away at the roller's choice, after
    -- those (Probability Flux's "ignore one of the results").
    ignoredAtWill :: Natural.Natural,
    instead :: Bool
  }
  deriving (Eq, Ord, Show)
