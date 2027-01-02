{-# LANGUAGE Safe #-}

-- | What "fully station" means (Pirk, Heroic Captain): unlocking a permanent's
-- highest station number. Its charge counters go from below that number to at
-- least it as they are put there by its station ability (CR 702.184a), and by
-- nothing else (docs/decisions/what-fully-stationing-a-spacecraft-is.md).
module Parun.Engine.Station where

import qualified Data.Foldable as Foldable
import qualified Data.List.NonEmpty as NonEmpty
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Parun.Engine.Game as Game
import qualified Parun.Engine.Keyword as Keyword.Engine
import qualified Parun.Engine.Projection.View as Projection.View
import qualified Parun.Engine.Saga as Saga
import qualified Parun.Extra.Integer as Integer
import qualified Parun.Types.ActivatedAbility as ActivatedAbility
import qualified Parun.Types.ActivatedAbilitySource as ActivatedAbilitySource
import qualified Parun.Types.Compares as Compares
import qualified Parun.Types.Comparison as Comparison
import qualified Parun.Types.Condition as Condition
import qualified Parun.Types.CounterKind as CounterKind
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.Object as Object
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.ProjectedCharacteristics as PC
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.Source as Source
import qualified Parun.Types.StaticAbility as StaticAbility

-- | The number of a station symbol, a static ability that functions while its
-- permanent has that many charge counters (CR 722.2a).
symbolOf :: StaticAbility.StaticAbility ability -> Maybe Integer
symbolOf ability = case StaticAbility.condition ability of
  Just (Condition.Compares (Compares.MkCompares (Quantity.ObjectCounters kind) Comparison.AtLeast (Quantity.Literal n)))
    | kind == charge -> Just n
  _ -> Nothing

charge :: CounterKind.CounterKind Keyword.Keyword
charge = CounterKind.Named Keyword.Engine.chargeCounter

-- | The highest number of the station symbols among these abilities.
highest :: [StaticAbility.StaticAbility ability] -> Maybe Integer
highest = fmap Foldable.maximum . NonEmpty.nonEmpty . Maybe.mapMaybe symbolOf

-- | Did a count of charge counters going from `before`'s to `after`'s unlock
-- this permanent's highest station number? The number is the one printed, so it
-- is read off the copiable values (CR 707.2).
unlocked :: GameState.GameState -> GameState.GameState -> ObjectId.ObjectId -> Bool
unlocked before after oid =
  let count = maybe 0 (Map.findWithDefault 0 charge . Object.counters) . Game.lookupObject oid
   in maybe False (Saga.crossed (count before) (count after) . Integer.toNaturalSaturating) (highest (PC.staticAbilities (Projection.View.copiableCharacteristics oid after)))

-- | CR 702.184a: is this object on the stack a station ability?
isStation :: ObjectId.ObjectId -> GameState.GameState -> Bool
isStation oid gs = case fmap Object.source (Game.lookupObject oid gs) of
  Just (Source.OfAbility activated) -> ActivatedAbility.keyword (ActivatedAbilitySource.ability activated) == Just Keyword.Station
  _ -> False
