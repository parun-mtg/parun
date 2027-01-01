{-# LANGUAGE GADTs #-}
{-# LANGUAGE RankNTypes #-}
{-# LANGUAGE Safe #-}
{-# LANGUAGE ScopedTypeVariables #-}

-- | The search bot's information-set tree search (Parun.Play.Search).
module Parun.Play.Search.Tree where

import qualified Control.Monad as Monad
import qualified Control.Monad.Trans.State.Strict as State
import qualified Data.Bifunctor as Bifunctor
import qualified Data.Containers.ListUtils as ListUtils
import qualified Data.Foldable as Foldable
import qualified Data.List.NonEmpty as NonEmpty
import qualified Data.Map.Strict as Map
import qualified Data.Sequence as Seq
import qualified Numeric.Natural as Natural.Type
import qualified Parun.Engine.Game as Engine.Game
import qualified Parun.Engine.ObjectIds as ObjectIds
import qualified Parun.Engine.Visibility as Visibility
import qualified Parun.Play.Game as Game
import qualified Parun.Play.Generator as Generator
import qualified Parun.Play.Search.Choices as Choices
import qualified Parun.Play.Search.Contest as Contest
import qualified Parun.Play.Search.Evaluation as Evaluation
import qualified Parun.Play.Search.Policy as Policy
import qualified Parun.Play.Search.Rollout as Rollout
import qualified Parun.Play.Search.Sample as Sample
import qualified Parun.Registry as Registry
import qualified Parun.Types.Asked as Asked
import qualified Parun.Types.Game as Game.Type
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.Printing as Printing
import qualified Parun.Types.Program as Program
import qualified Parun.Types.Prompt as Prompt
import qualified Parun.Types.Result as Result
import qualified Parun.Types.SearchBudget as SearchBudget
import qualified Parun.Types.TurnRegisters as TurnRegisters
import qualified Parun.Types.Viewpoint as Viewpoint
import qualified Parun.Types.Visibility as Visibility.Type
import qualified Parun.Types.Weights as Weights

-- | Single-observer information-set Monte Carlo tree search (Cowling, Powley
-- & Whitehouse 2012, "Information Set Monte Carlo Tree Search", SO-ISMCTS):
-- in each of `SearchBudget.samples` worlds `deal` deals, an iteration for
-- each of `viewer`'s choices, all from the same random stream as 'Search.flat'
-- plays its options and until `expired` ('Contest.spending'), each descending one
-- 'Node' tree shared by every world ('descend'), so a later decision is
-- valued over the worlds `viewer` cannot tell apart rather than in each as
-- if it could see it. The one taken by 'Contest.contested'.
-- Parun.SearchSpec's attack into a pump spell is the proof.
informationSet :: (Monad m) => Registry.Registry m -> SearchBudget.SearchBudget -> Weights.Weights -> Game.Play m () -> Game.Play m Bool -> Game.Type.Game Result.Result -> PlayerId.PlayerId -> GameState.GameState -> Game.Play m GameState.GameState -> NonEmpty.NonEmpty a -> (a -> Rollout.Move) -> Game.Play m a
informationSet registry budget weights breathe expired restart viewer gs deal choices move = do
  let edgeFor option = edgeOf viewer gs viewer (move option)
      forcing option = MkForced (edgeFor option) (edgeOf viewer gs viewer (Rollout.opening (move option))) (drop 1 (Rollout.picking viewer (move option)))
      play world (grown, tallies) (index, option) = do
        (path, value) <- descend registry budget weights breathe restart viewer (Just (forcing option)) grown world
        pure (backup value path grown, Map.insertWith (flip (<>)) index (Seq.singleton (value viewer)) tallies)
  Contest.contested budget expired deal play snd (MkTree (MkNode Map.empty) Nothing, Map.empty) choices move

-- | The first decision of a descent answered: its edge in the tree, the edge
-- among the decision's legal ones that answers it, and the picks after.
data Forced = MkForced Edge Edge [Rollout.Pick]

-- | What the searcher tells apart of a mover's move: the move, each object
-- it names that the searcher cannot see (CR 400.2) standing as 'unseenSlot',
-- and beside it, for each object it names in order, that one's printing if
-- it stands so. Two worlds' casts of a card from the same hidden hand tell
-- apart only by the card, not by which object held it.
data Edge = MkEdge PlayerId.PlayerId Rollout.Move [Maybe Printing.Printing]
  deriving (Eq, Ord, Show)

-- | The edge `viewer` sees of `mover`'s `move` in `gs`.
edgeOf :: PlayerId.PlayerId -> GameState.GameState -> PlayerId.PlayerId -> Rollout.Move -> Edge
edgeOf viewer gs mover move =
  let hide oid = case Engine.Game.lookupObject oid gs >>= (\x -> Sample.printingOf x gs) of
        Just printing | Visibility.sees (Viewpoint.Seat viewer) oid gs /= Visibility.Type.Visible -> ([Just printing], unseenSlot)
        _ -> ([Nothing], oid)
   in case move of
        Rollout.Acted action ->
          let (named, shown) = ObjectIds.action hide action
           in MkEdge mover (Rollout.Acted shown) named
        Rollout.Aimed action line ->
          let (named, shown) = ObjectIds.action hide action
           in MkEdge mover (Rollout.Aimed shown line) named
        _ -> MkEdge mover move []

-- | Where an 'Edge' names an object its searcher cannot see.
unseenSlot :: ObjectId.ObjectId
unseenSlot = ObjectId.MkObjectId 0

-- | The tree's root and the lowest and highest rewards backed up through it,
-- whose spread scales its exploration ('select').
data Tree = MkTree Node (Maybe (Integer, Integer))

-- | A decision of the tree: each move tried from it, by its 'Edge'.
newtype Node = MkNode (Map.Map Edge Branch)

-- | A move tried from a node.
data Branch = MkBranch
  { -- | The rewards of the iterations through it, for its mover.
    reward :: Integer,
    -- | The iterations through it.
    visits :: Natural.Type.Natural,
    -- | The iterations reaching its node in a world offering it (SO-ISMCTS's
    -- availability count).
    available :: Natural.Type.Natural,
    -- | The decisions after it.
    child :: Node
  }

-- | One iteration of `viewer`'s tree from a world at its decision, which
-- `restart` asks again and the `forced` edge answers where legal. Each decision
-- the tree holds is answered by 'select' once every legal edge has been tried,
-- else by an untried one at random, which ends the descent; everything else as
-- a 'Rollout.rollout' answers it. The edges walked, each beside those legal at
-- its node, and the reward for each player ('Evaluation.score' at a result,
-- else 'Evaluation.evaluate').
descend :: forall m. (Monad m) => Registry.Registry m -> SearchBudget.SearchBudget -> Weights.Weights -> Game.Play m () -> Game.Type.Game Result.Result -> PlayerId.PlayerId -> Maybe Forced -> Tree -> GameState.GameState -> Game.Play m ([([Edge], Edge)], PlayerId.PlayerId -> Integer)
descend registry budget weights breathe restart viewer forced (MkTree root range) world =
  let scale = maybe 1 (\(lowest, highest) -> max 1 (highest - lowest)) range
      seats = Game.consulting registry (Map.fromList (fmap (\seat -> (seat, Policy.policyOf registry budget)) (Map.keys (GameState.players world))))
      final = TurnRegisters.turnNumber (GameState.turn world) + SearchBudget.turns budget
      go :: Natural.Type.Natural -> Maybe Node -> [([Edge], Edge)] -> Rollout.Script -> Program.Program (Asked.Asked GameState.GameState) (Result.Result, GameState.GameState) -> Game.Play m ([([Edge], Edge)], PlayerId.PlayerId -> Integer)
      go left at path script program =
        breathe >> case program of
          Program.Return (result, _) -> pure (reverse path, \x -> Evaluation.score x result)
          Program.Then asked _ k
            | left == 0 || TurnRegisters.turnNumber (GameState.turn (Asked.game asked)) > final -> pure (reverse path, \pid -> Evaluation.cut weights pid (Asked.game asked))
            | Just (MkNode branches) <- at,
              Just (mover, choices) <- decisionOf asked -> do
                let keyed = ListUtils.nubOrdOn fst (fmap (Bifunctor.first (edgeOf viewer (Asked.game asked) mover)) (NonEmpty.toList choices))
                    legal = fmap fst keyed
                    pending = Rollout.lapsing script (Asked.prompt asked)
                case ( Foldable.null path,
                       do
                         MkForced taken opened rest <- Foldable.toList forced
                         (edge, answer) <- keyed
                         Monad.guard (edge == opened)
                         pure (taken, answer, rest),
                       NonEmpty.nonEmpty
                         ( do
                             choice@(edge, _) <- keyed
                             Monad.guard (Map.notMember edge branches)
                             pure choice
                         )
                     ) of
                  (True, (taken, answer, rest) : _, _) -> go (left - 1) (fmap child (Map.lookup taken branches)) ((legal, taken) : path) script {Rollout.answersLeft = rest} (k answer)
                  (_, _, Just untried) -> do
                    (edge, answer) <- Generator.pick untried
                    go (left - 1) Nothing ((legal, edge) : path) pending (k answer)
                  _ -> do
                    let (edge, answer) = select scale branches keyed
                    go (left - 1) (fmap child (Map.lookup edge branches)) ((legal, edge) : path) pending (k answer)
            | otherwise -> Rollout.answering seats script asked >>= \(answer, rest) -> go (Rollout.counting (Asked.prompt asked) left) at path rest (k answer)
   in go (SearchBudget.prompts budget) (Just root) [] (Rollout.scripted []) (State.runStateT restart world)

-- | The decision a prompt asks that the tree holds: a 'Choices.searchable'
-- priority decision, declaration of attackers or declaration of blockers, its
-- decider and each choice as a 'Rollout.Move' beside the answer it gives.
decisionOf :: Asked.Asked GameState.GameState r -> Maybe (PlayerId.PlayerId, NonEmpty.NonEmpty (Rollout.Move, r))
decisionOf asked = case Asked.prompt asked of
  Prompt.ChooseAction decider pid menu
    | Choices.searchable asked decider pid (Choices.options Visibility.Type.Visible pid (Asked.game asked) menu) -> (,) pid <$> NonEmpty.nonEmpty (fmap (\action -> (Rollout.Acted action, action)) (Choices.options Visibility.Type.Visible pid (Asked.game asked) menu))
  Prompt.DeclareAttackers decider pid offered
    | Choices.searchable asked decider pid (Choices.attacks offered) -> (,) pid <$> NonEmpty.nonEmpty (fmap (\declared -> (Rollout.Attacked declared, declared)) (Choices.attackChoices pid offered (Asked.game asked)))
  Prompt.DeclareBlockers decider pid candidates _
    | Choices.searchable asked decider pid (Choices.blocks candidates) -> (,) pid <$> NonEmpty.nonEmpty (fmap (\declared -> (Rollout.Blocked declared, declared)) (Choices.thrifty pid (Asked.game asked) (Choices.blockChoices pid candidates (Asked.game asked))))
  _ -> Nothing

-- | UCB1 over a node's legal edges, all tried, by availability (SO-ISMCTS):
-- each one's mean reward plus 'exploration' times `scale` times the root of
-- the log of its availability over its visits; the first highest.
select :: Integer -> Map.Map Edge Branch -> [(Edge, r)] -> (Edge, r)
select scale branches keyed =
  let value (edge, _) = case Map.lookup edge branches of
        Just branch
          | visits branch > 0 ->
              let n = real (visits branch)
               in real (reward branch) / n + exploration * real scale * sqrt (log (real (max 1 (available branch))) / n)
        _ -> 1 / 0
   in Foldable.maximumBy (\a b -> compare (value a) (value b)) keyed

-- | A count or reward as a 'Double', for 'select's arithmetic.
real :: (Real a) => a -> Double
real = fromRational . toRational

-- | UCB1's exploration constant, of a reward scaled to one.
exploration :: Double
exploration = 0.7

-- | `tree` with an iteration backed up: along the edges walked, each node's
-- legal edges tried before made available once more and the one walked
-- visited, given its mover's reward, and made available.
backup :: (PlayerId.PlayerId -> Integer) -> [([Edge], Edge)] -> Tree -> Tree
backup value path (MkTree root range) =
  let along steps (MkNode branches) = case steps of
        [] -> MkNode branches
        (legal, taken@(MkEdge mover _ _)) : rest ->
          let offered = Foldable.foldl' (flip (Map.adjust (\branch -> branch {available = available branch + 1}))) branches (filter (/= taken) legal)
              before = Map.findWithDefault (MkBranch 0 0 0 (MkNode Map.empty)) taken offered
           in MkNode (Map.insert taken before {reward = reward before + value mover, visits = visits before + 1, available = available before + 1, child = along rest (child before)} offered)
      rewards = do
        (_, MkEdge mover _ _) <- path
        pure (value mover)
      widened = Foldable.foldr (\r -> Just . maybe (r, r) (\(lowest, highest) -> (min lowest r, max highest r))) range rewards
   in MkTree (along path root) widened
