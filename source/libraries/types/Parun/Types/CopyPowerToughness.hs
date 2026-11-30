{-# LANGUAGE DeriveDataTypeable #-}

module Parun.Types.CopyPowerToughness where

import qualified Data.Data as Data
import qualified Parun.Types.CharacteristicPT as CharacteristicPT
import qualified Parun.Types.SetPowerToughness as SetPowerToughness

-- | CR 707.9: the power and toughness a copy exception gives the copy in place
-- of the copied object's. Either kind clears the copied object's
-- characteristic-defining P/T (CR 707.9d; docs/decisions.md, "Whether a copy
-- exception granting a power-and-toughness ability strips the copied one").
data CopyPowerToughness
  = -- | CR 707.9b: these numbers ("except it's 7/7").
    Numbers SetPowerToughness.SetPowerToughness
  | -- | CR 707.9a / 604.3a(2): a characteristic-defining ability setting them,
    -- applied in layer 7a (Colossal Clone Master's "it has 'This creature's
    -- power and toughness are each equal to ...'").
    Defined CharacteristicPT.CharacteristicPT
  | -- | CR 707.9b: the copying object's own copiable numbers, read before it
    -- copies (Hulking Metamorph's "equal to this creature's power and
    -- toughness").
    Own
  deriving (Data.Data, Eq, Ord, Show)
