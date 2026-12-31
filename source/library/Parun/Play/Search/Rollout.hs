{-# LANGUAGE GADTs #-}
{-# LANGUAGE RankNTypes #-}
{-# LANGUAGE Safe #-}
{-# LANGUAGE ScopedTypeVariables #-}

-- | A playout of the search bot's (Parun.Play.Search): a move searched, the
-- answers it gives the prompts ahead, and the world played on from it.
module Parun.Play.Search.Rollout where

import qualified Control.Monad.Trans.State.Strict as State
import qualified Data.List.NonEmpty as NonEmpty
import qualified Data.Map.Strict as Map
import qualified Data.Set as Set
import qualified Numeric.Natural as Natural.Type
import qualified Parun.Play.Game as Game
import qualified Parun.Play.Search.Aim as Aim
import qualified Parun.Play.Search.Evaluation as Evaluation
import qualified Parun.Play.Search.Payment as Payment
import qualified Parun.Play.Search.Policy as Policy
import qualified Parun.Play.Search.Step as Step
import qualified Parun.Registry as Registry
import qualified Parun.Types.Action as Action
import qualified Parun.Types.Answerer as Answerer
import qualified Parun.Types.Asked as Asked
import qualified Parun.Types.Decider as Decider
import qualified Parun.Types.Game as Game.Type
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.Program as Program
import qualified Parun.Types.Prompt as Prompt
import qualified Parun.Types.Result as Result
import qualified Parun.Types.SearchBudget as SearchBudget
import qualified Parun.Types.TurnRegisters as TurnRegisters
import qualified Parun.Types.Weights as Weights

-- | A choice at a decision the tree holds, whatever its prompt answers.
data Move
  = -- | A priority decision's action (CR 117).
    Acted Action.Action
  | -- | A declaration of attackers (CR 508.1).
    Attacked [ObjectId.ObjectId]
  | -- | A declaration of blockers (CR 509.1).
    Blocked (Map.Map ObjectId.ObjectId (Set.Set ObjectId.ObjectId))
  | -- | A priority decision's action and the line of answers it leads to
    -- (CR 601.2b, 601.2c, 602.2b, 603.3d).
    Aimed Action.Action Step.Line
  deriving (Eq, Ord, Show)

-- | The move of the decision a move begins at, as the tree holds it
-- ('Tree.decisionOf'): an 'Aimed' action's 'Acted' one.
opening :: Move -> Move
opening move = case move of
  Aimed action _ -> Acted action
  _ -> move

-- | `pid`'s picks making a move, in order: the decision it begins at
-- answered, then each step of an 'Aimed' action's line.
picking :: PlayerId.PlayerId -> Move -> [Pick]
picking pid move = case move of
  Acted action -> [acting pid action]
  Attacked declared -> [attacking pid declared]
  Blocked declared -> [blocking pid declared]
  Aimed action line -> acting pid action : fmap (stepping pid) (NonEmpty.toList line)

-- | A part of the searched option a playout gives a prompt: its answer to
-- each prompt.
newtype Pick = MkPick (forall r. Prompt.Prompt r -> Fit r)

-- | What a pick makes of a prompt.
data Fit r
  = -- | It answers it.
    Fits r
  | -- | It waits for a later prompt.
    Waits
  | -- | It answers no prompt now: this one is answered as if it were not
    -- there.
    Lapses

-- | What a playout has left of the searched option, and what it is paying.
data Script = MkScript
  { -- | Its answers to the prompts ahead, in order.
    answersLeft :: [Pick],
    -- | The payments of mana under way ('Payment.debtsAt').
    owing :: [Payment.Debt]
  }

-- | The option made by these picks, none answered.
scripted :: [Pick] -> Script
scripted picked = MkScript {answersLeft = picked, owing = []}

-- | The prompt answered by the first of the script's picks, past each that
-- 'Lapses' there, where it 'Fits', else as the search bot pays where it asks
-- its player to pay mana ('Payment.paymentAnswer'), else by `seats`; the script
-- left, less the picks that lapsed and that one where it does not 'Waits'.
-- Parun.SearchChoicesSpec's Fearless Swashbuckler is the proof.
answering :: (Monad m) => Answerer.Answerer (Asked.Asked GameState.GameState) (Game.Play m) -> Script -> Asked.Asked GameState.GameState r -> Game.Play m (r, Script)
answering seats script asked =
  let prompt = Asked.prompt asked
      owed = Payment.debtsAt prompt (Asked.game asked) (owing script)
      unpicked = do
        answer <- maybe (Answerer.unwrap seats asked) pure (Payment.paymentAnswer owed prompt (Asked.game asked))
        pure (answer, script {owing = Payment.answeredTo prompt answer (Asked.game asked) owed})
   in case answersLeft script of
        MkPick pick : rest -> case pick prompt of
          Fits answer -> pure (answer, script {answersLeft = rest})
          Waits -> unpicked
          Lapses -> answering seats script {answersLeft = rest} asked
        [] -> unpicked

-- | The script left once a prompt the tree holds is answered: less each pick
-- before the first that 'Waits' there, nothing being paid.
lapsing :: Script -> Prompt.Prompt r -> Script
lapsing script prompt = scripted (dropWhile (\(MkPick pick) -> case pick prompt of Waits -> False; _ -> True) (answersLeft script))

-- | `pid`'s priority decision answered `action`.
acting :: PlayerId.PlayerId -> Action.Action -> Pick
acting pid action = MkPick $ \prompt -> case prompt of
  Prompt.ChooseAction _ holder _ | holder == pid -> Fits action
  _ -> Waits

-- | `pid`'s declaration of attackers answered `declared`: the part `pid`
-- decides, where the team's one declaration is cut in parts (CR 805.10b,
-- Combat.declarationParts).
attacking :: PlayerId.PlayerId -> [ObjectId.ObjectId] -> Pick
attacking pid declared = MkPick $ \prompt -> case prompt of
  Prompt.DeclareAttackers decider declarer _ | declarer == pid && Decider.unwrap decider == pid -> Fits declared
  _ -> Waits

-- | `pid`'s declaration of blockers answered `declared`: the part `pid`
-- decides, where the team's one declaration is cut in parts (CR 805.10d,
-- Combat.declarationParts).
blocking :: PlayerId.PlayerId -> Map.Map ObjectId.ObjectId (Set.Set ObjectId.ObjectId) -> Pick
blocking pid declared = MkPick $ \prompt -> case prompt of
  Prompt.DeclareBlockers decider declarer _ _ | declarer == pid && Decider.unwrap decider == pid -> Fits declared
  _ -> Waits

-- | `pid`'s next prompt a line answers ('Aim.lined') answered by the step where
-- it may, lapsing there otherwise or at `pid`'s next priority decision.
stepping :: PlayerId.PlayerId -> Step.Step -> Pick
stepping pid step = MkPick $ \prompt -> case Aim.lined prompt of
  Just (_, chooser, Aim.MkLined _ answers) | chooser == pid -> maybe Lapses Fits (answers step)
  _ -> case prompt of
    Prompt.ChooseAction _ holder _ | holder == pid -> Lapses
    _ -> Waits

-- | The prompts a playout has left once it answers this one: a concession
-- (CR 104.3a), which every playout declines, costs none. A priority decision
-- follows it and costs one, so a playout still ends.
counting :: Prompt.Prompt r -> Natural.Type.Natural -> Natural.Type.Natural
counting prompt left = case prompt of
  Prompt.Concede _ -> left
  _ -> left - 1

-- | One playout for `pid` from a world at a decision, `restart` asking it again
-- and the `picked` answering the prompts they fit ('answering'), every seat
-- paying mana as the search bot does and answered by the budget's
-- 'Playout.Playout' otherwise, scored 'Evaluation.won' a win, minus it a loss,
-- 0 a draw; a playout cut off once it begins `SearchBudget.turns` turns after
-- the decision's, or after `SearchBudget.prompts` prompts ('counting'), is
-- scored by 'Evaluation.cut' at the prompt it stopped at.
rollout :: forall m. (Monad m) => Registry.Registry m -> SearchBudget.SearchBudget -> Weights.Weights -> Game.Play m () -> Game.Type.Game Result.Result -> PlayerId.PlayerId -> [Pick] -> GameState.GameState -> Game.Play m Integer
rollout registry budget weights breathe restart pid picked world =
  let seats = Game.consulting registry (Map.fromList (fmap (\seat -> (seat, Policy.policyOf registry budget)) (Map.keys (GameState.players world))))
      final = TurnRegisters.turnNumber (GameState.turn world) + SearchBudget.turns budget
      go :: Natural.Type.Natural -> Script -> Program.Program (Asked.Asked GameState.GameState) (Result.Result, GameState.GameState) -> Game.Play m Integer
      go left script program =
        breathe >> case program of
          Program.Return (result, _) -> pure (Evaluation.score pid result)
          Program.Then asked _ k
            | left == 0 || TurnRegisters.turnNumber (GameState.turn (Asked.game asked)) > final -> pure (Evaluation.cut weights pid (Asked.game asked))
            | otherwise -> answering seats script asked >>= \(answer, rest) -> go (counting (Asked.prompt asked) left) rest (k answer)
   in go (SearchBudget.prompts budget) (scripted picked) (State.runStateT restart world)
