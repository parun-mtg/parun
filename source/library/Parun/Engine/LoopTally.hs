{-# LANGUAGE Safe #-}

-- | CR 104.4b's measure of a loop of mandatory actions, for
-- Parun.Engine.Departure.checkMandatoryLoop to read: how far the game has run
-- by itself since a player was last asked something. Two tallies are kept, one
-- any question restarts (Bookkeeping.sinceQuestion) and one that a required
-- ordering or a declined "unless" payment does not (Bookkeeping.sinceChoice);
-- every writer here writes both.
--
-- It measures repetition, never how much one event did: a chain is as long as
-- the resolutions that led one to the next, so abilities put on the stack
-- together share a link, and a thousand tokens add none.
--
-- docs/decisions/when-a-game-running-by-itself-is-a-mandatory-loop.md.
module Parun.Engine.LoopTally where

import qualified Data.Foldable as Foldable
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Set as Set
import qualified Numeric.Natural as Natural
import qualified Parun.Types.Bookkeeping as Bookkeeping
import qualified Parun.Types.LoopTally as LoopTally
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.Phase as Phase

-- | How far a measure may go with no player asked anything before the game is
-- declared a loop of mandatory actions.
--
-- A HEURISTIC: detecting such a loop in general is the halting problem, so the
-- question is "has this gone on longer than any real game would?". The longest
-- chain that ends by itself is about two links for each life a player has
-- (Sanguine Bond beside Exquisite Blood), and the longest run of turns nobody
-- can act in is one for each card in the players' libraries.
mandatoryLoopLimit :: Natural.Natural
mandatoryLoopLimit = 1000

-- | mandatoryLoopLimit where the only questions asked were required orderings
-- (CR 603.3b, 613.7m, 401.4) or "unless" payments the player declined (CR
-- 733.6). Higher, since either answer can decide whether a loop goes on.
orderedLoopLimit :: Natural.Natural
orderedLoopLimit = 5000

-- | A player was asked something they could have answered more than one way.
restart :: Bookkeeping.Bookkeeping -> Bookkeeping.Bookkeeping
restart bookkeeping = (restartOrdered bookkeeping) {Bookkeeping.sinceChoice = LoopTally.empty}

-- | A player was asked only for an order the rules require of them, or declined
-- an "unless" payment (CR 733.6).
restartOrdered :: Bookkeeping.Bookkeeping -> Bookkeeping.Bookkeeping
restartOrdered bookkeeping = bookkeeping {Bookkeeping.sinceQuestion = LoopTally.empty}

-- | `into` with the tallies of `live`: being asked something is not undone with
-- what followed it. Bookkeeping.nextTimestamp comes along, since the tallies'
-- `halfway` is drawn from it.
carriedFrom :: Bookkeeping.Bookkeeping -> Bookkeeping.Bookkeeping -> Bookkeeping.Bookkeeping
carriedFrom live into =
  into
    { Bookkeeping.sinceQuestion = Bookkeeping.sinceQuestion live,
      Bookkeeping.sinceChoice = Bookkeeping.sinceChoice live,
      Bookkeeping.nextTimestamp = max (Bookkeeping.nextTimestamp into) (Bookkeeping.nextTimestamp live)
    }

-- | An object was put on the stack: one link past what is resolving, or last
-- did.
stacked :: ObjectId.ObjectId -> Bookkeeping.Bookkeeping -> Bookkeeping.Bookkeeping
stacked oid =
  measuring
    ( \tally ->
        let link = LoopTally.current tally + 1
         in ( link,
              tally
                { LoopTally.links = Map.insert oid link (LoopTally.links tally),
                  LoopTally.longest = max link (LoopTally.longest tally)
                }
            )
    )

-- | An object on the stack begins to resolve.
resolving :: ObjectId.ObjectId -> Bookkeeping.Bookkeeping -> Bookkeeping.Bookkeeping
resolving oid =
  overTallies
    ( \tally ->
        tally
          { LoopTally.current = Map.findWithDefault 0 oid (LoopTally.links tally),
            LoopTally.links = Map.delete oid (LoopTally.links tally)
          }
    )

-- | A phase or step begins, `onStack` being on some stack. What triggers in it
-- was caused by its beginning, so its chains start at the first link.
stepBegan :: Phase.Phase -> Set.Set ObjectId.ObjectId -> Bookkeeping.Bookkeeping -> Bookkeeping.Bookkeeping
stepBegan phase onStack =
  measuring
    ( \tally ->
        let begun = Map.findWithDefault 0 phase (LoopTally.steps tally) + 1
         in ( begun,
              tally
                { LoopTally.current = 0,
                  LoopTally.links = Map.restrictKeys (LoopTally.links tally) onStack,
                  LoopTally.steps = Map.insert phase begun (LoopTally.steps tally)
                }
            )
    )

-- | A run of state-based action passes, or of a repeated process, begins, inside
-- any already under way.
passesBegan :: Bookkeeping.Bookkeeping -> Bookkeeping.Bookkeeping
passesBegan = overTallies (\tally -> tally {LoopTally.passes = 0 : LoopTally.passes tally})

-- | The innermost run has made another pass. A question asked meanwhile dropped
-- every run's count, so this one starts again.
passed :: Bookkeeping.Bookkeeping -> Bookkeeping.Bookkeeping
passed =
  measuring
    ( \tally ->
        let (count, outer) = case LoopTally.passes tally of
              [] -> (1, [])
              n : rest -> (n + 1, rest)
         in (count, tally {LoopTally.passes = count : outer})
    )

-- | The innermost run has ended.
passesEnded :: Bookkeeping.Bookkeeping -> Bookkeeping.Bookkeeping
passesEnded = overTallies (\tally -> tally {LoopTally.passes = drop 1 (LoopTally.passes tally)})

-- | Whichever tally has reached its limit.
overrun :: Bookkeeping.Bookkeeping -> Maybe LoopTally.LoopTally
overrun bookkeeping =
  let at (limit, tally)
        | reached limit tally = Just tally
        | otherwise = Nothing
   in Maybe.listToMaybe
        ( Maybe.mapMaybe
            at
            [ (mandatoryLoopLimit, Bookkeeping.sinceQuestion bookkeeping),
              (orderedLoopLimit, Bookkeeping.sinceChoice bookkeeping)
            ]
        )

-- | Whether any of a tally's measures is at `limit`.
reached :: Natural.Natural -> LoopTally.LoopTally -> Bool
reached limit tally =
  LoopTally.longest tally >= limit
    || Foldable.any (>= limit) (LoopTally.steps tally)
    || Foldable.any (>= limit) (LoopTally.passes tally)

overTallies :: (LoopTally.LoopTally -> LoopTally.LoopTally) -> Bookkeeping.Bookkeeping -> Bookkeeping.Bookkeeping
overTallies f bookkeeping =
  bookkeeping
    { Bookkeeping.sinceQuestion = f (Bookkeeping.sinceQuestion bookkeeping),
      Bookkeeping.sinceChoice = f (Bookkeeping.sinceChoice bookkeeping)
    }

-- | overTallies for a step answering the measure it moved, noting when that
-- gets halfway to the tally's limit: the later half is what every cycle of a
-- loop reaches and a shorter lead-in does not (CR 801.16).
measuring :: (LoopTally.LoopTally -> (Natural.Natural, LoopTally.LoopTally)) -> Bookkeeping.Bookkeeping -> Bookkeeping.Bookkeeping
measuring f bookkeeping =
  let noting limit tally =
        let (measure, moved) = f tally
         in if measure == div limit 2
              then moved {LoopTally.halfway = Bookkeeping.nextTimestamp bookkeeping}
              else moved
   in bookkeeping
        { Bookkeeping.sinceQuestion = noting mandatoryLoopLimit (Bookkeeping.sinceQuestion bookkeeping),
          Bookkeeping.sinceChoice = noting orderedLoopLimit (Bookkeeping.sinceChoice bookkeeping)
        }
