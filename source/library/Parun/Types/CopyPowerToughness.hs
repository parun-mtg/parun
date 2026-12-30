{-# LANGUAGE Safe #-}

module Parun.Types.CopyPowerToughness where

import qualified Parun.Types.CharacteristicPT as CharacteristicPT
import qualified Parun.Types.SetPowerToughness as SetPowerToughness

-- | CR 707.9: the power and toughness a copy exception gives the copy in place
-- of the copied object's. Either kind clears the copied object's
-- characteristic-defining P/T (CR 707.9d;
-- docs/decisions/whether-a-copy-exception-granting-a-power-and-toughness-ability-strips-the-copied-one.md).
--
-- A Quantity where a resolving effect writes it (CR 608.2h), and an Integer
-- once settled, and in an entry replacement (CR 614.12a), which has no
-- resolution to measure one in.
data CopyPowerToughness count
  = -- | CR 707.9b: these numbers.
    Numbers (SetPowerToughness.SetPowerToughness count)
  | -- | CR 707.9a / 604.3a(2): a characteristic-defining ability setting them, in layer 7a.
    Defined CharacteristicPT.CharacteristicPT
  | -- | CR 707.9b: the copying object's own copiable numbers, read before it copies.
    Own
  deriving (Eq, Ord, Show)
