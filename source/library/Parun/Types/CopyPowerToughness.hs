{-# LANGUAGE Safe #-}

module Parun.Types.CopyPowerToughness where

import qualified Parun.Types.CharacteristicPT as CharacteristicPT
import qualified Parun.Types.SetPowerToughness as SetPowerToughness

-- | CR 707.9: the power and toughness a copy exception gives the copy in place
-- of the copied object's. Either kind clears the copied object's
-- characteristic-defining P/T (CR 707.9d;
-- docs/decisions/whether-a-copy-exception-granting-a-power-and-toughness-ability-strips-the-copied-one.md).
--
-- PARAMETRIC in the number, Parun.Types.EntryRiders's way: a Quantity where a
-- resolving effect writes it, measured as that effect applies (CR 608.2h), and
-- an Integer once settled, and in an entry replacement (CR 614.12a), which has
-- no resolution to measure one in.
data CopyPowerToughness count
  = -- | CR 707.9b: these numbers ("except it's 7/7", Saw in Half's "half
    -- that creature's power").
    Numbers (SetPowerToughness.SetPowerToughness count)
  | -- | CR 707.9a / 604.3a(2): a characteristic-defining ability setting them,
    -- applied in layer 7a (Colossal Clone Master's "it has 'This creature's
    -- power and toughness are each equal to ...'").
    Defined CharacteristicPT.CharacteristicPT
  | -- | CR 707.9b: the copying object's own copiable numbers, read before it
    -- copies (Hulking Metamorph's "equal to this creature's power and
    -- toughness").
    Own
  deriving (Eq, Ord, Show)
