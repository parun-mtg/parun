{-# LANGUAGE Safe #-}

-- CR 702.95: soulbond, and the record that pairing leaves on both creatures.
-- Rule 702.95a's two triggered abilities are minted by Parun.Engine.Keyword.
--
-- A SWEEP AND NOT A LIVE READ: CR 702.95b makes the pairing a record rather
-- than a characteristic, so a reader asks Object.paired, and `endWhenBroken`
-- ends it (CR 702.95e) after every action of a resolution
-- (Resolve.Common.observeAction) and where Parun.Engine.Engine settles. The
-- sweep's predicate is SYMMETRIC, which keeps the two rows from drifting apart.
-- It walks the battlefield, so a creature phasing out drops its own half as it
-- goes (Phasing.phaseOut).
module Parun.Engine.Soulbond where

import qualified Control.Monad as Monad
import qualified Control.Monad.Trans.State.Strict as State
import qualified Data.Foldable as Foldable
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Set as Set
import qualified Parun.Engine.Game as Game
import qualified Parun.Engine.Projection as Projection
import qualified Parun.Engine.Projection.View as Projection
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.Game as Game.Type
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.Object as Object
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.Pairing as Pairing
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.ProjectedCharacteristics as PC

-- CR 702.95c / 702.95d: pair `one` with `other` under `under`, unless either is
-- no longer a creature on the battlefield under that player's control, or
-- either is already paired. A failure writes nothing at all rather than half a
-- pairing. A no-op for an id naming nothing, and for `one == other`.
--
-- The triggers' intervening "if" (CR 603.4) already asks the `paired` test; it
-- is asked again because Effect.Pair is reachable from any card that states
-- one.
pair :: PlayerId.PlayerId -> ObjectId.ObjectId -> ObjectId.ObjectId -> GameState.GameState -> GameState.GameState
pair under one other gs =
  let pcs = Projection.projectAll gs
      grants = Projection.controlGrants gs
      eligible oid =
        Set.member oid (GameState.battlefield gs)
          && maybe False (Set.member CardType.Creature . PC.cardTypes) (Map.lookup oid pcs)
          && Projection.controllerOfGiven grants oid gs == Just under
          && maybe True (Maybe.isNothing . Object.paired) (Game.lookupObject oid gs)
      mark partner = Map.adjust (\o -> o {Object.paired = Just (Pairing.MkPairing {Pairing.partner = partner, Pairing.under = under})})
   in if one == other || not (eligible one) || not (eligible other)
        then gs
        else gs {GameState.objects = mark other one (mark one other (GameState.objects gs))}

-- CR 702.95b read backwards: drop this permanent's half of a pairing. Only ever
-- CLEARS, Parun.Engine.Ring.endOnControlChange's posture -- no rule restores a
-- pairing that CR 702.95e, or a phasing out, has ended.
unpair :: ObjectId.ObjectId -> Map.Map ObjectId.ObjectId Object.Object -> Map.Map ObjectId.ObjectId Object.Object
unpair = Map.adjust (\o -> o {Object.paired = Nothing})

-- CR 702.95e: a paired creature becomes unpaired when another player gains
-- control of either, when either stops being a creature, or when either leaves
-- the battlefield. Reports whether it acted, so that what runs it loops again
-- (CR 704.3).
--
-- The scenario
-- cr-702-95e-solar-tide-spares-the-druids-familiar-its-first-instruction-unpaired
-- proves a pairing ends between two instructions of one resolution.
--
-- "Another player gains control" is a comparison against `under`, the seat the
-- pairing was made under, and not against the partner's controller: an effect
-- that takes BOTH creatures at once (Insurrection) leaves the two controllers
-- equal and the pairing ended.
--
-- The leaver arrives unpaired by Object.newIncarnation (CR 400.7); this clears
-- the row of the creature left behind. The projection is forced only if any
-- permanent is paired.
endWhenBroken :: Game.Type.Game Bool
endWhenBroken = do
  gs <- State.get
  let marked =
        Maybe.mapMaybe
          (\oid -> fmap ((,) oid) (Game.lookupObject oid gs >>= Object.paired))
          (Set.toList (GameState.battlefield gs))
  if Foldable.null marked
    then pure False
    else do
      let pcs = Projection.projectAll gs
          grants = Projection.controlGrants gs
          holds under oid =
            Set.member oid (GameState.battlefield gs)
              && maybe False (Set.member CardType.Creature . PC.cardTypes) (Map.lookup oid pcs)
              && Projection.controllerOfGiven grants oid gs == Just under
          lapsed (oid, pairing) =
            not (holds (Pairing.under pairing) oid && holds (Pairing.under pairing) (Pairing.partner pairing))
          broken = fmap fst (filter lapsed marked)
      Monad.unless (Foldable.null broken) $
        State.put gs {GameState.objects = Foldable.foldr unpair (GameState.objects gs) broken}
      pure (not (Foldable.null broken))
