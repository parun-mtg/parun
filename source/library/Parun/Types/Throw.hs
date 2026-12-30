{-# LANGUAGE Safe #-}

module Parun.Types.Throw where

import qualified Data.Sequence as Seq
import qualified Numeric.Natural as Natural
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.ThrowKind as ThrowKind

-- | CR 705.1 / 706.1 / 614.1a: a flip of coins or a roll of dice, as CR 614's
-- loop settles it. One type for both, because Pokey, the Scallywagg turns one
-- into the other inside the same CR 616.1 loop (CR 614.6).
--
-- `units` has one entry per coin or die the instruction names, and one per die
-- a row adds; each is how many are thrown for it, of which one is kept by the
-- thrower's choice.
--
-- `ignored` is how many of the lowest units are then thrown away, or of planar
-- dice their roller picks (CR 706.6). A coin standing for a die is low on
-- tails.
--
-- `instead` marks a throw made instead of the other kind (CR 614.6), so its
-- result is read back as what it stands for.
data Throw = MkThrow
  { thrower :: PlayerId.PlayerId,
    kind :: ThrowKind.ThrowKind,
    units :: Seq.Seq Natural.Natural,
    ignored :: Natural.Natural,
    -- | CR 706.6: how many more are thrown away at the roller's choice, after those.
    ignoredAtWill :: Natural.Natural,
    instead :: Bool
  }
  deriving (Eq, Ord, Show)
