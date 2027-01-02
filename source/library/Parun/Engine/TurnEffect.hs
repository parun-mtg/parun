{-# LANGUAGE Safe #-}

-- CR 611.2: the stored "until end of turn" and "this turn" effects, as a player
-- chooses one to keep (Effect.HoldTurnEffect).
module Parun.Engine.TurnEffect where

import qualified Control.Monad as Monad
import qualified Data.Containers.ListUtils as ListUtils
import qualified Data.Foldable as Foldable
import qualified Data.Functor.Const as Const
import qualified Data.Functor.Identity as Identity
import qualified Data.Map.Strict as Map
import qualified Data.Set as Set
import qualified Parun.Engine.Expiry as Expiry
import qualified Parun.Types.Expiry as Expiry.Type
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.StatedEffect as StatedEffect
import qualified Parun.Types.Timestamp as Timestamp

-- | One effect, as the rows storing it.
data TurnEffect = MkTurnEffect
  { -- | The effect as its chooser is shown it, naming whatever any row names.
    shown :: StatedEffect.StatedEffect,
    rows :: Set.Set StatedEffect.StatedEffect,
    -- | How long its rows last.
    expiries :: Set.Set Expiry.Type.Expiry,
    -- | When its last row began.
    ended :: Maybe Timestamp.Timestamp
  }
  deriving (Eq, Show)

-- | CR 611.2: every such effect in the game, whoever's it is, oldest first.
--
-- One effect is what one source stored at one timestamp, together with what it
-- stored at the next for the same objects, players and duration
-- (docs/decisions/which-stored-rows-are-one-until-end-of-turn-effect.md).
--
-- Not implemented: an "until end of turn" effect kept as a mark with no
-- Expiry, a saddled permanent's or retained mana's, is not offered (#16948).
offered :: GameState.GameState -> [TurnEffect]
offered gs =
  let stated = Const.getConst (Expiry.traverseStated (\row expiry -> Const.Const [(row, expiry)]) gs)
      single (row, expiry) = MkTurnEffect {shown = row, rows = Set.singleton row, expiries = Set.singleton expiry, ended = StatedEffect.began row}
      ofOneMoment row = (StatedEffect.began row, StatedEffect.source row, StatedEffect.resolution row)
      found = do
        (row, expiry) <- ListUtils.nubOrd stated
        Monad.guard (Expiry.endsWithTurn gs (StatedEffect.source row) expiry)
        pure (ofOneMoment row, single (row, expiry))
   in reverse (Foldable.foldl' chained [] (Map.elems (Map.fromListWith joined found)))

-- Two parts of one effect, `first` the earlier.
joined :: TurnEffect -> TurnEffect -> TurnEffect
joined first second =
  MkTurnEffect
    { shown =
        (shown first)
          { StatedEffect.objects = Set.union (StatedEffect.objects (shown first)) (StatedEffect.objects (shown second)),
            StatedEffect.players = Set.union (StatedEffect.players (shown first)) (StatedEffect.players (shown second))
          },
      rows = Set.union (rows first) (rows second),
      expiries = Set.union (expiries first) (expiries second),
      ended = max (ended first) (ended second)
    }

-- The effects so far, newest first, with `next` joined to the one it continues.
chained :: [TurnEffect] -> TurnEffect -> [TurnEffect]
chained earlier next =
  let following = Timestamp.MkTimestamp . (+ 1) . Timestamp.unwrap
      alike effect = (StatedEffect.source (shown effect), StatedEffect.objects (shown effect), StatedEffect.players (shown effect), expiries effect)
      continues effect = maybe False (\stamp -> Just (following stamp) == StatedEffect.began (shown next)) (ended effect)
   in case earlier of
        latest : rest | continues latest && alike latest == alike next -> joined latest next : rest
        _ -> next : earlier

-- | CR 611.2b: keep `chosen` from ending while `holder` remains tapped.
hold :: ObjectId.ObjectId -> TurnEffect -> GameState.GameState -> GameState.GameState
hold holder chosen gs =
  let keep row expiry
        | Set.member row (rows chosen) && Expiry.endsWithTurn gs (StatedEffect.source row) expiry = Expiry.heldBy holder expiry
        | otherwise = expiry
   in Identity.runIdentity (Expiry.traverseStated (\row -> Identity.Identity . Just . keep row) gs)
