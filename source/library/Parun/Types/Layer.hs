{-# LANGUAGE Safe #-}

module Parun.Types.Layer where

-- | CR 613.1: the layers a continuous effect can apply in. The DERIVED Ord IS
-- the application order, the sole thing the projection sorts on. Rules is not a
-- layer: CR 613.11's rules-modifying effects apply after every layer, so it
-- sorts last. Nor is Intensity, no characteristic (CR 109.3) but one a layer may
-- read, so it sorts first. Copy and CharacteristicPT have no Modification
-- producer (Projection.copiableCharacteristics,
-- Projection.applyCharacteristicPT).
data Layer
  = Intensity -- Alchemy's, before every layer
  | Copy -- 613.1a, layer 1
  | Control -- 613.1b, layer 2
  | Text -- 613.1c, layer 3
  | Type -- 613.1d, layer 4
  | Color -- 613.1e, layer 5
  | Ability -- 613.1f, layer 6
  | CharacteristicPT -- 613.1g / 613.3, layer 7a (characteristic-defining)
  | SetPT -- layer 7b
  | ModifyPT -- layer 7c
  | SwitchPT -- layer 7d
  | Rules -- 613.11, after objects' characteristics
  deriving (Bounded, Enum, Eq, Ord, Show)
