{-# LANGUAGE Safe #-}

-- CR 611.2c: reading a stored, resolution-generated row's subject -- a
-- Parun.Types.RestrictedCreatures -- against the objects a rule is asking
-- about. The one reader of that type's two arms, so every stored carrier that
-- holds one (attack and block requirements, attack restrictions, object
-- prohibitions) answers CR 611.2c the same way.
module Parun.Engine.RestrictedCreatures where

import qualified Data.Foldable as Foldable
import qualified Data.Set as Set
import qualified Parun.Engine.Expiry as Expiry
import qualified Parun.Engine.Filter as Filter
import qualified Parun.Engine.Projection as Projection
import qualified Parun.Types.ActiveObjectProhibition as ActiveObjectProhibition
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.Prohibition as Prohibition
import qualified Parun.Types.RestrictedCreatures as RestrictedCreatures
import qualified Parun.Types.StoredEffects as StoredEffects

-- Which of `candidates` a stored row's subject covers. A Named row is the id the
-- resolution froze; a Matching row is CR 611.2c's class, re-read against the
-- LIVE board each time it is asked, so a permanent that entered or changed
-- control after the effect began is inside it.
--
-- CR 109.5's "you" in the Filter is the STORED controller, not the source's
-- projected one: the source is a sorcery in a graveyard by now, with no
-- controller to project (Parun.Types.ActivePlayerEffect's argument).
covered :: PlayerId.PlayerId -> ObjectId.ObjectId -> RestrictedCreatures.RestrictedCreatures ObjectId.ObjectId -> [ObjectId.ObjectId] -> GameState.GameState -> [ObjectId.ObjectId]
covered controller source affected candidates gs = case affected of
  RestrictedCreatures.Named oid -> filter (== oid) candidates
  RestrictedCreatures.Matching f ->
    let context = Projection.sourceContext gs (Just controller) source
     in filter (\oid -> Filter.matches context (Projection.viewOfObject oid gs) f) candidates

-- CR 611.2a / 613.11: the `candidates` a stored prohibition of this kind
-- covers right now (StoredEffects.objectProhibitions). A row whose window has not
-- begun covers nothing yet (Expiry.begun): Exhaustion's "during their next
-- untap step" is stored as the sorcery resolves.
prohibited :: Prohibition.Prohibition -> [ObjectId.ObjectId] -> GameState.GameState -> Set.Set ObjectId.ObjectId
prohibited what candidates gs =
  let live row = ActiveObjectProhibition.what row == what && Expiry.begun gs (ActiveObjectProhibition.expiry row)
      covers row = covered (ActiveObjectProhibition.controller row) (ActiveObjectProhibition.source row) (ActiveObjectProhibition.affected row) candidates gs
   in Set.fromList (Foldable.concatMap covers (filter live (StoredEffects.objectProhibitions (GameState.stored gs))))
