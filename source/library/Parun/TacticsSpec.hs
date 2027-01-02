{-# LANGUAGE GADTs #-}
{-# LANGUAGE Safe #-}
{-# OPTIONS_GHC -O0 #-}

-- Covers Parun.Play.Tactics: the search bot's rules of thumb, each on a board
-- where one answer is plainly better.
module Parun.TacticsSpec where

import qualified Control.Monad as Monad
import qualified Control.Monad.Trans.State.Strict as State
import qualified Data.Foldable as Foldable
import qualified Data.Functor.Identity as Identity
import Data.List.NonEmpty (NonEmpty ((:|)))
import qualified Data.List.NonEmpty as NonEmpty
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Engine.Binding as Binding
import qualified Parun.Engine.Commander as Commander
import qualified Parun.Engine.Engine as Engine
import qualified Parun.Engine.Projection as Projection
import qualified Parun.Engine.Stack as Stack
import qualified Parun.Play.Tactics as Tactics
import qualified Parun.Registry as Registry
import qualified Parun.SearchContestSpec as SearchContestSpec
import qualified Parun.SearchSampleSpec as SearchSampleSpec
import qualified Parun.Spec as Spec
import qualified Parun.Support as S
import qualified Parun.Types.AffectedPlayers as AffectedPlayers
import qualified Parun.Types.Asked as Asked
import qualified Parun.Types.CardName as CardName
import qualified Parun.Types.Color as Color
import qualified Parun.Types.CommandZoneDecision as CommandZoneDecision
import qualified Parun.Types.Decider as Decider
import qualified Parun.Types.Expiry as Expiry
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.Label as Label
import qualified Parun.Types.LibraryPosition as LibraryPosition
import qualified Parun.Types.ListedSubtype as ListedSubtype
import qualified Parun.Types.ManaCost as ManaCost
import qualified Parun.Types.ManaSymbol as ManaSymbol
import qualified Parun.Types.ManaType as ManaType
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.PlayerEffect as PlayerEffect
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.PlayerScope as PlayerScope
import qualified Parun.Types.ProjectedCharacteristics as PC
import qualified Parun.Types.Prompt as Prompt
import qualified Parun.Types.Recipient as Recipient
import qualified Parun.Types.Seat as Seat
import qualified Parun.Types.Staged as Staged
import qualified Parun.Types.Subtype as Subtype
import qualified Parun.Types.SubtypeFamily as SubtypeFamily
import qualified Parun.Types.XDecision as XDecision
import qualified Parun.Types.Zone as Zone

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
        (world, decider, pid, candidates, attackers) <- maybe (Spec.assertFailure s (what <> ": no declaration of blockers")) pure (SearchContestSpec.untilBlocks (State.runStateT Engine.resumeTurnBasedAction gs))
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
        image <- maybe (Spec.assertFailure s "no Mirror Image") pure (Maybe.listToMaybe (SearchSampleSpec.handIds gs S.alice))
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

    Spec.it s "CR 903.9a a commander returns to the command zone" $ do
      (gs, _, his) <- facing s registry [] ["Giada, Font of Hope"] (20, 20)
      giada <- maybe (Spec.assertFailure s "no Giada") pure (Maybe.listToMaybe his)
      Spec.assertEqWith s "returned" (Tactics.judged (Asked.MkAsked [] gs (Prompt.ReturnCommander (Decider.MkDecider S.bob) S.bob giada Seq.empty))) (Just CommandZoneDecision.Returns)

    -- Each return would put one of the two into the graveyard again.
    Spec.it s "CR 733.1b a commander stays out of a command zone Spice Rack's limit has full" $ do
      (gs, _, his) <- facing s registry [] ["Giada, Font of Hope"] (20, 20)
      giada <- maybe (Spec.assertFailure s "no Giada") pure (Maybe.listToMaybe his)
      akiri <- S.printingOf s registry "Akiri, Line-Slinger"
      let limited = S.addPlayerEffect Expiry.AtCleanup (AffectedPlayers.Scoped (PlayerScope.Related PlayerRelation.Opponent)) PlayerEffect.OneCommanderInCommandZone S.alice
          (other, placed) = S.addObjectIn Zone.Command akiri S.bob gs
          beside = Commander.promote other placed
          decided board = Tactics.judged (Asked.MkAsked [] board (Prompt.ReturnCommander (Decider.MkDecider S.bob) S.bob giada Seq.empty))
      Spec.assertEqWith s "another there, limited" (decided (limited beside)) (Just CommandZoneDecision.Leaves)
      Spec.assertEqWith s "another there, unlimited" (decided beside) (Just CommandZoneDecision.Returns)
      Spec.assertEqWith s "none there, limited" (decided (limited gs)) (Just CommandZoneDecision.Returns)

    Spec.it s "CR 105.4 a colour chosen for mana is the one the hand and library are shortest of, one warded from the opponent's, and one helped the chooser's own" $ do
      let white = ["Savannah Lions", "Savannah Lions", "Wind Drake"]
          table :: [(String, String, [String], [String], [String], [String], Maybe Color.Color)]
          table =
            [ ("the Lair makes white for a white-blue deck", "Valgavoth's Lair", [], [], white, [], Just Color.White),
              ("the hand counts for more than the library", "Valgavoth's Lair", [], ["Wind Drake"], ["Savannah Lions", "Savannah Lions"], [], Just Color.Blue),
              ("blue where three Plains already make white", "Valgavoth's Lair", ["Plains", "Plains", "Plains"], [], white, [], Just Color.Blue),
              ("no colour where no card has one", "Valgavoth's Lair", [], [], ["Forest"], [], Nothing),
              ("CR 702.16a protection from the opponent's red", "Mother of Runes", [], [], white, ["Hill Giant"], Just Color.Red),
              ("a source of the opponent's green", "Story Circle", [], [], white, ["Grizzly Bears"], Just Color.Green),
              ("a bar on the opponent's green spells", "Iona, Shield of Emeria", [], [], white, ["Grizzly Bears"], Just Color.Green),
              ("the discard of the opponent's green cards", "Persecute", [], [], white, ["Grizzly Bears"], Just Color.Green),
              ("the Mare watches for white spells", "Diamond Mare", ["Plains", "Plains", "Plains"], [], white, ["Hill Giant"], Just Color.White),
              ("the Hall helps white creatures", "Hall of Triumph", ["Plains", "Plains", "Plains"], [], white, ["Hill Giant"], Just Color.White)
            ]
      Foldable.for_ table $ \(what, source, others, hand, library, theirs, expected) -> do
        (gs, oid) <- choosing s registry source others hand library theirs
        let every = Color.White :| [Color.Blue, Color.Black, Color.Red, Color.Green]
        Spec.assertEqWith s what (Tactics.judged (Asked.MkAsked [] gs (Prompt.ChooseColor (Decider.MkDecider S.alice) S.alice oid every))) expected
        Monad.unless (Foldable.elem source ["Diamond Mare", "Hall of Triumph"]) $
          Spec.assertEqWith s (what <> ", as a type of mana") (Tactics.judged (Asked.MkAsked [] gs (Prompt.ChooseManaType (Decider.MkDecider S.alice) S.alice oid (ManaType.Colorless :| fmap ManaType.Colored (Foldable.toList every))))) (fmap ManaType.Colored expected)

    Spec.it s "CR 702.16a the colour warded from is an opponent's spell's before their permanents'" $ do
      let alice = S.battlefield S.alice [S.settled "source" "Mother of Runes"]
          bob = (S.battlefield S.bob (S.settled "target" "Grizzly Bears" : fmap S.cardSetup ["Mountain", "Craw Wurm"])) {Seat.hand = Seq.fromList [S.cardSetup "Shock"]}
      built <- S.buildBoardOrFail s registry (S.board (alice :| [bob]) S.bob S.precombatMain)
      mother <- maybe (Spec.assertFailure s "no Mother") pure (Map.lookup (Label.MkLabel (Text.pack "source")) (Staged.objects built))
      shock <- maybe (Spec.assertFailure s "no Shock") pure (Maybe.listToMaybe (SearchSampleSpec.handIds (Staged.state built) S.bob))
      let after = snd (Identity.runIdentity (Engine.runGameAsked (Identity.Identity . S.identityAnswer . Asked.prompt) (Staged.state built) (S.cast S.bob shock)))
          asking gs = Tactics.judged (Asked.MkAsked [] gs (Prompt.ChooseColor (Decider.MkDecider S.alice) S.alice mother (Color.Green :| [Color.Red])))
      Spec.assertEqWith s "green before the Shock, red once it is cast" (fmap asking [Staged.state built, after]) [Just Color.Green, Just Color.Red]

    Spec.it s "CR 205.3 the creature type chosen is the one the chooser's cards share most, the opponent's where it harms, and a basic land type makes the colour needed" $ do
      let pirates = ["Fathom Fleet Captain", "Fathom Fleet Captain", "Grizzly Bears"]
          table :: [(String, String, [String], [String], [String], SubtypeFamily.SubtypeFamily, Maybe Subtype.Subtype)]
          table =
            [ ("the Courtyard names Pirate or Human", "Secluded Courtyard", [], pirates <> ["Kitesail Freebooter", "Rigging Runner"], [], SubtypeFamily.CreatureType, Just (Subtype.Listed ListedSubtype.Pirate)),
              ("a creature on the battlefield counts for more", "Secluded Courtyard", ["Hill Giant"], ["Grizzly Bears", "Grizzly Bears"], [], SubtypeFamily.CreatureType, Just (Subtype.Listed ListedSubtype.Giant)),
              ("the Plague names the opponent's Bear", "Engineered Plague", ["Hill Giant"], pirates, ["Hill Giant", "Grizzly Bears"], SubtypeFamily.CreatureType, Just (Subtype.Listed ListedSubtype.Bear)),
              ("Extinction names the opponent's Bear", "Extinction", ["Hill Giant"], pirates, ["Hill Giant", "Grizzly Bears"], SubtypeFamily.CreatureType, Just (Subtype.Listed ListedSubtype.Bear)),
              ("CR 305.6 an Island for blue cards", "Thran Portal", [], ["Wind Drake"], [], SubtypeFamily.BasicLandType, Just (Subtype.Listed ListedSubtype.Island))
            ]
      Foldable.for_ table $ \(what, source, others, library, theirs, family, expected) -> do
        (gs, oid) <- choosing s registry source others [] library theirs
        Spec.assertEqWith s what (Tactics.judged (Asked.MkAsked [] gs (Prompt.ChooseSubtype (Decider.MkDecider S.alice) S.alice oid family Nothing))) expected

    Spec.it s "a card put into a library goes on top where its owner wants it, and an opponent's to the bottom" $ do
      (gs, mine, his) <- facing s registry ["Forest"] ["Forest"] (20, 20)
      let asking = fmap (\oid -> Tactics.judged (Asked.MkAsked [] gs (Prompt.ChooseLibraryEnd (Decider.MkDecider S.alice) S.alice oid 0)))
      Spec.assertEqWith s "her Forest and his" (asking (mine <> his)) [Just LibraryPosition.Top, Just LibraryPosition.Bottom]
      flooded <- holding s registry (replicate 6 "Forest") ["Forest"]
      Spec.assertEqWith s "her seventh Forest" (fmap (\oid -> Tactics.judged (Asked.MkAsked [] (fst flooded) (Prompt.ChooseLibraryEnd (Decider.MkDecider S.alice) S.alice oid 0))) (snd flooded)) [Just LibraryPosition.Bottom]

    Spec.it s "CR 609.7a the source guarded against is the opponent's worth most, and an attacker before it" $ do
      (gs, mine, his) <- facing s registry ["Grizzly Bears", "Wall of Frost"] ["Grizzly Bears", "Air Elemental"] (20, 20)
      (world, _, _, _, _) <- maybe (Spec.assertFailure s "no declaration of blockers") pure (SearchContestSpec.untilBlocks (State.runStateT Engine.resumeTurnBasedAction gs))
      candidates <- maybe (Spec.assertFailure s "no candidates") pure (NonEmpty.nonEmpty (mine <> his))
      let asking pid board some = Tactics.judged (Asked.MkAsked [] board (Prompt.ChooseDamageSource (Decider.MkDecider pid) pid (NonEmpty.head some) some))
      Spec.assertEqWith s "the Air Elemental" (asking S.alice gs candidates) (Just (his !! 1))
      Spec.assertEqWith s "nothing where all are her own" (asking S.alice gs (NonEmpty.head candidates :| [])) Nothing
      Spec.assertEqWith s "the attacking Bears before the Wall" (asking S.bob world candidates) (Just (NonEmpty.head candidates))

    Spec.it s "CR 507.1 the defending player is the one with least life, CR 701.54a and 701.47a the creature marked the one worth most, CR 701.4a the one beheld the one worth least" $ do
      (gs, mine, _) <- facing s registry ["Grizzly Bears", "Craw Wurm", "Hill Giant"] [] (20, 7)
      candidates <- maybe (Spec.assertFailure s "no candidates") pure (NonEmpty.nonEmpty mine)
      let source = NonEmpty.head candidates
          alice = Decider.MkDecider S.alice
          asking :: Prompt.Prompt r -> Maybe r
          asking = Tactics.judged . Asked.MkAsked [] gs
          wurm = Just (mine !! 1)
      Spec.assertEqWith s "Bob at 7" (asking (Prompt.ChooseDefender alice S.alice (S.alice :| [S.bob]))) (Just S.bob)
      Spec.assertEqWith s "the Ring-bearer" (asking (Prompt.ChooseRingBearer alice S.alice candidates)) wurm
      Spec.assertEqWith s "the Army" (asking (Prompt.ChooseAmass alice S.alice source candidates)) wurm
      Spec.assertEqWith s "CR 702.99a the creature encoded on" (asking (Prompt.ChooseEncode alice S.alice source candidates)) (Just wurm)
      Spec.assertEqWith s "CR 601.2f the total offered first, the cheapest" (asking (Prompt.ChooseReducedCost alice S.alice source (ManaCost.MkManaCost [] :| [ManaCost.MkManaCost [ManaSymbol.Generic 2]]))) (Just (ManaCost.MkManaCost []))
      Spec.assertEqWith s "beheld" (asking (Prompt.ChooseBehold alice S.alice source (NonEmpty.reverse candidates))) (Just source)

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
  pure (gs, SearchSampleSpec.handIds gs S.alice)

-- | Alice with a permanent that has her choose a quality, or a spell stood
-- in for one, beside these others, this hand and this library,
-- against Bob's permanents: the game and the object chosen for.
choosing :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> String -> [String] -> [String] -> [String] -> [String] -> m (GameState.GameState, ObjectId.ObjectId)
choosing s registry source others hand library theirs = do
  let alice = (S.battlefield S.alice (S.settled "source" source : fmap S.cardSetup others)) {Seat.hand = Seq.fromList (fmap S.cardSetup hand), Seat.library = Seq.fromList (fmap S.cardSetup library)}
  built <- S.buildBoardOrFail s registry (S.board (alice :| [S.battlefield S.bob (fmap S.cardSetup theirs)]) S.alice S.precombatMain)
  oid <- maybe (Spec.assertFailure s ("no " <> source)) pure (Map.lookup (Label.MkLabel (Text.pack "source")) (Staged.objects built))
  pure (Staged.state built, oid)

-- | Alice's rule of thumb discarding one of these cards.
discarding :: (GameState.GameState, [ObjectId.ObjectId]) -> Maybe [ObjectId.ObjectId]
discarding (gs, cards) = Tactics.judged (Asked.MkAsked [] gs (Prompt.ChooseDiscard (Decider.MkDecider S.alice) S.alice cards 1 Seq.empty))

-- | Alice's rule of thumb scrying these cards: those bottomed and those kept.
scrying :: (GameState.GameState, [ObjectId.ObjectId]) -> Maybe ([ObjectId.ObjectId], [ObjectId.ObjectId])
scrying (gs, cards) = Tactics.judged (Asked.MkAsked [] gs (Prompt.ChooseScry (Decider.MkDecider S.alice) S.alice cards))
