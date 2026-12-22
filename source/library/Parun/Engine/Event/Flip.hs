{-# LANGUAGE Safe #-}

-- Coin results kept, ignored or substituted (CR 705) and their faces.
module Parun.Engine.Event.Flip where

import qualified Control.Monad as Monad
import qualified Control.Monad.Trans.State.Strict as State
import qualified Data.Containers.ListUtils as ListUtils
import qualified Data.Foldable as Foldable
import qualified Data.List as List
import Data.List.NonEmpty (NonEmpty ((:|)))
import qualified Data.List.NonEmpty as NonEmpty
import qualified Data.Maybe as Maybe
import qualified Data.Traversable as Traversable
import qualified Numeric.Natural as Natural.Type
import qualified Parun.Engine.Coin as Coin
import qualified Parun.Engine.Decide as Decide
import qualified Parun.Engine.Dice as Dice
import qualified Parun.Engine.Game as Game
import qualified Parun.Engine.Replacement as Replacement
import qualified Parun.Extra.Natural as Natural
import qualified Parun.Types.CoinFace as CoinFace
import qualified Parun.Types.CoinFlipped as CoinFlipped
import qualified Parun.Types.Game as Game.Type
import qualified Parun.Types.GameEvent as GameEvent
import qualified Parun.Types.OptionalDecision as OptionalDecision
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.Prompt as Prompt
import qualified Parun.Types.ReplacementCandidate as ReplacementCandidate
import qualified Parun.Types.StatedFlip as StatedFlip
import qualified Parun.Types.Throw as Throw

-- Pokey, the Scallywagg's "1-10 is tails and 11-20 is heads", read off the one
-- roll its d20 kept (CR 706.6 drops Pixie Guide's extra). Nothing for no result
-- at all, or more than one.
faceOfRoll :: [Natural.Type.Natural] -> Maybe CoinFace.CoinFace
faceOfRoll results = case results of
  [result] -> faceOfResult result
  _ -> Nothing

-- `faceOfRoll` for one die. Nothing for any number past Pokey's 1-20, which a
-- modifier can carry the result to.
faceOfResult :: Natural.Type.Natural -> Maybe CoinFace.CoinFace
faceOfResult result
  | result >= 1 && result <= 10 = Just CoinFace.Tails
  | result >= 11 && result <= 20 = Just CoinFace.Heads
  | otherwise = Nothing

-- Pokey's "tails is 1 and heads is 20": the number a coin flipped instead of a
-- d20 stands for.
resultOfFace :: CoinFace.CoinFace -> Natural.Type.Natural
resultOfFace face = case face of
  CoinFace.Tails -> 1
  CoinFace.Heads -> 20

-- Pokey, the Scallywagg's and Retriever Phoenix's "you may" (CR 614.1a), asked
-- of the row's controller, whose flip, roll or learn its "you" watches; spent
-- under CR 614.5 when taken. With no controller nobody is asked and the row is
-- not applied, ZoneChangeR's optional posture.
substitutes :: ReplacementCandidate.ReplacementCandidate -> Game.Type.Game Bool
substitutes candidate = case ReplacementCandidate.controller candidate of
  Nothing -> pure False
  Just pid -> do
    gs <- State.get
    answer <- Game.choose (Prompt.ChooseSubstitute (Decide.deciderFor pid gs) pid (ReplacementCandidate.source candidate))
    let exercised = answer == OptionalDecision.Exercises
    Monad.when exercised (Replacement.consume (ReplacementCandidate.identity candidate))
    pure exercised

-- CR 705.1 for a flip CR 614's loop has settled -- `flipOneCoin`'s, and
-- `proposeDiceRoll`'s for a roll Pokey replaced: every unit's coins flipped,
-- one kept per unit (Krark's Thumb's "ignore one"), CR 705.3's statements
-- applied, and CR 706.6's lowest units dropped where the coins stand for dice
-- (Pixie Guide's ignore, carried across by Pokey), a coin being low on tails.
-- Answers each coin kept: its face, whether a statement wins it, and CR 705.1's
-- event, which the caller records -- at once, or with the die a coin stood in
-- for a reroll of, since CR 706.6 may yet ignore that die
-- (Parun.Engine.Resolve.Effect.throwSettled's `recordRerolls`).
--
-- The FACE of each coin goes through Game.ask and never Game.choose: nobody
-- decides how a coin lands. WHICH coin is kept goes through Game.choose, because
-- CR 614.1a's replacement does leave a decision. Every coin is flipped before
-- any is kept -- the Thumb's ruling, "you will know the results of all
-- simultaneous flips before choosing which to ignore".
--
-- The coins are flipped even when a statement will discard the result: rule 705.3
-- says to ignore the actual result, not to skip the flip, and an interpreter
-- replaying a transcript must be asked the same questions either way.
--
-- A coin standing for a die is CALLED, each before it is flipped, and won or
-- lost, CR 705.2's second kind, per Pokey's 2024-11-08 ruling: "after the roll,
-- the ability of Tavern Scoundrel would trigger". That holds even where the d20
-- itself stood for a flip that only reads its face. A flip the instruction
-- already called (`called`) keeps that call; an uncalled one records no
-- outcome, unless a statement wins it.
--
-- A dropped unit's coin records nothing: CR 706.6's ignored roll "is considered
-- to have never happened", and the coin stands for that roll.
--
-- The coins, once every coin of every unit has landed, are open to Goblin
-- Bookie's "reflip any coin" (`reflip`, Parun.Engine.Resolve.Effect.reflipWindow):
-- the coin at the place it answers is flipped again, its first face discarded,
-- and the window opens again over the faces then showing, until it answers
-- none -- all before Krark's Thumb's ignore is chosen, whose ruling has every
-- simultaneous flip known first. It is offered the places of the coins told
-- apart: a coin showing an earlier coin's face under the same call is not one,
-- reflipping either leaving the same flip, `keepCoin`'s posture; the scenario
-- coin/cr-705-1-goblin-bookie-is-asked-once-over-krark-s-thumb-s-coins-showing-the-same-face
-- proves it.
-- docs/decisions/what-goblin-bookies-reflip-is.md, says why a reflip is
-- neither a new flip nor called again.
settleCoins :: (PlayerId.PlayerId -> NonEmpty.NonEmpty CoinFace.CoinFace -> [Natural.Type.Natural] -> Game.Type.Game (Maybe Natural.Type.Natural)) -> PlayerId.PlayerId -> Throw.Throw -> Maybe CoinFace.CoinFace -> [StatedFlip.StatedFlip] -> Game.Type.Game [(CoinFace.CoinFace, Bool, GameEvent.GameEvent)]
settleCoins reflip flipper settled called stated = do
  landed <- Traversable.for (Foldable.toList (Throw.units settled)) $ \coins -> do
    call <- case called of
      Just face -> pure (Just face)
      Nothing
        | Throw.instead settled -> do
            gs <- State.get
            Just <$> Game.choose (Prompt.CallCoin (Decide.deciderFor flipper gs) flipper)
        | otherwise -> pure Nothing
    faces <- Monad.replicateM (Natural.toIntSaturating coins) (Game.ask Prompt.FlipCoin)
    pure (call, faces)
  let calls = Foldable.concatMap (\(call, faces) -> fmap (const call) faces) landed
      reflipping faces = do
        let coins = zip calls (NonEmpty.toList faces)
            places = fmap fst (filter (\(place, coin) -> Foldable.notElem coin (List.genericTake place coins)) (zip [0 :: Natural.Type.Natural ..] coins))
        again <- reflip flipper faces places
        case again of
          Nothing -> pure (NonEmpty.toList faces)
          Just place -> do
            face <- Game.ask Prompt.FlipCoin
            reflipping (NonEmpty.zipWith (\at old -> if at == place then face else old) (0 :| [1 ..]) faces)
  settledFaces <- maybe (pure []) reflipping (NonEmpty.nonEmpty (Foldable.concatMap snd landed))
  -- Each unit takes back its own coins, in order.
  let regroup faces units = case units of
        [] -> []
        (call, flippedFaces) : rest -> let (own, later) = List.splitAt (Foldable.length flippedFaces) faces in (call, own) : regroup later rest
      flips = regroup settledFaces landed
  kept <- Traversable.for flips $ \(call, faces) -> do
    face <- keepCoin flipper faces
    pure (call, Maybe.fromMaybe face (Coin.statedFace stated))
  let wins = Foldable.any StatedFlip.wins stated
      -- CR 705.2's win or loss where a call was made; otherwise its first
      -- sentence, no outcome, save CR 705.3's stated win.
      outcomes = do
        (call, face) <- kept
        let won = maybe (if wins then Just True else Nothing) (\face' -> Just (wins || face == face')) call
        pure (face, won)
  -- Two coins tied for the lowest can be a won flip and a lost one, so CR
  -- 706.6's "the player chooses" is asked of them (Dice.ignoreLowest), each
  -- shown with its flip's event.
  let flipped won = GameEvent.CoinFlipped CoinFlipped.MkCoinFlipped {CoinFlipped.flipper = flipper, CoinFlipped.won = won}
  survivors <- Dice.ignoreLowest flipper (toInteger . resultOfFace . fst) snd (\(face, won) -> (resultOfFace face, flipper, [flipped won], [])) (Throw.ignored settled) outcomes
  pure (fmap (\(face, won) -> (face, wins, flipped won)) survivors)

-- The face kept of one unit's coins (Krark's Thumb's "ignore one").
keepCoin :: PlayerId.PlayerId -> [CoinFace.CoinFace] -> Game.Type.Game CoinFace.CoinFace
keepCoin flipper faces =
  -- CR 705.1 designates exactly two sides, so the coins that came up carry at
  -- most two distinct answers and every face this prompt is raised with is one a
  -- coin actually landed on -- which is why the answer needs no filtering back
  -- against the candidates, where an object choice would.
  case ListUtils.nubOrd faces of
    -- Unreachable: a unit starts at one coin, and the same lint admits only a
    -- scaling that cannot reach zero (Multiply by one or more, AddMore of a
    -- non-negative literal). A row that did reach zero would be wrong here too:
    -- this asks rule 705.1's one coin anyway.
    [] -> Game.ask Prompt.FlipCoin
    -- One face is not a choice: with every coin agreeing, which one is ignored is
    -- indistinguishable, so where the rules leave nothing to ask, don't prompt.
    [face] -> pure face
    first : rest -> do
      gs <- State.get
      Game.choose (Prompt.ChooseCoinResult (Decide.deciderFor flipper gs) flipper (first :| rest))
