{-# LANGUAGE Safe #-}

-- | How the search bot (Parun.Play.Search) spends its playouts on a decision's
-- options and which of them it takes from their scores.
module Parun.Play.Search.Contest where

import qualified Control.Monad.Trans.State.Strict as State
import qualified Data.Foldable as Foldable
import qualified Data.List as List
import qualified Data.List.NonEmpty as NonEmpty
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Ord as Ord
import qualified Data.Sequence as Seq
import qualified Numeric.Natural as Natural.Type
import qualified Parun.Play.Game as Game
import qualified Parun.Play.Generator as Generator
import qualified Parun.Play.Search.Rollout as Rollout
import qualified Parun.Types.Action as Action
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.Generator as Generator.Type
import qualified Parun.Types.SearchBudget as SearchBudget

-- | Starts a searched decision's clock, giving whether its time has run out.
type Clock m = Game.Play m (Game.Play m Bool)

-- | A clock that never runs out: every decision spends its whole budget, so
-- a seeded game plays alike however fast it is played.
unhurried :: (Monad m) => Clock m
unhurried = pure (pure False)

-- | `samples` rounds, each in a world `deal` deals playing each of `choices`
-- out from the same random stream, folded by `play` from `start`; cut short
-- once `expired` says so, asked before every playout but the first.
spending :: (Monad m) => Game.Play m Bool -> Natural.Type.Natural -> Game.Play m GameState.GameState -> (GameState.GameState -> s -> a -> Game.Play m s) -> s -> [a] -> Game.Play m s
spending expired samples deal play start choices =
  let rounds left asking folded
        | left == 0 = pure folded
        | otherwise = do
            over <- if asking then expired else pure False
            if over
              then pure folded
              else do
                world <- deal
                shared <- State.get
                let each acc rest = case rest of
                      [] -> rounds (left - 1) True acc
                      option : later -> do
                        State.put shared
                        played <- play world acc option
                        stop <- if Foldable.null later then pure False else expired
                        if stop then pure played else each played later
                each folded choices
   in rounds samples False start

-- | The choices scored, less every one never scored where one was.
scoredOnly :: NonEmpty.NonEmpty (Maybe s, a) -> NonEmpty.NonEmpty (Maybe s, a)
scoredOnly scored = Maybe.fromMaybe scored (NonEmpty.nonEmpty (NonEmpty.filter (Maybe.isJust . fst) scored))

-- | The scores of each option by its number, a round each, in order.
type Tallies = Map.Map Int (Seq.Seq Integer)

-- | The choice taken once every option is played out in `SearchBudget.samples`
-- worlds, then those 'contending' in one more at a time until one is left or all
-- score alike, `SearchBudget.finals` at most, `play` folding each playout into a state
-- `tallied` reads the scores of.
contested :: (Monad m) => SearchBudget.SearchBudget -> Game.Play m Bool -> Game.Play m GameState.GameState -> (GameState.GameState -> s -> (Int, a) -> Game.Play m s) -> (s -> Tallies) -> s -> NonEmpty.NonEmpty a -> (a -> Rollout.Move) -> Game.Play m a
contested budget expired deal play tallied start choices move = do
  let indexed = NonEmpty.zip (NonEmpty.iterate (+ 1) (0 :: Int)) choices
      scores state (index, _) = foldMap Foldable.toList (Map.lookup index (tallied state))
      further left field state = do
        let rivals = contending (scores state) (idle . move . snd) field
            settled = Foldable.all ((== scores state (NonEmpty.head rivals)) . scores state) rivals
        over <- if left == 0 || settled then pure True else expired
        if over
          then settling budget move (tallied state) field
          else spending expired 1 deal play state (NonEmpty.toList rivals) >>= further (left - 1) rivals
  sifted <- spending expired (SearchBudget.samples budget) deal play start (NonEmpty.toList indexed)
  further (SearchBudget.finals budget) indexed sifted

-- | The options still in contention for the best average, from the scores of
-- each: a pass and the 'finalists' leading it, less each the best leads by
-- 'doubt' standard errors or more. One round tells none of them apart.
contending :: (option -> [Integer]) -> (option -> Bool) -> NonEmpty.NonEmpty option -> NonEmpty.NonEmpty option
contending scores resting field =
  let best = Foldable.maximumBy (Ord.comparing (mean . scores)) field
      close option = case zipWith (-) (scores best) (scores option) of
        leads@(_ : _ : _) -> Foldable.all (== 0) leads || not (convincing doubt leads)
        _ -> True
      (passing, others) = List.partition resting (NonEmpty.filter close field)
   in Maybe.fromMaybe field (NonEmpty.nonEmpty (passing <> take finalists (List.sortOn (Ord.Down . mean . scores) others)))

-- | The options beside a pass played out further ('contested').
finalists :: Int
finalists = 3

-- | The standard errors the best option must lead another by for the other to
-- be played out no further ('contending').
doubt :: Natural.Type.Natural
doubt = 2

-- | The choice taken of those numbered, from the scores of each, a round
-- each: the best average ('slipping') over the rounds every one was played
-- out in, or the first where the clock ran out within it, an action beating
-- passing only where 'unconvincing' lets it.
settling :: (Monad m) => SearchBudget.SearchBudget -> (a -> Rollout.Move) -> Tallies -> NonEmpty.NonEmpty (Int, a) -> Game.Play m a
settling budget move tallies indexed =
  let rounds = max 1 (Foldable.minimum (fmap (\(index, _) -> maybe 0 Seq.length (Map.lookup index tallies)) indexed))
      scores index = fmap (Foldable.toList . Seq.take rounds) (Map.lookup index tallies)
      passing = Foldable.find (idle . move . snd) indexed >>= scores . fst
      averaged (index, option) = (fmap (mean . maybe id (unconvincing (SearchBudget.margin budget) (move option)) passing) (scores index), option)
   in slipping budget (idle . move) (scoredOnly (fmap averaged indexed))

-- | An action's scores, or passing's in the same worlds where the action's
-- mean lead over them falls short of `margin` standard errors: then the two
-- tie, and 'slipping' passes. A land play stands on any lead, being offered
-- once a turn and costing nothing.
unconvincing :: Natural.Type.Natural -> Rollout.Move -> [Integer] -> [Integer] -> [Integer]
unconvincing margin move passing scores =
  let leads = zipWith (-) scores passing
      landing = case move of
        Rollout.Acted Action.Play {} -> True
        _ -> False
   in if mean leads > 0 && not landing && not (convincing margin leads) then passing else scores

-- | Whether the mean of these leads, a round each, is `margin` standard errors
-- or more.
convincing :: Natural.Type.Natural -> [Integer] -> Bool
convincing margin leads =
  let lead = mean leads
      n = toRational (Foldable.length leads)
      spreading = Foldable.sum (fmap (\x -> (toRational x - lead) ^ (2 :: Int)) leads)
   in -- lead >= margin * sqrt (spreading / (n (n - 1))), squared.
      lead * lead * n * (n - 1) >= toRational margin * toRational margin * spreading

-- | The mean of some scores, 0 of none.
mean :: [Integer] -> Rational
mean scores = if Foldable.null scores then 0 else toRational (Foldable.sum scores) / toRational (Foldable.length scores)

-- | The choice scored best, or at a 'mistaken' decision one of those scored
-- best below it and no lower than the 'idle' one, where one is; on a tie,
-- the 'idle' one where it is among them, else one at random.
-- Parun.SearchChoicesSpec's Drudge Skeletons and own Boomerang are the proofs.
slipping :: (Monad m, Ord s) => SearchBudget.SearchBudget -> (a -> Bool) -> NonEmpty.NonEmpty (s, a) -> State.StateT Generator.Type.Generator m a
slipping budget resting scored = do
  let top = Foldable.maximum (fmap fst scored)
      passing =
        fmap
          Foldable.maximum
          ( NonEmpty.nonEmpty
              (fmap fst (filter (\(_, option) -> resting option) (NonEmpty.toList scored)))
          )
      above total = maybe True (total >=) passing
  slipped <- mistaken budget
  let aim =
        if slipped
          then
            maybe
              top
              Foldable.maximum
              ( NonEmpty.nonEmpty
                  (fmap fst (filter (\(total, _) -> (total < top) && above total) (NonEmpty.toList scored)))
              )
          else top
      tied = fmap snd (filter (\(total, _) -> total == aim) (NonEmpty.toList scored))
  case (Foldable.find resting tied, NonEmpty.nonEmpty tied) of
    (Just option, _) -> pure option
    (Nothing, Just drawn) -> Generator.pick drawn
    (Nothing, Nothing) -> pure (snd (NonEmpty.head scored))

-- | Whether a move does nothing: a pass of priority (CR 117.3d).
idle :: Rollout.Move -> Bool
idle move = move == Rollout.Acted Action.Pass

-- | Whether a searched decision is a mistake, at the budget's
-- `SearchBudget.mistakes` percent: drawn once its playouts are, and only at
-- a rate above 0, so a budget making none plays as it did without the field.
mistaken :: (Monad m) => SearchBudget.SearchBudget -> State.StateT Generator.Type.Generator m Bool
mistaken budget
  | SearchBudget.mistakes budget == 0 = pure False
  | otherwise = fmap (< SearchBudget.mistakes budget) (Generator.between 0 99)
