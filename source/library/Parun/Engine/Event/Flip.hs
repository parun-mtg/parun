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
-- roll its d20 kept (CR 706.6). Nothing for no result, or more than one.
faceOfRoll :: [Natural.Type.Natural] -> Maybe CoinFace.CoinFace
faceOfRoll results = case results of
  [result] -> faceOfResult result
  _ -> Nothing

-- `faceOfRoll` for one die. Nothing past 20, which a modifier can reach.
faceOfResult :: Natural.Type.Natural -> Maybe CoinFace.CoinFace
faceOfResult result
  | result >= 1 && result <= 10 = Just CoinFace.Tails
  | result >= 11 && result <= 20 = Just CoinFace.Heads
  | otherwise = Nothing

-- Pokey's "tails is 1 and heads is 20", for a coin flipped instead of a d20.
resultOfFace :: CoinFace.CoinFace -> Natural.Type.Natural
resultOfFace face = case face of
  CoinFace.Tails -> 1
  CoinFace.Heads -> 20

-- Pokey, the Scallywagg's and Retriever Phoenix's "you may" (CR 614.1a), asked
-- of the row's controller; spent under CR 614.5 when taken. With no controller
-- the row is not applied.
substitutes :: ReplacementCandidate.ReplacementCandidate -> Game.Type.Game Bool
substitutes candidate = case ReplacementCandidate.controller candidate of
  Nothing -> pure False
  Just pid -> do
    gs <- State.get
    answer <- Game.choose (Prompt.ChooseSubstitute (Decide.deciderFor pid gs) pid (ReplacementCandidate.source candidate))
    let exercised = answer == OptionalDecision.Exercises
    Monad.when exercised (Replacement.consume (ReplacementCandidate.identity candidate))
    pure exercised

-- CR 705.1 for flips CR 614's loop has settled, made at once by one player,
-- each with the face its flipper called, where the instruction is CR 705.2's
-- win/lose kind. Every flip's every coin lands, one is kept per unit (Krark's
-- Thumb), CR 705.3's statements are applied, and CR 706.6's lowest units
-- dropped where the coins stand for dice, a coin being low on tails. Answers
-- each coin kept, flip by flip: its face, whether a statement wins it, and CR
-- 705.1's event, which the caller records -- at once, or with the die a coin
-- stood in for a reroll of, since CR 706.6 may yet ignore that die. A dropped
-- unit's coin records nothing (CR 706.6).
--
-- In two steps: the outer makes the calls, the inner lands the coins and leaves
-- the rest to Parun.Engine.Throwing, beside whatever is thrown at the same time
-- (CR 608.2f).
--
-- The FACE of each coin goes through Game.ask and never Game.choose: nobody
-- decides how a coin lands. WHICH coin is kept goes through Game.choose. Every
-- coin is flipped before any is kept (the Thumb's ruling), and even when a
-- statement will discard the result (CR 705.3), so an interpreter replaying a
-- transcript is asked the same questions either way.
--
-- A coin standing for a die is CALLED before it is flipped, and won or lost (CR
-- 705.2; Pokey's 2024-11-08 ruling), even where the d20 itself stood for a flip
-- that only reads its face. A flip the instruction already called keeps that
-- call; an uncalled one records no outcome, unless a statement wins it.
--
-- `reflip` is Goblin Bookie's window, reopened over the faces then showing until
-- it answers none, all before Krark's Thumb's ignore is chosen. It is offered
-- only the coins told apart
-- (coin/cr-705-1-goblin-bookie-is-asked-once-over-krark-s-thumb-s-coins-showing-the-same-face)
--
-- Each flip is beside its member, the object or player it is for: two members'
-- flips are always told apart, and every question over the coins names whose each
-- is (CR 608.2d). docs/decisions/what-goblin-bookies-reflip-is.md says why a
-- reflip is neither a new flip nor called again.
flipSettled :: (PlayerId.PlayerId -> NonEmpty.NonEmpty (Maybe Recipient.Recipient, CoinFace.CoinFace) -> [Natural.Type.Natural] -> Game.Type.Game [Natural.Type.Natural]) -> PlayerId.PlayerId -> [StatedFlip.StatedFlip] -> [(Maybe Recipient.Recipient, Throw.Throw, Maybe CoinFace.CoinFace)] -> Game.Type.Game (Game.Type.Game (LandedThrow.LandedThrow [[(CoinFace.CoinFace, Bool, GameEvent.GameEvent)]]))
flipSettled reflip flipper stated flips = do
  called <- Traversable.for flips $ \(member, settled, call) -> do
    units <- Traversable.for (Foldable.toList (Throw.units settled)) $ \coins -> do
      call' <- case call of
        Nothing | Throw.instead settled -> fmap Just (Throwing.throwingFor member (callCoin flipper))
        _ -> pure call
      pure (coins, call')
    pure ((member, (Throw.ignored settled, Throw.ignoredAtWill settled)), units)
  pure $ do
    landed <- traverse (traverse (traverse (\(coins, call) -> fmap ((,) call) (Monad.replicateM (Natural.toIntSaturating coins) (Game.ask Prompt.FlipCoin))))) called
    pure (landedCoins reflip flipper stated landed)

-- | CR 705.1: the one PlayerAction.FlipCoin of the coins these events record;
-- Nothing where no coin was flipped.
flipAct :: GameState.GameState -> [GameEvent.GameEvent] -> Maybe GameEvent.GameEvent
flipAct gs events = Maybe.listToMaybe $ do
  GameEvent.CoinFlipped flipped <- events
  pure (Record.actEvent gs PlayerAction.FlipCoin (CoinFlipped.flipper flipped))

-- | CR 705.2's call, its decider read as the call is made (CR 724.1).
callCoin :: PlayerId.PlayerId -> Game.Type.Game CoinFace.CoinFace
callCoin flipper = do
  gs <- State.get
  Game.choose (Prompt.CallCoin (Decide.deciderFor flipper gs) flipper)

-- | `flipSettled`'s coins once they have landed: each flip's member, CR 706.6
-- ignore and units, each unit its call and its coins' faces.
landedCoins :: (PlayerId.PlayerId -> NonEmpty.NonEmpty (Maybe Recipient.Recipient, CoinFace.CoinFace) -> [Natural.Type.Natural] -> Game.Type.Game [Natural.Type.Natural]) -> PlayerId.PlayerId -> [StatedFlip.StatedFlip] -> [((Maybe Recipient.Recipient, (Natural.Type.Natural, [PlayerId.PlayerId])), [(Maybe CoinFace.CoinFace, [CoinFace.CoinFace])])] -> LandedThrow.LandedThrow [[(CoinFace.CoinFace, Bool, GameEvent.GameEvent)]]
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
      -- These flips with the coin at this place showing this face.
      reflipped held (place, face) =
        let numberUnit at (call, faces) = fmap ((,) call) (Traversable.mapAccumL (\at' old -> (at' + 1, if at' == place then face else old)) at faces)
            numberFlip at (about, units) = fmap ((,) about) (Traversable.mapAccumL numberUnit at units)
         in snd (Traversable.mapAccumL numberFlip (0 :: Natural.Type.Natural) held)
      wins = Foldable.any StatedFlip.wins stated
      flipped won = GameEvent.CoinFlipped CoinFlipped.MkCoinFlipped {CoinFlipped.flipper = flipper, CoinFlipped.won = won}
      -- CR 705.2's win or loss where a call was made; otherwise no outcome, save
      -- CR 705.3's stated win.
      outcome (call, face) = (face, maybe (if wins then Just True else Nothing) (\called -> Just (wins || face == called)) call)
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
        ((member, (ignored, atWill)), units) : rest -> do
          kept <- keeping place units
          -- Two coins tied for the lowest can be a won flip and a lost one, so
          -- CR 706.6's choice is asked, each shown with its flip's event. The
          -- at-will ignore may take any, so all are of one value there.
          let ignoring picker valueOf = Dice.ignoreLowest picker valueOf snd (\(face, won) -> (resultOfFace face, flipper, [flipped won], []))
          survivors <- Throwing.throwingFor member $ ignoring flipper (toInteger . resultOfFace . fst) ignored (fmap outcome kept) >>= \left -> Foldable.foldlM (\some picker -> ignoring picker (const 0) 1 some) left atWill
          fmap ((member, survivors) :) (keepingFlips (place + List.genericLength units) rest)
   in LandedThrow.MkLandedThrow
        { LandedThrow.showing = shown (fmap fst coins),
          LandedThrow.offers = do
            again <- maybe (pure []) (\faces -> reflip flipper faces places) (NonEmpty.nonEmpty (fmap fst coins))
            case again of
              [] -> pure (False, landedCoins reflip flipper stated flips)
              _ -> do
                faces <- Traversable.for again (\place -> fmap ((,) place) (Game.ask Prompt.FlipCoin))
                (_, settled) <- LandedThrow.offers (landedCoins reflip flipper stated (Foldable.foldl' reflipped flips faces))
                pure (True, settled),
          LandedThrow.keep = do
            survivors <- keepingFlips (0 :: Natural.Type.Natural) flips
            let showing' = shown (Foldable.concatMap (\(member, kept) -> fmap ((,) member . fst) kept) survivors)
            pure (showing', pure (showing', fmap (fmap (\(face, won) -> (face, wins, flipped won)) . snd) survivors))
        }

-- The face kept of one unit's coins (Krark's Thumb), the unit at this place
-- among everything its flipper threw at once, each beside its member.
keepCoin :: PlayerId.PlayerId -> [(Maybe Recipient.Recipient, [CoinFace.CoinFace])] -> Natural.Type.Natural -> [CoinFace.CoinFace] -> Game.Type.Game CoinFace.CoinFace
keepCoin flipper thrown place faces =
  -- Every face offered is one a coin landed on, so the answer needs no filtering
  -- back against the candidates.
  case ListUtils.nubOrd faces of
    -- Unreachable: a unit starts at one coin, and a lint admits only a scaling
    -- that cannot reach zero.
    [] -> Game.ask Prompt.FlipCoin
    -- Every coin agrees, so there is nothing to ask.
    [face] -> pure face
    first : rest -> do
      gs <- State.get
      Game.choose (Prompt.ChooseCoinResult (Decide.deciderFor flipper gs) flipper (first :| rest) thrown place)
