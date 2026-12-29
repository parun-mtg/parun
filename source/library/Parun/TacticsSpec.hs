{-# LANGUAGE GADTs #-}
{-# LANGUAGE Safe #-}
{-# OPTIONS_GHC -O0 #-}

-- Covers Parun.Play.Tactics: the search bot's rules of thumb, each on a board
-- where one answer is plainly better.
module Parun.TacticsSpec where

import qualified Control.Monad.Trans.State.Strict as State
import qualified Data.Foldable as Foldable
import Data.List.NonEmpty (NonEmpty ((:|)))
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Engine.Binding as Binding
import qualified Parun.Engine.Engine as Engine
import qualified Parun.Engine.Projection as Projection
import qualified Parun.Engine.Stack as Stack
import qualified Parun.Play.Tactics as Tactics
import qualified Parun.Registry as Registry
import qualified Parun.SearchSpec as SearchSpec
import qualified Parun.Spec as Spec
import qualified Parun.Support as S
import qualified Parun.Types.Asked as Asked
import qualified Parun.Types.CardName as CardName
import qualified Parun.Types.Decider as Decider
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.Label as Label
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.ProjectedCharacteristics as PC
import qualified Parun.Types.Prompt as Prompt
import qualified Parun.Types.Recipient as Recipient
import qualified Parun.Types.Seat as Seat
import qualified Parun.Types.Staged as Staged
import qualified Parun.Types.XDecision as XDecision

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
spec s registry =
  Spec.describe s "Tactics" $ do
    Spec.it s "CR 508.1a the attackers declared are those no blocker beats, all where they kill, and fewer where the swing back would" $ do
      let table :: [(String, [String], [String], (Integer, Integer), [Int])]
          table =
            [ ("a bear stays home before a courser", ["Grizzly Bears"], ["Centaur Courser"], (20, 20), []),
              ("a bear trades with a bear", ["Grizzly Bears"], ["Grizzly Bears"], (20, 20), [0]),
              ("CR 702.9b a flyer attacks over a courser", ["Wind Drake", "Grizzly Bears"], ["Centaur Courser"], (20, 20), [0]),
              ("CR 702.2b a wurm stays home before a deathtouch blocker worth less", ["Craw Wurm"], ["Typhoid Rats"], (20, 20), []),
              ("two bears kill past one blocker", ["Grizzly Bears", "Grizzly Bears"], ["Centaur Courser"], (20, 2), [0, 1]),
              ("a courser stays home at 3 life before a bear and a drake", ["Centaur Courser"], ["Grizzly Bears", "Wind Drake"], (3, 20), [])
            ]
      Foldable.for_ table $ \(what, ours, theirs, lives, expected) -> do
        (gs, mine, _) <- facing s registry ours theirs lives
        Spec.assertEqWith s what (Tactics.judged (Asked.MkAsked [] gs (Prompt.DeclareAttackers (Decider.MkDecider S.alice) S.alice mine))) (Just (fmap (mine !!) expected))

    Spec.it s "an attack open to a swing back that would kill is dropped where staying home averts it, unless the attack may kill first or CR 508.1d a creature must attack" $ do
      let table :: [(String, [String], [String], (Integer, Integer), Int)]
          table =
            [ ("a courser at 3 life before a bear and a drake, whom it stops one of", ["Centaur Courser"], ["Grizzly Bears", "Wind Drake"], (3, 20), 1),
              ("at 20 life", ["Centaur Courser"], ["Grizzly Bears", "Wind Drake"], (20, 20), 2),
              ("at 2 life, dead either way", ["Centaur Courser"], ["Grizzly Bears", "Wind Drake"], (2, 20), 2),
              ("two coursers that kill past one blocker", ["Centaur Courser", "Centaur Courser"], ["Craw Wurm"], (3, 3), 2),
              ("CR 508.1d a Juggernaut", ["Juggernaut"], ["Grizzly Bears", "Wind Drake"], (3, 20), 2)
            ]
      Foldable.for_ table $ \(what, ours, theirs, lives, expected) -> do
        (gs, mine, _) <- facing s registry ours theirs lives
        Spec.assertEqWith s what (Foldable.length (Tactics.prudent S.alice mine gs [[], mine])) expected

    Spec.it s "CR 509.1a the blockers declared win their fights, gang up on one worth more than either, and chump only where the damage would kill" $ do
      let table :: [(String, [String], [String], (Integer, Integer), [(Int, Int)])]
          table =
            [ ("a courser blocks a bear", ["Grizzly Bears"], ["Centaur Courser"], (20, 20), [(0, 0)]),
              ("a bear lets a wurm through", ["Craw Wurm"], ["Grizzly Bears"], (20, 20), []),
              ("a bear chumps a wurm at 6 life", ["Craw Wurm"], ["Grizzly Bears"], (20, 6), [(0, 0)]),
              ("CR 702.2b a wurm gives itself up to deathtouch at 1 life", ["Typhoid Rats"], ["Craw Wurm"], (20, 1), [(0, 0)]),
              ("a wurm lets deathtouch through at 20", ["Typhoid Rats"], ["Craw Wurm"], (20, 20), []),
              ("two coursers gang up on a wurm", ["Craw Wurm"], ["Centaur Courser", "Centaur Courser"], (20, 20), [(0, 0), (1, 0)]),
              ("CR 702.111b two bears block menace", ["Boggart Brute"], ["Grizzly Bears", "Grizzly Bears"], (20, 3), [(0, 0), (1, 0)])
            ]
      Foldable.for_ table $ \(what, ours, theirs, lives, expected) -> do
        (gs, mine, his) <- facing s registry ours theirs lives
        (world, decider, pid, candidates, attackers) <- maybe (Spec.assertFailure s (what <> ": no declaration of blockers")) pure (SearchSpec.untilBlocks (State.runStateT Engine.resumeTurnBasedAction gs))
        Spec.assertEqWith s what (Tactics.judged (Asked.MkAsked [] world (Prompt.DeclareBlockers decider pid candidates attackers))) (Just (Map.fromList (fmap (\(b, a) -> (his !! b, Set.singleton (mine !! a))) expected)))

    Spec.it s "CR 510.1c-d combat damage kills the blocker worth most it can, CR 702.19b tramples past what is lethal" $ do
      (gs, mine, his) <- facing s registry ["Craw Wurm"] ["Grizzly Bears", "Air Elemental", "Craw Wurm"] (20, 20)
      attacker <- maybe (Spec.assertFailure s "no attacker") pure (Maybe.listToMaybe mine)
      let blocker n = Recipient.ToCreature (his !! n)
          asking gates lethal power = Asked.MkAsked [] gs (Prompt.AssignCombatDamage (Decider.MkDecider S.alice) S.alice attacker (Map.fromList gates) Map.empty (Map.fromList lethal) power)
      Spec.assertEqWith
        s
        "the Air Elemental and the Bears, not the Wurm"
        (Tactics.judged (asking [(blocker 0, 0), (blocker 1, 0), (blocker 2, 0)] [(blocker 0, 2), (blocker 1, 4), (blocker 2, 7)] 6))
        (Just (Map.fromList [(blocker 0, 2), (blocker 1, 4)]))
      Spec.assertEqWith
        s
        "the rest to the player"
        (Tactics.judged (asking [(blocker 0, 2), (Recipient.ToPlayer S.bob, 0)] [(blocker 0, 2)] 6))
        (Just (Map.fromList [(blocker 0, 2), (Recipient.ToPlayer S.bob, 4)]))

    Spec.it s "a discard gives up the land beyond the sixth, and with one land the spell far from cast" $ do
      flooded <- holding s registry (replicate 6 "Forest") ["Grizzly Bears", "Forest", "Craw Wurm"]
      Spec.assertEqWith s "the Forest" (discarding flooded) (Just (take 1 (drop 1 (snd flooded))))
      screwed <- holding s registry ["Forest"] ["Grizzly Bears", "Forest", "Craw Wurm"]
      Spec.assertEqWith s "the Craw Wurm" (discarding screwed) (Just (drop 2 (snd screwed)))

    Spec.it s "CR 601.2b an X with no greatest value is as much as any player has life" $ do
      (gs, mine, _) <- facing s registry ["Walking Ballista"] [] (12, 17)
      ballista <- maybe (Spec.assertFailure s "no Ballista") pure (Maybe.listToMaybe mine)
      let asking greatest = Tactics.judged (Asked.MkAsked [] gs (Prompt.ChooseX (Decider.MkDecider S.alice) S.alice ballista Binding.variableX 0 greatest))
      Spec.assertEqWith s "no greatest" (asking Nothing) (Just (XDecision.Announces 17))
      Spec.assertEqWith s "a greatest of 3" (asking (Just 3)) (Just (XDecision.Announces 3))

    Spec.it s "CR 701.22a a scry keeps a land with two and bottoms it with six, CR 701.21a a sacrifice gives up the creature worth least" $ do
      short <- holding s registry ["Forest"] ["Forest", "Craw Wurm"]
      Spec.assertEqWith s "the Forest on top, short of lands" (scrying short) (Just (drop 1 (snd short), take 1 (snd short)))
      flooded <- holding s registry (replicate 6 "Forest") ["Forest", "Craw Wurm"]
      Spec.assertEqWith s "the Craw Wurm on top, with lands to spare" (scrying flooded) (Just (splitAt 1 (snd flooded)))
      (gs, mine, _) <- facing s registry ["Craw Wurm", "Grizzly Bears", "Air Elemental"] [] (20, 20)
      Spec.assertEqWith s "the Bears" (Tactics.cheapest 1 mine gs) (Set.singleton (mine !! 1))

    Spec.it s "CR 707.5 an entering copy settles where a Mirror Image and a Mocking Doppelganger offer each other, and takes a Hill Giant past them" $ do
      let table =
            [ ("a Doppelganger", [], "Mocking Doppelganger"),
              ("the Hill Giant", ["Hill Giant"], "Hill Giant")
            ]
      Foldable.for_ table $ \(what, others, expected) -> do
        let islands = fmap S.cardSetup (replicate 3 "Island")
            alice = (S.battlefield S.alice (islands <> fmap S.cardSetup ["Glorious Anthem", "Mocking Doppelganger"])) {Seat.hand = Seq.fromList [S.cardSetup "Mirror Image"]}
            bob = S.battlefield S.bob (fmap S.cardSetup (["Glorious Anthem", "Mirror Image"] <> others))
        gs <- Staged.state <$> S.buildBoardOrFail s registry (S.board (alice :| [bob]) S.alice S.precombatMain)
        image <- maybe (Spec.assertFailure s "no Mirror Image") pure (Maybe.listToMaybe (SearchSpec.handIds gs S.alice))
        let -- Declines from the tenth question on, so an endless answerer fails.
            answering :: Asked.Asked GameState.GameState r -> State.State Int r
            answering asked = case Asked.prompt asked of
              Prompt.ChooseCopyTarget {} -> do
                asks <- State.get
                State.put (asks + 1)
                pure (if asks >= 10 then Nothing else Maybe.fromMaybe Nothing (Tactics.judged asked))
              prompt -> pure (S.identityAnswer prompt)
            ((_, after), count) = State.runState (Engine.runGameAsked answering gs (S.cast S.alice image >> Stack.resolveTop)) 0
            entered = Set.toList (Set.difference (GameState.battlefield after) (GameState.battlefield gs))
        Spec.assertEqWith s (what <> ", asked") count 2
        Spec.assertEqWith s what (fmap (\oid -> PC.names (Projection.project oid after)) entered) [Set.singleton (CardName.MkCardName (Text.pack expected))]

-- | Alice's declare attackers step, each side's creatures settled and at this
-- much life: the game, her creatures and Bob's.
facing :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> [String] -> [String] -> (Integer, Integer) -> m (GameState.GameState, [ObjectId.ObjectId], [ObjectId.ObjectId])
facing s registry ours theirs (life, hisLife) = do
  let labels side = fmap (\n -> side <> show n) [1 :: Int ..]
      library = Seq.fromList (replicate 5 (S.cardSetup "Forest"))
      alice = (S.battlefield S.alice (zipWith S.settled (labels "ours") ours)) {Seat.life = life, Seat.library = library}
      bob = (S.battlefield S.bob (zipWith S.settled (labels "his") theirs)) {Seat.life = hisLife, Seat.library = library}
  built <- S.buildBoardOrFail s registry (S.board (alice :| [bob]) S.alice S.declareAttackers)
  let found side names = Maybe.mapMaybe (\label -> Map.lookup (Label.MkLabel (Text.pack label)) (Staged.objects built)) (zipWith const (labels side) names)
  pure (Staged.state built, found "ours" ours, found "his" theirs)

-- | Alice with these lands and this hand: the game and the hand's cards.
holding :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> [String] -> [String] -> m (GameState.GameState, [ObjectId.ObjectId])
holding s registry lands hand = do
  let alice = (S.battlefield S.alice (fmap S.cardSetup lands)) {Seat.hand = Seq.fromList (fmap S.cardSetup hand)}
  gs <- Staged.state <$> S.buildBoardOrFail s registry (S.board (alice :| [S.battlefield S.bob []]) S.alice S.precombatMain)
  pure (gs, SearchSpec.handIds gs S.alice)

-- | Alice's rule of thumb discarding one of these cards.
discarding :: (GameState.GameState, [ObjectId.ObjectId]) -> Maybe [ObjectId.ObjectId]
discarding (gs, cards) = Tactics.judged (Asked.MkAsked [] gs (Prompt.ChooseDiscard (Decider.MkDecider S.alice) S.alice cards 1 Seq.empty))

-- | Alice's rule of thumb scrying these cards: those bottomed and those kept.
scrying :: (GameState.GameState, [ObjectId.ObjectId]) -> Maybe ([ObjectId.ObjectId], [ObjectId.ObjectId])
scrying (gs, cards) = Tactics.judged (Asked.MkAsked [] gs (Prompt.ChooseScry (Decider.MkDecider S.alice) S.alice cards))
