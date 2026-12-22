{-# LANGUAGE GADTs #-}
{-# LANGUAGE RankNTypes #-}
{-# LANGUAGE Safe #-}
{-# OPTIONS_GHC -O0 #-}

-- CR 701.38's vote: Parun.Engine.Resolve.Arms.Zones's Effect.Vote arm, the
-- Parun.Types.Vote payload it reads, Prompt.ChooseVote over each kind of listed
-- choice, Quantity.VotesReceived, Parun.Engine.PlayerEffect's
-- votesAllowed, and Parun.Engine.Game's turnOrderFrom,
-- which rule 701.38a's "starting with a specified player and proceeding in turn
-- order" is the second reader of (CR 101.4 is the first).
--
-- The word vote's is Plea for Power {3}{U} Sorcery: "Will of the council --
-- Starting with you, each player votes for time or knowledge. If time gets more
-- votes, take an extra turn after this one. If knowledge gets more votes or the
-- vote is tied, draw three cards." Rule 701.38d's extra vote is Brago's
-- Representative {2}{W} Creature -- Human Advisor: "While voting, you get an
-- additional vote." Its optional twin is Ballot Broker {2}{W} Creature -- Human
-- Advisor: "While voting, you may vote an additional time."
--
-- The player vote's is Mob Verdict {2}{R}{R} Sorcery: "Secret council -- Each
-- player secretly votes for another player, then those votes are revealed. ..."
--
-- Council's Judgment, Brago's Representative and Mob Verdict's resolving-object
-- tally are scenarios under data/scenarios/vote/. Círdan's seat-by-seat order
-- stays here: a scenario's timeline is keyed by player, with no check kind for
-- the order prompts are asked across seats.
module Parun.VoteSpec where

import qualified Control.Monad.Trans.State.Strict as State
import qualified Data.Foldable as Foldable
import qualified Data.List.NonEmpty as NonEmpty
import qualified Data.Map.Strict as Map
import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Numeric.Natural as Natural
import qualified Parun.Engine.Engine as Engine
import qualified Parun.Engine.Game as Game
import qualified Parun.Engine.Quantity as Quantity
import qualified Parun.Engine.Resolve.Effect as Resolve
import qualified Parun.Engine.Resolve.Slots as Slots
import qualified Parun.Engine.Stack as Stack
import qualified Parun.Registry as Registry
import qualified Parun.Spec as Spec
import qualified Parun.Support as S
import qualified Parun.Types.BallotChoice as BallotChoice
import qualified Parun.Types.Binding as Binding
import qualified Parun.Types.Effect as Effect
import qualified Parun.Types.ExtraTurn as ExtraTurn
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.Object as Object
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.OptionalDecision as OptionalDecision
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.Prompt as Prompt
import qualified Parun.Types.Quantity as Quantity.Type
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.Vote as Vote
import qualified Parun.Types.VoteChoices as VoteChoices
import qualified Parun.Types.VotePlayers as VotePlayers
import qualified Parun.Types.VotesReceived as VotesReceived
import qualified Parun.Types.Zone as Zone

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
spec s registry = Spec.describe s "Parun.Engine.Vote" $ do
  pleaForPowerSpec s registry
  playerVoteSpec s registry
  cirdanSpec s registry

-- Alice's four Islands, Plea for Power in her hand, and three Mountains in her
-- library so the printed "draw three cards" has cards to draw (CR 104.3c).
-- `representatives` many copies of the named vote-granting creature (Brago's
-- Representative, Ballot Broker) under her control. Returns the spell and that
-- state.
pleaBoard ::
  (Stack.HasCallStack, Monad m) =>
  Spec.Spec m n ->
  Registry.Registry m ->
  String ->
  Int ->
  m (ObjectId.ObjectId, GameState.GameState)
pleaBoard s registry granter representatives = do
  island <- S.printingOf s registry "Island"
  mountain <- S.printingOf s registry "Mountain"
  plea <- S.printingOf s registry "Plea for Power"
  representative <- S.printingOf s registry granter
  let g1 = S.landsFor island S.alice 4 S.threePlayerGame
      g2 = Foldable.foldl' (\gs _ -> snd (S.addPermanent representative S.alice gs)) g1 [1 .. representatives]
      g3 = Foldable.foldl' (\gs _ -> snd (S.addLibraryCard mountain S.alice gs)) g2 [1 .. 3 :: Int]
      (g4, spell) = S.handOne plea g3
  pure (spell, g4)

word :: String -> SlotName.SlotName
word = SlotName.MkSlotName . Text.pack

-- The player a listed choice names, if it names one.
playerOf :: BallotChoice.BallotChoice o -> [PlayerId.PlayerId]
playerOf choice = case choice of
  BallotChoice.ForPlayer pid -> [pid]
  _ -> []

-- How many cards are in alice's hand, and whom the extra turns queued are for:
-- the two observable halves of Plea for Power's two gated clauses.
outcome :: GameState.GameState -> (Int, [PlayerId.PlayerId])
outcome gs = (Foldable.length (Game.zoneMembers Zone.Hand S.alice gs), fmap ExtraTurn.taker (GameState.extraTurns gs))

pleaForPowerSpec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
pleaForPowerSpec s registry = Spec.describe s "Plea for Power" $ do
  -- Ballot Broker's "you may vote an additional time" (CR 701.38d), one board
  -- answered both ways. The same four ballots in the same order: taken up,
  -- alice's two split the words and the tie draws; declined, carol's vote is the
  -- second for time and the extra turn is taken instead.
  Spec.it s "CR 701.38d a vote a player may cast is cast when they take it up, before the next seat votes" $ do
    (spell, gs) <- pleaBoard s registry "Ballot Broker" 1
    let ballots = [word "time", word "knowledge", word "time", word "knowledge"]
        ((_, after), (_, asked)) = State.runState (Engine.runGame (mayVotingWords OptionalDecision.Exercises) gs (S.cast S.alice spell >> Stack.resolveTop)) (ballots, [])
    Spec.assertEqWith s "the vote is two all, so alice drew three cards and took no extra turn" (outcome after) (3, [])
    Spec.assertEqWith
      s
      "alice is asked her own ballot, then the may, then her extra ballot, all before bob and carol"
      asked
      [Right S.alice, Left S.alice, Right S.alice, Right S.bob, Right S.carol]
  Spec.it s "CR 701.38d a vote a player may cast is not cast when they decline it" $ do
    (spell, gs) <- pleaBoard s registry "Ballot Broker" 1
    let ballots = [word "time", word "knowledge", word "time", word "knowledge"]
        ((_, after), (_, asked)) = State.runState (Engine.runGame (mayVotingWords OptionalDecision.Declines) gs (S.cast S.alice spell >> Stack.resolveTop)) (ballots, [])
    Spec.assertEqWith s "time won two to one, so alice took an extra turn and drew nothing" (outcome after) (0, [S.alice])
    Spec.assertEqWith s "alice is still asked the may" asked [Right S.alice, Left S.alice, Right S.bob, Right S.carol]

-- Answers a word vote's Prompt.ChooseVote from a list of ballots consumed in the
-- order the prompts are raised, positionally so one seat's two ballots (CR
-- 701.38d) can differ, and every Prompt.OfferedExtra with `decision`. Records
-- each ballot's seat as Right and each "may" as Left, in the order asked.
mayVotingWords ::
  OptionalDecision.OptionalDecision ->
  Prompt.Prompt r ->
  State.State ([SlotName.SlotName], [Either PlayerId.PlayerId PlayerId.PlayerId]) r
mayVotingWords decision p = case p of
  Prompt.ChooseVote _ pid _ _ _ -> do
    (pending, asked) <- State.get
    State.put (drop 1 pending, asked <> [Right pid])
    pure (case pending of chosen : _ -> Just (BallotChoice.ForWord chosen); [] -> S.identityAnswer p)
  Prompt.OfferedExtra _ pid _ _ -> do
    State.modify (fmap (<> [Left pid]))
    pure decision
  _ -> pure (S.identityAnswer p)

-- Answers a player vote's Prompt.ChooseVote from a list of picks consumed in the order the
-- prompts are raised, and records which seat each prompt named and what it was
-- offered. Everything else defers to S.identityAnswer. Positional for
-- mayVotingWords' reason: CR 701.38d's second ballot is its own answer.
votingPlayers ::
  Prompt.Prompt r ->
  State.State ([PlayerId.PlayerId], [(PlayerId.PlayerId, [PlayerId.PlayerId])]) r
votingPlayers p = case p of
  Prompt.ChooseVote _ pid _ offered _ -> do
    (pending, asked) <- State.get
    State.put (drop 1 pending, asked <> [(pid, foldMap playerOf offered)])
    pure (case pending of chosen : _ -> Just (BallotChoice.ForPlayer chosen); [] -> S.identityAnswer p)
  _ -> pure (S.identityAnswer p)

-- The slot Mob Verdict's tally is bound at.
votesSlot :: SlotName.SlotName
votesSlot = word "votes"

-- Mob Verdict's "each player votes for another player" (Círdan the
-- Shipwright's "for a player" when @another@ is False), starting with alice,
-- resolved by `resolving` for `source` under alice with `picks` as the ballots
-- in voting order. Returns the seats asked with what each was offered, and the
-- state after.
playerVote ::
  Bool ->
  ObjectId.ObjectId ->
  ObjectId.ObjectId ->
  [PlayerId.PlayerId] ->
  GameState.GameState ->
  ([(PlayerId.PlayerId, [PlayerId.PlayerId])], GameState.GameState)
playerVote another resolving source picks gs =
  let vote = Effect.Vote (Vote.MkVote (PlayerRef.Relative PlayerRelation.You) (VoteChoices.Players (VotePlayers.MkVotePlayers another votesSlot)) False False)
      ((_, after), (_, asked)) = State.runState (Engine.runGame votingPlayers gs (Resolve.applyEffect resolving source S.alice Map.empty Map.empty vote)) (picks, [])
   in (asked, after)

-- The tally map bound at the vote's slot on `holder`.
boundTally :: ObjectId.ObjectId -> GameState.GameState -> Maybe (Map.Map PlayerId.PlayerId Natural.Natural)
boundTally holder gs = Game.lookupObject holder gs >>= Map.lookup votesSlot . Object.bindings >>= Binding.votes

-- Quantity.VotesReceived for one seat, read through the resolution's own
-- evaluation context as a later clause of the same resolution reads it.
received :: ObjectId.ObjectId -> ObjectId.ObjectId -> GameState.GameState -> PlayerId.PlayerId -> Maybe Integer
received resolving source gs pid =
  Quantity.evaluate
    (Slots.effectViewOf resolving source Map.empty gs)
    (Slots.effectContext gs resolving S.alice source Map.empty (Slots.slotBindings resolving gs))
    gs
    source
    (Quantity.Type.VotesReceived (VotesReceived.MkVotesReceived votesSlot (PlayerRef.Specific pid)))

-- CR 701.38b's third kind, a vote for a player (Mob Verdict). A Wall of Stone
-- under alice stands in as the source.
playerVoteSpec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
playerVoteSpec s registry = Spec.describe s "player vote" $ do
  Spec.it s "a player vote binds each candidate's tally, zeros included" $ do
    wall <- S.printingOf s registry "Wall of Stone"
    let (source, gs) = S.addPermanent wall S.alice S.threePlayerGame
        (_, after) = playerVote True source source [S.carol, S.carol, S.alice] gs
    Spec.assertEqWith s "the bound tally keys every seat, bob's zero included" (boundTally source after) (Just (Map.fromList [(S.alice, 1), (S.bob, 0), (S.carol, 2)]))
    Spec.assertEqWith s "VotesReceived reads each seat's tally" (fmap (received source source after) [S.alice, S.bob, S.carol]) [Just 1, Just 0, Just 2]
  Spec.it s "another player: a voter is never offered themself" $ do
    wall <- S.printingOf s registry "Wall of Stone"
    let (source, gs) = S.addPermanent wall S.alice S.threePlayerGame
        (asked, _) = playerVote True source source [S.carol, S.carol, S.alice] gs
    Spec.assertEqWith
      s
      "each seat, from alice in turn order, is offered the other two seats"
      asked
      [(S.alice, [S.bob, S.carol]), (S.bob, [S.alice, S.carol]), (S.carol, [S.alice, S.bob])]
  Spec.it s "a player, not another: a voter is offered themself" $ do
    wall <- S.printingOf s registry "Wall of Stone"
    let (source, gs) = S.addPermanent wall S.alice S.threePlayerGame
        (asked, after) = playerVote False source source [S.alice, S.alice, S.bob] gs
    Spec.assertEqWith
      s
      "each seat, from alice in turn order, is offered every seat"
      asked
      [(S.alice, [S.alice, S.bob, S.carol]), (S.bob, [S.alice, S.bob, S.carol]), (S.carol, [S.alice, S.bob, S.carol])]
    Spec.assertEqWith s "alice's vote for herself counts" (boundTally source after) (Just (Map.fromList [(S.alice, 2), (S.bob, 1), (S.carol, 0)]))

-- Círdan the Shipwright {3}{G}{U}, cast by alice and resolved, every seat voting
-- for her. Its ruling of 2023-06-16 has each player who received no votes decide
-- AND put in turn order, setting aside CR 608.2e's all-choices-first order
-- (MayPass.SeatBySeat). Two permanent cards in each of bob's and carol's hands,
-- so each card choice is a prompt of its own and the prompts' order is what
-- tells the two passes apart: all-seats-first asks both "may"s before either
-- card is chosen.
cirdanSpec :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> n ()
cirdanSpec s registry = Spec.describe s "Círdan the Shipwright" $ do
  Spec.it s "CR 101.4b each seat with no votes decides and puts its card before the next seat is asked" $ do
    cirdan <- S.printingOf s registry "Círdan the Shipwright"
    forest <- S.printingOf s registry "Forest"
    island <- S.printingOf s registry "Island"
    giant <- S.printingOf s registry "Hill Giant"
    ogre <- S.printingOf s registry "Gray Ogre"
    let stock pid g = Foldable.foldl' (\h _ -> snd (S.addLibraryCard island pid h)) g [1 :: Int .. 3]
        hand pid g = snd (S.addHandCard ogre pid (snd (S.addHandCard giant pid g)))
        lands = S.landsFor island S.alice 1 (S.landsFor forest S.alice 4 S.threePlayerGame)
        seated = hand S.carol (hand S.bob (stock S.carol (stock S.bob (stock S.alice lands))))
        (gs, spell) = S.handOne cirdan seated
        cast = snd (Engine.runGamePure S.identityAnswer gs (S.cast S.alice spell))
        onStack = snd (Engine.runGamePure S.identityAnswer cast (Stack.resolveTop >> Engine.settleForPriority))
        ((_, after), asked) = State.runState (Engine.runGame cirdanAnswer onStack Stack.resolveTop) []
        creatures pid = Foldable.length (Game.zoneMembers Zone.Battlefield pid after)
    Spec.assertEqWith
      s
      "CR 101.4b bob decides and chooses his card, then carol is asked"
      asked
      [(S.bob, CirdanMay), (S.bob, CirdanCard), (S.carol, CirdanMay), (S.carol, CirdanCard)]
    Spec.assertEqWith s "and each put one creature onto the battlefield" (fmap creatures [S.bob, S.carol]) [1, 1]

-- Which of Círdan's per-seat questions a prompt was.
data CirdanAsk = CirdanMay | CirdanCard
  deriving (Eq, Show)

-- Every ballot goes to alice, every "may" is taken and every card choice takes
-- the first card offered; the "may"s and card choices are recorded in order.
cirdanAnswer :: Prompt.Prompt r -> State.State [(PlayerId.PlayerId, CirdanAsk)] r
cirdanAnswer p = case p of
  Prompt.ChooseVote {} -> pure (Just (BallotChoice.ForPlayer S.alice))
  Prompt.ChooseOptional _ pid _ _ _ _ -> do
    State.modify' (<> [(pid, CirdanMay)])
    pure OptionalDecision.Exercises
  Prompt.ChooseCardInHand _ pid _ offered -> do
    State.modify' (<> [(pid, CirdanCard)])
    pure (NonEmpty.head offered)
  _ -> pure (S.identityAnswer p)
