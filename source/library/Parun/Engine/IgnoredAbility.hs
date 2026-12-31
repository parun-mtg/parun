{-# LANGUAGE Safe #-}

-- CR 116.2d: the SUPPRESSION side of the special action Parun.Engine.Ignore
-- offers and takes payment for.
--
-- A PLAYER-aimed ability suppresses for the player it names. An OBJECT-aimed
-- one names no player, so the seat is the restricted object's controller.
module Parun.Engine.IgnoredAbility where

import qualified Data.Foldable as Foldable
import qualified Parun.Engine.Projection.View as Projection
import qualified Parun.Types.AbilityName as AbilityName
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.IgnoredAbility as IgnoredAbility
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.StoredEffects as StoredEffects

-- CR 116.2d: has `pid` paid to ignore the ability `source` states under `name`?
--
-- An UNNAMED row can never be suppressed, which is exact: a face that names no
-- ability grants no ignore either (Parun.AbilitySlotLintSpec's "CR 116.2d every
-- ignore names an ignorable ability its face declares").
ignoredBy :: PlayerId.PlayerId -> ObjectId.ObjectId -> Maybe AbilityName.AbilityName -> GameState.GameState -> Bool
ignoredBy pid source name gs =
  let matches ignored =
        IgnoredAbility.player ignored == pid
          && IgnoredAbility.source ignored == source
          && Just (IgnoredAbility.ability ignored) == name
   in Foldable.any matches (StoredEffects.ignoredAbilities (GameState.stored gs))

-- The same question about an OBJECT-aimed row, whose seat is the subject's
-- controller, read LIVE off the projection: a creature that changed hands since
-- the payment answers for whoever controls it now.
--
-- The EMPTY-LIST guard comes first for cost: every caller asks per (row,
-- restricted object), and would otherwise pay a control projection per pair.
ignoredForSubject :: ObjectId.ObjectId -> ObjectId.ObjectId -> Maybe AbilityName.AbilityName -> GameState.GameState -> Bool
ignoredForSubject subject source name gs
  | Foldable.null (StoredEffects.ignoredAbilities (GameState.stored gs)) = False
  | otherwise = case Projection.controllerOf subject gs of
      Nothing -> False
      Just pid -> ignoredBy pid source name gs
