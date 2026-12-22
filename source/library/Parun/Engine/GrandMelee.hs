{-# LANGUAGE Safe #-}

-- | CR 807: the Grand Melee variant -- its options, CR 807.4's turn markers and
-- CR 807.5a's priority over each marker's stack. Parun.Engine.Engine runs the
-- markers' turns at once (CR 807.4b), each over its own stack (CR 807.5).
module Parun.Engine.GrandMelee where

import qualified Data.Foldable as Foldable
import qualified Data.List as List
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Numeric.Natural as Natural.Type
import qualified Parun.Engine.Game as Game
import qualified Parun.Engine.Projection.View as View
import qualified Parun.Extra.Natural as Natural
import qualified Parun.Types.AttackOption as AttackOption
import qualified Parun.Types.ExtraTurn as ExtraTurn
import qualified Parun.Types.GameSettings as GameSettings
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.MatchScope as MatchScope
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.RangeOfInfluence as RangeOfInfluence
import qualified Parun.Types.TurnMarker as TurnMarker
import qualified Parun.Types.TurnRegisters as TurnRegisters

-- | CR 807.2 / 807.4b: a Grand Melee game's options over this game's seating
-- (GameState.seating) -- CR 807.2a's range of 1, CR 807.2b's attack left
-- option and CR 807.2c's options off -- and its turn markers, handed out from
-- the active player. CR 807.3's random seating is
-- Parun.Engine.Setup.randomSeating's.
setUp :: GameState.GameState -> GameState.GameState
setUp gs =
  handOut
    gs
      { GameState.match =
          (GameState.match gs)
            { MatchScope.settings =
                (MatchScope.settings (GameState.match gs))
                  { GameSettings.grandMelee = True,
                    GameSettings.rangeOfInfluence = RangeOfInfluence.MkRangeOfInfluence (Map.fromList (fmap (\pid -> (pid, 1)) (GameState.seating gs))),
                    GameSettings.attackOption = Just AttackOption.Leftward,
                    GameSettings.deployCreatures = False
                  }
            }
      }

-- | CR 807.4a / 807.4b: one marker for each full four players, the first to
-- the starting player (the active player) and each next one four seats to the
-- left, numbered in that order; the first marker's turn is the game's first.
-- Nothing outside the variant. Parun.Engine.Setup calls it again once CR
-- 103.1's starting player is settled.
handOut :: GameState.GameState -> GameState.GameState
handOut gs
  | not (GameSettings.grandMelee (MatchScope.settings (GameState.match gs))) = gs
  | otherwise =
      let seats = case List.break (== TurnRegisters.activePlayer (GameState.turn gs)) (Game.stillPlayingInOrder gs) of
            (before, after) -> after <> before
          holders =
            take
              (Natural.toIntSaturating (markersFor (Natural.length seats)))
              (fmap snd (filter (\(i, _) -> mod i 4 == 0) (zip [0 :: Int ..] seats)))
          marker n pid =
            TurnMarker.MkTurnMarker
              { TurnMarker.number = n,
                TurnMarker.holder = pid,
                TurnMarker.underWay = n == 1,
                TurnMarker.owesTurn = n /= 1,
                TurnMarker.removals = 0,
                TurnMarker.lapsed = False
              }
       in gs {GameState.turnMarkers = zipWith marker [1 ..] holders}

-- | CR 807.4a: how many markers this many players have, never fewer than one
-- (docs/decisions/whether-a-grand-melee-game-keeps-a-turn-marker.md).
markersFor :: Natural.Type.Natural -> Natural.Type.Natural
markersFor players = max 1 (div players 4)

-- | CR 807.5a: whether a player gets priority for the stack of
-- GameState.turn -- its marker (the active player's), or the
-- controller of an object on that stack, is within their range of
-- influence. Everyone outside the variant.
eligible :: GameState.GameState -> PlayerId.PlayerId -> Bool
eligible gs pid =
  not (GameSettings.grandMelee (MatchScope.settings (GameState.match gs)))
    -- CR 800.4j: a departed holder's marker stays at their seat until their
    -- turn ends (CR 807.4c).
    || Game.wasInRangeOf pid (TurnRegisters.activePlayer (GameState.turn gs)) gs
    || Foldable.any (\controller -> Game.inRangeOf pid controller gs) (Maybe.mapMaybe (\x -> View.controllerOf x gs) (TurnRegisters.stack (GameState.turn gs)))

-- Every other seat, departed ones included, nearest `pid`'s left first.
seatsLeftOf :: PlayerId.PlayerId -> GameState.GameState -> [PlayerId.PlayerId]
seatsLeftOf pid gs =
  let order = GameState.seating gs
   in drop 1 (dropWhile (/= pid) order) <> takeWhile (/= pid) order

-- The still-playing players to `pid`'s left, nearest first, `pid` excluded.
leftOf :: PlayerId.PlayerId -> GameState.GameState -> [PlayerId.PlayerId]
leftOf pid gs = filter (\x -> Foldable.elem x (Game.stillPlaying gs)) (seatsLeftOf pid gs)

-- The still-playing players to `pid`'s right, nearest first, `pid` excluded.
rightOf :: PlayerId.PlayerId -> GameState.GameState -> [PlayerId.PlayerId]
rightOf pid gs = reverse (leftOf pid gs)

-- Whether another marker is held within three seats of this one, on the side
-- `side` lists. CR 807.4d's seats are the still-playing players'
-- (docs/decisions/which-seats-grand-melees-three-seat-window-counts.md).
crowded :: (PlayerId.PlayerId -> GameState.GameState -> [PlayerId.PlayerId]) -> TurnMarker.TurnMarker -> GameState.GameState -> Bool
crowded side marker gs =
  let near = take 3 (side (TurnMarker.holder marker) gs)
   in Foldable.any (\other -> TurnMarker.number other /= TurnMarker.number marker && Foldable.elem (TurnMarker.holder other) near) (GameState.turnMarkers gs)

-- | CR 807.4d: a marker whose holder can't begin their turn yet.
blocked :: TurnMarker.TurnMarker -> GameState.GameState -> Bool
blocked = crowded leftOf

overMarker :: Natural.Type.Natural -> (TurnMarker.TurnMarker -> TurnMarker.TurnMarker) -> GameState.GameState -> GameState.GameState
overMarker n f gs = gs {GameState.turnMarkers = fmap (\m -> if TurnMarker.number m == n then f m else m) (GameState.turnMarkers gs)}

markerNumbered :: Natural.Type.Natural -> GameState.GameState -> Maybe TurnMarker.TurnMarker
markerNumbered n gs = Foldable.find ((== n) . TurnMarker.number) (GameState.turnMarkers gs)

-- CR 807.4c: the marker goes to the player on its holder's left, whose turn
-- under it is still to come.
passLeft :: TurnMarker.TurnMarker -> GameState.GameState -> GameState.GameState
passLeft marker gs = case leftOf (TurnMarker.holder marker) gs of
  next : _ -> overMarker (TurnMarker.number marker) (\m -> m {TurnMarker.holder = next, TurnMarker.underWay = False, TurnMarker.owesTurn = True, TurnMarker.lapsed = False}) gs
  [] -> overMarker (TurnMarker.number marker) (\m -> m {TurnMarker.underWay = False}) gs

-- | CR 807.4e / 807.4g: designate a marker for removal this many more times.
-- One whose holder is not taking a turn is removed at once.
designate :: Natural.Type.Natural -> Natural.Type.Natural -> GameState.GameState -> GameState.GameState
designate times n gs
  | times == 0 = gs
  | otherwise =
      let marked = overMarker n (\m -> m {TurnMarker.removals = TurnMarker.removals m + times}) gs
       in case markerNumbered n marked of
            Just m | not (TurnMarker.underWay m) -> remove m marked
            _ -> marked

-- | CR 807.4g: remove a marker, the marker to its right inheriting its
-- designations but one. The last marker stays, its designations dropped
-- (docs/decisions/whether-a-grand-melee-game-keeps-a-turn-marker.md).
remove :: TurnMarker.TurnMarker -> GameState.GameState -> GameState.GameState
remove marker gs
  | Foldable.length (GameState.turnMarkers gs) <= 1 = overMarker (TurnMarker.number marker) (\m -> m {TurnMarker.removals = 0}) gs
  | otherwise =
      let removed = gs {GameState.turnMarkers = filter ((/= TurnMarker.number marker) . TurnMarker.number) (GameState.turnMarkers gs)}
       in case nearestRightOf (TurnMarker.holder marker) removed of
            Just right -> designate (TurnMarker.removals marker - min 1 (TurnMarker.removals marker)) (TurnMarker.number right) removed
            Nothing -> removed

-- | The departed seats immediately to `pid`'s right, nearest first, up to the
-- first player still in the game.
departedRightOf :: PlayerId.PlayerId -> GameState.GameState -> [PlayerId.PlayerId]
departedRightOf pid gs = takeWhile (\x -> Foldable.notElem x (Game.stillPlaying gs)) (reverse (seatsLeftOf pid gs))

-- The marker nearest `pid`'s right, `pid`'s own seat looked at last.
nearestRightOf :: PlayerId.PlayerId -> GameState.GameState -> Maybe TurnMarker.TurnMarker
nearestRightOf pid gs =
  let seats = reverse (seatsLeftOf pid gs) <> [pid]
      heldBy seat = Foldable.find ((== seat) . TurnMarker.holder) (GameState.turnMarkers gs)
   in Maybe.listToMaybe (Maybe.mapMaybe heldBy seats)

-- | CR 807.4c / 807.4e / 807.4f: the markers once these players have left
-- (their statuses already flipped). A marker whose holder left before their
-- turn began goes left at once; one whose holder's turn is under way waits for
-- it to end (passTurn). Each marker the departures cost is designated on the
-- marker nearest a departed seat's right, the lowest-numbered such marker when
-- they name several. Nothing outside the variant.
departed :: [PlayerId.PlayerId] -> GameState.GameState -> GameState.GameState
departed pids gs
  | not (GameSettings.grandMelee (MatchScope.settings (GameState.match gs))) || Foldable.null (GameState.turnMarkers gs) = gs
  | otherwise =
      let candidates = List.sort (fmap TurnMarker.number (Maybe.mapMaybe (\x -> nearestRightOf x gs) pids))
          leaving m = Foldable.elem (TurnMarker.holder m) pids && not (TurnMarker.underWay m)
          moved = Foldable.foldl' (flip passLeft) gs (filter leaving (GameState.turnMarkers gs))
       in case candidates of
            n : _ -> designate (cost pids gs) n moved
            _ -> moved

-- | CR 807.4e / 807.4f: how many turn markers these players leaving the game
-- costs, markers already designated for removal disregarded. Read before or
-- after they leave: the departing players are not counted either way. None
-- outside the variant, which has no markers.
cost :: [PlayerId.PlayerId] -> GameState.GameState -> Natural.Type.Natural
cost pids gs =
  let counted = Natural.minusSaturating (Natural.length (GameState.turnMarkers gs)) (Foldable.sum (fmap TurnMarker.removals (GameState.turnMarkers gs)))
   in Natural.minusSaturating counted (markersFor (Natural.length (filter (\x -> Foldable.notElem x pids) (Game.stillPlaying gs))))

-- | CR 901.14b: the marker numbered `n` stops carrying planar control.
lapse :: Natural.Type.Natural -> GameState.GameState -> GameState.GameState
lapse n = overMarker n (\m -> m {TurnMarker.lapsed = True})

-- | CR 807.4c / 807.4g / 807.4i: the marker numbered `n` once its holder's
-- turn ends. Removed if designated; kept if its holder's ordinary turn is
-- still to come, or if they have an extra turn pending and no marker within
-- three seats to their right; passed left otherwise.
passTurn :: Natural.Type.Natural -> GameState.GameState -> GameState.GameState
passTurn n gs = case markerNumbered n gs of
  Nothing -> gs
  Just marker ->
    let pid = TurnMarker.holder marker
        playing = Foldable.elem pid (Game.stillPlaying gs)
        extra = Foldable.any ((== pid) . ExtraTurn.taker) (GameState.extraTurns gs)
        keep = overMarker (TurnMarker.number marker) (\m -> m {TurnMarker.underWay = False}) gs
        after
          | TurnMarker.removals marker > 0 = remove marker gs
          | playing && TurnMarker.owesTurn marker = keep
          | playing && extra && not (crowded rightOf marker gs) = keep
          | otherwise = passLeft marker gs
     in after

-- | CR 807.4d: the marker whose turn begins next among those with none under
-- way -- the first in number order whose holder can begin, or failing one the
-- first.
nextMarker :: GameState.GameState -> Maybe TurnMarker.TurnMarker
nextMarker gs =
  let idle = filter (not . TurnMarker.underWay) (GameState.turnMarkers gs)
   in Maybe.listToMaybe (filter (\m -> not (blocked m gs)) idle <> idle)

-- | CR 807.4i / 807.4j: begin this marker's turn -- its holder's most recently
-- created extra turn if they have one pending, and their ordinary turn under
-- it otherwise.
begin :: TurnMarker.TurnMarker -> GameState.GameState -> (Maybe ExtraTurn.ExtraTurn, GameState.GameState)
begin marker gs =
  let pid = TurnMarker.holder marker
   in case Foldable.find ((== pid) . ExtraTurn.taker) (GameState.extraTurns gs) of
        Just entry ->
          ( Just entry,
            (overMarker (TurnMarker.number marker) (\m -> m {TurnMarker.underWay = True}) gs)
              { GameState.extraTurns = List.delete entry (GameState.extraTurns gs)
              }
          )
        Nothing -> (Nothing, overMarker (TurnMarker.number marker) (\m -> m {TurnMarker.underWay = True, TurnMarker.owesTurn = False}) gs)
