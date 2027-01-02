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

-- | A stored continuous effect (CR 611.2): `timestamp` orders it within its
-- layer (CR 613.7), `expiry` decides when a sweep drops it (CR 514.2, 611.2a,
-- 611.2b), and `affected` is its fixed set (CR 611.2c), or a class read live
-- (Parun.Types.Affected). Static-ability effects are re-derived each projection
-- instead (Parun.Engine.Projection.View.staticAbilitiesOf).
--
-- Made by a resolution, with three exceptions: a game-start action's
-- (Face.gameStartActions), CR 106.6a's rider, created as the mana is spent, and
-- StaticAbility.lingers, handed over as the permanent goes and keeping its CR
-- 613.7a timestamp.
data ContinuousEffect card = MkContinuousEffect
  { source :: ObjectId.ObjectId,
    timestamp :: Timestamp.Timestamp,
    expiry :: Expiry.Expiry,
    modification :: Modification.Modification (GrantedAbility.GrantedAbility card),
    affected :: Affected.Affected,
    -- | CR 612.5: the text box a move of them puts on each object, as the effect began; else Nothing.
    textBoxes :: Maybe (Map.Map ObjectId.ObjectId TextBox.TextBox)
  }
  deriving (Eq, Ord, Show)
