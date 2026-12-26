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
import qualified Data.Set as Set
import qualified Data.Traversable as Traversable
import qualified Numeric.Natural as Natural.Type
import qualified Parun.Engine.Coin as Coin
import qualified Parun.Engine.Decide as Decide
import qualified Parun.Engine.Dice as Dice
import qualified Parun.Engine.Event.Record as Record
import qualified Parun.Engine.Game as Game
import qualified Parun.Engine.Replacement as Replacement
import qualified Parun.Engine.Throwing as Throwing
import qualified Parun.Extra.Natural as Natural
import qualified Parun.Types.CoinFace as CoinFace
import qualified Parun.Types.CoinFlipped as CoinFlipped
import qualified Parun.Types.Game as Game.Type
import qualified Parun.Types.GameEvent as GameEvent
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.LandedThrow as LandedThrow
import qualified Parun.Types.OptionalDecision as OptionalDecision
import qualified Parun.Types.PlayerAction as PlayerAction
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.Prompt as Prompt
import qualified Parun.Types.Recipient as Recipient
import qualified Parun.Types.ReplacementCandidate as ReplacementCandidate
import qualified Parun.Types.StatedFlip as StatedFlip
import qualified Parun.Types.Throw as Throw
import qualified Parun.Types.ThrowResult as ThrowResult
import qualified Parun.Types.ThrownBeside as ThrownBeside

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

-- CR 705.1 for flips CR 614's loop has settled, made at once by one player --
-- `proposeFlips`' coins of one instruction, and `proposeDiceRoll`'s for a roll
-- Pokey replaced -- each with the face its flipper called, where the
-- instruction is CR 705.2's win/lose kind. Every flip's every coin lands, one is
-- kept per unit (Krark's Thumb's "ignore one"), CR 705.3's statements are
-- applied, and CR 706.6's lowest units dropped where the coins stand for dice
-- (Pixie Guide's ignore, carried across by Pokey), a coin being low on tails.
-- Answers each coin kept, flip by flip: its face, whether a statement wins it,
-- and CR 705.1's event, which the caller records -- at once, or with the die a
-- coin stood in for a reroll of, since CR 706.6 may yet ignore that die
-- (Parun.Engine.Resolve.Effect.throwSettled's `recordRerolls`).
--
-- In two steps: the outer makes the calls, the inner lands the coins and
-- leaves the rest to Parun.Engine.Throwing, beside whatever is thrown at the
-- same time (CR 608.2f).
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
-- already called keeps that call; an uncalled one records no outcome, unless a
-- statement wins it.
--
-- A dropped unit's coin records nothing: CR 706.6's ignored roll "is considered
-- to have never happened", and the coin stands for that roll.
--
-- The coins, once every coin has landed, are open to Goblin Bookie's "reflip
-- any coin" (`reflip`, Parun.Engine.Resolve.Effect.reflipWindow): the coin at the
-- place it answers is flipped again, its first face discarded, and the window
-- opens again over the faces then showing, until it answers none -- all before
-- Krark's Thumb's ignore is chosen, whose ruling has every simultaneous flip
-- known first. It is offered the places of the coins told apart: a coin is not
-- one where an earlier coin shows its face under the same call, in a unit and a
-- flip showing the same, reflipping either leaving the same flips, `keepCoin`'s
-- posture; the scenario
-- coin/cr-705-1-goblin-bookie-is-asked-once-over-krark-s-thumb-s-coins-showing-the-same-face
-- proves it. Each flip is beside its member, the object or player it is for
-- (Rakdos, the Showstopper's creatures): two members' flips are always told
-- apart, and every question over the coins names whose each is (CR 608.2d).
-- docs/decisions/what-goblin-bookies-reflip-is.md, says why a reflip is
-- neither a new flip nor called again.
flipSettled :: (PlayerId.PlayerId -> NonEmpty.NonEmpty (Maybe Recipient.Recipient, CoinFace.CoinFace) -> [Natural.Type.Natural] -> Game.Type.Game (Maybe Natural.Type.Natural)) -> PlayerId.PlayerId -> [StatedFlip.StatedFlip] -> [(Maybe Recipient.Recipient, Throw.Throw, Maybe CoinFace.CoinFace)] -> Game.Type.Game (Game.Type.Game (LandedThrow.LandedThrow [[(CoinFace.CoinFace, Bool, GameEvent.GameEvent)]]))
flipSettled reflip flipper stated flips = do
  called <- Traversable.for flips $ \(member, settled, call) -> do
    units <- Traversable.for (Foldable.toList (Throw.units settled)) $ \coins -> do
      call' <- case call of
        Nothing | Throw.instead settled -> fmap Just (Throwing.throwingFor member (callCoin flipper))
        _ -> pure call
      pure (coins, call')
    pure ((member, Throw.ignored settled), units)
  pure $ do
    landed <- traverse (traverse (traverse (\(coins, call) -> fmap ((,) call) (Monad.replicateM (Natural.toIntSaturating coins) (Game.ask Prompt.FlipCoin))))) called
    pure (landedCoins reflip flipper stated landed)

-- | CR 705.1: the one PlayerAction.FlipCoin of the coins these events record,
-- all flipped at once by one player; Nothing where no coin was flipped.
flipAct :: GameState.GameState -> [GameEvent.GameEvent] -> Maybe GameEvent.GameEvent
flipAct gs events = Maybe.listToMaybe $ do
  GameEvent.CoinFlipped flipped <- events
  pure (Record.actEvent gs PlayerAction.FlipCoin (CoinFlipped.flipper flipped))

-- | CR 705.2's call. The decider is read as the call is made, so CR 724.1's
-- control is read then.
callCoin :: PlayerId.PlayerId -> Game.Type.Game CoinFace.CoinFace
callCoin flipper = do
  gs <- State.get
  Game.choose (Prompt.CallCoin (Decide.deciderFor flipper gs) flipper)

-- | `flipSettled`'s coins once they have landed: each flip's member, CR 706.6
-- ignore and units, each unit its call and its coins' faces.
landedCoins :: (PlayerId.PlayerId -> NonEmpty.NonEmpty (Maybe Recipient.Recipient, CoinFace.CoinFace) -> [Natural.Type.Natural] -> Game.Type.Game (Maybe Natural.Type.Natural)) -> PlayerId.PlayerId -> [StatedFlip.StatedFlip] -> [((Maybe Recipient.Recipient, Natural.Type.Natural), [(Maybe CoinFace.CoinFace, [CoinFace.CoinFace])])] -> LandedThrow.LandedThrow [[(CoinFace.CoinFace, Bool, GameEvent.GameEvent)]]
landedCoins reflip flipper stated flips =
  let shown = ThrownBeside.MkThrownBeside flipper . fmap (fmap ThrowResult.CoinCameUp)
      -- Each coin beside everything a card can tell it by.
      coins = do
        ((member, ignored), units) <- flips
        let alike = List.sort (fmap (fmap List.sort) units)
        (call, faces) <- units
        face <- faces
        pure ((member, face), (member, ignored, alike, call, List.sort faces, face))
      firstOfEach seen numbered = case numbered of
        [] -> []
        (place, coin) : rest
          | Set.member coin seen -> firstOfEach seen rest
          | otherwise -> place : firstOfEach (Set.insert coin seen) rest
      places = firstOfEach Set.empty (zip [0 :: Natural.Type.Natural ..] (fmap snd coins))
      -- The flips with the coin at this place showing this face.
      reflipped place face =
        let numberUnit at (call, faces) = fmap ((,) call) (Traversable.mapAccumL (\at' old -> (at' + 1, if at' == place then face else old)) at faces)
            numberFlip at (about, units) = fmap ((,) about) (Traversable.mapAccumL numberUnit at units)
         in snd (Traversable.mapAccumL numberFlip (0 :: Natural.Type.Natural) flips)
      wins = Foldable.any StatedFlip.wins stated
      flipped won = GameEvent.CoinFlipped CoinFlipped.MkCoinFlipped {CoinFlipped.flipper = flipper, CoinFlipped.won = won}
      -- CR 705.2's win or loss where a call was made; otherwise its first
      -- sentence, no outcome, save CR 705.3's stated win.
      outcome (call, face) = (face, maybe (if wins then Just True else Nothing) (\called -> Just (wins || face == called)) call)
      -- Every unit of every flip, which is what the flipper keeps one coin of.
      thrown = do
        ((member, _), units) <- flips
        (_, faces) <- units
        pure (member, faces)
      keeping place units = case units of
        [] -> pure []
        (call, faces) : rest -> do
          face <- keepCoin flipper thrown place faces
          fmap ((call, Maybe.fromMaybe face (Coin.statedFace stated)) :) (keeping (place + 1) rest)
      keepingFlips place held = case held of
        [] -> pure []
        ((member, ignored), units) : rest -> do
          kept <- keeping place units
          -- Two coins tied for the lowest can be a won flip and a lost one, so
          -- CR 706.6's "the player chooses" is asked of them
          -- (Dice.ignoreLowest), each shown with its flip's event.
          survivors <- Throwing.throwingFor member $ Dice.ignoreLowest flipper (toInteger . resultOfFace . fst) snd (\(face, won) -> (resultOfFace face, flipper, [flipped won], [])) ignored (fmap outcome kept)
          fmap ((member, survivors) :) (keepingFlips (place + List.genericLength units) rest)
   in LandedThrow.MkLandedThrow
        { LandedThrow.showing = shown (fmap fst coins),
          LandedThrow.offers = do
            again <- maybe (pure Nothing) (\faces -> reflip flipper faces places) (NonEmpty.nonEmpty (fmap fst coins))
            case again of
              Nothing -> pure (False, landedCoins reflip flipper stated flips)
              Just place -> do
                face <- Game.ask Prompt.FlipCoin
                (_, settled) <- LandedThrow.offers (landedCoins reflip flipper stated (reflipped place face))
                pure (True, settled),
          LandedThrow.keep = do
            survivors <- keepingFlips (0 :: Natural.Type.Natural) flips
            let showing' = shown (Foldable.concatMap (\(member, kept) -> fmap ((,) member . fst) kept) survivors)
            pure (showing', pure (showing', fmap (fmap (\(face, won) -> (face, wins, flipped won)) . snd) survivors))
        }

-- The face kept of one unit's coins (Krark's Thumb's "ignore one"), the one at
-- this place among everything its flipper threw at once, each beside its member.
keepCoin :: PlayerId.PlayerId -> [(Maybe Recipient.Recipient, [CoinFace.CoinFace])] -> Natural.Type.Natural -> [CoinFace.CoinFace] -> Game.Type.Game CoinFace.CoinFace
keepCoin flipper thrown place faces =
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
      Game.choose (Prompt.ChooseCoinResult (Decide.deciderFor flipper gs) flipper (first :| rest) thrown place)
