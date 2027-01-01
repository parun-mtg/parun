{-# LANGUAGE GADTs #-}
{-# LANGUAGE RankNTypes #-}
{-# LANGUAGE Safe #-}
{-# LANGUAGE ScopedTypeVariables #-}
{-# OPTIONS_GHC -O0 #-}

-- Covers Parun.Play.Search.Policy and Parun.Play.Polarity: how a playout
-- answers a prompt.
module Parun.SearchPolicySpec where

import qualified Control.Monad as Monad
import qualified Control.Monad.Trans.Class as Trans
import qualified Control.Monad.Trans.Except as Except
import qualified Control.Monad.Trans.State.Strict as State
import qualified Data.Foldable as Foldable
import qualified Data.List as List
import Data.List.NonEmpty (NonEmpty ((:|)))
import qualified Data.List.NonEmpty as NonEmpty
import qualified Data.Map.Strict as Map
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified Data.Word as Word
import qualified GHC.Stack as Stack
import qualified Parun.BotSpec as BotSpec
import qualified Parun.Engine.Card as Card
import qualified Parun.Engine.Engine as Engine
import qualified Parun.Engine.Game as Engine.Game
import qualified Parun.Engine.Modal as Engine.Modal
import qualified Parun.Engine.Projection as Projection
import qualified Parun.Engine.Projection.View as Projection.View
import qualified Parun.Engine.Replay as Replay
import qualified Parun.Play.Command as Command
import qualified Parun.Play.Game as Game
import qualified Parun.Play.Polarity as Polarity
import qualified Parun.Play.Search as Search
import qualified Parun.Play.Search.Aim as Aim
import qualified Parun.Play.Search.Choices as Choices
import qualified Parun.Play.Search.Contest as Contest
import qualified Parun.Play.Search.Policy as Policy
import qualified Parun.Play.Search.Rollout as Rollout
import qualified Parun.Play.Search.Sample as Sample
import qualified Parun.Registry as Registry
import qualified Parun.Spec as Spec
import qualified Parun.Support as S
import qualified Parun.Types.Action as Action
import qualified Parun.Types.Answerer as Answerer
import qualified Parun.Types.Asked as Asked
import qualified Parun.Types.Card as Card.Type
import qualified Parun.Types.CardName as CardName
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.CostComponent as CostComponent
import qualified Parun.Types.Decider as Decider
import qualified Parun.Types.Deck as Deck
import qualified Parun.Types.Face as Face
import qualified Parun.Types.Features as Features
import qualified Parun.Types.GameSettings as GameSettings
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.Limits as Limits
import qualified Parun.Types.ModeIndex as ModeIndex
import qualified Parun.Types.Object as Object
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.OptionalDecision as OptionalDecision
import qualified Parun.Types.PayOffer as PayOffer
import qualified Parun.Types.PaymentDecision as PaymentDecision
import qualified Parun.Types.Placement as Placement
import qualified Parun.Types.PlayOptions as PlayOptions
import qualified Parun.Types.Player as Player
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.Playout as Playout
import qualified Parun.Types.Polarity as Polarity.Type
import qualified Parun.Types.Program as Program
import qualified Parun.Types.ProjectedCharacteristics as ProjectedCharacteristics
import qualified Parun.Types.Prompt as Prompt
import qualified Parun.Types.Recipient as Recipient
import qualified Parun.Types.SearchBudget as SearchBudget
import qualified Parun.Types.SearchMethod as SearchMethod
import qualified Parun.Types.Seat as Seat
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.Staged as Staged
import qualified Parun.Types.TapState as TapState
import qualified Parun.Types.TurnRegisters as TurnRegisters
import qualified Parun.Types.Visibility as Visibility
import qualified Parun.Types.Weights as Weights
import qualified Parun.Types.XDecision as XDecision

spec :: forall m n. (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
spec s registry =
  Spec.describe s "Search" $ do
    Spec.it s "the greedy policy plays a land where it may, else casts a permanent spell" $ do
      let greedily asked seed = either (Spec.assertFailure s . Text.unpack) pure =<< Except.runExceptT (State.evalStateT (Answerer.unwrap (Policy.greedy (S.fixtureRegistry [])) asked) (S.seeded seed))
      (_, landed) <- capturing s registry 3 "a menu offering a land play" $ \asked -> case Asked.prompt asked of
        Prompt.ChooseAction _ _ menu | Foldable.any isPlay menu && Foldable.any isCast menu -> Just (Asked.game asked, Asked.MkAsked [] (Asked.game asked) (Asked.prompt asked))
        _ -> Nothing
      played <- traverse (greedily landed) [1 .. 4]
      Spec.assertBool s (Foldable.all isPlay played) ("a land played in every seed: " <> show played)
      (_, casting) <- capturing s registry 3 "a menu offering a cast and no land play" $ \asked -> case Asked.prompt asked of
        Prompt.ChooseAction _ _ menu | Foldable.any isCast menu && not (Foldable.any isPlay menu) -> Just (Asked.game asked, Asked.MkAsked [] (Asked.game asked) (Asked.prompt asked))
        _ -> Nothing
      cast <- traverse (greedily casting) [1 .. 4]
      Spec.assertBool s (Foldable.all isCast cast) ("a spell cast in every seed: " <> show cast)

    Spec.it s "a menu's land plays are read without the actions after the first cast" $ do
      (_, menu) <- capturing s registry 3 "a menu offering a land play" $ \asked -> case Asked.prompt asked of
        Prompt.ChooseAction _ _ menu | Foldable.any isPlay menu && Foldable.any isCast menu -> Just (Asked.game asked, menu)
        _ -> Nothing
      let lands = filter isPlay menu
          unread = takeWhile (not . isCast) menu <> take 1 (filter isCast menu) <> error "read past the first cast"
      Spec.assertEqWith s "every land play of the menu" (Policy.landPlays menu) (NonEmpty.nonEmpty lands)
      Spec.assertEqWith s "and the rest of it unread" (Policy.landPlays unread) (NonEmpty.nonEmpty lands)

    Spec.it s "the greedy policy leaves a spell with no permanent type to the random pick" $ do
      bear <- S.printingOf s registry "Grizzly Bears"
      growth <- S.printingOf s registry "Giant Growth"
      forest <- S.printingOf s registry "Forest"
      let deck = Deck.fromCards (Map.fromList [(bear, 6), (growth, 6), (forest, 8)])
      (_, instant) <- capturingIn s (deck :| [deck]) 3 "a menu offering only a cast with no permanent type" $ \asked -> case Asked.prompt asked of
        Prompt.ChooseAction _ _ menu
          | Foldable.any isCast menu && not (Foldable.any isPlay menu) && Foldable.all (\action -> not (isCast action) || notPermanent (Asked.game asked) action) menu ->
              Just (Asked.game asked, Asked.MkAsked [] (Asked.game asked) (Asked.prompt asked))
        _ -> Nothing
      chosen <- traverse (\seed -> either (Spec.assertFailure s . Text.unpack) pure =<< Except.runExceptT (State.evalStateT (Answerer.unwrap (Policy.greedy (S.fixtureRegistry [])) instant) (S.seeded seed))) [1 .. 8]
      Spec.assertBool s (Foldable.elem Action.Pass chosen) ("passed in some seed: " <> show chosen)

    Spec.it s "an effect's polarity toward its target slot, by the card behind each arm" $ do
      let table =
            [ ("Lightning Bolt", "target", Just Polarity.Type.Harms),
              ("Murder", "target", Just Polarity.Type.Harms),
              ("Counterspell", "spell", Just Polarity.Type.Harms),
              ("Downpour", "target", Just Polarity.Type.Harms),
              ("Blatant Thievery", "target", Just Polarity.Type.Harms),
              ("Unsummon", "target", Just Polarity.Type.Harms),
              ("Ashen Powder", "target", Just Polarity.Type.Helps),
              ("Giant Growth", "target", Just Polarity.Type.Helps),
              ("Disfigure", "target", Just Polarity.Type.Harms),
              ("Critical Hit", "target", Just Polarity.Type.Helps),
              ("Battlegrowth", "target", Just Polarity.Type.Helps),
              ("Blight Rot", "target", Just Polarity.Type.Harms),
              ("Ancestral Recall", "target", Just Polarity.Type.Helps),
              ("Natural Spring", "target", Just Polarity.Type.Helps),
              ("Final Punishment", "target", Just Polarity.Type.Harms),
              ("Dreadwaters", "target", Just Polarity.Type.Harms),
              ("Deception", "target", Just Polarity.Type.Harms),
              ("Lightning Bolt", "other", Nothing)
            ]
      Foldable.for_ table $ \(name, slot, expected) -> do
        card <- S.cardOf s registry name
        let effects = Engine.Modal.allEffects (Face.spell (NonEmpty.head (Card.Type.faces card)))
        Spec.assertEqWith s (name <> "'s " <> slot) (Polarity.slotPolarity (SlotName.MkSlotName (Text.pack slot)) effects) expected

    Spec.it s "CR 303.4a an Aura's polarity toward what it enchants, by the static ability behind each arm" $ do
      let table =
            [ ("Hero's Resolve", Just Polarity.Type.Helps),
              ("Holy Strength", Just Polarity.Type.Helps),
              ("Weakness", Just Polarity.Type.Harms),
              ("Pacifism", Just Polarity.Type.Harms),
              ("Claustrophobia", Just Polarity.Type.Harms),
              ("Control Magic", Just Polarity.Type.Harms),
              ("Grizzly Bears", Nothing)
            ]
      Foldable.for_ table $ \(name, expected) -> do
        card <- S.cardOf s registry name
        Spec.assertEqWith s name (Polarity.enchantPolarity (NonEmpty.head (Card.Type.faces card))) expected

    Spec.it s "CR 303.4a the polar policy enchants its own creature with Hero's Resolve and the opponent's with Weakness" $ do
      aiming s registry "Plains" "Hero's Resolve" (==)
      aiming s registry "Swamp" "Weakness" (/=)

    Spec.it s "the polar policy aims a harmful spell's targets at the chooser's opponent" $
      aiming s registry "Mountain" "Lightning Bolt" (/=)

    Spec.it s "the polar policy aims a helpful spell's targets at the chooser's own side" $
      aiming s registry "Mountain" "Giant Growth" (==)

    Spec.it s "the classified policy chooses the mode whose targets its effect favours" $ do
      -- Boros Charm's caster controls no creature, so its double strike
      -- helps only an opponent's bear and its indestructible names no slot:
      -- the 4 damage to a player is the one mode a target favours.
      charm <- S.printingOf s registry "Boros Charm"
      mountain <- S.printingOf s registry "Mountain"
      plains <- S.printingOf s registry "Plains"
      bears <- fmap snd <$> BotSpec.bears s registry
      let caster = Deck.fromCards (Map.fromList [(charm, 12), (mountain, 12), (plains, 12)])
      (_, asked :: Asked.Asked GameState.GameState (Seq.Seq ModeIndex.ModeIndex)) <- capturingIn s (caster :| [NonEmpty.last bears]) 3 "Boros Charm's modes with a creature to target" $ \asked -> case Asked.prompt asked of
        Prompt.ChooseModes decider chooser oid legal selection
          | Set.member (ModeIndex.MkModeIndex 2) legal -> Just (Asked.game asked, Asked.MkAsked [] (Asked.game asked) (Prompt.ChooseModes decider chooser oid legal selection))
        _ -> Nothing
      chosen <- traverse (\seed -> either (Spec.assertFailure s . Text.unpack) pure =<< Except.runExceptT (State.evalStateT (Answerer.unwrap (Policy.classified (S.fixtureRegistry [])) asked) (S.seeded seed))) [1 .. 8]
      Spec.assertEqWith s "the damage mode in every seed" chosen (Seq.singleton (ModeIndex.MkModeIndex 0) <$ chosen)

    Spec.it s "the classified policy pays to keep its own spell from being countered" $ do
      asked <- forceSpiked s registry
      chosen <- traverse (\seed -> either (Spec.assertFailure s . Text.unpack) pure =<< Except.runExceptT (State.evalStateT (Answerer.unwrap (Policy.classified (S.fixtureRegistry [])) asked) (S.seeded seed))) [1 .. 8]
      Spec.assertEqWith s "paid in every seed" chosen (PaymentDecision.Pays <$ chosen)

    Spec.it s "the tactical policy casts its dearest permanent spell, and no Aura with nothing it favours to enchant" $ do
      both <- castingAtLife s registry ["Grizzly Bears", "Craw Wurm"] (replicate 6 "Forest") [] 20
      cast <- tactically s both (\_ prompt answer -> case (prompt, answer) of (Prompt.ChooseAction _ pid _, Action.Cast _ name _) | pid == S.alice -> Just name; _ -> Nothing)
      Spec.assertEqWith s "the Craw Wurm in every seed" (fmap (take 1) cast) ([CardName.MkCardName (Text.pack "Craw Wurm")] <$ cast)
      alone <- castingAtLife s registry ["Pacifism"] ["Plains", "Plains", "Grizzly Bears"] [] 20
      enchanting <- tactically s alone (\_ prompt answer -> case (prompt, answer) of (Prompt.ChooseAction {}, Action.Cast {}) -> Just (); _ -> Nothing)
      Spec.assertEqWith s "no Pacifism in any seed" enchanting ([] <$ enchanting)

    Spec.it s "CR 601.2c the tactical policy aims damage at the player it kills, else at the creature worth most it kills" $ do
      let aimedAt life = do
            gs <- castingAtLife s registry ["Lightning Bolt"] ["Mountain"] ["Elvish Mystic", "Grizzly Bears", "Craw Wurm"] life
            aims <- tactically s gs (\world prompt answer -> case prompt of Prompt.ChooseTargets {} -> Just (foldMap (Set.map (fmap (\oid -> ProjectedCharacteristics.names (Projection.project oid world)) . Recipient.objectOf)) answer); _ -> Nothing)
            pure (Set.fromList (Foldable.concat aims))
      healthy <- aimedAt 20
      Spec.assertEqWith s "the Grizzly Bears at 20 life" healthy (Set.singleton (Set.singleton (Just (Set.singleton (CardName.MkCardName (Text.pack "Grizzly Bears"))))))
      dying <- aimedAt 3
      Spec.assertEqWith s "the player at 3 life" dying (Set.singleton (Set.singleton Nothing))

    Spec.it s "CR 603.5 the tactical policy mostly takes the may its own permanent offers" $ do
      gs <- castingAtLife s registry ["Borderland Ranger"] (replicate 3 "Forest") [] 20
      taken <- Foldable.concat <$> tactically s gs (\_ prompt answer -> case prompt of Prompt.ChooseOptional {} -> Just answer; _ -> Nothing)
      Spec.assertEqWith s "asked in every seed" (Foldable.length taken) 24
      Spec.assertBool s (Foldable.length (filter (== OptionalDecision.Exercises) taken) >= 18) ("taken three times in four: " <> show taken)

    Spec.it s "CR 118.12 the tactical policy pays the mana its own permanent offers to take" $ do
      gs <- castingAtLife s registry ["Snaremaster Sprite"] (replicate 3 "Island") ["Grizzly Bears"] 20
      decided <- Foldable.concat <$> tactically s gs (\_ prompt answer -> case prompt of Prompt.ChooseToPay {} -> Just answer; _ -> Nothing)
      Spec.assertEqWith s "paid in every seed" decided (replicate 24 PaymentDecision.Pays)

    Spec.it s "CR 601.2b the tactical policy announces the greatest X its mana pays" $ do
      gs <- castingAtLife s registry ["Blaze"] (replicate 5 "Mountain") [] 20
      announced <- tactically s gs (\_ prompt answer -> case prompt of Prompt.ChooseX {} -> Just answer; _ -> Nothing)
      Spec.assertBool s (Foldable.any (not . Foldable.null) announced) "Blaze cast in some seed"
      Spec.assertEqWith s "4 whenever asked" (Foldable.concat announced) (XDecision.Announces 4 <$ Foldable.concat announced)

    Spec.it s "CR 601.2d the tactical policy divides damage to destroy the creatures it can" $ do
      let named = Just . Set.singleton . CardName.MkCardName . Text.pack
          dividedAmong creatures = do
            gs <- castingAtLife s registry ["Arc Lightning"] (replicate 3 "Mountain") creatures 20
            Foldable.concat <$> tactically s gs (\world prompt answer -> case prompt of Prompt.ChooseDivision {} -> Just (Map.mapKeys (fmap (\oid -> ProjectedCharacteristics.names (Projection.project oid world)) . Recipient.objectOf) answer); _ -> Nothing)
      both <- dividedAmong ["Elvish Mystic", "Grizzly Bears"]
      Spec.assertBool s (not (Foldable.null both)) "divided in some seed"
      Spec.assertEqWith s "1 to the Elvish Mystic and 2 to the Grizzly Bears" both (Map.fromList [(named "Elvish Mystic", 1), (named "Grizzly Bears", 2)] <$ both)
      one <- dividedAmong ["Hill Giant", "Grizzly Bears"]
      Spec.assertBool s (not (Foldable.null one)) "divided beside a Hill Giant in some seed"
      Spec.assertEqWith s "2 to the Grizzly Bears it destroys, not to the Hill Giant it cannot" one (Map.fromList [(named "Hill Giant", 1), (named "Grizzly Bears", 2)] <$ one)

    Spec.it s "CR 601.2d the tactical policy distributes all of the counters it may distribute up to" $ do
      gs <- castingAtLife s registry ["Chaplain's Blessing"] ["Plains", "Lathiel, the Bounteous Dawn", "Grizzly Bears"] [] 20
      given <- Foldable.concat <$> tactically s gs (\_ prompt answer -> case prompt of Prompt.ChooseDivision {} -> Just (Foldable.sum answer); _ -> Nothing)
      Spec.assertBool s (not (Foldable.null given)) "distributed in some seed"
      Spec.assertEqWith s "5 whenever asked" given (5 <$ given)

    Spec.it s "CR 608.2d the tactical policy returns its own permanent worth least, a tapped land and not the one asking" $ do
      let returnedTo hand lands = do
            gs <- castingAtLife s registry hand lands [] 20
            Foldable.concat <$> tactically s gs (\world prompt answer -> case prompt of Prompt.ChoosePermanent {} -> Just (ProjectedCharacteristics.names (Projection.project answer world), fmap Object.tapped (Engine.Game.lookupObject answer world)); _ -> Nothing)
          plains tapped = (Set.singleton (CardName.MkCardName (Text.pack "Plains")), Just tapped)
      skyfisher <- returnedTo ["Kor Skyfisher"] ["Craw Wurm", "Plains", "Plains", "Plains"]
      Spec.assertEqWith s "a tapped Plains to Kor Skyfisher in every seed" skyfisher (replicate 24 (plains TapState.Tapped))
      garrison <- returnedTo ["Boros Garrison"] ["Plains"]
      Spec.assertEqWith s "the Plains to Boros Garrison in every seed" garrison (replicate 24 (plains TapState.Untapped))
      wurm <- returnedTo ["Shivan Wurm"] (["Grizzly Bears", "Forest"] <> replicate 4 "Mountain")
      Spec.assertEqWith s "the Grizzly Bears to Shivan Wurm in every seed" wurm (replicate 24 (Set.singleton (CardName.MkCardName (Text.pack "Grizzly Bears")), Just TapState.Untapped))

    Spec.it s "CR 601.2h the tactical policy taps a Blood token and discards before sacrificing it, so no activation is reversed" $ do
      gs <- castingAtLife s registry ["Voldaren Epicure", "Mountain", "Mountain"] ["Mountain", "Mountain"] [] 20
      ordered <- Foldable.concat <$> tactically s gs (\_ prompt answer -> case prompt of Prompt.OrderCostComponents _ _ parts -> Just (Foldable.concatMap (Foldable.toList . snd . List.genericIndex parts) answer); _ -> Nothing)
      Spec.assertBool s (not (Foldable.null ordered)) "a Blood activated in some seed"
      Spec.assertEqWith s "the sacrifice last" (fmap (take 1 . reverse) ordered) ([CostComponent.SacrificeThis] <$ ordered)

    Spec.it s "CR 603.3b the tactical policy has Hero of Bladehold's tokens made before its battle cry resolves" $ do
      let stocked seat = seat {Seat.library = Seq.fromList (replicate 5 (S.cardSetup "Plains"))}
      built <- Staged.state <$> S.buildBoardOrFail s registry (S.board (stocked (S.battlefield S.alice [S.settled "hero" "Hero of Bladehold"]) :| [stocked (S.battlefield S.bob [])]) S.alice S.precombatMain)
      let gs = built {GameState.turn = (GameState.turn built) {TurnRegisters.priority = Just S.alice}}
      lives <- tactically s gs (\world _ _ -> fmap Player.life (Map.lookup S.bob (GameState.players world)))
      Spec.assertEqWith s "7 damage in every seed" (fmap (Foldable.minimum . (20 :)) lives) (13 <$ lives)

    Spec.it s "CR 701.9b the search bot discards a prompt it does not search by its playouts' policy, the land beyond the sixth" $ do
      gs <- castingAtLife s registry ["Grizzly Bears", "Forest", "Craw Wurm"] (replicate 6 "Forest") [] 20
      let hand = handIds gs S.alice
      discarded <- traverse (searchedAt s (convinced SearchMethod.Flat) Weights.neutral (Asked.MkAsked [] gs (Prompt.ChooseDiscard (Decider.MkDecider S.alice) S.alice hand 1 Seq.empty))) [1 .. 8]
      Spec.assertEqWith s "the Forest in every seed" discarded (take 1 (drop 1 hand) <$ discarded)

    Spec.it s "a greedy playout plays a land at the decision it restarts" $ do
      (gs, pid) <- capturing s registry 3 "a menu offering a land play" $ \asked -> case Asked.prompt asked of
        Prompt.ChooseAction decider pid menu | Foldable.any isPlay menu && Choices.searchable asked decider pid (Choices.options Visibility.Visible pid (Asked.game asked) menu) -> Just (Asked.game asked, pid)
        _ -> Nothing
      let budget = SearchBudget.MkSearchBudget {SearchBudget.samples = 1, SearchBudget.turns = 1000, SearchBudget.prompts = 3, SearchBudget.candidates = 0, SearchBudget.playout = Playout.Greedy, SearchBudget.mistakes = 0, SearchBudget.margin = 0, SearchBudget.finals = 0, SearchBudget.method = SearchMethod.Flat}
          lands = Weights.MkWeights {Weights.ours = zero {Features.lands = 1}, Weights.theirs = zero}
          before =
            toInteger
              ( Foldable.length
                  (filter (\oid -> (Projection.View.controllerOf oid gs == Just pid) && Set.member CardType.Land (ProjectedCharacteristics.cardTypes (Projection.project oid gs))) (Set.toList (GameState.battlefield gs)))
              )
      scores <- traverse (\n -> either (Spec.assertFailure s . Text.unpack) pure =<< Except.runExceptT (State.evalStateT (Rollout.rollout (S.fixtureRegistry []) budget lands (pure ()) Engine.resumePriority pid [] gs) (S.seeded n))) [1 .. 8]
      Spec.assertEqWith s "a land more in every seed" scores ((before + 1) <$ scores)

-- The first targets announced for `spell` from turn 3 on whose every slot
-- offers recipients on both sides, in a game of decks of bears, `land` and `spell`,
-- answered by Policy.polar in eight seeds: every target chosen lies on a side
-- `related` to the chooser.
aiming :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> String -> String -> (PlayerId.PlayerId -> PlayerId.PlayerId -> Bool) -> m ()
aiming s registry land spell related = do
  bear <- S.printingOf s registry "Grizzly Bears"
  cast <- S.printingOf s registry spell
  source <- S.printingOf s registry land
  forest <- S.printingOf s registry "Forest"
  let deck = Deck.fromCards (Map.fromList [(bear, 16), (cast, 4), (source, 4), (forest, 8)])
      side gs recipient = Foldable.asum [Recipient.playerOf recipient, (\x -> Projection.View.controllerOf x gs) =<< Recipient.objectOf recipient]
      both gs chooser legal = Foldable.any (\r -> side gs r == Just chooser) legal && Foldable.any (maybe False (/= chooser) . side gs) legal
      named gs oid = Set.member (CardName.MkCardName (Text.pack spell)) (ProjectedCharacteristics.names (Projection.project oid gs))
  (gs, (chooser, asked :: Asked.Asked GameState.GameState (Map.Map SlotName.SlotName (Set.Set Recipient.Recipient)))) <- capturingIn s (deck :| [deck]) 3 ("targets for " <> spell <> " on both sides") $ \asked -> case Asked.prompt asked of
    Prompt.ChooseTargets decider chooser oid slots
      | named (Asked.game asked) oid && Foldable.all (both (Asked.game asked) chooser . snd) slots ->
          Just (Asked.game asked, (chooser, Asked.MkAsked [] (Asked.game asked) (Prompt.ChooseTargets decider chooser oid slots)))
    _ -> Nothing
  chosen <- traverse (\seed -> either (Spec.assertFailure s . Text.unpack) pure =<< Except.runExceptT (State.evalStateT (Answerer.unwrap (Policy.polar (S.fixtureRegistry [])) asked) (S.seeded seed))) [1 .. 8]
  let sides = do
        answer <- chosen
        recipient <- foldMap Set.toList (Map.elems answer)
        pure (side gs recipient)
  Spec.assertBool s (not (Foldable.null sides) && Foldable.all (maybe False (related chooser)) sides) ("every target on the side wanted: " <> show sides)

-- The first prompt from turn 3 on that `found` takes, in a game of the bears
-- decks from `seed`, the random bot in both seats answering everything else.
capturing :: forall m n x. (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> Word.Word32 -> String -> (forall r. Asked.Asked GameState.GameState r -> Maybe (GameState.GameState, x)) -> m (GameState.GameState, x)
capturing s registry seed what found = do
  decks <- fmap snd <$> BotSpec.bears s registry
  capturingIn s decks seed what found

-- 'capturing' in a game of these decks.
capturingIn :: forall m n x. (Stack.HasCallStack, Monad m) => Spec.Spec m n -> NonEmpty.NonEmpty Deck.Deck -> Word.Word32 -> String -> (forall r. Asked.Asked GameState.GameState r -> Maybe (GameState.GameState, x)) -> m (GameState.GameState, x)
capturingIn s decks seed what found =
  let lifted :: Registry.Registry (State.StateT (Maybe (GameState.GameState, x)) m)
      lifted = Registry.hoist Trans.lift (S.fixtureRegistry [])
      capture :: Answerer.Answerer (Asked.Asked GameState.GameState) (Game.Play (State.StateT (Maybe (GameState.GameState, x)) m))
      capture = Answerer.MkAnswerer $ \asked -> case found asked of
        Just taken
          | TurnRegisters.turnNumber (GameState.turn (Asked.game asked)) >= 3 -> do
              Game.underneath (State.put (Just taken))
              Game.stop (Text.pack "found")
        _ -> Answerer.unwrap (Game.bot lifted) asked
   in do
        (_, taken) <- State.runStateT (Game.run Program.foldProgramM lifted GameSettings.plain Limits.standard [] (Map.fromList [(Command.idOf 1, capture), (Command.idOf 2, capture)]) (S.seeded seed) Map.empty Nothing (Command.seated 1 decks)) Nothing
        maybe (Spec.assertFailure s ("no " <> what <> " from turn 3 on")) pure taken

-- The ids in a player's hand.
handIds :: GameState.GameState -> PlayerId.PlayerId -> [ObjectId.ObjectId]
handIds gs pid = Foldable.toList (Map.findWithDefault mempty pid (GameState.hand gs))

-- Alice's board for casting a spell: `lands` on the battlefield and `hand`
-- in hand, Bob at `life` with `his` permanents, Alice holding priority.
castingAtLife :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> [String] -> [String] -> [String] -> Integer -> m GameState.GameState
castingAtLife s registry hand lands his life = do
  let cards :: [String] -> [Placement.Placement]
      cards = fmap S.cardSetup
      alice = (S.battlefield S.alice (cards lands)) {Seat.hand = Seq.fromList (cards hand), Seat.library = Seq.fromList (cards (replicate 5 "Mountain"))}
      bob = (S.battlefield S.bob (fmap (\(n, name) -> S.settled ("his" <> show n) name) (zip [1 :: Int ..] his))) {Seat.life = life, Seat.library = Seq.fromList (cards (replicate 5 "Forest"))}
  gs <- Staged.state <$> S.buildBoardOrFail s registry (S.board (alice :| [bob]) S.alice S.precombatMain)
  pure gs {GameState.turn = (GameState.turn gs) {TurnRegisters.priority = Just S.alice}}

-- The search bot's budget unless told otherwise, by `method`, with finals.
convinced :: SearchMethod.SearchMethod -> SearchBudget.SearchBudget
convinced method = PlayOptions.budget {SearchBudget.finals = 2, SearchBudget.method = method}

-- The rest of the turn played on from `gs`'s priority decision
-- (Engine.resumePriority), every seat the tactical policy, in 24 seeds: what
-- `found` takes of each answer, in order.
tactically :: forall m n x. (Stack.HasCallStack, Monad m) => Spec.Spec m n -> GameState.GameState -> (forall r. GameState.GameState -> Prompt.Prompt r -> r -> Maybe x) -> m [[x]]
tactically s gs found =
  let turn = TurnRegisters.turnNumber (GameState.turn gs)
      policy :: Answerer.Answerer (Asked.Asked GameState.GameState) (Game.Play m)
      policy = Policy.tactical (S.fixtureRegistry [])
      go :: Int -> [x] -> Program.Program (Asked.Asked GameState.GameState) a -> Game.Play m [x]
      go left taken program = case program of
        Program.Then asked _ k
          | left > 0,
            TurnRegisters.turnNumber (GameState.turn (Asked.game asked)) == turn -> do
              answer <- Answerer.unwrap policy asked
              go (left - 1) (Foldable.toList (found (Asked.game asked) (Asked.prompt asked) answer) <> taken) (k answer)
        _ -> pure (reverse taken)
   in traverse (\seed -> either (Spec.assertFailure s . Text.unpack) pure =<< Except.runExceptT (State.evalStateT (go (200 :: Int) [] (State.runStateT Engine.resumePriority gs)) (S.seeded seed))) [1 .. 24]

-- Force Spike's CR 118.12a offer to Alice: her Grizzly Bears cast with three
-- Forests, Bob's Force Spike cast at it with an Island.
forceSpiked :: forall m n. (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> m (Asked.Asked GameState.GameState PaymentDecision.PaymentDecision)
forceSpiked s registry = do
  let cards :: [String] -> [Placement.Placement]
      cards = fmap S.cardSetup
      alice = (S.battlefield S.alice (cards (replicate 3 "Forest"))) {Seat.hand = Seq.fromList (cards ["Grizzly Bears"]), Seat.library = Seq.fromList (cards (replicate 5 "Forest"))}
      bob = (S.battlefield S.bob (cards ["Island"])) {Seat.hand = Seq.fromList (cards ["Force Spike"]), Seat.library = Seq.fromList (cards (replicate 5 "Island"))}
  built <- Staged.state <$> S.buildBoardOrFail s registry (S.board (alice :| [bob]) S.alice S.precombatMain)
  let gs = built {GameState.turn = (GameState.turn built) {TurnRegisters.priority = Just S.alice}}
      named name g oid = Set.member (CardName.MkCardName (Text.pack name)) (ProjectedCharacteristics.names (Projection.project oid g))
      casting name g menu = do
        action@(Action.Cast oid _ _) <- menu
        Monad.guard (named name g oid)
        pure action
      go :: (Stack.HasCallStack) => Int -> Program.Program (Asked.Asked GameState.GameState) a -> m (Asked.Asked GameState.GameState PaymentDecision.PaymentDecision)
      go left program = case program of
        Program.Then asked _ k
          | left <= 0 -> Spec.assertFailure s "Alice is never offered Force Spike's payment"
          | otherwise -> case Asked.prompt asked of
              prompt@(Prompt.ChooseToPay _ payer _ PayOffer.AtClause {} _ _) | payer == S.alice -> pure (Asked.MkAsked [] (Asked.game asked) prompt)
              Prompt.ChooseAction _ pid menu
                | pid == S.alice, cast : _ <- casting "Grizzly Bears" (Asked.game asked) menu -> go (left - 1) (k cast)
                | pid == S.bob, cast : _ <- casting "Force Spike" (Asked.game asked) menu -> go (left - 1) (k cast)
              prompt -> go (left - 1) (k (Replay.defaultAnswer prompt))
        _ -> Spec.assertFailure s "the game ended before Alice was offered Force Spike's payment"
  go 100 (State.runStateT Engine.resumePriority gs)

-- The search bot's answer at `budget` and `weights`, from `seed`.
searchedAt :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> SearchBudget.SearchBudget -> Weights.Weights -> Asked.Asked GameState.GameState r -> Word.Word32 -> m r
searchedAt s budget weights asked seed = either (Spec.assertFailure s . Text.unpack) pure =<< Except.runExceptT (State.evalStateT (Answerer.unwrap (Search.search (S.fixtureRegistry []) budget weights Sample.known (pure []) (pure Sample.blank) Aim.unkept (pure ()) Contest.unhurried) asked) (S.seeded seed))

-- Whether an action plays a land.
isPlay :: Action.Action -> Bool
isPlay action = case action of
  Action.Play {} -> True
  _ -> False

-- Whether an action casts a card with no permanent type (CR 110.4).
notPermanent :: GameState.GameState -> Action.Action -> Bool
notPermanent gs action = case action of
  Action.Cast oid _ _ -> not (Foldable.any Card.isPermanentType (ProjectedCharacteristics.cardTypes (Projection.project oid gs)))
  _ -> False

-- Whether an action casts a spell.
isCast :: Action.Action -> Bool
isCast action = case action of
  Action.Cast {} -> True
  _ -> False

-- No feature weighted.
zero :: Features.Features
zero = Features.MkFeatures 0 0 0 0 0 0 0
