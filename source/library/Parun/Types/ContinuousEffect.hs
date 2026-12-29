{-# LANGUAGE Safe #-}

module Parun.Types.ContinuousEffect where

import qualified Data.Map.Strict as Map
import qualified Parun.Types.Affected as Affected
import qualified Parun.Types.Expiry as Expiry
import qualified Parun.Types.GrantedAbility as GrantedAbility
import qualified Parun.Types.Modification as Modification
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.TextBox as TextBox
import qualified Parun.Types.Timestamp as Timestamp

-- | A stored continuous effect (CR 611.2), held in StoredEffects.continuousEffects.
-- `timestamp` orders it within its layer (CR 613.7); `expiry` decides when a
-- sweep drops it (Parun.Engine.Expiry; CR 514.2, 611.2a, 611.2b); `affected` is
-- its fixed set (CR 611.2c). Static-ability effects are NOT stored here -- they
-- are re-derived each projection, from the object's copiable static abilities
-- (Parun.Engine.Projection.View.staticAbilitiesOf).
--
-- Made by a resolution, with two exceptions: CR 106.6a's rider, created as the
-- mana is spent (Parun.Engine.ManaRider.granted), and StaticAbility.lingers,
-- handed over as the permanent goes and keeping its CR 613.7a timestamp
-- (Parun.Engine.Event.Leave.lingeringHandover).
--
-- Parametric in `card` for Parun.Types.StaticAbility's reason, and instantiated at
-- the SAME width: the lingers clause hands a static ability's own modification
-- over here, so this position has to hold a granted ability. What a RESOLUTION
-- stores arrives narrower (Parun.Types.ModifyTarget) and is widened on the way in.
data ContinuousEffect card = MkContinuousEffect
  { source :: ObjectId.ObjectId,
    timestamp :: Timestamp.Timestamp,
    expiry :: Expiry.Expiry,
    modification :: Modification.Modification (GrantedAbility.GrantedAbility card),
    affected :: Affected.Affected,
    -- | CR 612.5: the text box an exchange puts on each of its two objects, as
    -- it was when the effect began; Nothing for every other effect.
    textBoxes :: Maybe (Map.Map ObjectId.ObjectId TextBox.TextBox)
  }
  deriving (Eq, Ord, Show)
