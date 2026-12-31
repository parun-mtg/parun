{-# LANGUAGE GADTs #-}
{-# LANGUAGE Safe #-}

-- | The lines of answers the search bot (Parun.Play.Search) searches beside a
-- priority action, its announcements and targets among them, and the one it
-- keeps for the prompts ahead.
module Parun.Play.Search.Aim where

import qualified Control.Monad.Trans.State.Strict as State
import qualified Data.Foldable as Foldable
import qualified Data.List as List
import qualified Data.List.NonEmpty as NonEmpty
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Set as Set
import qualified Numeric.Natural as Natural.Type
import qualified Parun.Engine.Engine as Engine
import qualified Parun.Engine.Modal as Engine.Modal
import qualified Parun.Extra.Natural as Natural
import qualified Parun.Play.Game as Game
import qualified Parun.Play.Search.Choices as Choices
import qualified Parun.Play.Search.Payment as Payment
import qualified Parun.Play.Search.Step as Step
import qualified Parun.Types.Action as Action
import qualified Parun.Types.Asked as Asked
import qualified Parun.Types.BuybackDecision as BuybackDecision
import qualified Parun.Types.Concession as Concession
import qualified Parun.Types.Decider as Decider
import qualified Parun.Types.EntwineDecision as EntwineDecision
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.KickerDecision as KickerDecision
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.Program as Program
import qualified Parun.Types.Prompt as Prompt
import qualified Parun.Types.Recipient as Recipient
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.TargetCount as TargetCount
import qualified Parun.Types.XDecision as XDecision

-- | The search bot's last priority action and its line, kept for the prompts
-- that action leads to.
data Aiming = MkAiming
  { -- | The game at that priority decision, where a prompt the line has no
    -- answer for is searched from ('onward').
    decisionGame :: GameState.GameState,
    -- | The action taken.
    decisionAction :: Action.Action,
    -- | The steps of its line that answered a prompt, in order.
    stepsAnswered :: [Step.Step],
    -- | The steps of its line kept for the prompts ahead, in order.
    stepsAhead :: [Step.Step]
  }
  deriving (Eq, Show)

-- | What the search bot keeps for the prompts its last priority action leads
-- to.
data Kept = MkKept
  { -- | That action and its line, if any.
    aiming :: Maybe Aiming,
    -- | The payments of mana its seat has under way ('Payment.debtsAt').
    debts :: [Payment.Debt]
  }
  deriving (Eq, Show)

-- | Keeping nothing.
nothingKept :: Kept
nothingKept = MkKept {aiming = Nothing, debts = []}

-- | Where the search bot keeps its 'Kept'.
data Aim m = MkAim
  { held :: Game.Play m Kept,
    hold :: Kept -> Game.Play m ()
  }

-- | Keeping nothing: every prompt past a priority action the playout policy's.
unkept :: (Monad m) => Aim m
unkept = MkAim {held = pure nothingKept, hold = const (pure ())}

-- | What `pid` keeps among every seat's, read by `kept` and changed through
-- `keep`.
keptBy :: (Monad m) => m (Map.Map PlayerId.PlayerId Kept) -> ((Map.Map PlayerId.PlayerId Kept -> Map.Map PlayerId.PlayerId Kept) -> m ()) -> PlayerId.PlayerId -> Aim m
keptBy kept keep pid = MkAim {held = Game.underneath (fmap (Map.findWithDefault nothingKept pid) kept), hold = Game.underneath . keep . Map.insert pid}

-- | `pid`'s priority action searched: beside each 'Step.Line' it leads to in
-- `world` ('deepest'), where there are two or more, else alone; no line, and
-- so not the action where every one is, that 'Choices.squanders' a card.
aimed :: PlayerId.PlayerId -> GameState.GameState -> Action.Action -> [(Action.Action, Maybe Step.Line)]
aimed pid world action =
  let sound = filter (not . Choices.squanders pid world action . NonEmpty.toList)
   in case deepest False (\through -> linesAfter through [] pid action world) of
        [] -> [(action, Nothing)]
        [only] -> (action, Nothing) <$ sound [only]
        several -> fmap ((,) action . Just) (sound several)

-- | The lines `pid` searches past the steps an aiming answered, from a world at
-- its priority decision ('deepest'), less each that 'Choices.squanders' a card:
-- a prompt its line kept no answer for searched beside each of these whose
-- first step answers it.
onward :: PlayerId.PlayerId -> Aiming -> GameState.GameState -> [Step.Line]
onward pid at world = filter (\line -> not (Choices.squanders pid world (decisionAction at) (stepsAnswered at <> NonEmpty.toList line))) $ deepest True (\through -> linesAfter through (stepsAnswered at) pid (decisionAction at) world)

-- | The nonempty lines `enumerate` gives through the most steps (Nothing
-- for every step) that keep them to 'Choices.widest', or through one step past
-- that where `oneStep`, however many, else none. A step deeper never gives
-- fewer lines, so too many through one step is answered before enumerating
-- every step, which plays each line on through its payments.
deepest :: Bool -> (Maybe Natural.Type.Natural -> [[Step.Step]]) -> [Step.Line]
deepest oneStep enumerate =
  let within enumerated = case Maybe.mapMaybe NonEmpty.nonEmpty (take (Choices.widest + 1) enumerated) of
        found | Foldable.length found <= Choices.widest -> Just found
        _ -> Nothing
      firstStep = enumerate (Just 1)
      deeper through found = maybe found (deeper (through + 1)) (within (enumerate (Just through)))
   in case within firstStep of
        Nothing -> if oneStep then Maybe.mapMaybe NonEmpty.nonEmpty firstStep else []
        Just found -> Maybe.fromMaybe (deeper 2 found) (within (enumerate Nothing))

-- | Every line of answers `pid` gives once taking `action` at the priority
-- decision restarted in `world` (Engine.resumePriority), a spell's or an
-- ability's (CR 601.2b, 601.2c, 602.2b, 603.3d), past the `forcing` steps, each
-- answering the first prompt it fits where one before it lapses
-- ('Rollout.stepping'): each answer to each prompt 'lined' offers that `pid`
-- decides for themselves, each payment of theirs answered as
-- 'Payment.paymentAnswer' answers it knowing no cost, every concession prompt
-- answered Continues, a line ending after `through` steps, where given, or at
-- any other prompt, a prompt offering none ending it there. An ability
-- activated 'Choices.again' is given no X of 0.
linesAfter :: Maybe Natural.Type.Natural -> [Step.Step] -> PlayerId.PlayerId -> Action.Action -> GameState.GameState -> [[Step.Step]]
linesAfter through forcing pid action world =
  let go :: Bool -> [Step.Step] -> Maybe Natural.Type.Natural -> [Step.Step] -> Program.Program (Asked.Asked GameState.GameState) a -> [[Step.Step]]
      go acted forced left taken program = case program of
        Program.Then asked _ k -> case Asked.prompt asked of
          Prompt.Concede _ -> go acted forced left taken (k Concession.Continues)
          Prompt.ChooseAction _ holder _ | holder == pid && not acted -> go True forced left taken (k action)
          prompt
            | acted,
              Just (decider, chooser, MkLined _ fits) <- lined prompt,
              chooser == pid && Decider.unwrap decider == pid,
              Just (_, answer, rest) <- firstFitting fits forced ->
                go acted rest left taken (k answer)
            | acted,
              Just (decider, chooser, MkLined every _) <- lined prompt,
              chooser == pid && Decider.unwrap decider == pid,
              offers@(_ : _) <- filter (not . free . fst) every ->
                let after = fmap (\x -> Natural.minusSaturating x 1) left
                 in if after == Just 0
                      then fmap (\(step, _) -> reverse (step : taken)) offers
                      else foldMap (\(step, answer) -> go acted [] after (step : taken) (k answer)) offers
            | acted,
              Payment.paymentPayer prompt == Just pid,
              Just answer <- Payment.paymentAnswer (Payment.debtsAt prompt (Asked.game asked) []) prompt (Asked.game asked) ->
                go acted forced left taken (k answer)
          _ -> [reverse taken]
        Program.Return _ -> [reverse taken]
      free step = case step of
        Step.Valued _ 0 -> Choices.again world action
        _ -> False
   in go False forcing through [] (State.runStateT Engine.resumePriority world)

-- | How a line answers a prompt: every answer it may give, as the random bot
-- gives them (Bot.bot), each beside its step; and the answer a kept step gives
-- it, where the step may.
data Lined r = MkLined [(Step.Step, r)] (Step.Step -> Maybe r)

-- | The prompt's decider, chooser and how a line answers it, where a line
-- does: a modal choice (Engine.Modal.selections), a cost to cast for, an
-- optional additional cost's times paid, whether an entwine or a buyback cost
-- is paid, the cards spliced in each order, a variable's value (CR 601.2b),
-- an announcement of numbers of targets ('announcements', 'announcing'), a
-- choice of targets ('aims', 'fitting'; CR 601.2c, 603.3d) and the player
-- asked to assist, if any (CR 601.2g, 702.132a).
lined :: Prompt.Prompt r -> Maybe (Decider.Decider, PlayerId.PlayerId, Lined r)
lined prompt = case prompt of
  Prompt.ChooseModes decider chooser _ legal selection ->
    let picks = Engine.Modal.selections legal selection
     in Just (decider, chooser, MkLined (fmap (\modes -> (Step.Moded modes, modes)) picks) (\step -> case step of Step.Moded modes | Foldable.elem modes picks -> Just modes; _ -> Nothing))
  Prompt.ChooseKicker decider chooser _ keyword which limit ->
    let paid = fmap KickerDecision.Pays [0 .. Maybe.fromMaybe 1 limit]
     in Just (decider, chooser, MkLined (fmap (\times -> (Step.Kicked keyword which times, times)) paid) (\step -> case step of Step.Kicked k i (KickerDecision.Pays times) | k == keyword && i == which && maybe True (times <=) limit -> Just (KickerDecision.Pays times); _ -> Nothing))
  Prompt.ChooseEntwine decider chooser _ _ ->
    let decisions = [EntwineDecision.Declines, EntwineDecision.Entwines]
     in Just (decider, chooser, MkLined (fmap (\decision -> (Step.Entwined decision, decision)) decisions) (\step -> case step of Step.Entwined decision | Foldable.elem decision decisions -> Just decision; _ -> Nothing))
  Prompt.ChooseBuyback decider chooser _ _ ->
    let decisions = [BuybackDecision.Declines, BuybackDecision.BuysBack]
     in Just (decider, chooser, MkLined (fmap (\decision -> (Step.BoughtBack decision, decision)) decisions) (\step -> case step of Step.BoughtBack decision | Foldable.elem decision decisions -> Just decision; _ -> Nothing))
  Prompt.ChooseSplice decider chooser _ offers ->
    let spliced = Foldable.concatMap List.permutations (List.subsequences (fmap fst offers))
     in Just (decider, chooser, MkLined (fmap (\cards -> (Step.Spliced cards, cards)) spliced) (\step -> case step of Step.Spliced cards | Foldable.elem cards spliced -> Just cards; _ -> Nothing))
  Prompt.ChooseAssistant decider chooser _ candidates ->
    let asked = Nothing : fmap Just (NonEmpty.toList candidates)
     in Just (decider, chooser, MkLined (fmap (\assistant -> (Step.Assisted assistant, assistant)) asked) (\step -> case step of Step.Assisted assistant | Foldable.elem assistant asked -> Just assistant; _ -> Nothing))
  Prompt.ChooseCost decider chooser _ candidates _ _ ->
    Just (decider, chooser, MkLined (fmap (\candidate -> (Step.Costed candidate, candidate)) candidates) (\step -> case step of Step.Costed candidate | Foldable.elem candidate candidates -> Just candidate; _ -> Nothing))
  Prompt.ChooseX decider chooser _ slot least greatest ->
    Just (decider, chooser, MkLined (fmap (\value -> (Step.Valued slot value, XDecision.Announces value)) [least .. Maybe.fromMaybe (least + 9) greatest]) (\step -> case step of Step.Valued named value | named == slot && least <= value && Foldable.all (value <=) greatest -> Just (XDecision.Announces value); _ -> Nothing))
  Prompt.AnnounceTargets decider chooser _ offers ->
    Just (decider, chooser, MkLined (fmap (\counts -> (Step.Announced counts, counts)) (announcements offers)) (\step -> case step of Step.Announced counts | announcing offers counts -> Just counts; _ -> Nothing))
  Prompt.ChooseTargets decider chooser _ offered ->
    Just (decider, chooser, MkLined (fmap (\targets -> (Step.Targeted targets, targets)) (aims offered)) (\step -> case step of Step.Targeted targets | fitting offered targets -> Just targets; _ -> Nothing))
  _ -> Nothing

-- | The first of the steps that answers a prompt as `fits` says, its answer
-- and the steps after it, every one before it lapsing ('Rollout.stepping').
firstFitting :: (Step.Step -> Maybe r) -> [Step.Step] -> Maybe (Step.Step, r, [Step.Step])
firstFitting fits steps = case steps of
  step : rest | Just answer <- fits step -> Just (step, answer, rest)
  _ : rest -> firstFitting fits rest
  [] -> Nothing

-- | Every announcement of these slots' numbers of targets, each slot's from
-- its least through what its legal recipients allow (TargetCount.ceilingOn),
-- as the random bot announces them (Bot.bot).
announcements :: Map.Map SlotName.SlotName (TargetCount.TargetCount, Set.Set Recipient.Recipient) -> [Map.Map SlotName.SlotName Natural.Type.Natural]
announcements = traverse (\(count, legal) -> [TargetCount.least count .. TargetCount.ceilingOn (Natural.length legal) count])

-- | Whether a kept announcement may answer an announcement of numbers of
-- targets: each slot it offers given a number in its range, and no other.
announcing :: Map.Map SlotName.SlotName (TargetCount.TargetCount, Set.Set Recipient.Recipient) -> Map.Map SlotName.SlotName Natural.Type.Natural -> Bool
announcing offers counts =
  Map.keysSet offers == Map.keysSet counts
    && Foldable.and (Map.intersectionWith (\(count, legal) n -> TargetCount.least count <= n && n <= TargetCount.ceilingOn (Natural.length legal) count) offers counts)

-- | Every choice of targets for these slots, each slot its count of its legal
-- recipients or all of them where it is offered fewer, as the random bot
-- takes them (Bot.bot). The engine judges each (CR 601.2e).
aims :: Map.Map SlotName.SlotName (Natural.Type.Natural, Set.Set Recipient.Recipient) -> [Step.Targets]
aims = traverse (\(count, legal) -> fmap Set.fromList (combinations count (Set.toList legal)))

-- | Every choice of `count` of the items in order, or of all of them where
-- there are fewer.
combinations :: Natural.Type.Natural -> [a] -> [[a]]
combinations count items
  | count == 0 = [[]]
  | Natural.length items <= count = [items]
  | otherwise = case items of
      [] -> [[]]
      item : rest -> fmap (item :) (combinations (count - 1) rest) <> combinations count rest

-- | Whether targets kept may answer a choice of targets: each slot it offers
-- given its count of its legal recipients, or all of them where it offers
-- fewer, and no other slot.
fitting :: Map.Map SlotName.SlotName (Natural.Type.Natural, Set.Set Recipient.Recipient) -> Step.Targets -> Bool
fitting offered chosen =
  Map.keysSet offered == Map.keysSet chosen
    && Foldable.and (Map.intersectionWith (\(count, legal) taken -> Set.isSubsetOf taken legal && Natural.length taken == min count (Natural.length legal)) offered chosen)
