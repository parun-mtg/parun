{-# LANGUAGE GADTs #-}
{-# LANGUAGE RankNTypes #-}
{-# LANGUAGE Safe #-}
{-# LANGUAGE ScopedTypeVariables #-}
{-# OPTIONS_GHC -O0 #-}

-- Covers Parun.Engine.Cast and Parun.Engine.Stack: cast timing, the stack, discard, and
-- summoning sickness.
module Parun.CastSpec where

import qualified Control.Monad as Monad
import qualified Control.Monad.Trans.State.Strict as State
import qualified Data.List as List
import Data.List.NonEmpty (NonEmpty ((:|)))
import qualified Data.List.NonEmpty as NonEmpty
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Numeric.Natural as Natural.Type
import qualified Parun.CardSpec as CardSpec
import qualified Parun.Engine.Action as Action
import qualified Parun.Engine.Activatable as Activatable
import qualified Parun.Engine.Activate as Activate
import qualified Parun.Engine.Binding as Binding
import qualified Parun.Engine.Card as Card
import qualified Parun.Engine.Cast as Cast
import qualified Parun.Engine.Cost as Cost
import qualified Parun.Engine.Engine as Engine
import qualified Parun.Engine.Event.Core as Event
import qualified Parun.Engine.Game as Game
import qualified Parun.Engine.Keyword as Keyword.Engine
import qualified Parun.Engine.PlayerEffect as PlayerEffect
import qualified Parun.Engine.Projection as Projection
import qualified Parun.Engine.Projection.View as View
import qualified Parun.Engine.Replay as Replay
import qualified Parun.Engine.Setup as Setup
import qualified Parun.Engine.Stack as Stack
import qualified Parun.Engine.Target as Target
import qualified Parun.EngineSpec as EngineSpec
import qualified Parun.Extra.Natural as Natural
import qualified Parun.Registry as Registry
import qualified Parun.Spec as Spec
import qualified Parun.Support as S
import qualified Parun.Types.Action as A
import qualified Parun.Types.AppliedReduction as AppliedReduction
import qualified Parun.Types.BeginningStep as BeginningStep
import qualified Parun.Types.Board as Board
import qualified Parun.Types.CandidateCost as CandidateCost
import qualified Parun.Types.CardIdentity as CardIdentity
import qualified Parun.Types.CardName as CardName
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.CastingPermission as CastingPermission
import qualified Parun.Types.Color as Color
import qualified Parun.Types.Cost as Cost.Type
import qualified Parun.Types.EndingStep as EndingStep
import qualified Parun.Types.EntwineDecision as EntwineDecision
import qualified Parun.Types.Face as Face
import qualified Parun.Types.Facing as Facing
import qualified Parun.Types.GameEvent as GameEvent
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.Gift as Gift
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.KeywordInstance as KeywordInstance
import qualified Parun.Types.KickerDecision as KickerDecision
import qualified Parun.Types.Label as Label
import qualified Parun.Types.ManaCost as ManaCost
import qualified Parun.Types.ManaNarrowing as ManaNarrowing
import qualified Parun.Types.ManaSpending as ManaSpending
import qualified Parun.Types.ManaSymbol as ManaSymbol
import qualified Parun.Types.ManaType as ManaType
import qualified Parun.Types.ModeIndex as ModeIndex
import qualified Parun.Types.Modification as Modification
import qualified Parun.Types.Object as Object
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.OptionalDecision as OptionalDecision
import qualified Parun.Types.Phase as Phase
import qualified Parun.Types.Placement as Placement
import qualified Parun.Types.Player as Player
import qualified Parun.Types.PlayerChoice as PlayerChoice
import qualified Parun.Types.PlayerCounterKind as PlayerCounterKind
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.Printing as Printing
import qualified Parun.Types.Prompt as Prompt
import qualified Parun.Types.Recipient as Recipient
import qualified Parun.Types.Response as Response
import qualified Parun.Types.RevealCause as RevealCause
import qualified Parun.Types.Revealed as Revealed
import qualified Parun.Types.Scratch as Scratch
import qualified Parun.Types.Seat as Seat
import qualified Parun.Types.Settle as Settle
import qualified Parun.Types.Sickness as Sickness
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.Source as Source
import qualified Parun.Types.SpellWasCast as SpellWasCast
import qualified Parun.Types.StackObjectKind as StackObjectKind
import qualified Parun.Types.Staged as Staged
import qualified Parun.Types.Subtype as Subtype
import qualified Parun.Types.TapState as TapState
import qualified Parun.Types.TurnRegisters as TurnRegisters
import qualified Parun.Types.XDecision as XDecision
import qualified Parun.Types.Zone as Zone

sicknessOf :: ObjectId.ObjectId -> GameState.GameState -> Maybe Sickness.Sickness
sicknessOf oid gs = fmap Object.sickness (Game.lookupObject oid gs)

sicknessSpec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
sicknessSpec s registry = Spec.describe s "Sickness" $ do
  Spec.it s "CR 302.6 a permanent entering the battlefield is summoning sick" $ do
    -- changeZone mints a new object, so the id to inspect is the new one.
    mountain <- S.printingOf s registry "Mountain"
    piker <- S.printingOf s registry "Goblin Piker"
    let (gs, oid) = S.pikerInHand mountain piker 3 Phase.PrecombatMain
        after = S.runPure S.identityAnswer gs (Event.changeZone Settle.none oid Zone.Battlefield)
    case Game.zoneMembers Zone.Battlefield S.alice after of
      [] -> Spec.assertFailure s "expected a permanent"
      ids -> case filter (\o -> sicknessOf o after == Just Sickness.Sick) ids of
        [] -> Spec.assertFailure s "the new permanent should be Sick"
        _ -> pure ()
  Spec.it s "CR 302.6 the untap step settles the active player's permanents" $ do
    piker <- S.printingOf s registry "Goblin Piker"
    let (oid, gs) = S.addPermanent piker S.alice (Setup.emptyGame S.bothPlayers)
        sick = gs {GameState.objects = Map.adjust (\o -> o {Object.sickness = Sickness.Sick}) oid (GameState.objects gs)}
        after = snd (Engine.runGamePure S.identityAnswer sick (Engine.settleAll S.alice))
    Spec.assertEqWith s "settled" (sicknessOf oid after) (Just (Sickness.Settled S.alice))
  Spec.it s "CR 302.6 settling does not touch the other player's permanents" $ do
    piker <- S.printingOf s registry "Goblin Piker"
    let (oid, gs) = S.addPermanent piker S.bob (Setup.emptyGame S.bothPlayers)
        sick = gs {GameState.objects = Map.adjust (\o -> o {Object.sickness = Sickness.Sick}) oid (GameState.objects gs)}
        after = snd (Engine.runGamePure S.identityAnswer sick (Engine.settleAll S.alice))
    Spec.assertEqWith s "still sick" (sicknessOf oid after) (Just Sickness.Sick)

castGameState :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> m GameState.GameState
castGameState s registry = do
  matchup <- S.redRed (S.printingOf s registry)
  -- Six turns: lands, creatures and a Lightning Bolt or two.
  pure (S.opening 6 1 S.castAnswer matchup)

castEngineSpec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
castEngineSpec s registry = Spec.describe s "CastEngine" $ do
  Spec.it s "a castable Piker is offered as a legal action" $ do
    mountain <- S.printingOf s registry "Mountain"
    piker <- S.printingOf s registry "Goblin Piker"
    let (gs, oid) = S.pikerInHand mountain piker 2 Phase.PrecombatMain
    Spec.assertBool s (elem (A.Cast oid (S.printingName piker) Facing.FaceUp) (Action.legalActions S.alice gs)) "offered"
  Spec.it s "an unaffordable Piker is not offered" $ do
    mountain <- S.printingOf s registry "Mountain"
    piker <- S.printingOf s registry "Goblin Piker"
    let (gs, oid) = S.pikerInHand mountain piker 1 Phase.PrecombatMain
    Spec.assertBool s (not (any (S.isCastOf oid) (Action.legalActions S.alice gs))) "not offered"
  -- The mechanism, against Parun.CardSpec's hand-built fixture: Wax a green
  -- instant costing {G}, Wane a white sorcery costing {W}, and each half
  -- carrying inert text that only Parun.CardSpec's CR 709.4 merge test reads.
  -- waxWaneSpec below asserts the same rules against the printed Wax // Wane,
  -- which is what proves the card data; this pair says the gate is the layout's
  -- and does not depend on what those halves happen to do.
  Spec.it s "CR 709.3a both halves are offered, each priced from its own half" $ do
    forest <- S.printingOf s registry "Forest"
    plains <- S.printingOf s registry "Plains"
    let waxWane = Printing.ofCard CardSpec.splitCard
        namesOffered gs = Maybe.mapMaybe (\action -> case action of A.Cast _ n _ -> Just n; _ -> Nothing) (Action.legalActions S.alice gs)
        (green, _) = S.handOne waxWane (S.landsInPlay forest 1)
        (both, _) = S.handOne waxWane (snd (S.addPermanent plains S.alice (S.landsInPlay forest 1)))
    -- CR 709.3: "A player chooses which half of a split card they are casting
    -- before putting it onto the stack." Two actions, one card: the choice is
    -- offered, never made.
    Spec.assertEqWith
      s
      "a Forest and a Plains: both halves"
      (namesOffered both)
      [CardName.MkCardName (Text.pack "Wax"), CardName.MkCardName (Text.pack "Wane")]
    -- CR 709.3a: "Only the chosen half is evaluated to see if it can be cast."
    -- One Forest pays Wax's {G} and cannot pay Wane's {W}, so the halves are
    -- gated apart. Falsifier: an engine that priced either half from CR 709.4's
    -- combined {G}{W} would offer NEITHER, since one Forest pays neither.
    Spec.assertEqWith s "one Forest: only the affordable half" (namesOffered green) [CardName.MkCardName (Text.pack "Wax")]
  Spec.it s "CR 709.3a only the chosen half is put onto the stack" $ do
    forest <- S.printingOf s registry "Forest"
    let wax = CardName.MkCardName (Text.pack "Wax")
        (gs, oid) = S.handOne (Printing.ofCard CardSpec.splitCard) (S.landsInPlay forest 1)
        after = S.runPure S.identityAnswer gs (Cast.castSpell S.manaPerformer S.alice oid wax Facing.FaceUp)
    case TurnRegisters.stack (GameState.turn after) of
      [] -> Spec.assertFailure s "expected the spell on the stack"
      top : _ -> do
        -- CR 709.3a: "Only that half is considered to be put onto the stack."
        -- Stamped by the cast rather than by hand, which is what makes CR
        -- 601.2b's previously made choice a fact about the stack object.
        Spec.assertEqWith s "the stack object records the half cast" (fmap Object.face (Game.lookupObject top after)) (Just (Just wax))
        -- CR 709.3b: "While on the stack, only the characteristics of the half
        -- being cast exist." Green alone, not the green-and-white CR 709.4
        -- gives the same card in hand.
        Spec.assertEqWith s "and it shows only that half's colour" (Projection.colorsOf top after) (Set.singleton Color.Green)
    -- Priced from Wax alone: the combined {G}{W} could not have been paid here.
    Spec.assertEqWith s "one Forest tapped to pay Wax's {G}" (S.tappedCount S.alice after) 1
  -- A creature on the battlefield was cast and resolved: S.castAnswer puts
  -- one there no other way, and six turns are too few for the red deck's
  -- Lightning Bolts to have cleared both boards.
  Spec.it s "casting actually happens in a game" $ do
    gs <- castGameState s registry
    Spec.assertBool s (any (\pid -> S.creaturesInPlay pid gs > 0) [S.alice, S.bob]) "a creature spell resolved"
  -- Cards, not objects: mid-game the object map also holds what is no card
  -- (EngineSpec.cardBackedCount).
  Spec.it s "CR 400.7 a casting game conserves its cards" $ do
    gs <- castGameState s registry
    Spec.assertEqWith s "cards" (EngineSpec.cardBackedCount gs) 120
  -- CR 500.5 is no longer unconditional: Upwelling keeps unspent mana across
  -- every step and phase end. It holds here because none of the hand-tuned
  -- decks in Parun.Cards plays one, so a future deck that does must expect
  -- this assertion to change rather than treat it as a regression.
  Spec.it s "CR 500.5 no mana floats from one turn of a game into the next" $ do
    gs <- castGameState s registry
    Spec.assertEqWith s "pools empty" (GameState.manaPool gs) Map.empty

-- A Piker cast and left on the stack, ready to resolve.
pikerOnStack :: (Stack.HasCallStack) => Printing.Printing -> Printing.Printing -> GameState.GameState
pikerOnStack mountain piker =
  let (gs, oid) = S.pikerInHand mountain piker 3 Phase.PrecombatMain
   in snd (Engine.runGamePure S.identityAnswer gs (S.cast S.alice oid))

stackSpec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
stackSpec s registry = Spec.describe s "Stack" $ do
  Spec.it s "CR 400.7 the permanent is a new object" $ do
    mountain <- S.printingOf s registry "Mountain"
    piker <- S.printingOf s registry "Goblin Piker"
    let after = snd (Engine.runGamePure S.identityAnswer (pikerOnStack mountain piker) Stack.resolveTop)
    case TurnRegisters.stack (GameState.turn (pikerOnStack mountain piker)) of
      [] -> Spec.assertFailure s "fixture should have a spell on the stack"
      top : _ -> Spec.assertEqWith s "old id gone" (Game.lookupObject top after) Nothing
  Spec.it s "resolving conserves objects" $ do
    mountain <- S.printingOf s registry "Mountain"
    piker <- S.printingOf s registry "Goblin Piker"
    Spec.assertEqWith
      s
      "conserved"
      (Game.objectCount (snd (Engine.runGamePure S.identityAnswer (pikerOnStack mountain piker) Stack.resolveTop)))
      (Game.objectCount (pikerOnStack mountain piker))
  Spec.it s "resolving an empty stack is a no-op" $
    let gs = Setup.emptyGame S.bothPlayers
     in Spec.assertEqWith s "unchanged" (snd (Engine.runGamePure S.identityAnswer gs Stack.resolveTop)) gs

castSpec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
castSpec s registry = Spec.describe s "Cast" $ do
  Spec.it s "a Piker is castable with two Mountains in a main phase" $ do
    mountain <- S.printingOf s registry "Mountain"
    piker <- S.printingOf s registry "Goblin Piker"
    let (gs, oid) = S.pikerInHand mountain piker 2 Phase.PrecombatMain
    Spec.assertBool s (S.castable S.alice oid gs) "castable"
  Spec.it s "a Piker is not castable with one Mountain" $ do
    mountain <- S.printingOf s registry "Mountain"
    piker <- S.printingOf s registry "Goblin Piker"
    let (gs, oid) = S.pikerInHand mountain piker 1 Phase.PrecombatMain
    Spec.assertBool s (not (S.castable S.alice oid gs)) "unaffordable"
  Spec.it s "CR 302.1 no creature spell in the upkeep" $ do
    mountain <- S.printingOf s registry "Mountain"
    piker <- S.printingOf s registry "Goblin Piker"
    let (gs, oid) = S.pikerInHand mountain piker 2 (Phase.Beginning BeginningStep.Upkeep)
    Spec.assertBool s (not (S.castable S.alice oid gs)) "wrong timing"
  Spec.it s "CR 302.1 no creature spell with a non-empty stack" $ do
    mountain <- S.printingOf s registry "Mountain"
    piker <- S.printingOf s registry "Goblin Piker"
    let (gs, oid) = S.pikerInHand mountain piker 2 Phase.PrecombatMain
        busy =
          gs
            { GameState.turn =
                (GameState.turn gs)
                  { TurnRegisters.stack = [ObjectId.MkObjectId 999]
                  }
            }
    Spec.assertBool s (not (S.castable S.alice oid busy)) "stack not empty"
  Spec.it s "CR 302.1 a non-active player cannot cast at sorcery speed" $ do
    mountain <- S.printingOf s registry "Mountain"
    piker <- S.printingOf s registry "Goblin Piker"
    let (gs, oid) = S.pikerInHand mountain piker 2 Phase.PrecombatMain
        bobsTurn =
          gs
            { GameState.turn =
                (GameState.turn gs)
                  { TurnRegisters.activePlayer = S.bob
                  }
            }
    Spec.assertBool s (not (S.castable S.alice oid bobsTurn)) "not active"
  Spec.it s "a Mountain in hand is not castable: lands have no mana cost" $ do
    mountain <- S.printingOf s registry "Mountain"
    Spec.assertBool s (not (S.castable S.alice (ObjectId.MkObjectId 0) (S.oneMountainState mountain Phase.PrecombatMain))) "no cost"
  Spec.it s "CR 117.1a a Bolt is castable outside a main phase" $ do
    mountain <- S.printingOf s registry "Mountain"
    lightningBolt <- S.printingOf s registry "Lightning Bolt"
    let (gs, oid) = S.boltInHand mountain lightningBolt 1 (Phase.Beginning BeginningStep.Upkeep)
    Spec.assertBool s (S.castable S.alice oid gs) "instant speed"
  Spec.it s "CR 117.1a a Bolt is castable on the opponent's turn" $ do
    mountain <- S.printingOf s registry "Mountain"
    lightningBolt <- S.printingOf s registry "Lightning Bolt"
    let (gs, oid) = S.boltInHand mountain lightningBolt 1 Phase.PrecombatMain
        bobsTurn =
          gs
            { GameState.turn =
                (GameState.turn gs)
                  { TurnRegisters.activePlayer = S.bob
                  }
            }
    Spec.assertBool s (S.castable S.alice oid bobsTurn) "not my turn, still castable"
  Spec.it s "CR 117.1a a Bolt is castable with a non-empty stack" $ do
    mountain <- S.printingOf s registry "Mountain"
    lightningBolt <- S.printingOf s registry "Lightning Bolt"
    let (gs, oid) = S.boltInHand mountain lightningBolt 1 Phase.PrecombatMain
        busy =
          gs
            { GameState.turn =
                (GameState.turn gs)
                  { TurnRegisters.stack = [ObjectId.MkObjectId 999]
                  }
            }
    Spec.assertBool s (S.castable S.alice oid busy) "in response"
  Spec.it s "a Bolt in the graveyard is not castable" $ do
    mountain <- S.printingOf s registry "Mountain"
    lightningBolt <- S.printingOf s registry "Lightning Bolt"
    let (gs, oid) = S.boltInHand mountain lightningBolt 1 Phase.PrecombatMain
        buried = S.runPure S.identityAnswer gs (Event.changeZone Settle.none oid Zone.Graveyard)
    Spec.assertEqWith s "nothing castable" (Cast.castableSpells S.alice buried) []
  Spec.it s "CR 601.2c casting a Bolt stamps the chosen target on the stack object" $ do
    piker <- S.printingOf s registry "Goblin Piker"
    mountain <- S.printingOf s registry "Mountain"
    lightningBolt <- S.printingOf s registry "Lightning Bolt"
    let (base, gs, _) = S.boltAtBobsPiker piker mountain lightningBolt
    case TurnRegisters.stack (GameState.turn gs) of
      [] -> Spec.assertFailure s "expected the Bolt on the stack"
      top : _ -> case Game.lookupObject top gs of
        Nothing -> Spec.assertFailure s "stack id should resolve"
        Just obj -> do
          Spec.assertEqWith s "one Mountain tapped" (S.tappedCount S.alice gs) 1
          -- The `you` entry alongside it is CR 109.5's and the `self` entry CR
          -- 201.5's, both stamped for every spell rather than chosen -- so these
          -- three are the whole of the recipients the cast bound, and nothing was
          -- asked for to get the other two. `self` is the STACK object's own id,
          -- which is what CR 608.2 resolves.
          Spec.assertEqWith
            s
            "the Piker is the target, alice is CR 109.5's you, and CR 201.5's self is the spell on the stack"
            (Binding.targetsOf (Object.bindings obj))
            ( Map.fromList
                [ (SlotName.MkSlotName (Text.pack "target"), Set.singleton (Recipient.ToCreature (S.pikerOf base))),
                  (Binding.you, Set.singleton (Recipient.ToPlayer S.alice)),
                  (Binding.triggerSource, Set.singleton (Recipient.ToObject top))
                ]
            )

  Spec.it s "an illegal target answer makes the cast a no-op" $ do
    mountain <- S.printingOf s registry "Mountain"
    lightningBolt <- S.printingOf s registry "Lightning Bolt"
    let (gs, oid) = S.boltInHand mountain lightningBolt 1 Phase.PrecombatMain
        liar :: Prompt.Prompt r -> r
        liar p = case p of
          Prompt.ChooseTargets _ _ _ sets ->
            fmap (const (Set.singleton (Recipient.ToCreature (ObjectId.MkObjectId 999)))) sets
          _ -> S.identityAnswer p
        after = snd (Engine.runGamePure liar gs (S.cast S.alice oid))
    Spec.assertEqWith s "nothing on the stack" (length (TurnRegisters.stack (GameState.turn after))) 0
    Spec.assertEqWith s "nothing paid" (S.tappedCount S.alice after) 0
  Spec.it s "Panglacial Wurm in the library is castable-while-searching with mana" $ do
    forest <- S.printingOf s registry "Forest"
    panglacialWurm <- S.printingOf s registry "Panglacial Wurm"
    let base = S.landsInPlay forest 7
        (_, gs) = S.addLibraryCard panglacialWurm S.alice base
    Spec.assertEqWith s "one castable-while-searching option" (length (Cast.castableWhileSearching Nothing S.alice gs)) 1
  Spec.it s "with too little mana, Panglacial is not castable-while-searching" $ do
    forest <- S.printingOf s registry "Forest"
    panglacialWurm <- S.printingOf s registry "Panglacial Wurm"
    let base = S.landsInPlay forest 3
        (_, gs) = S.addLibraryCard panglacialWurm S.alice base
    Spec.assertEqWith s "unaffordable, so no options" (length (Cast.castableWhileSearching Nothing S.alice gs)) 0
  Spec.it s "castWhileSearching casts Panglacial from the library onto the stack" $ do
    forest <- S.printingOf s registry "Forest"
    panglacialWurm <- S.printingOf s registry "Panglacial Wurm"
    let base = S.landsInPlay forest 7
        (_, gs) = S.addLibraryCard panglacialWurm S.alice base
        after = snd (Engine.runGamePure castFirstOption gs (Cast.castWhileSearching Nothing S.manaPerformer S.alice))
        onStack = length (filter (nameOnStack (CardName.MkCardName $ Text.pack "Panglacial Wurm") after) (TurnRegisters.stack (GameState.turn after)))
    Spec.assertEqWith s "Panglacial is on the stack" onStack 1
    Spec.assertEqWith s "Panglacial left the library" (S.countByName (CardName.MkCardName $ Text.pack "Panglacial Wurm") S.alice after) 0
    Spec.assertEqWith s "seven Forests tapped to pay {5}{G}{G}" (S.tappedCount S.alice after) 7
  -- CR 734.1 reverses a move from a library TO THE STACK; only a move to any
  -- other zone, a shuffle, a reveal or a look stands.
  -- Cost.keepingLibraryActions once kept the failed state's library wholesale,
  -- which left a refused library cast in no zone at all.
  Spec.it s "CR 734.1 a refused library cast puts Panglacial back in the library" $ do
    forest <- S.printingOf s registry "Forest"
    panglacialWurm <- S.printingOf s registry "Panglacial Wurm"
    let base = S.landsInPlay forest 7
        (wurmId, gs) = S.addLibraryCard panglacialWurm S.alice base
        -- Accepts the offer ONCE: with the Wurm back in the library the search
        -- offers it again, and CR 601.3 lets alice keep declining.
        refuse :: Prompt.Prompt r -> State.State Bool r
        refuse p = case p of
          Prompt.CastWhileSearching _ _ options -> do
            offered <- State.get
            State.put True
            pure (if offered then Nothing else Maybe.listToMaybe options)
          Prompt.ChooseManaSource {} -> pure Nothing
          _ -> pure (S.identityAnswer p)
        after = snd (State.evalState (Engine.runGame refuse gs (Cast.castWhileSearching Nothing S.manaPerformer S.alice)) False)
    Spec.assertEqWith s "CR 734.1 Panglacial is back in the library" (Game.zoneMembers Zone.Library S.alice after) [wurmId]
    Spec.assertEqWith s "nothing on the stack" (length (TurnRegisters.stack (GameState.turn after))) 0
    Spec.assertEqWith s "no Forest tapped" (S.tappedCount S.alice after) 0
    Spec.assertEqWith s "CR 400.7 the same object, never moved" (Game.objectCount after) (Game.objectCount gs)
  -- CR 709.3 ("A player chooses which half of a split card they are casting
  -- before putting it onto the stack") does not stop at the library door, and CR
  -- 601.3 grants a permission to CAST rather than a narrower one: a split card
  -- printing the Panglacial permission on each half offers TWO options during a
  -- search, and picking between them is the player's choice.
  Spec.it s "CR 709.3 a split card offers BOTH halves during a search" $ do
    forest <- S.printingOf s registry "Forest"
    mountain <- S.printingOf s registry "Mountain"
    split <- S.printingOf s registry "Synthetic Glacial Half"
    let (_, withMountain) = S.addPermanent mountain S.alice (S.landsInPlay forest 1)
        (_, gs) = S.addLibraryCard split S.alice withMountain
    Spec.assertEqWith s "both halves offered, by name" (fmap (\(_, name, _) -> name) (Cast.castableWhileSearching Nothing S.alice gs)) [glacialHalf, volcanicHalf]
  -- The control, one Mountain apart from the pair above: CR 709.3a's "Only the
  -- chosen half is evaluated to see if it can be cast" gates each half on its
  -- OWN cost, so a lone Forest reaches {G} and not {R}. Without this, "both
  -- halves offered" is indistinguishable from "the search offers whatever it
  -- finds".
  Spec.it s "CR 709.3a a lone Forest reaches only the {G} half" $ do
    forest <- S.printingOf s registry "Forest"
    split <- S.printingOf s registry "Synthetic Glacial Half"
    let (_, gs) = S.addLibraryCard split S.alice (S.landsInPlay forest 1)
    Spec.assertEqWith s "only the affordable half" (fmap (\(_, name, _) -> name) (Cast.castableWhileSearching Nothing S.alice gs)) [glacialHalf]

  Spec.it s "CR 601.2i casting a spell records a SpellCast event for the caster" $ do
    mountain <- S.printingOf s registry "Mountain"
    lightningBolt <- S.printingOf s registry "Lightning Bolt"
    let (gs, oid) = S.boltInHand mountain lightningBolt 1 Phase.PrecombatMain
        after = S.runPure S.identityAnswer gs (S.cast S.alice oid)
        casts = fmap SpellWasCast.player (Maybe.mapMaybe Game.castOf (S.eventsOf after))
    Spec.assertEqWith s "no cast before" (Maybe.mapMaybe Game.castOf (S.eventsOf gs)) []
    Spec.assertEqWith s "exactly one cast, by alice" casts [S.alice]
  Spec.it s "CR 601.2i a cast that is rejected records nothing" $ do
    -- A Bolt with no mana available: legalActions would never offer it, and
    -- castSpell's payment fails, so no event is recorded.
    mountain <- S.printingOf s registry "Mountain"
    lightningBolt <- S.printingOf s registry "Lightning Bolt"
    let (gs, oid) = S.boltInHand mountain lightningBolt 0 Phase.PrecombatMain
        after = S.runPure S.identityAnswer gs (S.cast S.alice oid)
    Spec.assertEqWith s "no cast recorded" (Maybe.mapMaybe Game.castOf (S.eventsOf after)) []

-- Chooses this value of X and aims every target slot at bob; other prompts take
-- the identity fallback. Casing on a GADT prompt with an identityAnswer default
-- is the liar pattern from the illegal-target test.
answerXOf :: Natural.Type.Natural -> Prompt.Prompt r -> r
answerXOf n p = case p of
  Prompt.ChooseX {} -> XDecision.Announces n
  Prompt.ChooseTargets _ _ _ sets -> fmap (const (Set.singleton (Recipient.ToPlayer S.bob))) sets
  _ -> S.identityAnswer p

-- Discards from the BACK of hand. Deliberately unlike every fallback, so the
-- CR 514.2 test proves the prompted choice is actually honored.
discardLastAnswer :: Prompt.Prompt r -> r
discardLastAnswer p = case p of
  Prompt.ChooseDiscard _ _ ids n _ -> lastN n ids
  _ -> S.identityAnswer p

lastN :: Natural.Type.Natural -> [a] -> [a]
lastN n xs = reverse (List.genericTake n (reverse xs))

-- Bob draws to eight, then discards at cleanup under discardLastAnswer.
bobDiscardChoice :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> m (GameState.GameState, [ObjectId.ObjectId])
bobDiscardChoice s registry = do
  matchup <- S.redRed (S.printingOf s registry)
  let start = Setup.emptyGame S.bothPlayers
      steps = do
        Setup.newGame S.performer matchup
        State.modify' $ \gs ->
          gs
            { GameState.turn =
                (GameState.turn gs)
                  { TurnRegisters.activePlayer = S.bob,
                    TurnRegisters.turnNumber = 2
                  }
            }
        S.drawStep
        beforeCleanup <- State.gets (Game.zoneMembers Zone.Hand S.bob)
        Engine.runTurnBasedActions (Phase.Ending EndingStep.Cleanup)
        pure beforeCleanup
      (held, final) = Engine.runGamePure discardLastAnswer start steps
  pure (final, held)

discardSpec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
discardSpec s registry = Spec.describe s "Discard" $ do
  Spec.it s "CR 514.2 discard trims to hand size" $ do
    (final, _held) <- bobDiscardChoice s registry
    Spec.assertEqWith s "hand" (S.handSize S.bob final) 7
  Spec.it s "CR 514.2 the prompted choice is honored" $ do
    (final, held) <- bobDiscardChoice s registry
    let kept = Game.zoneMembers Zone.Hand S.bob final
        -- discardLastAnswer pitched the last card, so the first seven of the
        -- pre-cleanup hand are exactly what survives. Ids are stable here:
        -- the kept cards never changed zones.
        expected = take 7 held
    Spec.assertEqWith s "kept the front seven" kept expected

-- Put one card of a printing into alice's hand over an existing board, in a main
-- phase with priority.
handInPlay :: Printing.Printing -> GameState.GameState -> (GameState.GameState, ObjectId.ObjectId)
handInPlay printing board =
  let (printingId, boardP) = Game.intern printing board
      (oid, g1) = Game.freshObjectId boardP
      (ts, g2) = Game.freshTimestamp g1
      obj =
        (Game.cardObject oid S.alice printingId Zone.Hand ts)
          { Object.sickness = Sickness.Settled S.alice
          }
   in ( g2
          { GameState.objects = Map.insert oid obj (GameState.objects g2),
            GameState.hand = Map.insertWith (<>) S.alice (Seq.singleton oid) (GameState.hand g2),
            GameState.turn =
              (GameState.turn g2)
                { TurnRegisters.phase = Phase.PrecombatMain,
                  TurnRegisters.activePlayer = S.alice,
                  TurnRegisters.priority = Just S.alice
                }
          },
        oid
      )

magicalHackSpec :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> n ()
magicalHackSpec s registry = Spec.describe s "MagicalHack" $ do
  Spec.it s "CR 601.2c Magical Hack with no legal target is uncastable" $ do
    magicalHack <- S.printingOf s registry "Magical Hack"
    let (gs, hackId) = handInPlay magicalHack (Setup.emptyGame S.bothPlayers)
    -- Empty battlefield and stack: SpellOrPermanentTarget has no legal
    -- recipient (and there is no mana either), so it is uncastable.
    Spec.assertBool s (not (S.castable S.alice hackId gs)) "no target -> uncastable"

-- Answers Prompt.ChooseX with the affordability bound the prompt carries, and
-- records that bound in the State. The log is how a test sees a payload nothing
-- on the board records; answering WITH it is what proves the bound is payable
-- rather than merely reported. Aims every target slot at bob, and takes the
-- identity fallback elsewhere (the liar pattern answerXOf uses).
answerAtBound :: Prompt.Prompt r -> State.State [Natural.Type.Natural] r
answerAtBound p = case p of
  Prompt.ChooseX _ _ _ _ _ bound -> do
    State.modify' (\seen -> seen <> [bound])
    pure (XDecision.Announces bound)
  Prompt.ChooseTargets _ _ _ sets -> pure (fmap (const (Set.singleton (Recipient.ToPlayer S.bob))) sets)
  _ -> pure (S.identityAnswer p)

-- Announces ONE MORE than the bound -- legal under CR 601.2b and unaffordable by
-- construction, whatever the board is.
answerAboveBound :: Prompt.Prompt r -> r
answerAboveBound p = case p of
  Prompt.ChooseX _ _ _ _ _ bound -> XDecision.Announces (bound + 1)
  Prompt.ChooseTargets _ _ _ sets -> fmap (const (Set.singleton (Recipient.ToPlayer S.bob))) sets
  _ -> S.identityAnswer p

-- answerAtBound and answerAboveBound in one, COUNTING the CR 601.2c target
-- questions the cast asks: `offset` 0 announces the bound and 1 announces one
-- past it. The count is the only way a test can see a step the cast did NOT
-- take, since a cast reversed at CR 601.2h leaves a board identical to one
-- reversed earlier.
answerAtBoundOffsetCounting :: Natural.Type.Natural -> Prompt.Prompt r -> State.State Int r
answerAtBoundOffsetCounting offset p = case p of
  Prompt.ChooseX _ _ _ _ _ bound -> pure (XDecision.Announces (bound + offset))
  Prompt.ChooseTargets _ _ _ sets -> do
    State.modify' (+ 1)
    pure (fmap (const (Set.singleton (Recipient.ToPlayer S.bob))) sets)
  _ -> pure (S.identityAnswer p)

-- How many cards of this name sit in alice's hand (the reject-not-repair no-op
-- check: a cast that reverses leaves the card exactly where it was).
inHandNamed :: String -> GameState.GameState -> Int
inHandNamed name gs = length (filter (nameOnStack (CardName.MkCardName $ Text.pack name) gs) (Game.zoneMembers Zone.Hand S.alice gs))

blazeSpec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
blazeSpec s registry = Spec.describe s "Blaze" $ do
  Spec.it s "Blaze at an unaffordable X is a no-op (reject-not-repair)" $ do
    blaze <- S.printingOf s registry "Blaze"
    mountain <- S.printingOf s registry "Mountain"
    let (gs0, oid) = S.handOne blaze (S.landsInPlay mountain 1)
        after = snd (Engine.runGamePure (answerXOf 3) gs0 (S.cast S.alice oid))
    Spec.assertEqWith s "still in hand" (inHandNamed "Blaze" after) 1
    Spec.assertEqWith s "no mana spent" (S.tappedCount S.alice after) 0
    Spec.assertEqWith s "Bob unharmed" (S.lifeOf S.bob after) (Just 20)
  -- The bound is what the BOARD can pay, so it moves with the board: {X}{R}
  -- off four Mountains admits X=3, off six admits X=5, and off the one
  -- Mountain that only just makes Blaze castable admits nothing but CR
  -- 601.2b's floor. No constant, and nothing read off the printed cost,
  -- satisfies all three (#417).
  Spec.it s "CR 601.2b the ChooseX bound is the greatest X the board can pay" $ do
    blaze <- S.printingOf s registry "Blaze"
    mountain <- S.printingOf s registry "Mountain"
    let boundsOff n =
          let (gs0, oid) = S.handOne blaze (S.landsInPlay mountain n)
           in State.execState (Engine.runGame answerAtBound gs0 (S.cast S.alice oid)) []
    Spec.assertEqWith s "four Mountains bound X at 3" (boundsOff 4) [3]
    Spec.assertEqWith s "six Mountains bound X at 5" (boundsOff 6) [5]
    Spec.assertEqWith s "one Mountain bounds X at 0" (boundsOff 1) [0]
  -- The assertion that keeps the bound honest. It is ADVISORY: CR 601.2b lets
  -- the player announce the value of the variable freely, so one more than the
  -- bound is announced, is unaffordable, and reverses the whole casting (CR
  -- 601.2) exactly as any other unaffordable value does. A bound quietly
  -- turned into a clamp would deal 3 damage and tap four Mountains here.
  Spec.it s "CR 601.2b the bound does not clamp: X one above it is a no-op" $ do
    blaze <- S.printingOf s registry "Blaze"
    mountain <- S.printingOf s registry "Mountain"
    let (gs0, oid) = S.handOne blaze (S.landsInPlay mountain 4)
        after = snd (Engine.runGamePure answerAboveBound gs0 (S.cast S.alice oid))
    Spec.assertEqWith s "still in hand" (inHandNamed "Blaze" after) 1
    Spec.assertEqWith s "no mana spent" (S.tappedCount S.alice after) 0
    Spec.assertEqWith s "Bob unharmed" (S.lifeOf S.bob after) (Just 20)
  -- WHERE the reversal happens, which the no-op above cannot see. CR 601.2 puts
  -- the reversal at the step the player "is unable to comply with", and the
  -- announced value of X is the first step that can be one -- every candidate
  -- cost was measured at CR 601.2b's X=0 floor, since that is the only value
  -- castability can know before the announcement exists. So the cast ends there,
  -- and CR 601.2c's target question is never put to a player whose spell is
  -- already lost.
  --
  -- That is the posture castability itself takes -- parun refuses to propose a
  -- cast it cannot pay rather than proposing and reversing at CR 601.2h -- and
  -- carrying it through to the announced X is what leaves Mana.announce
  -- with no cost it has no offer for (#417).
  Spec.it s "CR 601.2 an unaffordable X ends the cast before CR 601.2c's targets are asked for" $ do
    blaze <- S.printingOf s registry "Blaze"
    mountain <- S.printingOf s registry "Mountain"
    let (gs0, oid) = S.handOne blaze (S.landsInPlay mountain 4)
        asked offset = State.execState (Engine.runGame (answerAtBoundOffsetCounting offset) gs0 (S.cast S.alice oid)) 0
    Spec.assertEqWith s "at the bound the cast goes on and asks for its target" (asked 0) 1
    Spec.assertEqWith s "one above it, there is nothing left to target for" (asked 1) 0
  -- The bound is measured at CR 601.2f's TOTAL, not on the printed cost:
  -- Thalia's "noncreature spells cost {1} more" (AnyPlayer-scoped, so her own
  -- controller pays it too) eats one of the four Mountains, and the board that
  -- admitted X=3 above admits only X=2.
  Spec.it s "CR 601.2f a cost increase lowers the ChooseX bound" $ do
    blaze <- S.printingOf s registry "Blaze"
    mountain <- S.printingOf s registry "Mountain"
    thalia <- S.printingOf s registry "Thalia, Guardian of Thraben"
    let (gs0, oid) = S.handOne blaze (snd (S.addPermanent thalia S.alice (S.landsInPlay mountain 4)))
        cast = do S.cast S.alice oid; Stack.resolveTop
        bounds = State.execState (Engine.runGame answerAtBound gs0 cast) []
        after = snd (State.evalState (Engine.runGame answerAtBound gs0 cast) [])
    Spec.assertEqWith s "the taxed bound is 2" bounds [2]
    Spec.assertEqWith s "Bob at 18" (S.lifeOf S.bob after) (Just 18)
    Spec.assertEqWith s "four Mountains paid {2}{R} plus Thalia's {1}" (S.tappedCount S.alice after) 4

-- Vitalizing Cascade ({X}{G}{W} Instant, "You gain X plus 3 life"), the pool's
-- first card whose X is not a bare X: the life-gain's quantity is
-- Plus X (Literal 3), so CR 601.2b's announced value is one summand of a
-- compound quantity rather than the whole of it.
--
-- THE ARITHMETIC, and it is why X=2 and X=1 rather than any other pair. Off five
-- lands 20 life becomes 25 and 24, and no other reading of the printed quantity
-- lands on either: "X plus X" gives 24 and 22, the literal 3 alone gives 23 and
-- 23, and X alone gives 22 and 21. Two values pin both the slope and the
-- intercept, which one cannot -- and X=3 would have been the vacuous choice,
-- since "X plus 3", "X plus X" and "3 plus 3" all reach 26 there.
--
-- Five lands, not the four the announcement costs: CR 601.2b's bound off this
-- board is X=3, so the life total is the value alice NAMED and not the largest
-- one she could have paid for.
vitalizingCascadeSpec :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> n ()
vitalizingCascadeSpec s registry = Spec.describe s "VitalizingCascade" $ do
  Spec.it s "CR 119.3 gains X plus 3 life, the announced X inside a sum (CR 107.3a)" $ do
    cascade <- S.printingOf s registry "Vitalizing Cascade"
    forest <- S.printingOf s registry "Forest"
    plains <- S.printingOf s registry "Plains"
    let board = snd (S.addPermanent plains S.alice (snd (S.addPermanent plains S.alice (S.landsInPlay forest 3))))
        (gs0, oid) = S.handOne cascade board
        gainedAt x = snd (Engine.runGamePure (answerXOf x) gs0 (do S.cast S.alice oid; Stack.resolveTop))
        atTwo = gainedAt 2
    Spec.assertEqWith s "alice at 25, so X=2 was read as one summand of X+3" (S.lifeOf S.alice atTwo) (Just 25)
    Spec.assertEqWith s "and at 24 for X=1, which fixes the summand as X and not another 3" (S.lifeOf S.alice (gainedAt 1)) (Just 24)
    Spec.assertEqWith s "bob untouched, the gain being the controller's own" (S.lifeOf S.bob atTwo) (Just 20)
    Spec.assertEqWith s "four of the five lands paid {2}{G}{W}" (S.tappedCount S.alice atTwo) 4
    Spec.assertEqWith s "and it resolved out of hand" (inHandNamed "Vitalizing Cascade" atTwo) 0

-- Corrosive Gale ({X}{G/P} Sorcery, "Corrosive Gale deals X damage to each
-- creature with flying"), the only card in the pool -- and one of only two ever
-- printed, the other being Postmortem Lunge -- carrying CR 107.3's {X} beside
-- CR 107.4f's Phyrexian symbol. That pairing is what makes CR 601.2b's two
-- announcements measure the same cost or visibly disagree, and #417 was the
-- disagreement: castability was gated at X=0 while the Phyrexian announcement
-- ran on the value the player named.
--
-- THE ARITHMETIC, stated once because every board below is Forests and nothing
-- else. At the announced X the total is {X}{G/P}, and CR 601.2b's two nonhybrid
-- equivalents of that are X+1 mana (paying the {G}) or X mana plus 2 life. Off n
-- untapped Forests at 20 life the mana route therefore admits X <= n-1 and the
-- life route X <= n, so the greatest payable X is n. A bound that counted only
-- mana -- the obvious wrong implementation -- would answer n-1 on every one of
-- them.
corrosiveGaleSpec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
corrosiveGaleSpec s registry = Spec.describe s "CorrosiveGale" $ do
  Spec.it s "CR 601.2b the ChooseX bound counts CR 107.4f's 2-life route" $ do
    gale <- S.printingOf s registry "Corrosive Gale"
    forest <- S.printingOf s registry "Forest"
    let boundsOff n =
          let (gs0, oid) = S.handOne gale (S.landsInPlay forest n)
           in State.execState (Engine.runGame answerAtBound gs0 (S.cast S.alice oid)) []
    Spec.assertEqWith s "three Forests bound X at 3, not the 2 the mana alone buys" (boundsOff 3) [3]
    Spec.assertEqWith s "two Forests bound X at 2, not 1" (boundsOff 2) [2]
  -- The CR 118.13a half of #417. One above the bound leaves NEITHER of CR
  -- 601.2b's two resolutions payable, so there is nothing to announce and the
  -- whole casting reverses (CR 601.2). Announcing it is legal all the same --
  -- CR 601.2b lets the player announce the value of the variable, and the bound
  -- is information rather than a clamp.
  --
  -- The life assertion is the one that carries the CR 118.13a claim: an engine
  -- that answered the unpayable announcement for the player would have committed
  -- one of the two routes, and the reversal has to give it back.
  Spec.it s "CR 118.13a X one above the bound announces nothing and reverses the cast" $ do
    gale <- S.printingOf s registry "Corrosive Gale"
    forest <- S.printingOf s registry "Forest"
    let (gs0, oid) = S.handOne gale (S.landsInPlay forest 3)
        after = snd (Engine.runGamePure answerAboveBound gs0 (S.cast S.alice oid))
    Spec.assertEqWith s "still in hand" (inHandNamed "Corrosive Gale" after) 1
    Spec.assertEqWith s "no Forest tapped" (S.tappedCount S.alice after) 0
    Spec.assertEqWith s "and no life paid for the {G/P}" (S.lifeOf S.alice after) (Just 20)

-- CR 700.2a: an illegal mode can't be chosen, so a modal spell is castable when
-- at least `count` of its modes are fillable -- not when every mode's slots are.
-- Chaos Charm has three modes (destroy target Wall / damage target creature /
-- give target creature haste); the falsifier is castability via the damage or
-- haste mode with no Wall on the board at all.
modalCastSpec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
modalCastSpec s registry = Spec.describe s "ModalCast" $ do
  Spec.it s "CR 700.2a Chaos Charm is castable off its non-Wall modes with no Wall in play" $ do
    chaosCharm <- S.printingOf s registry "Chaos Charm"
    mountain <- S.printingOf s registry "Mountain"
    piker <- S.printingOf s registry "Goblin Piker"
    let (gs0, oid) = S.handOne chaosCharm (S.landsInPlay mountain 1)
        (_, gs1) = S.addPermanent piker S.alice gs0
    Spec.assertBool s (S.castable S.alice oid gs1) "castable via the damage/haste mode"
  Spec.it s "CR 700.2a Chaos Charm is not castable with no creature on the board at all" $ do
    chaosCharm <- S.printingOf s registry "Chaos Charm"
    mountain <- S.printingOf s registry "Mountain"
    let (gs0, oid) = S.handOne chaosCharm (S.landsInPlay mountain 1)
    Spec.assertBool s (not (S.castable S.alice oid gs0)) "no mode is fillable"

-- Dream's Grip's two modes, in printed order (CR 700.2 /
-- data/cards/dreams-grip.json):
--   0. "Tap target permanent."   -- slot "tapped"
--   1. "Untap target permanent." -- slot "untapped"
-- plus "Entwine {1}" (CR 702.42).
--
-- The board: alice has `lands` untapped `land`s, bob has a Goblin Piker
-- (untapped) and a Wall of Stone (TAPPED), and `modal` is in alice's hand.
-- The two victims start in OPPOSITE tap states on purpose -- an entwined cast
-- that tapped the Piker and untapped the Wall leaves a board that neither mode
-- alone can produce, and that a cast which fused the two slots could not produce
-- either.
--
-- `land` and `modal` are parameters rather than Island and Dream's Grip because
-- Synthetic Twofold Braid prints Dream's Grip's two modes over Forests, so the
-- two-entwine-ability group below reads its board off this one.
entwineBoard ::
  Printing.Printing ->
  Printing.Printing ->
  Printing.Printing ->
  Printing.Printing ->
  Int ->
  (GameState.GameState, ObjectId.ObjectId, ObjectId.ObjectId, ObjectId.ObjectId)
entwineBoard land modal piker wallOfStone lands =
  let (pikerId, gs1) = S.addPermanent piker S.bob (S.landsInPlay land lands)
      (wallId, gs2) = S.addPermanent wallOfStone S.bob gs1
      (gs, spellId) = S.handOne modal (S.tapObject wallId gs2)
   in (gs, spellId, pikerId, wallId)

tapSlot :: SlotName.SlotName
tapSlot = SlotName.MkSlotName (Text.pack "tapped")

-- Answers CR 702.42a's entwine question with `decision`, aims mode 0's "tapped"
-- slot at `toTap` and every other slot -- which for Dream's Grip is mode 1's
-- "untapped", its only other one -- at `toUntap`, and defers everything else to
-- S.identityAnswer, so the MODE choice on a declined cast is identityAnswer's
-- (the first legal mode, which is the tap one).
grips ::
  EntwineDecision.EntwineDecision ->
  ObjectId.ObjectId ->
  ObjectId.ObjectId ->
  Prompt.Prompt r ->
  r
grips decision toTap toUntap p = case p of
  Prompt.ChooseEntwine {} -> decision
  Prompt.ChooseTargets _ _ _ sets ->
    Map.mapWithKey (\slot _ -> Set.singleton (Recipient.ToObject (if slot == tapSlot then toTap else toUntap))) sets
  _ -> S.identityAnswer p

-- Was CR 702.42a's question actually put to the player, and what did they say?
entwineAnnouncements :: [Response.Response] -> [EntwineDecision.EntwineDecision]
entwineAnnouncements = Maybe.mapMaybe (\response -> case response of Response.AnnouncedEntwine d -> Just d; _ -> Nothing)

-- Cast and resolve in one go, keeping the transcript -- the ManaSpec shape, so
-- an assertion about a prompt reads the answers actually given rather than
-- reaching past the prompt.
castAndResolve ::
  (Stack.HasCallStack) =>
  (forall r. Prompt.Prompt r -> r) ->
  GameState.GameState ->
  ObjectId.ObjectId ->
  ([Response.Response], GameState.GameState)
castAndResolve answer gs oid =
  let ((_, cast), asked) = Replay.record answer gs (S.cast S.alice oid)
   in (asked, snd (S.runPureWith answer cast Stack.resolveTop))

-- CR 702.42: entwine, the first keyword that decides a modal spell's SELECTION
-- while it is being cast rather than reading it off the card.
entwineSpec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
entwineSpec s registry = Spec.describe s "Entwine" $ do
  -- CR 702.42a's "you MAY choose all modes": declining is a real answer, and
  -- it leaves the printed ChooseExactly 1 alone.
  Spec.it s "CR 702.42a declining entwine chooses one mode: the Piker is tapped, the Wall stays tapped" $ do
    island <- S.printingOf s registry "Island"
    dreamsGrip <- S.printingOf s registry "Dream's Grip"
    piker <- S.printingOf s registry "Goblin Piker"
    wallOfStone <- S.printingOf s registry "Wall of Stone"
    let (gs, spellId, pikerId, wallId) = entwineBoard island dreamsGrip piker wallOfStone 2
        (asked, after) = castAndResolve (grips EntwineDecision.Declines pikerId wallId) gs spellId
    Spec.assertEqWith s "the player was asked, and declined" (entwineAnnouncements asked) [EntwineDecision.Declines]
    Spec.assertEqWith s "mode 0 tapped the Piker" (tapStateOf pikerId after) (Just TapState.Tapped)
    Spec.assertEqWith s "mode 1 never ran, so the Wall is still tapped" (tapStateOf wallId after) (Just TapState.Tapped)
    Spec.assertEqWith s "only {U} was paid, so one Island is still untapped" (S.tappedCount S.alice after) 1
  -- CR 702.42a's "instead of just the number specified": paying widens the
  -- selection from the printed one to ALL of them.
  Spec.it s "CR 702.42a paying entwine chooses both modes: the Piker is tapped AND the Wall is untapped" $ do
    island <- S.printingOf s registry "Island"
    dreamsGrip <- S.printingOf s registry "Dream's Grip"
    piker <- S.printingOf s registry "Goblin Piker"
    wallOfStone <- S.printingOf s registry "Wall of Stone"
    let (gs, spellId, pikerId, wallId) = entwineBoard island dreamsGrip piker wallOfStone 2
        (asked, after) = castAndResolve (grips EntwineDecision.Entwines pikerId wallId) gs spellId
    Spec.assertEqWith s "the player was asked, and entwined" (entwineAnnouncements asked) [EntwineDecision.Entwines]
    Spec.assertEqWith s "mode 0 tapped the Piker" (tapStateOf pikerId after) (Just TapState.Tapped)
    Spec.assertEqWith s "mode 1 untapped the Wall" (tapStateOf wallId after) (Just TapState.Untapped)
    Spec.assertEqWith s "{U} plus the entwine {1}: both Islands are tapped" (S.tappedCount S.alice after) 2
  -- CR 702.42b: "If the entwine cost was paid, follow the text of each of the
  -- modes in the order written on the card when the spell resolves." Aiming
  -- BOTH slots at one untapped permanent is what makes the order observable:
  -- tap-then-untap ends untapped, and untap-then-tap ends tapped.
  Spec.it s "CR 702.42b both modes aimed at one untapped Piker resolve tap-then-untap, leaving it untapped" $ do
    island <- S.printingOf s registry "Island"
    dreamsGrip <- S.printingOf s registry "Dream's Grip"
    piker <- S.printingOf s registry "Goblin Piker"
    wallOfStone <- S.printingOf s registry "Wall of Stone"
    let (gs, spellId, pikerId, _) = entwineBoard island dreamsGrip piker wallOfStone 2
        (_, after) = castAndResolve (grips EntwineDecision.Entwines pikerId pikerId) gs spellId
    Spec.assertEqWith s "the untap mode ran last, as printed, so the Piker ends untapped" (tapStateOf pikerId after) (Just TapState.Untapped)
  -- CR 601.2b/601.2f-h: the additional cost is a real cost. With one Island
  -- there is {U} and nothing more, so entwining is not on offer at all -- and
  -- the ordinary modal cast still is.
  Spec.it s "CR 702.42a with only {U} available the entwine option is not offered, and the ordinary cast still is" $ do
    island <- S.printingOf s registry "Island"
    dreamsGrip <- S.printingOf s registry "Dream's Grip"
    piker <- S.printingOf s registry "Goblin Piker"
    wallOfStone <- S.printingOf s registry "Wall of Stone"
    let (gs, spellId, pikerId, wallId) = entwineBoard island dreamsGrip piker wallOfStone 1
        -- An interpreter that WOULD entwine: it never gets the chance, which
        -- is what makes this discriminating rather than a restatement of the
        -- answerer.
        (asked, after) = castAndResolve (grips EntwineDecision.Entwines pikerId wallId) gs spellId
    Spec.assertBool s (S.castable S.alice spellId gs) "the spell is still castable"
    Spec.assertEqWith s "no entwine question was put" (entwineAnnouncements asked) []
    Spec.assertEqWith s "mode 0 tapped the Piker" (tapStateOf pikerId after) (Just TapState.Tapped)
    Spec.assertEqWith s "and mode 1 never ran: the Wall is still tapped" (tapStateOf wallId after) (Just TapState.Tapped)
  -- The gate itself, asked directly, so the two arms of "is entwining
  -- available" are pinned apart from the cast that consumes them.
  Spec.it s "CR 702.42a Cast.entwineOffer is the {1} with two Islands and Nothing with one" $ do
    island <- S.printingOf s registry "Island"
    dreamsGrip <- S.printingOf s registry "Dream's Grip"
    piker <- S.printingOf s registry "Goblin Piker"
    wallOfStone <- S.printingOf s registry "Wall of Stone"
    let (rich, richSpell, _, _) = entwineBoard island dreamsGrip piker wallOfStone 2
        (poor, poorSpell, _, _) = entwineBoard island dreamsGrip piker wallOfStone 1
    Spec.assertEqWith
      s
      "two Islands: the additional cost is {1}"
      (Cast.entwineOffer ManaSpending.AsProduced S.alice richSpell (candidatePairs (Cost.candidateCostsFor S.alice (S.printingName dreamsGrip) richSpell rich)) (Cast.pricedBoard S.alice richSpell rich))
      (Just (Cost.Type.MkCost {Cost.Type.mana = Just (ManaCost.MkManaCost [ManaSymbol.Generic 1]), Cost.Type.components = []}))
    Spec.assertEqWith s "one Island: unaffordable, so not offered" (Cast.entwineOffer ManaSpending.AsProduced S.alice poorSpell (candidatePairs (Cost.candidateCostsFor S.alice (S.printingName dreamsGrip) poorSpell poor)) (Cast.pricedBoard S.alice poorSpell poor)) Nothing
  -- CR 702.42 states no limit on how many entwine abilities an object has --
  -- contrast CR 702.41b for affinity and CR 702.43b for modular, which each say
  -- what multiple instances do -- and CR 118.8a's "any number of additional
  -- costs may be applied to a spell as it's being cast" makes two of them a SUM,
  -- not a choice. No printing has two (Scryfall keyword:entwine, 2026-08-21:
  -- every hit prints a single entwine ability), so Synthetic Twofold Braid
  -- (data/cards/synthetic-twofold-braid.json) is Dream's Grip's two modes for
  -- {G}, printing "Entwine {2}" AND "Entwine {1}{G}".
  --
  -- Entwining therefore costs {G} plus {1}{G} plus {2}: five mana, two green.
  -- Five Forests pay it exactly, so the tapped count is what tells the sum from
  -- either cost alone -- {G} plus one of them is three mana, and a board of five
  -- would leave two Forests standing.
  Spec.it s "CR 118.8a two entwine abilities sum: entwining the Braid taps all five Forests" $ do
    forest <- S.printingOf s registry "Forest"
    braid <- S.printingOf s registry "Synthetic Twofold Braid"
    piker <- S.printingOf s registry "Goblin Piker"
    wallOfStone <- S.printingOf s registry "Wall of Stone"
    let (gs, spellId, pikerId, wallId) = entwineBoard forest braid piker wallOfStone 5
        (asked, after) = castAndResolve (grips EntwineDecision.Entwines pikerId wallId) gs spellId
    Spec.assertEqWith s "{G} plus the entwine {1}{G} plus the entwine {2}: all five Forests are tapped" (S.tappedCount S.alice after) 5
    Spec.assertEqWith s "mode 0 tapped the Piker" (tapStateOf pikerId after) (Just TapState.Tapped)
    Spec.assertEqWith s "mode 1 untapped the Wall" (tapStateOf wallId after) (Just TapState.Untapped)
    Spec.assertEqWith s "the player was asked once, at the combined price, and entwined" (entwineAnnouncements asked) [EntwineDecision.Entwines]
  -- The negative, one Forest away from the board above and identical otherwise:
  -- four mana pays {G} plus EITHER entwine cost but not both, so under CR 118.8a
  -- entwining is not on offer. An engine that read one of the two costs would
  -- offer it here, which is what makes this the discriminating case.
  Spec.it s "CR 118.8a with four Forests neither entwine cost alone is enough, so nothing is offered" $ do
    forest <- S.printingOf s registry "Forest"
    braid <- S.printingOf s registry "Synthetic Twofold Braid"
    piker <- S.printingOf s registry "Goblin Piker"
    wallOfStone <- S.printingOf s registry "Wall of Stone"
    let (gs, spellId, pikerId, wallId) = entwineBoard forest braid piker wallOfStone 4
        -- An interpreter that WOULD entwine, entwineSpec's shape above: it
        -- never gets the chance.
        (asked, after) = castAndResolve (grips EntwineDecision.Entwines pikerId wallId) gs spellId
    Spec.assertEqWith s "mode 1 never ran, so the Wall is still tapped" (tapStateOf wallId after) (Just TapState.Tapped)
    Spec.assertEqWith s "mode 0 tapped the Piker, so the ordinary cast did happen" (tapStateOf pikerId after) (Just TapState.Tapped)
    Spec.assertEqWith s "only {G} was paid: three Forests are still untapped" (S.tappedCount S.alice after) 1
    Spec.assertBool s (S.castable S.alice spellId gs) "the spell is still castable"
    Spec.assertEqWith s "no entwine question was put" (entwineAnnouncements asked) []
  -- The gate itself, so the summed cost is pinned rather than inferred from the
  -- mana it consumed. The mana parts CONCATENATE in ascending Set order
  -- (Cost.plus), which puts {1}{G} before {2}.
  Spec.it s "CR 601.2f Cast.entwineOffer is the two entwine costs summed" $ do
    forest <- S.printingOf s registry "Forest"
    braid <- S.printingOf s registry "Synthetic Twofold Braid"
    piker <- S.printingOf s registry "Goblin Piker"
    wallOfStone <- S.printingOf s registry "Wall of Stone"
    let (gs, spellId, _, _) = entwineBoard forest braid piker wallOfStone 5
    Spec.assertEqWith
      s
      "five Forests: the additional cost is {1}{G} plus {2}"
      (Cast.entwineOffer ManaSpending.AsProduced S.alice spellId (candidatePairs (Cost.candidateCostsFor S.alice (S.printingName braid) spellId gs)) (Cast.pricedBoard S.alice spellId gs))
      ( Just
          ( Cost.Type.MkCost
              { Cost.Type.mana =
                  Just
                    ( ManaCost.MkManaCost
                        [ ManaSymbol.Generic 1,
                          ManaSymbol.OfType (ManaType.Colored Color.Green),
                          ManaSymbol.Generic 2
                        ]
                    ),
                Cost.Type.components = []
              }
          )
      )
  -- A card with no entwine is never asked, which is the other half of "where
  -- the rules leave nothing to ask, don't prompt".
  Spec.it s "CR 702.42a a modal spell without entwine (Chaos Charm) is never offered one" $ do
    mountain <- S.printingOf s registry "Mountain"
    chaosCharm <- S.printingOf s registry "Chaos Charm"
    piker <- S.printingOf s registry "Goblin Piker"
    let (gs0, spellId) = S.handOne chaosCharm (S.landsInPlay mountain 3)
        (_, gs) = S.addPermanent piker S.bob gs0
    Spec.assertEqWith s "no entwine cost to offer" (Cast.entwineOffer ManaSpending.AsProduced S.alice spellId (candidatePairs (Cost.candidateCostsFor S.alice (S.printingName chaosCharm) spellId gs)) (Cast.pricedBoard S.alice spellId gs)) Nothing

-- Jilt (Scryfall, 2026-10-10): {1}{U} Instant, "Kicker {1}{R}. Return target
-- creature to its owner's hand. If this spell was kicked, it deals 2 damage to
-- another target creature." Alice has two Islands and two Mountains; bob has a
-- Hill Giant and, when `bears`, a Grizzly Bears.
jiltBoard :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> Bool -> m (GameState.GameState, ObjectId.ObjectId, ObjectId.ObjectId, ObjectId.ObjectId)
jiltBoard s registry bears = do
  island <- S.printingOf s registry "Island"
  mountain <- S.printingOf s registry "Mountain"
  jilt <- S.printingOf s registry "Jilt"
  hillGiant <- S.printingOf s registry "Hill Giant"
  grizzlyBears <- S.printingOf s registry "Grizzly Bears"
  let (giantId, withGiant) = S.addPermanent hillGiant S.bob (S.landsFor mountain S.alice 2 (S.landsInPlay island 2))
      (bearsId, withBears) = if bears then S.addPermanent grizzlyBears S.bob withGiant else (giantId, withGiant)
      (gs, spellId) = S.handOne jilt withBears
  pure (gs, spellId, giantId, bearsId)

-- Into the Flood Maw in alice's hand with one Island; bob has a Sol Ring and,
-- when `bears`, a Grizzly Bears. The third id is the Bears if there is one, else
-- the Sol Ring.
floodMawBoard :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> Bool -> m (GameState.GameState, ObjectId.ObjectId, ObjectId.ObjectId)
floodMawBoard s registry bears = do
  island <- S.printingOf s registry "Island"
  maw <- S.printingOf s registry "Into the Flood Maw"
  solRing <- S.printingOf s registry "Sol Ring"
  grizzlyBears <- S.printingOf s registry "Grizzly Bears"
  let (ringId, withRing) = S.addPermanent solRing S.bob (S.landsInPlay island 1)
      (victim, withBears) = if bears then S.addPermanent grizzlyBears S.bob withRing else (ringId, withRing)
      (gs, spellId) = S.handOne maw withBears
  pure (gs, spellId, victim)

-- Promises every gift once, a Food to bob and anything else to carol, by the
-- gift Prompt.ChooseOpponent's promise names, FILTERED out of the offer. bob heads the
-- offer, so carol's card is the answer the fallback would not give.
promisesByGift :: Prompt.Prompt r -> r
promisesByGift p = case p of
  Prompt.ChooseKicker {} -> KickerDecision.Pays 1
  Prompt.ChooseOpponent _ _ _ (Just (PlayerChoice.Promised gift _)) offered ->
    let wanted = if gift == Gift.Food then S.bob else S.carol
     in Maybe.fromMaybe (NonEmpty.head offered) (List.find (== wanted) (NonEmpty.toList offered))
  _ -> S.identityAnswer p

-- Promises the gift `times` times and aims each slot at `victim`, FILTERED out
-- of the offered set, since a Sol Ring is offered as a ToObject.
floodMaws :: Natural.Type.Natural -> ObjectId.ObjectId -> Prompt.Prompt r -> r
floodMaws times victim p = case p of
  Prompt.ChooseKicker {} -> KickerDecision.Pays times
  Prompt.ChooseTargets _ _ _ sets -> Map.map (Set.filter (\x -> elem x [Recipient.ToCreature victim, Recipient.ToObject victim]) . snd) sets
  _ -> S.identityAnswer p

-- Jilt in alice's hand with two Islands and `mountains` Mountains, her Grizzly
-- Bears, and bob's Kopala, Warden of Waves; the ids are Jilt, the Bears and
-- Kopala.
jiltKopalaBoard :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> Int -> m (GameState.GameState, ObjectId.ObjectId, ObjectId.ObjectId, ObjectId.ObjectId)
jiltKopalaBoard s registry mountains = do
  island <- S.printingOf s registry "Island"
  mountain <- S.printingOf s registry "Mountain"
  jilt <- S.printingOf s registry "Jilt"
  bears <- S.printingOf s registry "Grizzly Bears"
  kopala <- S.printingOf s registry "Kopala, Warden of Waves"
  let (bearsId, gs0) = S.addPermanent bears S.alice (S.landsFor mountain S.alice mountains (S.landsInPlay island 2))
      (kopalaId, gs1) = S.addPermanent kopala S.bob gs0
      (gs, spellId) = S.handOne jilt gs1
  pure (gs, spellId, bearsId, kopalaId)

-- Kicks `times` times and pins each of Jilt's slots: "target" at `bounced`,
-- "other" at `damaged`.
jilts :: Natural.Type.Natural -> ObjectId.ObjectId -> ObjectId.ObjectId -> Prompt.Prompt r -> r
jilts times bounced damaged p = case p of
  Prompt.ChooseKicker {} -> KickerDecision.Pays times
  Prompt.ChooseTargets _ _ _ sets -> Map.mapWithKey (\slot _ -> Set.singleton (Recipient.ToCreature (if slot == SlotName.MkSlotName (Text.pack "target") then bounced else damaged))) sets
  _ -> S.identityAnswer p

-- Was CR 702.33a's question actually put to the player, and what did they say?
-- ONE entry per kicker cost the spell offered, in the order they were asked.
kickerAnnouncements :: [Response.Response] -> [KickerDecision.KickerDecision]
kickerAnnouncements = Maybe.mapMaybe (\response -> case response of Response.AnnouncedKicker d -> Just d; _ -> Nothing)

-- CR 702.33b's board: alice has three Plains, two Forests and three Islands --
-- enough for {2}{W} plus BOTH of Sunscape Battlemage's kicker costs, so neither
-- question is withheld for want of mana -- two cards in her library for the {2}{U}
-- payoff to draw, an empty hand but for the Battlemage, and bob has a Bird Maiden
-- (a 1/2 flier) for the {1}{G} payoff to destroy.
battlemageBoard :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> m BattlemageBoard
battlemageBoard s registry = do
  plains <- S.printingOf s registry "Plains"
  forest <- S.printingOf s registry "Forest"
  island <- S.printingOf s registry "Island"
  battlemage <- S.printingOf s registry "Sunscape Battlemage"
  birdMaiden <- S.printingOf s registry "Bird Maiden"
  let lands = S.landsFor island S.alice 3 (S.landsFor forest S.alice 2 (S.landsInPlay plains 3))
      (_, withFlier) = S.addPermanent birdMaiden S.bob lands
      (_, withLibrary1) = S.addLibraryCard plains S.alice withFlier
      (_, withLibrary2) = S.addLibraryCard forest S.alice withLibrary1
      (gs, spellId) = S.handOne battlemage withLibrary2
  pure (MkBattlemageBoard gs spellId (S.printingName birdMaiden))

-- The board `battlemageBoard` built, its Battlemage and the flier's name to count.
data BattlemageBoard = MkBattlemageBoard GameState.GameState ObjectId.ObjectId CardName.CardName

birdMaidenName :: BattlemageBoard -> CardName.CardName
birdMaidenName (MkBattlemageBoard _ _ name) = name

-- Casts the Battlemage with `answer`, then puts CR 603.3's entry triggers on the
-- stack and resolves them. Twice, because the card prints two and only one of them
-- ever triggers here; resolveTop on an empty stack does nothing.
castBattlemage :: (Stack.HasCallStack) => (forall r. Prompt.Prompt r -> r) -> BattlemageBoard -> ([Response.Response], GameState.GameState)
castBattlemage answer (MkBattlemageBoard gs spellId _) =
  let (asked, after) = castAndResolve answer gs spellId
      drained = S.runPure answer after (Monad.replicateM_ 2 (Engine.settleForPriority >> Stack.resolveTop))
   in (asked, S.settleSba drained)

-- CR 702.33f: kicks ONE of the two costs, told apart by the Cost the prompt
-- carries -- which is the whole of what makes the two questions distinguishable.
kicksGreen :: Prompt.Prompt r -> r
kicksGreen = kicksMatching greenKicker

kicksBlue :: Prompt.Prompt r -> r
kicksBlue = kicksMatching blueKicker

kicksMatching :: Cost.Type.Cost Keyword.Keyword -> Prompt.Prompt r -> r
kicksMatching wanted p = case p of
  Prompt.ChooseKicker _ _ _ keyword _ _ ->
    KickerDecision.Pays (if keyword == Keyword.Kicker wanted then 1 else 0)
  -- One legal target per slot, FILTERED out of the offered set rather than built
  -- by hand, so CR 608.2b sees the recipient the prompt offered.
  Prompt.ChooseTargets _ _ _ sets -> Map.map (Set.take 1 . snd) sets
  _ -> S.identityAnswer p

greenKicker :: Cost.Type.Cost Keyword.Keyword
greenKicker = manaOnly [ManaSymbol.Generic 1, ManaSymbol.OfType (ManaType.Colored Color.Green)]

blueKicker :: Cost.Type.Cost Keyword.Keyword
blueKicker = manaOnly [ManaSymbol.Generic 2, ManaSymbol.OfType (ManaType.Colored Color.Blue)]

manaOnly :: [ManaSymbol.ManaSymbol] -> Cost.Type.Cost Keyword.Keyword
manaOnly symbols = Cost.Type.MkCost {Cost.Type.mana = Just (ManaCost.MkManaCost symbols), Cost.Type.components = []}

-- How many cards this player holds, which is where the {2}{U} payoff shows up.
handSize :: PlayerId.PlayerId -> GameState.GameState -> Int
handSize pid gs = length (Game.zoneMembers Zone.Hand pid gs)

-- Borrowed Malevolence's two modes, in printed order (CR 700.2 /
-- data/cards/borrowed-malevolence.json):
--   0. "Target creature gets +1/+1 until end of turn." -- slot "boosted"
--   1. "Target creature gets -1/-1 until end of turn." -- slot "weakened"
-- under "Choose one or both --" (ModeSelection.ChooseBetween 1 2), plus
-- "Escalate {2}" (CR 702.120).
--
-- The board: alice has `lands` untapped Swamps, bob has a Hill Giant (3/3) and a
-- Wall of Stone (0/8), and the spell is in alice's hand. Two victims of DIFFERENT
-- sizes, so neither mode's effect can be mistaken for the other's, and the Wall's
-- eight toughness keeps CR 704.5f from destroying it once mode 1 has run.
malevolenceBoard ::
  Printing.Printing ->
  Printing.Printing ->
  Printing.Printing ->
  Printing.Printing ->
  Int ->
  (GameState.GameState, ObjectId.ObjectId, ObjectId.ObjectId, ObjectId.ObjectId)
malevolenceBoard swamp malevolence hillGiant wallOfStone lands =
  let (giantId, gs1) = S.addPermanent hillGiant S.bob (S.landsInPlay swamp lands)
      (wallId, gs2) = S.addPermanent wallOfStone S.bob gs1
      (gs, spellId) = S.handOne malevolence gs2
   in (gs, spellId, giantId, wallId)

boostSlot :: SlotName.SlotName
boostSlot = SlotName.MkSlotName (Text.pack "boosted")

-- Answers CR 601.2b's mode question with `modes`, aims mode 0's "boosted" slot at
-- `toBoost` and mode 1's "weakened" slot at `toWeaken`, and defers everything else
-- to S.identityAnswer.
--
-- The targets are FILTERED out of the offered set rather than built, so an answer
-- that names a recipient the engine never offered cannot slip past CR 608.2b's
-- re-read at resolution as a silent no-op.
malevolences ::
  [Natural.Type.Natural] ->
  ObjectId.ObjectId ->
  ObjectId.ObjectId ->
  Prompt.Prompt r ->
  r
malevolences modes toBoost toWeaken p = case p of
  Prompt.ChooseModes {} -> Seq.fromList (fmap ModeIndex.MkModeIndex modes)
  Prompt.ChooseTargets _ _ _ sets ->
    Map.mapWithKey
      (\slot (_, options) -> Set.filter (== Recipient.ToCreature (if slot == boostSlot then toBoost else toWeaken)) options)
      sets
  _ -> S.identityAnswer p

-- CR 702.120: escalate, the first additional cost whose SIZE is a function of the
-- mode choice CR 601.2b makes one step earlier.
escalateSpec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
escalateSpec s registry = Spec.describe s "Escalate" $ do
  -- CR 702.120a's "for each mode you choose beyond the first": two modes is one
  -- extra {2}, so the cast costs {B} plus {2}. Three Swamps pay it exactly, which
  -- is what tells the escalated total from the printed {B} alone.
  Spec.it s "CR 702.120a both modes cost {B} plus the escalate {2}: all three Swamps are tapped and both modes land" $ do
    swamp <- S.printingOf s registry "Swamp"
    malevolence <- S.printingOf s registry "Borrowed Malevolence"
    hillGiant <- S.printingOf s registry "Hill Giant"
    wallOfStone <- S.printingOf s registry "Wall of Stone"
    let (gs, spellId, giantId, wallId) = malevolenceBoard swamp malevolence hillGiant wallOfStone 3
        (_, after) = castAndResolve (malevolences [0, 1] giantId wallId) gs spellId
    Spec.assertEqWith s "mode 0 gave the Hill Giant +1/+1" (S.powerToughnessOf giantId after) (Just (4, 4))
    Spec.assertEqWith s "mode 1 gave the Wall of Stone -1/-1" (S.powerToughnessOf wallId after) (Just (-1, 7))
    Spec.assertEqWith s "{B} plus the escalate {2}: all three Swamps are tapped" (S.tappedCount S.alice after) 3
  -- The complement, one Swamp away from nothing: the SAME board answered with one
  -- mode pays no escalate cost at all, so an engine charging it per mode rather
  -- than per mode beyond the first is caught here.
  Spec.it s "CR 702.120a one mode costs only {B}: one Swamp is tapped and mode 1 never runs" $ do
    swamp <- S.printingOf s registry "Swamp"
    malevolence <- S.printingOf s registry "Borrowed Malevolence"
    hillGiant <- S.printingOf s registry "Hill Giant"
    wallOfStone <- S.printingOf s registry "Wall of Stone"
    let (gs, spellId, giantId, wallId) = malevolenceBoard swamp malevolence hillGiant wallOfStone 3
        (_, after) = castAndResolve (malevolences [0] giantId wallId) gs spellId
    Spec.assertEqWith s "mode 0 gave the Hill Giant +1/+1" (S.powerToughnessOf giantId after) (Just (4, 4))
    Spec.assertEqWith s "mode 1 never ran, so the Wall of Stone is untouched" (S.powerToughnessOf wallId after) (Just (0, 8))
    Spec.assertEqWith s "only {B} was paid, so two Swamps are still untapped" (S.tappedCount S.alice after) 1
  -- CR 601.2b puts the mode choice BEFORE the cost, so a player holding one Swamp
  -- may still announce both modes -- and CR 601.2e then returns the game to the
  -- moment before the cast was proposed. Nothing is narrowed for them, and nothing
  -- is charged: the rewind is the rule's own answer to an unpayable proposal.
  Spec.it s "CR 601.2e with only {B} the two-mode cast rewinds: no Swamp is tapped and neither creature moves" $ do
    swamp <- S.printingOf s registry "Swamp"
    malevolence <- S.printingOf s registry "Borrowed Malevolence"
    hillGiant <- S.printingOf s registry "Hill Giant"
    wallOfStone <- S.printingOf s registry "Wall of Stone"
    let (gs, spellId, giantId, wallId) = malevolenceBoard swamp malevolence hillGiant wallOfStone 1
        (_, after) = castAndResolve (malevolences [0, 1] giantId wallId) gs spellId
    Spec.assertEqWith s "mode 0 never ran: the Hill Giant is untouched" (S.powerToughnessOf giantId after) (Just (3, 3))
    Spec.assertEqWith s "mode 1 never ran either: the Wall of Stone is untouched" (S.powerToughnessOf wallId after) (Just (0, 8))
    Spec.assertEqWith s "and nothing was paid: the one Swamp is still untapped" (S.tappedCount S.alice after) 0
    Spec.assertBool s (S.castable S.alice spellId gs) "the spell was castable all along"
  -- The other half of the rewind, one Swamp and one board away from the case
  -- above and differing only in the ANSWER: the one-mode cast the player can
  -- afford is still there for them.
  Spec.it s "CR 601.2e the same one-Swamp board casts for one mode: the Hill Giant gets +1/+1" $ do
    swamp <- S.printingOf s registry "Swamp"
    malevolence <- S.printingOf s registry "Borrowed Malevolence"
    hillGiant <- S.printingOf s registry "Hill Giant"
    wallOfStone <- S.printingOf s registry "Wall of Stone"
    let (gs, spellId, giantId, wallId) = malevolenceBoard swamp malevolence hillGiant wallOfStone 1
        (_, after) = castAndResolve (malevolences [0] giantId wallId) gs spellId
    Spec.assertEqWith s "mode 0 gave the Hill Giant +1/+1" (S.powerToughnessOf giantId after) (Just (4, 4))
    Spec.assertEqWith s "mode 1 never ran, so the Wall of Stone is untouched" (S.powerToughnessOf wallId after) (Just (0, 8))
    Spec.assertEqWith s "{B} and nothing more: the one Swamp is tapped" (S.tappedCount S.alice after) 1

-- Explosive Derailment's two modes, in printed order (CR 700.2 /
-- data/cards/explosive-derailment.json):
--   0. "{2} -- Explosive Derailment deals 4 damage to target creature." -- slot
--      "creature"
--   1. "{2} -- Destroy target artifact." -- slot "artifact"
-- under CR 702.172a's spree, which is the printed "Choose one or more --"
-- (ModeSelection.ChooseBetween 1 2) plus CR 700.2h's per-mode costs.
--
-- The board: alice has `lands` untapped Mountains, bob has a Hill Giant (3/3) and
-- a Chromatic Sphere, and the spell is in alice's hand. One victim for each mode,
-- of different card types, so neither mode's effect can be mistaken for the
-- other's.
derailmentBoard ::
  Printing.Printing ->
  Printing.Printing ->
  Printing.Printing ->
  Printing.Printing ->
  Int ->
  (GameState.GameState, ObjectId.ObjectId, ObjectId.ObjectId, ObjectId.ObjectId)
derailmentBoard mountain derailment hillGiant sphere lands =
  let (giantId, gs1) = S.addPermanent hillGiant S.bob (S.landsInPlay mountain lands)
      (sphereId, gs2) = S.addPermanent sphere S.bob gs1
      (gs, spellId) = S.handOne derailment gs2
   in (gs, spellId, giantId, sphereId)

-- Answers CR 601.2b's mode question with `modes` and aims each mode's slot at the
-- one permanent it is for, FILTERED out of the offered set for `malevolences`'
-- reason.
derailments ::
  [Natural.Type.Natural] ->
  ObjectId.ObjectId ->
  ObjectId.ObjectId ->
  Prompt.Prompt r ->
  r
derailments modes toBurn toDestroy p = case p of
  Prompt.ChooseModes {} -> Seq.fromList (fmap ModeIndex.MkModeIndex modes)
  Prompt.ChooseTargets _ _ _ sets ->
    Map.map
      (\(_, options) -> Set.filter (\r -> r == Recipient.ToCreature toBurn || r == Recipient.ToObject toDestroy) options)
      sets
  _ -> S.identityAnswer p

-- CR 702.172: spree, and with it CR 700.2h -- the first additional cost the CARD
-- prints per mode rather than once for the spell.
spreeSpec :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> n ()
spreeSpec s registry = Spec.describe s "Spree" $ do
  -- CR 700.2h's "if more than one such mode is chosen, all additional costs must
  -- be paid": {R} plus {2} plus {2}, which five Mountains pay exactly.
  Spec.it s "CR 700.2h both modes cost {R} plus {2} plus {2}: all five Mountains are tapped, and both modes land" $ do
    mountain <- S.printingOf s registry "Mountain"
    derailment <- S.printingOf s registry "Explosive Derailment"
    hillGiant <- S.printingOf s registry "Hill Giant"
    sphere <- S.printingOf s registry "Chromatic Sphere"
    let (gs, spellId, giantId, sphereId) = derailmentBoard mountain derailment hillGiant sphere 5
        (_, after) = castAndResolve (derailments [0, 1] giantId sphereId) gs spellId
        settled = S.settleSba after
    Spec.assertEqWith s "{R} plus both modes' {2}: all five Mountains are tapped" (S.tappedCount S.alice settled) 5
    Spec.assertEqWith s "mode 0 dealt 4 to the Hill Giant, which is lethal" (S.countOnBattlefieldByName (S.printingName hillGiant) S.bob settled) 0
    Spec.assertEqWith s "mode 1 destroyed the Chromatic Sphere" (S.countOnBattlefieldByName (S.printingName sphere) S.bob settled) 0

-- CR 702.33: kicker, the first OPTIONAL ADDITIONAL COST whose payoff is read back
-- during resolution rather than settled while the spell is cast.
kickerSpec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
kickerSpec s registry = Spec.describe s "Kicker" $ do
  -- CR 702.33g: Jilt's "another target creature" belongs to its kicked clause, so
  -- unkicked it is cast as if it had no such target. One creature on the board,
  -- which an unkicked Jilt can bounce and a two-target one could not be cast at.
  Spec.it s "CR 702.33g unkicked Jilt needs no second target: the lone Hill Giant returns to bob's hand" $ do
    (gs, spellId, giantId, _) <- jiltBoard s registry False
    let (asked, after) = castAndResolve (jilts 0 giantId giantId) gs spellId
        settled = S.settleSba after
    Spec.assertEqWith s "the Giant is in bob's hand" (handSize S.bob settled) 1
    Spec.assertEqWith s "the player was asked, and declined" (kickerAnnouncements asked) [KickerDecision.Pays 0]
    Spec.assertEqWith s "only {1}{U} was paid" (S.tappedCount S.alice settled) 2
  -- The kicked half on a board with two creatures: the second target is chosen,
  -- and takes the 2 damage.
  Spec.it s "CR 702.33g kicked Jilt bounces the Hill Giant and deals 2 to the Grizzly Bears" $ do
    (gs, spellId, giantId, bearsId) <- jiltBoard s registry True
    let (_, after) = castAndResolve (jilts 1 giantId bearsId) gs spellId
        settled = S.settleSba after
    Spec.assertEqWith s "the Giant is in bob's hand" (handSize S.bob settled) 1
    Spec.assertEqWith s "2 damage destroyed the Bears, the one card in bob's graveyard" (length (Game.zoneMembers Zone.Graveyard S.bob settled)) 1
    Spec.assertEqWith s "{1}{U} plus the kicker {1}{R}: all four lands are tapped" (S.tappedCount S.alice settled) 4
  -- "Another target creature": the Giant cannot be both targets, so a kicked
  -- Jilt aimed twice at it is an illegal announcement (CR 601.2e).
  Spec.it s "CR 702.33g kicked Jilt cannot aim both targets at the Hill Giant" $ do
    (gs, spellId, giantId, _) <- jiltBoard s registry True
    let (_, after) = castAndResolve (jilts 1 giantId giantId) gs spellId
        settled = S.settleSba after
    Spec.assertEqWith s "the Giant is still on the battlefield" (handSize S.bob settled) 0
    Spec.assertEqWith s "and Jilt is back in alice's hand" (handSize S.alice settled) 1
  -- Kicked over a lone creature, the second target has nothing to name: the
  -- kicked announcement is illegal, though the unkicked one above is not.
  Spec.it s "CR 702.33g kicked Jilt over a lone Hill Giant has no second target, so the cast is taken back" $ do
    (gs, spellId, giantId, _) <- jiltBoard s registry False
    let (_, after) = castAndResolve (jilts 1 giantId giantId) gs spellId
        settled = S.settleSba after
    Spec.assertEqWith s "the Giant is still on the battlefield" (handSize S.bob settled) 0
    Spec.assertEqWith s "and Jilt is back in alice's hand" (handSize S.alice settled) 1
  -- CR 601.2f prices each reading on its own slots. bob's Kopala, Warden of
  -- Waves ("Spells your opponents cast that target a Merfolk you control cost
  -- {2} more to cast") and alice's Grizzly Bears are the only creatures, so the
  -- kicked reading's "another target creature" must be the taxed Kopala and the
  -- unkicked one can aim at the untaxed Bears alone.
  Spec.it s "CR 601.2f under Kopala, kicked Jilt is unaffordable on {1}{U}{1}{R}, so kicker is not offered" $ do
    (gs, spellId, bearsId, kopalaId) <- jiltKopalaBoard s registry 2
    let (asked, after) = castAndResolve (jilts 1 bearsId kopalaId) gs spellId
        settled = S.settleSba after
    Spec.assertEqWith s "CR 601.2f the unkicked cast returned the Bears to alice's hand" (namesOwned Zone.Hand S.alice settled) (cardNames ["Grizzly Bears"])
    Spec.assertEqWith s "CR 702.33a kicker, which would owe Kopala's {2} too, was never offered" (kickerAnnouncements asked) []
    Spec.assertEqWith s "and only {1}{U} was paid" (S.tappedCount S.alice settled) 2
  Spec.it s "CR 601.2f under Kopala, unkicked Jilt at the Bears owes no tax and is cast on {1}{U}" $ do
    (gs, spellId, bearsId, kopalaId) <- jiltKopalaBoard s registry 0
    let (_, after) = castAndResolve (jilts 0 bearsId kopalaId) gs spellId
        settled = S.settleSba after
    Spec.assertEqWith s "CR 601.2f the Bears is in alice's hand" (namesOwned Zone.Hand S.alice settled) (cardNames ["Grizzly Bears"])
    Spec.assertEqWith s "and both Islands paid for it" (S.tappedCount S.alice settled) 2
  -- CR 702.174a with two DIFFERENT gifts: Valley Rally's printed gift a Food
  -- and Synthetic Generous Host's granted gift a card. Prompt.ChooseOpponent's
  -- promise names the gift, so promisesByGift sends the Food to bob and the card to carol by
  -- gift rather than by the order the promises are asked in.
  Spec.it s "CR 702.174a Valley Rally's Food goes to bob and its granted card to carol, each promise asked by its gift" $ do
    mountain <- S.printingOf s registry "Mountain"
    rally <- S.printingOf s registry "Valley Rally"
    host <- S.printingOf s registry "Synthetic Generous Host"
    let (_, withHost) = S.addPermanent host S.alice (S.landsFor mountain S.alice 3 S.threePlayerGame)
        (_, bobStocked) = S.addLibraryCard mountain S.bob withHost
        (_, stocked) = S.addLibraryCard mountain S.carol bobStocked
        (gs, spellId) = S.handOne rally stocked
        (_, after) = castAndResolve promisesByGift gs spellId
        foods pid = length (filter (\o -> Set.member Subtype.Food (Projection.subtypesOf o after)) (Game.zoneMembers Zone.Battlefield pid after))
    Spec.assertEqWith s "CR 702.174e carol, promised the card, drew it" (S.handSize S.carol after) 1
    Spec.assertEqWith s "CR 702.174d bob, promised the Food, created it" (foods S.bob) 1
    Spec.assertEqWith s "and bob drew nothing" (S.handSize S.bob after) 0
    Spec.assertEqWith s "and carol created no Food" (foods S.carol) 0
  -- CR 702.174a with two IDENTICAL gifts from two Synthetic Generous Hosts:
  -- Prompt.ChooseKicker and Prompt.ChooseOpponent each name the instance they
  -- ask about, so the answerer pays only the second Host's gift and promises it
  -- to carol by that name rather than by the order it is asked in.
  Spec.it s "CR 702.174a each gift prompt names its Host's instance, so alice pays and promises only the second Host's" $ do
    island <- S.printingOf s registry "Island"
    divination <- S.printingOf s registry "Divination"
    host <- S.printingOf s registry "Synthetic Generous Host"
    let (_, withFirst) = S.addPermanent host S.alice (S.landsFor island S.alice 3 S.threePlayerGame)
        (second, withHosts) = S.addPermanent host S.alice withFirst
        stocked = List.foldl' (\g pid -> snd (S.addLibraryCard island pid g)) withHosts [S.alice, S.alice, S.bob, S.carol]
        (gs, spellId) = S.handOne divination stocked
        grantedBySecond which = case which of
          KeywordInstance.Granted src _ _ -> src == second
          KeywordInstance.Own _ -> False
        answer :: Prompt.Prompt r -> r
        answer p = case p of
          Prompt.ChooseKicker _ _ _ _ which _ -> KickerDecision.Pays (if any grantedBySecond which then 1 else 0)
          Prompt.ChooseOpponent _ _ _ (Just (PlayerChoice.Promised _ which)) offered ->
            let wanted = if grantedBySecond which then S.carol else S.bob
             in Maybe.fromMaybe (NonEmpty.head offered) (List.find (== wanted) (NonEmpty.toList offered))
          _ -> S.identityAnswer p
        (_, after) = castAndResolve answer gs spellId
    Spec.assertEqWith s "CR 702.174e carol, promised the second Host's gift, drew a card" (S.handSize S.carol after) 1
    Spec.assertEqWith s "and bob, promised nothing, drew none" (S.handSize S.bob after) 0
  -- CR 601.2c's alternative targets: Into the Flood Maw ({U} Instant, "Gift a
  -- tapped Fish. Return target creature an opponent controls to its owner's hand.
  -- If the gift was promised, instead return target nonland permanent an opponent
  -- controls to its owner's hand", Scryfall 2026-10-10). Bob has a Sol Ring and no
  -- creature, so only the promised cast has a target -- and it is still offered.
  Spec.it s "CR 601.2c promised Into the Flood Maw returns bob's Sol Ring though bob has no creature" $ do
    (gs, spellId, ringId) <- floodMawBoard s registry False
    let (_, after) = castAndResolve (floodMaws 1 ringId) gs spellId
    Spec.assertEqWith s "the Sol Ring is in bob's hand" (handSize S.bob after) 1
    Spec.assertEqWith s "and bob has the tapped Fish" (length (filter (\o -> Set.member Subtype.Fish (Projection.subtypesOf o after)) (Game.zoneMembers Zone.Battlefield S.bob after))) 1
  Spec.it s "CR 601.2c unpromised Into the Flood Maw returns bob's Grizzly Bears, not the Sol Ring" $ do
    (gs, spellId, bearsId) <- floodMawBoard s registry True
    let (_, after) = castAndResolve (floodMaws 0 bearsId) gs spellId
    Spec.assertEqWith s "the Bears is in bob's hand" (handSize S.bob after) 1
    Spec.assertEqWith s "and the Sol Ring is still on the battlefield, with no Fish beside it" (length (Game.zoneMembers Zone.Battlefield S.bob after)) 1
  -- CR 702.33b: two kicker costs on one spell, each with its own CR 702.33f payoff.
  -- Sunscape Battlemage {2}{W} Creature -- Human Wizard 2/2, "Kicker {1}{G} and/or
  -- {2}{U}", with an enters trigger per cost (Scryfall, 2026-08-31). The board pays
  -- for BOTH, so each case answers one question yes and the other no on the same
  -- board -- which is what a single kicked bit cannot tell apart.
  Spec.it s "CR 702.33f kicked with its {1}{G} kicker only: the flier dies and no cards are drawn" $ do
    board <- battlemageBoard s registry
    let (asked, settled) = castBattlemage kicksGreen board
    Spec.assertEqWith s "the {1}{G} trigger destroyed bob's Bird Maiden" (S.countOnBattlefieldByName (birdMaidenName board) S.bob settled) 0
    Spec.assertEqWith s "and the {2}{U} trigger did not run, so alice's hand is empty" (handSize S.alice settled) 0
    Spec.assertEqWith s "both questions were put, and only the green one kicked" (kickerAnnouncements asked) [KickerDecision.Pays 1, KickerDecision.Pays 0]
  Spec.it s "CR 702.33f kicked with its {2}{U} kicker only: two cards are drawn and the flier lives" $ do
    board <- battlemageBoard s registry
    let (asked, settled) = castBattlemage kicksBlue board
    Spec.assertEqWith s "the {2}{U} trigger drew two cards" (handSize S.alice settled) 2
    Spec.assertEqWith s "and the {1}{G} trigger did not run, so bob's Bird Maiden lives" (S.countOnBattlefieldByName (birdMaidenName board) S.bob settled) 1
    Spec.assertEqWith s "both questions were put, and only the blue one kicked" (kickerAnnouncements asked) [KickerDecision.Pays 0, KickerDecision.Pays 1]

-- CR 702.27a: buyback, the one keyword whose cast-time announcement changes where
-- CR 608.2n sends the spell. Elvish Fury {G} Instant is the producer -- "Buyback
-- {4} / Target creature gets +2/+2 until end of turn" (Oracle text fetched from
-- Scryfall 2026-09-07, MH1) -- whose payoff is an Effect.ModifyTarget pair parun
-- already builds, so the buyback machinery is the only thing under test.
--
-- The board: alice has `forests` untapped Forests, bob has a Goblin Piker, and
-- Elvish Fury is in alice's hand. The ZONE the spell ends in is what the cases
-- assert, and not the board: a spell resolved twice and a correct buyback agree
-- on the Piker and differ only on where the card went.

-- CR 303.4a/601.2c: an Aura spell's target is its enchant slot, defined by the
-- card, not by a mode -- Unholy Strength (the Auras gate card) has one empty
-- mode and a Face.enchant of "target creature" (CardSpec's auraCardSpec).
-- Task 6 merges Card.enchantSlotMap into allTargetSlots/modesTargetSlots and
-- teaches Target.fillableModes the extra slots a card declares outside its
-- modes, so castability sees the enchant slot too -- without either function
-- learning what an Aura is.
auraTargetSpec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
auraTargetSpec s registry = Spec.describe s "AuraTarget" $ do
  Spec.it s "CR 303.4a: an Aura spell targets, so it prompts for the creature it enchants" $ do
    swamp <- S.printingOf s registry "Swamp"
    piker <- S.printingOf s registry "Goblin Piker"
    unholyStrength <- S.printingOf s registry "Unholy Strength"
    let base = S.landsInPlay swamp 1
        (creature, withCreature) = S.addPermanent piker S.bob base
        (gs, spellId) = S.handOne unholyStrength withCreature
        slots = Card.modesTargetSlots (Seq.singleton (ModeIndex.MkModeIndex 0)) (S.combinedFace unholyStrength)
    Spec.assertEqWith s "one slot, the enchant slot" (Set.singleton Card.enchantSlot) (Map.keysSet slots)
    Spec.assertEqWith
      s
      "its legal set is the one creature"
      (Target.legalSets StackObjectKind.Spell Nothing Nothing False Map.empty spellId slots gs)
      (Map.singleton Card.enchantSlot (Set.singleton (Recipient.ToCreature creature)))
  -- CR 601.2c: a spell whose required target has no legal choice cannot be
  -- cast at all. Reading only Mode.targetSlots would call this castable and
  -- let it be countered on resolution instead.
  Spec.it s "CR 601.2c: an Aura with no creature on the battlefield is not castable" $ do
    swamp <- S.printingOf s registry "Swamp"
    unholyStrength <- S.printingOf s registry "Unholy Strength"
    let base = S.landsInPlay swamp 1
        (gs, spellId) = S.handOne unholyStrength base
    Spec.assertBool s (not (S.castable S.alice spellId gs)) "not castable with an empty board"

-- alice active in her own precombat main phase, holding priority. boardWith's
-- tail, split out so the three-seat board below sets up the same way.
aliceOnTurn :: GameState.GameState -> GameState.GameState
aliceOnTurn gs =
  gs
    { GameState.turn =
        (GameState.turn gs)
          { TurnRegisters.phase = Phase.PrecombatMain,
            TurnRegisters.activePlayer = S.alice,
            TurnRegisters.priority = Just S.alice
          }
    }

-- alice controls `n` untapped copies of `land` and has one card of `printing`
-- wherever `place` puts it, with priority in her own precombat main phase.
boardWith :: (Printing.Printing -> PlayerId.PlayerId -> GameState.GameState -> (ObjectId.ObjectId, GameState.GameState)) -> Printing.Printing -> Printing.Printing -> Int -> (ObjectId.ObjectId, GameState.GameState)
boardWith place land printing n =
  let (oid, gs) = place printing S.alice (S.landsInPlay land n)
   in (oid, aliceOnTurn gs)

-- The same board with the card in alice's HAND / in her GRAVEYARD.
inHandWith, inGraveyardWith :: Printing.Printing -> Printing.Printing -> Int -> (ObjectId.ObjectId, GameState.GameState)
inHandWith = boardWith S.addHandCard
inGraveyardWith = boardWith S.addGraveyardCard

theRed :: ManaSymbol.ManaSymbol
theRed = ManaSymbol.OfType (ManaType.Colored Color.Red)

-- Firebolt {R} Sorcery: "Firebolt deals 2 damage to any target." / "Flashback
-- {4}{R}" -- rule 702.34a's TWO static abilities on one card, and the proving
-- card for casting from a zone other than the hand.
--
-- Three of its rulings are what this group encodes. "You must still follow any
-- timing restrictions and permissions, including those based on the card's type.
-- For instance, you can cast a sorcery using flashback only when you could
-- normally cast a sorcery." "A spell cast using flashback will always be exiled
-- afterward, whether it resolves, is countered, or leaves the stack in some
-- other way." "The mana value of the spell is determined only by its mana cost,
-- no matter what the total cost to cast the spell was."
fireboltSpec :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> n ()
fireboltSpec s registry = Spec.describe s "Firebolt" $ do
  -- The negative that keeps the permission a PERMISSION: an ordinary card in
  -- the graveyard stays uncastable. Lightning Bolt is affordable from six
  -- Mountains, so only the missing permission can be stopping it.
  Spec.it s "CR 601.3 a card without flashback is not castable from the graveyard" $ do
    mountain <- S.printingOf s registry "Mountain"
    bolt <- S.printingOf s registry "Lightning Bolt"
    let (inGraveyard, gs) = inGraveyardWith mountain bolt 6
        (inHand, handBoard) = inHandWith mountain bolt 6
    Spec.assertBool s (S.castable S.alice inHand handBoard) "castable from hand"
    Spec.assertBool s (not (S.castable S.alice inGraveyard gs)) "not castable from the graveyard"
    Spec.assertBool s (not (any (S.isCastOf inGraveyard) (Action.legalActions S.alice gs))) "and not offered"

-- CR 702.34a's conditional: "You may cast this card from your graveyard IF THE
-- RESULTING SPELL IS AN INSTANT OR SORCERY SPELL by paying [cost] rather than
-- paying its mana cost." The clause is a real condition on the CR 601.3
-- permission, not a restatement of where flashback is printed, and it is the one
-- half of rule 702.34a no printing can reach.
--
-- The proving card is a LABELED SYNTHETIC: "Synthetic Flashback Creature", a
-- {R} 2/1 creature with "Flashback {4}{R}". Nothing in the CR forbids the
-- printing -- rule 702.34a's "appears on some instants and sorceries" describes
-- the pool rather than restricting it, and the clause would be dead text if the
-- restriction were structural. No real card reaches it: every printed card with
-- flashback is an instant or a sorcery, every printed effect that GRANTS
-- flashback restricts itself to instant and sorcery cards (Snapcaster Mage), and
-- no effect in this pool changes a card's types while it sits in a graveyard.
--
-- What makes the negative discriminating is that its costs are Firebolt's
-- exactly, {R} with flashback {4}{R}, on Firebolt's own six-Mountain board. So
-- the two directions below differ in the type line and in nothing else, and the
-- from-hand case rules out mana, timing and the card itself as the reason the
-- graveyard cast is missing.
-- CR 702.34a's flashback GRANTED rather than printed, which is the whole of what
-- separates this group from Firebolt's above: the permission and the cost are
-- both read through the CR 613 projection of the card as it lies in the
-- graveyard, so a keyword nothing printed reaches them (#1385).
--
-- The EXILE assertions below are CR 400.7g's, and this group is where that rule
-- is proved: "if an effect grants a nonland card an ability that allows it to be
-- cast, that ability will continue to apply to the new object that card became
-- after it moved to the stack". Neither grant survives CR 601.2a's move -- one
-- is derived from the card as it lies in the graveyard and the other is anchored
-- to that object's id, and the move mints a new one either way -- so only the
-- carry across it (Parun.Engine.Cast.keywordsBefore) can still arm rule 702.34a's
-- second static ability on the spell, and only Parun.Types.Object.castGrants can
-- leave the spell the KEYWORD (the Altar of the Lost case below).
--
-- Viral Spawning {2}{G} Sorcery is the producer: "Create a 3/3 green Phyrexian
-- Beast creature token with toxic 1." plus "Corrupted -- As long as an opponent
-- has three or more poison counters and this card is in your graveyard, it has
-- flashback {2}{G}." Its static ability functions in the graveyard by CR 113.6b,
-- which the card's own text states ("this card is in your graveyard") and its
-- functionsFrom carries; CR 113.6f would put the same ability there anyway,
-- since the keyword it grants is one that says which zone the card may be cast
-- from, but CR 113.6b's "only" is what also keeps it OFF the stack while the
-- card is a spell.
--
-- The pair of boards differs in ONE number, the opponent's poison count, so the
-- branch cannot flip on mana, timing, the stack or the card. Three poison
-- counters is the rule's own threshold and two is one short. The case after it
-- adds a third seat, which is what makes the clause's "an opponent" observable
-- as an existential rather than as a name for the one other player.
--
-- What Viral Spawning cannot prove is WHICH cost was paid -- its flashback cost
-- and its mana cost are both {2}{G} -- so the second half of the group grants a
-- flashback that differs from the printed cost and pays that instead.
grantedFlashbackSpec :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> n ()
grantedFlashbackSpec s registry = Spec.describe s "GrantedFlashback" $ do
  -- CR 601.2b: the GRANTED cost is the one offered, and the printed mana cost is
  -- not. Lightning Bolt {R} carries no flashback of its own, so every candidate
  -- below came from the grant; the two costs share no symbol, so no board can
  -- pay one by paying the other.
  Spec.it s "CR 702.34a the granted cost, not the printed one, is what a graveyard cast pays" $ do
    island <- S.printingOf s registry "Island"
    mountain <- S.printingOf s registry "Mountain"
    bolt <- S.printingOf s registry "Lightning Bolt"
    let granted = Modification.GainKeyword (Keyword.Flashback (Cost.Type.MkCost (Just (ManaCost.MkManaCost [ManaSymbol.Generic 2, ManaSymbol.OfType (ManaType.Colored Color.Blue)])) []))
        withGrant oid = S.withEffect oid granted
        (onIslands, islandBoard) = inGraveyardWith island bolt 3
        (onMountains, mountainBoard) = inGraveyardWith mountain bolt 3
        blueBoard = withGrant onIslands islandBoard
        redBoard = withGrant onMountains mountainBoard
        manaOf oid gs = fmap Cost.Type.mana (Cost.costsFor S.alice (S.printingName bolt) oid gs)
    Spec.assertEqWith
      s
      "the flashback {2}{U} is the only candidate offered"
      (manaOf onIslands blueBoard)
      [Just (ManaCost.MkManaCost [ManaSymbol.Generic 2, ManaSymbol.OfType (ManaType.Colored Color.Blue)])]
    Spec.assertEqWith s "and with no grant there is no candidate at all" (manaOf onIslands islandBoard) []
    Spec.assertBool s (S.castable S.alice onIslands blueBoard) "three Islands pay the granted {2}{U}"
    -- Three Mountains pay the PRINTED {R} and cannot pay {2}{U}. The cast is
    -- permitted on this board -- the grant is the same one -- so only the cost
    -- can be refusing it.
    Spec.assertBool s (not (S.castable S.alice onMountains redBoard)) "three Mountains do not"
    Spec.assertBool s (uncurry (S.castable S.alice) (inHandWith mountain bolt 3)) "though they pay the printed {R} from hand"
    -- CR 400.7g, and CR 702.34a's second static ability off a grant that CANNOT
    -- survive the move: this one is stored against the graveyard object's id, and
    -- CR 601.2a mints a new one, so the replacement has to be armed from the
    -- keywords the card held where it lay. Lightning Bolt prints no flashback, so
    -- the grant is the only thing that can be exiling it.
    let cast = S.runPure S.identityAnswer blueBoard (S.cast S.alice onIslands)
        resolved = S.runPure S.identityAnswer cast Stack.resolveTop
    Spec.assertEqWith s "CR 400.7g: the flashed-back Bolt did not return to the graveyard" (Game.zoneMembers Zone.Graveyard S.alice resolved) []
    Spec.assertEqWith s "CR 400.7g: it was exiled" (length (Game.zoneMembers Zone.Exile S.alice resolved)) 1

-- Tinybones, the Pickpocket {B} Legendary Creature -- Skeleton Rogue 1/1 (oracle
-- text checked against Scryfall, 2026-09-05): "Deathtouch. Whenever Tinybones
-- deals combat damage to a player, you may cast target nonland permanent card
-- from that player's graveyard, and mana of any type can be spent to cast that
-- spell."
--
-- THE FIRST CARD IN data/cards/ that casts a spell out of a graveyard its caster
-- does not own. CR 400.3 puts a card only in its OWNER's graveyard, so on every
-- other board parun can build the caster, the zone's owner and the card's owner
-- are one seat; here they are two. Parun.Engine.Quantity's WasCastFrom arm is
-- what reads them apart, and Parun.ConditionSpec's Breathless Knight case is
-- where the two references disagree.
--
-- CR 608.2g is the road, and it grants CR 601.3's permission itself: the effect
-- naming the object IS it, so Cast.castableWhenOffered asks no zone at all and
-- nothing has to grant alice a cast from bob's graveyard. That was only half
-- true until this card arrived -- Cost.candidateCostsFor priced a graveyard card
-- at nothing without a permission it could FIND on the board, so the offer was
-- made and then withdrawn for want of a cost; Cost.candidateCostsGiven is where
-- the offer now says so. Havengul Lich would take the CR 601.3 road instead,
-- which still has no one-object permission to write.
--
-- "and mana of any type can be spent to cast that spell" is CR 118.14, carried
-- by the OFFER (Parun.Types.CastOffer.spending) where Dire Fleet Daredevil's rides
-- the exile permission. PickpocketAnyType below is what proves it: alice pays a
-- {1}{R} Goblin Piker out of two Swamps.

-- alice attacks with a Tinybones and holds two Swamps; bob's graveyard holds an
-- Archfiend's Vessel, a Goblin Piker, a Swamp and a Dryad Arbor, and alice's own
-- graveyard holds a second Vessel.
--
-- Four decoys, one per way the offer could be wrong. The Piker is the COUNT
-- decoy: a one-candidate slot is answered with no prompt at all, so a set
-- assertion over a single member could not tell "bob's graveyard" from "the one
-- card anywhere". The Swamp is the CARD TYPE decoy: a land alone is kept out by
-- the "nonland" and by the permanent-card Or's silence about lands alike, so it
-- cannot tell the two readings apart. The Dryad Arbor is what can, and it is the
-- decoy none of the others stands in for -- a Land Creature satisfies the
-- permanent-card half (CR 110.4a) and only CR 305.9's "nonland" subtracts it.
-- alice's Vessel is the ZONE decoy -- the same printing, the same card types, a
-- different pile -- so the only thing that keeps it out of the offer is whose
-- graveyard it is in, which is the axis this whole group is about.
pickpocketBoard :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> m (GameState.GameState, ObjectId.ObjectId, [ObjectId.ObjectId], Printing.Printing)
pickpocketBoard s registry = do
  swamp <- S.printingOf s registry "Swamp"
  tinybones <- S.printingOf s registry "Tinybones, the Pickpocket"
  vessel <- S.printingOf s registry "Archfiend's Vessel"
  piker <- S.printingOf s registry "Goblin Piker"
  arbor <- S.printingOf s registry "Dryad Arbor"
  let (combat, _, _) = S.combatBoardOf [tinybones] []
      (stolen, g1) = S.addGraveyardCard vessel S.bob (S.landsFor swamp S.alice 2 combat)
      (decoy, g2) = S.addGraveyardCard piker S.bob g1
      (_, g3) = S.addGraveyardCard swamp S.bob g2
      (_, g4) = S.addGraveyardCard arbor S.bob g3
      (_, g5) = S.addGraveyardCard vessel S.alice g4
  pure (g5, stolen, [stolen, decoy], vessel)

-- pickpocketBoard with the two ordinary permanent cards taken out of bob's
-- graveyard, so the Dryad Arbor is the only card there that a bare "permanent
-- card" would admit. The Swamp stays, which is what keeps the difference from
-- the board above to the CARDS rather than to the pile being empty.
--
-- Returns the Arbor's id, so the answerer below can be pointed AT it: the case
-- has to fail loudly if the slot offers it, not quietly pick something else.
arborOnlyBoard :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> m (GameState.GameState, ObjectId.ObjectId)
arborOnlyBoard s registry = do
  swamp <- S.printingOf s registry "Swamp"
  tinybones <- S.printingOf s registry "Tinybones, the Pickpocket"
  arbor <- S.printingOf s registry "Dryad Arbor"
  let (combat, _, _) = S.combatBoardOf [tinybones] []
      (_, g1) = S.addGraveyardCard swamp S.bob (S.landsFor swamp S.alice 2 combat)
      (arborId, g2) = S.addGraveyardCard arbor S.bob g1
  pure (g2, arborId)

-- Records what Tinybones' own slot was offered and which casts it went on to
-- offer, pinning the target to `wanted` and taking the offer.
--
-- The target is PINNED by identity rather than searched for: an answerer that
-- picked whatever was legal would find the Vessel again after a mutation, and
-- the recording is what tells a candidate set drawn from bob's graveyard from
-- one drawn from every graveyard on the board.
pickpocketAnswer :: ObjectId.ObjectId -> Prompt.Prompt r -> State.State ([Set.Set Recipient.Recipient], [CardName.CardName]) r
pickpocketAnswer wanted p = case p of
  Prompt.ChooseTargets _ _ _ sets -> do
    Monad.forM_
      (Map.lookup (SlotName.MkSlotName (Text.pack "stolen")) sets)
      (\(_, rs) -> State.modify' (\(ts, os) -> (ts <> [rs], os)))
    pure (fmap (\(_, legal) -> Set.filter ((== Just wanted) . Recipient.objectOf) legal) sets)
  Prompt.OfferedCast _ _ _ name -> do
    State.modify' (\(ts, os) -> (ts, os <> [name]))
    pure OptionalDecision.Exercises
  _ -> pure (S.attackTo S.bob p)

-- S.runCombat with a recording answerer: run whole steps while combat lasts.
runPickpocket :: ObjectId.ObjectId -> GameState.GameState -> (GameState.GameState, ([Set.Set Recipient.Recipient], [CardName.CardName]))
runPickpocket wanted =
  let go n g
        | n <= (0 :: Int) = pure g
        | not (S.inCombatPhase (TurnRegisters.phase (GameState.turn g))) = pure g
        | otherwise = do
            (_, g2) <- Engine.runGame (pickpocketAnswer wanted) g Engine.runStep
            go (n - 1) g2
   in \gs -> State.runState (go 24 gs) ([], [])

pickpocketSpec :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> n ()
pickpocketSpec s registry =
  Spec.describe s "Pickpocket"
    . Spec.it s "CR 601.2a alice casts a spell out of bob's graveyard"
    $ do
      (board, stolen, candidates, vessel) <- pickpocketBoard s registry
      let (after, (offered, offers)) = runPickpocket stolen board
          vessels owner =
            filter
              ( \oid ->
                  S.soleFaceName oid after == S.printingName vessel
                    && fmap Object.owner (Game.lookupObject oid after) == Just owner
              )
              (Set.toList (GameState.battlefield after))
      -- The gameplay reading, first: a card BOB owns is a permanent ALICE
      -- controls, and it got there by being cast. CR 400.3 is why the two seats
      -- are the whole point -- the Vessel was never in a pile of alice's.
      case vessels S.bob of
        [taken] -> Spec.assertEqWith s "CR 601.2a alice controls the Vessel she cast out of bob's graveyard" (View.controllerOf taken after) (Just S.alice)
        other -> Spec.assertFailure s ("expected exactly one Vessel bob owns on the battlefield, got " <> show (length other))
      Spec.assertEqWith s "and alice's own copy stayed in her graveyard" (length (vessels S.alice)) 0
      -- Then the two proxies. The candidate set is the pool's reading of "that
      -- player's graveyard": identity, not count, since the Piker and the Vessel
      -- are both bob's and the Swamp and alice's Vessel are not offered at all.
      Spec.assertEqWith s "the offer reached bob's graveyard, nonland permanent cards only" offered [Set.fromList (fmap Recipient.ToObject candidates)]
      Spec.assertEqWith s "and one cast was offered, of the targeted card" offers [S.printingName vessel]

-- Storm of Memories {2}{R}{R}{R} Sorcery (Scryfall, 2026-09-30): "Storm. Exile
-- an instant or sorcery card with mana value 3 or less from your graveyard at
-- random. You may cast it without paying its mana cost. If that spell would be
-- put into a graveyard, exile it instead." CR 608.2g's offer, whose later
-- sentence names the spell CR 400.7h lets it find -- OfferCast.slot.
--
-- alice holds the Storm and a Renewed Faith ({2}{W} Instant, "You gain 6
-- life") over five Mountains and three Plains: the worst payment for the
-- Storm still leaves {2}{W}. Her graveyard holds a second Faith, the only
-- eligible card, and Make a Wish, mana value 4. Returns the hand Faith's id and
-- the board with the Storm cast, the offered Faith cast, and both resolved.
stormOfMemoriesBoard :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> m (ObjectId.ObjectId, GameState.GameState)
stormOfMemoriesBoard s registry = do
  mountain <- S.printingOf s registry "Mountain"
  plains <- S.printingOf s registry "Plains"
  storm <- S.printingOf s registry "Storm of Memories"
  faith <- S.printingOf s registry "Renewed Faith"
  wish <- S.printingOf s registry "Make a Wish"
  let lands = S.landsFor plains S.alice 3 (S.landsFor mountain S.alice 5 S.threePlayerGame)
      (_, g1) = S.addGraveyardCard faith S.alice lands
      (_, g2) = S.addGraveyardCard wish S.alice g1
      (handFaith, g3) = S.addHandCard faith S.alice g2
      (stormId, board) = S.addHandCard storm S.alice g3
      answer :: Prompt.Prompt r -> r
      answer p = case p of
        Prompt.OfferedCast {} -> OptionalDecision.Exercises
        Prompt.RandomObject offered -> NonEmpty.head offered
        _ -> S.identityAnswer p
      -- The Storm, its storm trigger (no copies), the Storm itself, then the
      -- Faith CR 608.2g put on top of the stack.
      resolved = S.runPure answer board (S.cast S.alice stormId *> Engine.settleForPriority *> Stack.resolveTop *> Stack.resolveTop *> Stack.resolveTop)
  pure (handFaith, resolved)

-- The names in `pid`'s share of `zone`, sorted.
zoneNames :: Zone.Zone -> PlayerId.PlayerId -> GameState.GameState -> [Maybe CardName.CardName]
zoneNames zone pid gs = List.sort (fmap (\oid -> fmap Face.name (Game.faceOf oid gs)) (Game.zoneMembers zone pid gs))

stormOfMemoriesSpec :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> n ()
stormOfMemoriesSpec s registry =
  Spec.describe s "StormOfMemories"
    . Spec.it s "CR 400.7h the spell Storm of Memories' offer cast is exiled as it resolves, and a Faith from hand is not"
    $ do
      (handFaith, after) <- stormOfMemoriesBoard s registry
      let named n = Just (CardName.MkCardName (Text.pack n))
      Spec.assertEqWith s "CR 400.7h: the Faith the offer cast was exiled instead of put into alice's graveyard" (zoneNames Zone.Exile S.alice after) [named "Renewed Faith"]
      Spec.assertEqWith s "and her graveyard holds only Make a Wish and the Storm" (zoneNames Zone.Graveyard S.alice after) [named "Make a Wish", named "Storm of Memories"]
      Spec.assertEqWith s "the offered Faith was cast and resolved" (S.lifeOf S.alice after) (Just 26)
      -- The pair, on the same board: the redirect names one object, not every
      -- Faith, so this one goes where CR 608.2n sends it.
      let fromHand = S.runPure S.identityAnswer after (S.cast S.alice handFaith)
          resolved = S.runPure S.identityAnswer fromHand Stack.resolveTop
      Spec.assertBool s (not (null (TurnRegisters.stack (GameState.turn fromHand)))) "the hand Faith really was cast"
      Spec.assertEqWith s "CR 608.2n: the hand Faith goes to alice's graveyard" (zoneNames Zone.Graveyard S.alice resolved) [named "Make a Wish", named "Renewed Faith", named "Storm of Memories"]
      Spec.assertEqWith s "and alice gained its life too" (S.lifeOf S.alice resolved) (Just 32)

-- CR 305.9's subtraction on its own board: Dryad Arbor (Land Creature -- Forest
-- Dryad) is the only card in bob's graveyard that a bare "permanent card" would
-- admit, so with the printed "nonland" read there is no legal choice for the
-- slot at all and CR 603.3d removes the trigger from the stack.
--
-- The case above cannot make this claim: there the Arbor sits beside two cards
-- that ARE legal, so the trigger goes on the stack either way and only the
-- offered SET moves. Here the trigger's existence is what moves.
--
-- Why the cast being refused is not the same fact: Dryad Arbor prints no mana
-- cost, so CR 118.6 makes every candidate unpayable and
-- Cast.castableWhenOffered would decline the cast even if the target had been
-- announced. The divergence is at CR 601.2c, one step earlier -- a player
-- offered an illegal target, and a trigger spent on it.
arborTargetSpec :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> n ()
arborTargetSpec s registry =
  Spec.describe s "PickpocketNonland"
    . Spec.it s "CR 305.9 a land creature card in that graveyard is no legal target"
    $ do
      (board, arborId) <- arborOnlyBoard s registry
      let (after, (offered, offers)) = runPickpocket arborId board
      -- CR 603.3d: no legal choice can be made for the slot, so the ability is
      -- removed from the stack and no target prompt is ever raised.
      Spec.assertEqWith s "CR 305.9 the slot was offered nothing, so the trigger had no legal target" offered []
      Spec.assertEqWith s "and no cast was offered off it" offers []
      -- The preconditions, AFTER the behaviour so neither can absorb a mutation
      -- aimed at the filter: the combat damage really was dealt, and the Arbor
      -- really was sitting in bob's graveyard to be offered.
      Spec.assertEqWith s "off the combat damage the trigger watches for" (S.lifeOf S.bob after) (fmap (subtract 1) (S.lifeOf S.bob board))
      Spec.assertBool s (elem arborId (Game.zoneMembers Zone.Graveyard S.bob after)) "with the Arbor still in bob's graveyard"

-- pickpocketBoard's stolen card swapped for one alice CANNOT produce mana for:
-- bob's graveyard holds a Goblin Piker ({1}{R} Creature -- Goblin Warrior) and an
-- Archfiend's Vessel ({1}{B}), and alice's only lands are `swamps` Swamps. CR
-- 118.14's rider is the whole difference between paying {1}{R} out of them and
-- not.
--
-- The Vessel stays in the pile as the REPAIR decoy: {1}{B} is payable out of two
-- Swamps with or without the rider, so an answerer that searched for a legal
-- target rather than being pinned to the Piker would go on casting something
-- whatever CR 118.14 did.
--
-- `swamps` is the only thing the two cases below differ in, and it is what tells
-- CR 118.14's widening apart from an "everything is payable": the rider is
-- applied to the demands a cost resolves into (Parun.Engine.Mana.relax) and CR
-- 609.4b keeps the cost itself alone, so one Swamp still cannot pay a two-mana
-- spell.
anyTypeBoard :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> Int -> m (GameState.GameState, ObjectId.ObjectId, Printing.Printing)
anyTypeBoard s registry swamps = do
  swamp <- S.printingOf s registry "Swamp"
  tinybones <- S.printingOf s registry "Tinybones, the Pickpocket"
  vessel <- S.printingOf s registry "Archfiend's Vessel"
  piker <- S.printingOf s registry "Goblin Piker"
  let (combat, _, _) = S.combatBoardOf [tinybones] []
      (stolen, g1) = S.addGraveyardCard piker S.bob (S.landsFor swamp S.alice swamps combat)
      (_, g2) = S.addGraveyardCard vessel S.bob g1
  pure (g2, stolen, piker)

-- CR 118.14 on the offered-cast road, which is the road Parun.Types.CastOffer's
-- `spending` rider exists for. Dire Fleet Daredevil proves the same rule on the
-- exile-permission road (Parun.CastRestrictionSpec).
anyTypeSpec :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> n ()
anyTypeSpec s registry = Spec.describe s "PickpocketAnyType" $ do
  -- The pair, one Swamp short: CR 609.4b's "it doesn't change that cost", so the
  -- rider widens which mana pays a demand and never how many demands there are.
  Spec.it s "CR 609.4b one Swamp still cannot pay two mana" $ do
    (board, stolen, piker) <- anyTypeBoard s registry 1
    let (after, (_, offers)) = runPickpocket stolen board
    Spec.assertBool s (elem stolen (Game.zoneMembers Zone.Graveyard S.bob after)) "CR 609.4b the Piker stayed in bob's graveyard"
    Spec.assertEqWith s "and no cast was offered off it" offers []
    Spec.assertEqWith s "with the same printing the case above cast" (S.printingName piker) (CardName.MkCardName (Text.pack "Goblin Piker"))
    -- The trigger really did resolve, so the empty offer is CR 118.9's
    -- affordability and not a trigger that never happened.
    Spec.assertEqWith s "off the combat damage the trigger watches for" (S.lifeOf S.bob after) (fmap (subtract 1) (S.lifeOf S.bob board))

flashbackCardTypeSpec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
flashbackCardTypeSpec s registry = Spec.describe s "FlashbackCardType" $ do
  Spec.it s "CR 702.34a a creature card with flashback is not castable from the graveyard" $ do
    mountain <- S.printingOf s registry "Mountain"
    creature <- S.printingOf s registry "Synthetic Flashback Creature"
    let (inGraveyard, graveyardBoard) = inGraveyardWith mountain creature 6
        (inHand, handBoard) = inHandWith mountain creature 6
    Spec.assertBool s (not (Card.isInstant (S.combinedFace creature))) "not an instant"
    Spec.assertBool s (not (Card.isSorcery (S.combinedFace creature))) "not a sorcery"
    Spec.assertBool s (S.castable S.alice inHand handBoard) "castable from her hand, so the board affords it"
    Spec.assertBool s (not (S.castable S.alice inGraveyard graveyardBoard)) "not castable from the graveyard"
    Spec.assertBool s (not (any (S.isCastOf inGraveyard) (Action.legalActions S.alice graveyardBoard))) "and not offered"
  -- Rule 702.34a's clause is a DISJUNCTION, and Think Twice is its instant limb:
  -- {1}{U} "Draw a card." with "Flashback {2}{U}". Without this case a check that
  -- asked only about sorceries would still pass everything above.
  Spec.it s "CR 702.34a an instant card with flashback is castable from the graveyard too" $ do
    island <- S.printingOf s registry "Island"
    thinkTwice <- S.printingOf s registry "Think Twice"
    let (inGraveyard, gs) = inGraveyardWith island thinkTwice 3
    Spec.assertBool s (Card.isInstant (S.combinedFace thinkTwice)) "an instant"
    Spec.assertBool s (S.castable S.alice inGraveyard gs) "castable from the graveyard"
    Spec.assertBool s (any (S.isCastOf inGraveyard) (Action.legalActions S.alice gs)) "and offered"

namedOnBattlefield :: String -> GameState.GameState -> [ObjectId.ObjectId]
namedOnBattlefield name gs = filter (\o -> Projection.hasName (CardName.MkCardName (Text.pack name)) o gs) (Set.toList (GameState.battlefield gs))

-- CR 702.109a on Mardu Scout {R}{R} 3/1 Creature -- Goblin Scout, "Dash {1}{R}"
-- (Oracle text checked on Scryfall, 2026-09-11).
--
-- Every case casts the Scout off two Mountains in alice's precombat main phase
-- and plays the turn out through the end step attacking with everything, so bob's
-- life says who had haste and the hand says who was returned.
dashSpec :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> n ()
dashSpec s registry = Spec.describe s "Dash" $ do
  -- The dash cost paid against the printed {R}{R} on the same board.
  Spec.it s "CR 702.109a dashed, Mardu Scout attacks as it is cast and returns at the next end step; cast for {R}{R} it does neither" $ do
    (board, scout) <- scoutBoard s registry 2
    let dashed = throughEndStep (castResolved (payingAttacking dashCost) scout board)
        hardCast = throughEndStep (castResolved (payingAttacking scoutCost) scout board)
    Spec.assertEqWith s "CR 702.109a the dashed Scout attacked bob for 3" (S.lifeOf S.bob dashed) (Just 17)
    Spec.assertEqWith s "CR 702.109a and is back in alice's hand at the end step" (inHandNamed "Mardu Scout" dashed, length (namedOnBattlefield "Mardu Scout" dashed)) (1, 0)
    Spec.assertEqWith s "cast for {R}{R}, it could not attack and stays" (S.lifeOf S.bob hardCast, length (namedOnBattlefield "Mardu Scout" hardCast)) (Just 20, 1)

-- CR 601.3 / 702.152a on Tenacious Underdog {1}{B} 3/2 Creature -- Human
-- Warrior, "Blitz--{2}{B}{B}, Pay 2 life. / You may cast this card from your
-- graveyard using its blitz ability." and Sabin, Master Monk {4}{R} 4/3,
-- "Double strike / Blitz--{2}{R}{R}, Discard a card. / You may cast this card
-- from your graveyard using its blitz ability." (Oracle text checked on
-- Scryfall, 2026-10-12).
--
-- ONE board per card, four lands of its colour that pay either cost, so a
-- negative cannot be a shortage.
graveyardBlitzSpec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
graveyardBlitzSpec s registry = Spec.describe s "Blitz from a graveyard" $ do
  Spec.it s "CR 601.3 / 702.152a the Underdog is cast from the graveyard for its blitz cost, attacks, is sacrificed at the end step and draws" $ do
    (underdogId, board) <- underdogBoard s registry
    let blitzed = throughEndStep (castResolved (payingAttacking underdogBlitzCost) underdogId board)
    Spec.assertBool s (S.castable S.alice underdogId board) "CR 601.3 the Underdog is castable from the graveyard"
    Spec.assertEqWith s "CR 702.152a the hasty Underdog attacked bob for 3 and alice paid 2 life" (S.lifeOf S.bob blitzed, S.lifeOf S.alice blitzed) (Just 17, Just 18)
    Spec.assertEqWith s "CR 702.152a it was sacrificed at the end step and drew a card as it died" (namedOnBattlefield "Tenacious Underdog" blitzed, inGraveyardNamed "Tenacious Underdog" blitzed, 3 - length (Game.zoneMembers Zone.Library S.alice blitzed)) ([], 1, 1)
  -- An answerer asking for the printed {1}{B} takes it whenever it is offered
  -- (payingFor), so the blitz cost being paid anyway is the printed cost not
  -- being offered from the graveyard.
  Spec.it s "CR 601.3 asked for its printed {1}{B}, the Underdog cast from the graveyard still costs its blitz" $ do
    (underdogId, board) <- underdogBoard s registry
    let cast = castResolved (payingAttacking [ManaSymbol.Generic 1, theBlack]) underdogId board
    Spec.assertEqWith s "CR 601.3 alice paid the blitz cost's 2 life and four Swamps" (S.lifeOf S.alice cast, S.tappedCount S.alice cast) (Just 18, 4)

-- alice on turn with four Swamps, Tenacious Underdog in her graveyard and three
-- library cards, the rest of the turn scheduled.
underdogBoard :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> m (ObjectId.ObjectId, GameState.GameState)
underdogBoard s registry = do
  swamp <- S.printingOf s registry "Swamp"
  underdog <- S.printingOf s registry "Tenacious Underdog"
  let (underdogId, gs) = inGraveyardWith swamp underdog 4
  pure (underdogId, scheduled (List.foldl' (\g _ -> snd (S.addLibraryCard swamp S.alice g)) gs [1 :: Int .. 3]))

underdogBlitzCost :: [ManaSymbol.ManaSymbol]
underdogBlitzCost = [ManaSymbol.Generic 2, theBlack, theBlack]

inGraveyardNamed :: String -> GameState.GameState -> Int
inGraveyardNamed name gs = length (filter (nameOnStack (CardName.MkCardName $ Text.pack name) gs) (Game.zoneMembers Zone.Graveyard S.alice gs))

-- CR 601.2b / 702.152a on Henzie "Toolbox" Torre {B}{R}{G}, "Each creature spell
-- you cast with mana value 4 or greater has blitz. The blitz cost is equal to
-- its mana cost." (Oracle text checked on Scryfall, 2026-10-15). The blitz cost
-- of a Hill Giant {3}{R} IS its printed cost, so the two candidates differ only
-- in the ability that offered them, and choosing one is still an announcement
-- with consequences.
--
-- ONE board, four Mountains and three library cards; the cases differ only in
-- which offered candidate the answerer takes. Henzie, settled by S.addPermanent,
-- attacks for 3 in every case, so a hasty creature is bob's SECOND 3.
henzieSpec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
henzieSpec s registry =
  let giantCost = Cost.Type.MkCost (Just (ManaCost.MkManaCost [ManaSymbol.Generic 3, theRed])) []
      isBlitz = maybe False (\k -> case k of Keyword.Blitz _ -> True; _ -> False)
      -- CR 601.2b answered with the offered candidate the blitz ability did (True)
      -- or did not (False) offer, FILTERED from the offer, and every attack with
      -- everything.
      announcingBlitz :: Bool -> Prompt.Prompt r -> r
      announcingBlitz blitz p = case p of
        Prompt.ChooseCost _ _ _ candidates _ _ -> case filter ((== blitz) . isBlitz . CandidateCost.keyword) candidates of
          chosen : _ -> chosen
          [] -> S.identityAnswer p
        Prompt.DeclareAttackers {} -> S.aggressiveAnswer p
        _ -> S.identityAnswer p
      -- The candidates the cast's Prompt.ChooseCost offered, empty when none was
      -- raised.
      offeredCosts oid board =
        let record :: Prompt.Prompt r -> State.State [CandidateCost.CandidateCost] r
            record p = case p of
              Prompt.ChooseCost _ _ _ candidates _ _ -> announcingBlitz True p <$ State.put candidates
              _ -> pure (S.identityAnswer p)
         in State.execState (Engine.runGame record board (S.cast S.alice oid)) []
   in Spec.describe s "Henzie" $ do
        Spec.it s "CR 601.2b Henzie's blitz at a Hill Giant's own cost can be chosen, and it attacks, is sacrificed and draws; the equal printed cost does neither" $ do
          (giantId, board) <- henzieBoard s registry "Hill Giant"
          let blitzed = throughEndStep (castResolved (announcingBlitz True) giantId board)
              printed = throughEndStep (castResolved (announcingBlitz False) giantId board)
              drew gs = 3 - length (Game.zoneMembers Zone.Library S.alice gs)
          Spec.assertEqWith s "CR 702.152a the blitzed Giant attacked bob beside Henzie, was sacrificed at the end step and drew a card" (S.lifeOf S.bob blitzed, namedOnBattlefield "Hill Giant" blitzed, drew blitzed) (Just 14, [], 1)
          Spec.assertEqWith s "cast for its printed cost it neither attacked nor was sacrificed nor drew" (S.lifeOf S.bob printed, length (namedOnBattlefield "Hill Giant" printed), drew printed) (Just 17, 1, 0)
          Spec.assertEqWith s "CR 601.2b both candidates were offered, at one cost" (fmap (\c -> (isBlitz (CandidateCost.keyword c), CandidateCost.cost c)) (offeredCosts giantId board)) [(False, giantCost), (True, giantCost)]
        Spec.it s "CR 702.152a Henzie gives a Goblin Hero, of mana value 3, no blitz to choose" $ do
          (heroId, board) <- henzieBoard s registry "Goblin Hero"
          let cast = throughEndStep (castResolved (announcingBlitz True) heroId board)
          Spec.assertEqWith s "the Hero stayed and did not attack" (S.lifeOf S.bob cast, length (namedOnBattlefield "Goblin Hero" cast)) (Just 17, 1)
          Spec.assertEqWith s "no cost was asked" (offeredCosts heroId board) []
        -- CR 601.2f / 903.8 on Henzie's second sentence, "Blitz costs you pay cost {1}
        -- less for each time you've cast your commander from the command zone this
        -- game": alice's tally holds one cast each of two commanders, which Commander's
        -- Insignia's ruling sums for a partner pair, so the blitzed Giant costs {1}{R}
        -- and two of the four Mountains stay untapped. The same board's printed cost
        -- is not a blitz cost and takes nothing off.
        Spec.it s "CR 601.2f Henzie takes {1} off a blitz cost per commander cast, summed over both commanders, and nothing off the printed cost" $ do
          (giantId, board0) <- henzieBoard s registry "Hill Giant"
          let tallied p = p {Player.commanderCasts = Map.fromList [(CardIdentity.MkCardIdentity 900 S.alice, 1), (CardIdentity.MkCardIdentity 901 S.alice, 1)]}
              board = board0 {GameState.players = Map.adjust tallied S.alice (GameState.players board0)}
              blitzed = castResolved (announcingBlitz True) giantId board
              printed = castResolved (announcingBlitz False) giantId board
          Spec.assertEqWith s "CR 601.2f the blitzed Giant tapped two Mountains for {1}{R}" (S.tappedCount S.alice blitzed) 2
          Spec.assertEqWith s "the Giant cast for its printed cost tapped all four for {3}{R}" (S.tappedCount S.alice printed) 4
          Spec.assertEqWith s "both resolved" (fmap (length . namedOnBattlefield "Hill Giant") [blitzed, printed]) [1, 1]

-- alice on turn with Henzie and four Mountains, `creature` in her hand and three
-- library cards, the rest of the turn scheduled.
henzieBoard :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> String -> m (ObjectId.ObjectId, GameState.GameState)
henzieBoard s registry creature = do
  mountain <- S.printingOf s registry "Mountain"
  henzie <- S.printingOf s registry "Henzie \"Toolbox\" Torre"
  card <- S.printingOf s registry creature
  let (_, gs1) = S.addPermanent henzie S.alice (S.landsInPlay mountain 4)
      (oid, gs2) = S.addHandCard card S.alice gs1
  pure (oid, scheduled (List.foldl' (\g _ -> snd (S.addLibraryCard mountain S.alice g)) gs2 [1 :: Int .. 3]))

-- The names of the cards in `pid`'s `zone`, sorted: CR 400.7 gives a moved card
-- a new id, so a zone is compared by name.
namesOwned :: Zone.Zone -> PlayerId.PlayerId -> GameState.GameState -> [CardName.CardName]
namesOwned zone pid gs = List.sort (concatMap (\o -> Set.toList (Projection.namesOf o gs)) (Game.zoneMembers zone pid gs))

cardNames :: [String] -> [CardName.CardName]
cardNames = List.sort . fmap (CardName.MkCardName . Text.pack)

theBlack :: ManaSymbol.ManaSymbol
theBlack = ManaSymbol.OfType (ManaType.Colored Color.Black)

-- Mardu Scout's printed {R}{R} and its dash {1}{R}.
scoutCost, dashCost :: [ManaSymbol.ManaSymbol]
scoutCost = [theRed, theRed]
dashCost = [ManaSymbol.Generic 1, theRed]

-- alice with `n` Mountains and Mardu Scout in hand, on turn with the rest of the
-- turn scheduled.
scoutBoard :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> Int -> m (GameState.GameState, ObjectId.ObjectId)
scoutBoard s registry n = do
  mountain <- S.printingOf s registry "Mountain"
  scout <- S.printingOf s registry "Mardu Scout"
  let (scoutId, gs) = S.addHandCard scout S.alice (S.landsInPlay mountain n)
  pure (scheduled gs, scoutId)

-- aliceOnTurn with every step after the precombat main phase still to come.
scheduled :: GameState.GameState -> GameState.GameState
scheduled gs =
  (aliceOnTurn gs)
    { GameState.turn =
        (GameState.turn (aliceOnTurn gs))
          { TurnRegisters.remaining = S.phasesAfter Phase.PrecombatMain
          }
    }

-- CR 601.2b's announcement answered with `wanted`'s mana (payingFor), and every
-- combat declaration with S.aggressiveAnswer's: attack with everything.
payingAttacking :: [ManaSymbol.ManaSymbol] -> Prompt.Prompt r -> r
payingAttacking wanted p = case p of
  Prompt.DeclareAttackers {} -> S.aggressiveAnswer p
  _ -> payingFor wanted p

-- Cast `oid` for alice answering with `answer`, and resolve the stack down.
castResolved :: (Stack.HasCallStack) => (forall r. Prompt.Prompt r -> r) -> ObjectId.ObjectId -> GameState.GameState -> GameState.GameState
castResolved answer oid gs =
  S.runPure answer (S.runPure answer gs (S.cast S.alice oid)) (Monad.replicateM_ (3 :: Int) (Stack.resolveTop >> Engine.settleForPriority))

-- Play the turn out from the precombat main phase through the end step, where CR
-- 513.2's delayed abilities trigger and resolve: eight steps, attacking with
-- everything.
throughEndStep :: GameState.GameState -> GameState.GameState
throughEndStep gs = List.foldl' (\g _ -> S.runPure (payingAttacking []) g Engine.runStep) gs [1 .. (8 :: Int)]

theBlue :: ManaSymbol.ManaSymbol
theBlue = ManaSymbol.OfType (ManaType.Colored Color.Blue)

-- Cast.entwineOffer's and Cast.announceOptionalCosts' candidate list: each
-- candidate cost beside the CR 601.2f reductions it brings, which is empty for
-- every candidate but CR 702.119a's emerge, and its spend rule, which none here has.
candidatePairs :: [CandidateCost.CandidateCost] -> [([AppliedReduction.AppliedReduction], ManaNarrowing.ManaNarrowing, Cost.Type.Cost Keyword.Keyword)]
candidatePairs = fmap (\candidate -> (CandidateCost.reductions candidate, ManaNarrowing.none, CandidateCost.cost candidate))

-- CR 601.2b's announcement answered by naming a cost's mana.
payingFor :: [ManaSymbol.ManaSymbol] -> Prompt.Prompt r -> r
payingFor wanted p = case p of
  Prompt.ChooseCost _ _ _ candidates _ _ ->
    Maybe.fromMaybe (Cost.firstOffered candidates) (List.find ((== Just (ManaCost.MkManaCost wanted)) . Cost.Type.mana . CandidateCost.cost) candidates)
  _ -> S.identityAnswer p

-- CR 702.133a's two static abilities, on Direct Current {1}{R}{R} Sorcery,
-- "Direct Current deals 2 damage to any target." plus jump-start.
--
-- Firebolt's twin by design: the same 2 damage from a graveyard, differing only
-- in how the cast is paid for. That is what these cases are about -- rule
-- 702.133a's cost is ADDITIONAL where rule 702.34a's is alternative, so the
-- printed {1}{R}{R} is still owed and a card leaves the hand on top of it.
--
-- The cast-and-discard cases are scenarios under data/scenarios/cast (the
-- cr-702-133a files); this keeps the one case a board cannot express.
jumpStartSpec :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> n ()
jumpStartSpec s _registry = Spec.describe s "JumpStart" $ do
  -- Rule 702.133a's "if the resulting spell is an instant or sorcery spell",
  -- flashback's clause word for word. No printing can reach the failing side --
  -- jump-start appears only on instants and sorceries -- so this is asserted at
  -- the function rather than over a board, and is a regression fence rather than
  -- a card's behaviour.
  Spec.it s "CR 702.133a the permission is gated on the card's types" $ do
    Spec.assertEqWith
      s
      "a sorcery gets the permission"
      (Keyword.Engine.permissionsFor (Set.singleton CardType.Sorcery) Keyword.JumpStart)
      [CastingPermission.CastFrom Zone.Graveyard Nothing Nothing [] Nothing Nothing False]
    Spec.assertEqWith
      s
      "an instant does too"
      (Keyword.Engine.permissionsFor (Set.singleton CardType.Instant) Keyword.JumpStart)
      [CastingPermission.CastFrom Zone.Graveyard Nothing Nothing [] Nothing Nothing False]
    Spec.assertEqWith
      s
      "a creature does not"
      (Keyword.Engine.permissionsFor (Set.singleton CardType.Creature) Keyword.JumpStart)
      []

-- Run whole steps until the board reaches `stop`, or the game ends. Bounded so a
-- bug cannot loop forever; Parun.TurnSpec's runTurn is the same shape.
reboundRunUntil :: (forall r. Prompt.Prompt r -> r) -> (GameState.GameState -> Bool) -> GameState.GameState -> GameState.GameState
reboundRunUntil answer stop gs0 =
  let go n g =
        if n <= (0 :: Int) || stop g || Maybe.isJust (GameState.result g)
          then g
          else go (n - 1) (snd (Engine.runGamePure answer g Engine.runStep))
   in go 64 gs0

-- Eternal Dominion {7}{U}{U}{U} Sorcery -- "Search target opponent's library for
-- an artifact, creature, enchantment, or land card. Put that card onto the
-- battlefield under your control. Then that player shuffles. / Epic" (Oracle
-- text fetched from Scryfall 2026-09-30) -- on a three-seat board, so bob and
-- carol are two opponents the copy's target can tell apart. Ten Islands pay for
-- it; every library holds twelve Forests, the search's find and every draw.
eternalDominionBoard :: Printing.Printing -> Printing.Printing -> Printing.Printing -> (GameState.GameState, ObjectId.ObjectId)
eternalDominionBoard island forest dominion =
  let stock g pid = List.foldl' (\h _ -> snd (S.addLibraryCard forest pid h)) g [1 :: Int .. 12]
      stocked = List.foldl' stock (S.landsFor island S.alice 10 S.threePlayerGame) [S.alice, S.bob, S.carol]
      (dominionId, ready) = S.addHandCard dominion S.alice stocked
   in ( (aliceOnTurn ready)
          { GameState.turn =
              (GameState.turn (aliceOnTurn ready))
                { TurnRegisters.remaining = S.phasesAfter Phase.PrecombatMain
                }
          },
        dominionId
      )

-- Aims every target at `whom` and takes the search's find.
dominating :: PlayerId.PlayerId -> Prompt.Prompt r -> r
dominating whom p = case p of
  Prompt.ChooseTargets _ _ _ sets -> S.preferring (== Recipient.ToPlayer whom) sets
  Prompt.Search _ _ candidates n -> List.genericTake n candidates
  _ -> S.identityAnswer p

-- alice casts the Dominion at bob, and it resolves.
dominionCast :: (Stack.HasCallStack) => GameState.GameState -> ObjectId.ObjectId -> GameState.GameState
dominionCast gs dominionId = S.runPure (dominating S.bob) gs (S.cast S.alice dominionId >> Stack.resolveTop)

-- Runs to alice's next draw step, past the upkeep the copy is made at.
dominionUpkeep :: (forall r. Prompt.Prompt r -> r) -> GameState.GameState -> GameState.GameState
dominionUpkeep answer resolved =
  let startTurn = TurnRegisters.turnNumber (GameState.turn resolved)
   in reboundRunUntil answer (\g -> TurnRegisters.turnNumber (GameState.turn g) > startTurn + 2 && TurnRegisters.phase (GameState.turn g) == Phase.Beginning BeginningStep.DrawStep) resolved

-- How many permanents alice controls that bob owns, and that carol owns.
dominionHaul :: GameState.GameState -> (Int, Int)
dominionHaul gs =
  let taken owner = length (filter (\oid -> fmap Object.owner (Game.lookupObject oid gs) == Just owner) (Projection.controls S.alice gs))
   in (taken S.bob, taken S.carol)

epicSpec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
epicSpec s registry =
  let dominionBoard = do
        island <- S.printingOf s registry "Island"
        forest <- S.printingOf s registry "Forest"
        dominion <- S.printingOf s registry "Eternal Dominion"
        pure (eternalDominionBoard island forest dominion)
   in Spec.describe s "Epic" $ do
        -- Rule 702.50a's last sentence over CR 707.10's copied target, on Eternal
        -- Dominion: the upkeep copy searches the library of the opponent the spell
        -- targeted unless alice re-chooses. The pair differs only in the upkeep's
        -- answer; a copy carrying no target searches nobody's library.
        Spec.it s "CR 702.50a / 707.10 the epic copy keeps the spell's target" $ do
          (gs, dominionId) <- dominionBoard
          let upkept = dominionUpkeep (dominating S.bob) (dominionCast gs dominionId)
          Spec.assertEqWith s "alice took a second card of bob's and none of carol's" (dominionHaul upkept) (2, 0)
        Spec.it s "CR 702.50a / 707.10c the epic copy may choose a new target" $ do
          (gs, dominionId) <- dominionBoard
          let upkept = dominionUpkeep (dominating S.carol) (dominionCast gs dominionId)
          Spec.assertEqWith s "alice took carol's card at the upkeep" (dominionHaul upkept) (1, 1)

-- CR 205.4e: "A player can't cast a legendary instant or sorcery spell unless
-- that player controls a legendary creature or a legendary planeswalker." The
-- OTHER half of what the legendary supertype means -- CR 205.4d's legend rule
-- (CR 704.5j) is Parun.Engine.Sba's, and this one is Parun.Engine.Cast's.
--
-- The proving card is Urza's Ruinous Blast, {4}{W} Legendary Sorcery, "Exile all
-- nonland permanents that aren't legendary." (Its parenthetical is reminder text
-- for this very rule and is not transcribed.) Its sweep is an
-- ObjectRef.EachMatching over And [Not (HasCardType Land), Not (HasSupertype
-- Legendary)] moved to exile -- the shape Evacuation already carries with a
-- different destination and a simpler filter, so nothing new was built for it.
--
-- The cases over a board (the legendary creature, planeswalker, artifact and
-- opponent's creature, and none at all) are scenarios, the cr-205-4e files under
-- data/scenarios/cast; this keeps the one scope case below.
legendarySpellSpec :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> n ()
legendarySpellSpec s registry = Spec.describe s "LegendarySpell" $ do
  -- The scope of the restriction, from the other side: rule 205.4e is about
  -- a legendary INSTANT OR SORCERY, so a legendary creature spell is cast
  -- from an empty board exactly as before. A check that read only the
  -- supertype would make Thalia uncastable until a Thalia was already out.
  Spec.it s "CR 205.4e does not touch a legendary creature spell" $ do
    plains <- S.printingOf s registry "Plains"
    thalia <- S.printingOf s registry "Thalia, Guardian of Thraben"
    let (oid, gs) = inHandWith plains thalia 2
    Spec.assertBool s (S.castable S.alice oid gs) "castable"
    Spec.assertBool s (elem (A.Cast oid (S.printingName thalia) Facing.FaceUp) (Action.legalActions S.alice gs)) "and offered as a legal action"

-- CR 601.3: "A player can begin to cast a spell only if a rule or effect allows
-- that player to cast it and no rule or effect prohibits that player from casting
-- it." The PROHIBITION half, printed on a card about itself -- the direction
-- opposite to every CastingPermission, which grants a cast the rules would refuse.
--
-- Rally the Troops ({W} instant, Portal Three Kingdoms) is the proving card:
-- "Cast this spell only during the declare attackers step and only if you've been
-- attacked this step. / Untap all creatures you control." Its payload is
-- Aggravated Assault's untap clause, so nothing but the restriction is new.
--
-- This fixture is the declare attackers step BEFORE the declaration: alice has
-- one Piker able to attack, bob defends (CR 506.2) with one TAPPED Piker and
-- holds Rally plus a Plains. Each test declares the attack itself, or does not,
-- which is what makes the "you've been attacked" clause separable from the step.
--
-- alice holds a Rally and a Plains of her own: she is in the same step, with the
-- same mana, and the only thing she lacks is having been attacked -- so a check
-- that read the step alone would offer her the cast.
rallyBoard :: Printing.Printing -> Printing.Printing -> Printing.Printing -> (ObjectId.ObjectId, ObjectId.ObjectId, ObjectId.ObjectId, GameState.GameState)
rallyBoard piker plains rally =
  let (gs0, _, theirs) = S.combatBoardOf [piker] [piker]
      (_, gs1) = S.addPermanent plains S.bob gs0
      (bobsRally, gs2) = S.addHandCard rally S.bob gs1
      (_, gs3) = S.addPermanent plains S.alice gs2
      (alicesRally, gs4) = S.addHandCard rally S.alice gs3
      tapped = foldr S.tapObject gs4 theirs
   in case theirs of
        bobsPiker : _ -> (bobsRally, alicesRally, bobsPiker, tapped)
        -- combatBoardOf returns one id per printing given, so this is
        -- unreachable; a bogus id fails the assertions rather than the suite.
        [] -> (bobsRally, alicesRally, S.noSource, tapped)

tapStateOf :: ObjectId.ObjectId -> GameState.GameState -> Maybe TapState.TapState
tapStateOf oid gs = fmap Object.tapped (Game.lookupObject oid gs)

-- The two halves of
-- data/cards/synthetic-glacial-half-synthetic-volcanic-half.json, a split card
-- printing Panglacial Wurm's permission on each half. Synthetic because no
-- printing carries that permission on a multi-face card: an api.scryfall.com
-- sweep with include_extras for o:"searching your library" and
-- oracle:/you may cast .* from your library/ returns Panglacial Wurm and
-- Infernal Spawn of Infernal Spawn of Evil, both single-faced.
glacialHalf, volcanicHalf :: CardName.CardName
glacialHalf = CardName.MkCardName (Text.pack "Synthetic Glacial Half")
volcanicHalf = CardName.MkCardName (Text.pack "Synthetic Volcanic Half")

-- #435: castableSpells judges every card against one projection and one supply
-- sweep of the board, where the plain `castable` builds its own per question.
-- The two must agree on every proposal, whichever branch of `castable` it
-- reaches: an instant, a fuse split card, a flashback card in the graveyard, a
-- bestow creature and a morph creature, under Thalia's tax and an anthem, on a
-- mana base roomy enough for some casts and too tight for others.
sharedEnumerationSpec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
sharedEnumerationSpec s registry = Spec.describe s "SharedEnumeration" $ do
  Spec.it s "#435 castableSpells agrees with the per-card castable on a mixed hand" $ do
    let named = S.printingOf s registry
    mountain <- named "Mountain"
    island <- named "Island"
    battlefield <- traverse named ["Glorious Anthem", "Thalia, Guardian of Thraben", "Goblin Piker"]
    hand <- traverse named ["Lightning Bolt", "Wear", "Think Twice", "Nyxborn Rollicker", "Ainok Tracker", "Goblin Piker"]
    thinkTwice <- named "Think Twice"
    let place f printings gs = List.foldl' (\g p -> snd (f p S.alice g)) gs printings
        board lands =
          Game.overTurn
            ( \registers ->
                registers
                  { TurnRegisters.phase = Phase.PrecombatMain,
                    TurnRegisters.activePlayer = S.alice,
                    TurnRegisters.priority = Just S.alice
                  }
            )
            (place S.addGraveyardCard [thinkTwice] (place S.addHandCard hand (place S.addPermanent (battlefield <> lands) (Setup.emptyGame S.bothPlayers))))

        plain gs = filter (\(oid, name, facing) -> Cast.castable S.alice oid name facing gs) (Cast.castProposals (const True) S.alice gs)
        roomy = board (replicate 3 mountain <> replicate 2 island)
        tight = board [mountain, island]
    Spec.assertEqWith s "with five lands the shared enumeration offers what the plain one does" (Cast.castableSpells S.alice roomy) (plain roomy)
    Spec.assertEqWith s "and with two" (Cast.castableSpells S.alice tight) (plain tight)
    -- The boards discriminate: each offers some casts and refuses others.
    Spec.assertBool s (not (null (plain tight)) && length (plain tight) < length (plain roomy) && length (plain roomy) < length (Cast.castProposals (const True) S.alice roomy)) "some casts are offered and some refused on each board"

  -- #6472: castableSpells skips a graveyard card printing nothing under an
  -- anthem alone (Cast.unpermittedInGraveyard), and must skip none that
  -- Muldrotha's CastFrom row or Lier's granted flashback opens.
  Spec.it s "#6472 castableSpells skips no graveyard card a permission could name" $ do
    let named = S.printingOf s registry
    lands <- traverse named ["Mountain", "Mountain", "Mountain", "Island", "Island"]
    anthem <- named "Glorious Anthem"
    buried <- traverse named ["Mountain", "Hill Giant", "Divination", "Think Twice"]
    muldrotha <- named "Muldrotha, the Gravetide"
    lier <- named "Lier, Disciple of the Drowned"
    let place f printings gs = List.foldl' (\g p -> snd (f p S.alice g)) gs printings
        board extra =
          Game.overTurn
            ( \registers ->
                registers
                  { TurnRegisters.phase = Phase.PrecombatMain,
                    TurnRegisters.activePlayer = S.alice,
                    TurnRegisters.priority = Just S.alice
                  }
            )
            (place S.addGraveyardCard buried (place S.addPermanent (anthem : extra <> lands) (Setup.emptyGame S.bothPlayers)))

        plain gs = filter (\(oid, name, facing) -> Cast.castable S.alice oid name facing gs) (Cast.castProposals (const True) S.alice gs)
        offered gs =
          Set.fromList
            ( do
                (oid, _, _) <- Cast.castableSpells S.alice gs
                Just card <- [Game.cardOf oid gs]
                pure (S.nameOf card)
            )
        names = Set.fromList . fmap (CardName.MkCardName . Text.pack)
    Spec.assertEqWith s "under the anthem alone only Think Twice is cast from the graveyard" (offered (board [])) (names ["Think Twice"])
    Spec.assertEqWith s "and the enumeration offers what the plain one does" (Cast.castableSpells S.alice (board [])) (plain (board []))
    Spec.assertEqWith s "Muldrotha's row opens Hill Giant" (offered (board [muldrotha])) (names ["Hill Giant", "Think Twice"])
    Spec.assertEqWith s "and the enumeration offers what the plain one does" (Cast.castableSpells S.alice (board [muldrotha])) (plain (board [muldrotha]))
    Spec.assertEqWith s "Lier's flashback opens Divination" (offered (board [lier])) (names ["Divination", "Think Twice"])
    Spec.assertEqWith s "and the enumeration offers what the plain one does" (Cast.castableSpells S.alice (board [lier])) (plain (board [lier]))

  -- #6552: a keyword grants a graveyard card no permission unless CR 702 says
  -- so, so Serra Angel's flying and vigilance leave it ruled out unprojected,
  -- and Think Twice's flashback and Baithook Angler's disturb do not.
  Spec.it s "#6552 a buried Serra Angel is ruled out unprojected" $ do
    let named = S.printingOf s registry
    lands <- traverse named ["Mountain", "Mountain", "Island", "Island", "Island"]
    anthem <- named "Glorious Anthem"
    angel <- named "Serra Angel"
    thinkTwice <- named "Think Twice"
    angler <- named "Baithook Angler"
    let base = snd (S.addPermanent anthem S.alice (List.foldl' (\g p -> snd (S.addPermanent p S.alice g)) (Setup.emptyGame S.bothPlayers) lands))
        (angelId, g1) = S.addGraveyardCard angel S.alice base
        (thinkId, g2) = S.addGraveyardCard thinkTwice S.alice g1
        (anglerId, g3) = S.addGraveyardCard angler S.alice g2
        gs =
          g3
            { GameState.turn =
                (GameState.turn g3)
                  { TurnRegisters.phase = Phase.PrecombatMain,
                    TurnRegisters.activePlayer = S.alice,
                    TurnRegisters.priority = Just S.alice
                  }
            }
        plain = filter (\(oid, name, facing) -> Cast.castable S.alice oid name facing gs) (Cast.castProposals (const True) S.alice gs)
    Spec.assertEqWith s "the enumeration offers what the plain one does" (Cast.castableSpells S.alice gs) plain
    Spec.assertBool s (any (\(oid, _, _) -> oid == anglerId) plain && any (\(oid, _, _) -> oid == thinkId) plain) "both the flashback and the disturb cast are offered"
    Spec.assertEqWith s "Serra Angel is ruled out, Think Twice and the Angler are not" (fmap (Cast.unpermittedInGraveyard (PlayerEffect.printedRows gs) gs) [angelId, thinkId, anglerId]) [True, False, False]

  -- An effect beyond colour and power and toughness rules a graveyard card out
  -- unprojected unless its candidate set holds the card. Levitation's flying
  -- reaches only the battlefield; Painter's Servant's colour reaches the
  -- graveyard but opens no permission (CR 613.1e), so the card stays out.
  Spec.it s "an anthem confined to the battlefield leaves a buried card unprojected" $ do
    let named = S.printingOf s registry
    lands <- traverse named ["Mountain", "Mountain", "Island", "Island", "Island"]
    levitation <- named "Levitation"
    painter <- named "Painter's Servant"
    angel <- named "Serra Angel"
    thinkTwice <- named "Think Twice"
    let board extra =
          let base = List.foldl' (\g p -> snd (S.addPermanent p S.alice g)) (Setup.emptyGame S.bothPlayers) (extra <> lands)
              (angelId, g1) = S.addGraveyardCard angel S.alice base
              (thinkId, g2) = S.addGraveyardCard thinkTwice S.alice g1
              gs =
                g2
                  { GameState.turn =
                      (GameState.turn g2)
                        { TurnRegisters.phase = Phase.PrecombatMain,
                          TurnRegisters.activePlayer = S.alice,
                          TurnRegisters.priority = Just S.alice
                        }
                  }
           in (angelId, thinkId, gs)
        plain gs = filter (\(oid, name, facing) -> Cast.castable S.alice oid name facing gs) (Cast.castProposals (const True) S.alice gs)
        (angelL, thinkL, levitated) = board [levitation]
        (angelP, _, painted) = board [levitation, painter]
    Spec.assertEqWith s "under Levitation the enumeration offers what the plain one does" (Cast.castableSpells S.alice levitated) (plain levitated)
    Spec.assertBool s (any (\(oid, _, _) -> oid == thinkL) (plain levitated)) "Think Twice's flashback is offered"
    Spec.assertEqWith s "under Levitation Serra Angel is ruled out and Think Twice is not" (fmap (Cast.unpermittedInGraveyard (PlayerEffect.printedRows levitated) levitated) [angelL, thinkL]) [True, False]
    Spec.assertEqWith s "beside Painter's Servant the enumeration offers what the plain one does" (Cast.castableSpells S.alice painted) (plain painted)
    Spec.assertEqWith s "and Serra Angel is still ruled out" (Cast.unpermittedInGraveyard (PlayerEffect.printedRows painted) painted angelP) True

  -- CR 113.6b / 113.6f: a static functioning only on the battlefield is no
  -- reason to project a buried card. Glorious Anthem's and Goblin King's state
  -- no zone and grant no cast. Viral Spawning's Corrupted static states the
  -- graveyard, so with bob at three poison its flashback is offered; its
  -- MatchingAnywhere grant reaches every card, so it gets a board of its own.
  Spec.it s "a buried static that functions only on the battlefield is ruled out unprojected" $ do
    let named = S.printingOf s registry
    lands <- traverse named ["Forest", "Forest", "Forest"]
    anthem <- named "Glorious Anthem"
    king <- named "Goblin King"
    spawning <- named "Viral Spawning"
    let board buried =
          let base = S.addPlayerCounter PlayerCounterKind.Poison 3 S.bob (List.foldl' (\g p -> snd (S.addPermanent p S.alice g)) (Setup.emptyGame S.bothPlayers) lands)
              (ids, g1) = List.foldl' (\(acc, g) p -> let (oid, g') = S.addGraveyardCard p S.alice g in (acc <> [oid], g')) ([], base) buried
           in ( ids,
                g1
                  { GameState.turn =
                      (GameState.turn g1)
                        { TurnRegisters.phase = Phase.PrecombatMain,
                          TurnRegisters.activePlayer = S.alice,
                          TurnRegisters.priority = Just S.alice
                        }
                  }
              )
        plain gs = filter (\(oid, name, facing) -> Cast.castable S.alice oid name facing gs) (Cast.castProposals (const True) S.alice gs)
        (statics, quiet) = board [anthem, king]
        (spawningIds, corrupted) = board [spawning]
    Spec.assertEqWith s "the Anthem and the King are ruled out" (fmap (Cast.unpermittedInGraveyard (PlayerEffect.printedRows quiet) quiet) statics) [True, True]
    Spec.assertEqWith s "and the enumeration offers what the plain one does" (Cast.castableSpells S.alice quiet) (plain quiet)
    Spec.assertEqWith s "Viral Spawning is not ruled out" (fmap (Cast.unpermittedInGraveyard (PlayerEffect.printedRows corrupted) corrupted) spawningIds) [False]
    Spec.assertEqWith s "and the enumeration offers what the plain one does" (Cast.castableSpells S.alice corrupted) (plain corrupted)
    Spec.assertBool s (any (\(oid, _, _) -> elem oid spawningIds) (plain corrupted)) "Viral Spawning's flashback is offered"

-- CR 121.8: a card drawn while a spell is being cast or an ability activated is
-- kept face down until the spell becomes cast or the ability activated, and a
-- reveal it is offered "as it's being drawn" waits until then. Synthetic
-- Wellspring Growth draws mid-payment: its CR 605.1b triggered mana ability
-- resolves as the enchanted land is tapped in CR 601.2g's window, before CR
-- 601.2h pays the rest. Magmatic Insight's land half is
-- data/scenarios/cost's cr-121-8 pair.
-- CR 401.5, the ruling on Conspicuous Snoop: while a spell is being cast, Snoop
-- has nothing of a card that became the top card. Skirk Prospector's mana ability
-- is the only thing that could tell: Snoop pays if offered, so the Piker's payment
-- sacrifices a Goblin exactly when Snoop has it. The two boards differ in whether
-- the Prospector was already on top as the cast began.
announcedTopSpec :: forall m n. (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
announcedTopSpec s registry = Spec.describe s "CR 401.5" $ do
  let board :: (Stack.HasCallStack) => [(String, String)] -> [(String, String)] -> Board.Board
      board library held =
        let alice =
              (S.battlefield S.alice [S.ready (S.aliased "snoop" (S.permanent "Conspicuous Snoop")), S.ready (S.aliased "other" (S.permanent "Goblin Piker")), S.ready (S.permanent "Mountain"), S.ready (S.permanent "Island")])
                { Seat.hand = Seq.fromList (fmap (\(alias, name) -> S.aliased alias (S.cardSetup name)) held),
                  Seat.library = Seq.fromList (fmap (\(alias, name) -> S.aliased alias (S.cardSetup name)) library <> replicate 3 (S.cardSetup "Island"))
                }
         in S.board (alice :| [S.playerSetup S.bob]) S.alice S.precombatMain
      idOf :: (Stack.HasCallStack) => String -> Staged.Staged -> m ObjectId.ObjectId
      idOf alias built = maybe (Spec.assertFailure s ("no " <> alias)) pure (Map.lookup (Label.MkLabel (Text.pack alias)) (Staged.objects built))
      answerer :: (Stack.HasCallStack) => ObjectId.ObjectId -> ObjectId.ObjectId -> Prompt.Prompt r -> r
      answerer snoop other p = case p of
        Prompt.ChooseManaSource _ _ _ sources _ -> Just (if elem snoop sources then snoop else NonEmpty.head (NonEmpty.fromList (filter (/= other) (NonEmpty.toList sources))))
        Prompt.ChooseExtraManaSource {} -> Nothing
        _ -> S.identityAnswer p
      cast :: (Stack.HasCallStack) => [(String, String)] -> [(String, String)] -> m ([ObjectId.ObjectId], GameState.GameState)
      cast library held = do
        built <- S.buildBoardOrFail s registry (board library held)
        snoop <- idOf "snoop" built
        other <- idOf "other" built
        piker <- idOf "piker" built
        pure ([snoop, other], S.runPure (answerer snoop other) (Staged.state built) (S.cast S.alice piker))
      sacrificed goblins after = any (\goblin -> Game.zoneOf goblin after /= Just Zone.Battlefield) goblins
  Spec.it s "the control: a top card shown as the cast began pays for it" $ do
    (goblins, after) <- cast [("prospector", "Skirk Prospector")] [("piker", "Goblin Piker")]
    Spec.assertBool s (sacrificed goblins after) "Snoop paid with the Prospector's ability"
  Spec.it s "a top card the cast itself exposed does not" $ do
    (goblins, after) <- cast [("piker", "Goblin Piker"), ("prospector", "Skirk Prospector")] []
    Spec.assertBool s (not (sacrificed goblins after)) "Snoop had no ability of the Prospector during the payment"
    Spec.assertEqWith s "the Piker became cast" (fmap (\oid -> Game.namesOf oid after) (TurnRegisters.stack (GameState.turn after))) [Set.singleton (CardName.MkCardName (Text.pack "Goblin Piker"))]
    Spec.assertEqWith s "and the mark is gone with the window" (Scratch.announcedTops (GameState.scratch after)) Nothing
  -- The same hold-back, read by Vampire Nocturnus
  -- (docs/decisions/whether-a-librarys-held-back-top-card-is-its-top-card.md).
  -- Leafkin Avenger tells: it adds {G}{G} for Grizzly Bears' {1}{G} exactly
  -- when Nocturnus has +2/+1, and {G} otherwise, leaving the Forest to pay the
  -- rest.
  let nocturnusBoard :: (Stack.HasCallStack) => [(String, String)] -> [(String, String)] -> Board.Board
      nocturnusBoard library held =
        let alice =
              (S.battlefield S.alice [S.permanent "Future Sight", S.aliased "nocturnus" (S.permanent "Vampire Nocturnus"), S.ready (S.aliased "leafkin" (S.permanent "Leafkin Avenger")), S.ready (S.aliased "forest" (S.permanent "Forest"))])
                { Seat.hand = Seq.fromList (fmap (\(alias, name) -> S.aliased alias (S.cardSetup name)) held),
                  Seat.library = Seq.fromList (fmap (\(alias, name) -> S.aliased alias (S.cardSetup name)) library <> replicate 3 (S.cardSetup "Island"))
                }
         in S.board (alice :| [S.playerSetup S.bob]) S.alice S.precombatMain
      leafkinFirst :: ObjectId.ObjectId -> Prompt.Prompt r -> r
      leafkinFirst leafkin p = case p of
        Prompt.ChooseManaSource _ _ _ sources _ -> Just (if elem leafkin sources then leafkin else NonEmpty.head sources)
        Prompt.ChooseExtraManaSource {} -> Nothing
        _ -> S.identityAnswer p
      castBears library held = do
        built <- S.buildBoardOrFail s registry (nocturnusBoard library held)
        leafkin <- idOf "leafkin" built
        forest <- idOf "forest" built
        bears <- idOf "bears" built
        nocturnus <- idOf "nocturnus" built
        pure (forest, nocturnus, S.runPure (leafkinFirst leafkin) (Staged.state built) (S.cast S.alice bears))
  Spec.it s "the control: Vampire Nocturnus reads a black top card shown as the cast began" $ do
    (forest, _, after) <- castBears [("duress", "Duress")] [("bears", "Grizzly Bears")]
    Spec.assertBool s (not (Game.isTapped forest after)) "Leafkin Avenger paid all of the Bears"
  Spec.it s "Vampire Nocturnus reads no top card the cast itself exposed" $ do
    (forest, nocturnus, after) <- castBears [("bears", "Grizzly Bears"), ("duress", "Duress")] []
    Spec.assertBool s (Game.isTapped forest after) "Leafkin Avenger added only {G}: Nocturnus had no +2/+1 during the payment"
    Spec.assertEqWith s "the Bears became cast" (fmap (\oid -> Game.namesOf oid after) (TurnRegisters.stack (GameState.turn after))) [Set.singleton (CardName.MkCardName (Text.pack "Grizzly Bears"))]
    Spec.assertEqWith s "and once it was cast Nocturnus reads the Duress" (Projection.powerOf nocturnus after) (Just 5)

keptFaceDownSpec :: forall m n. (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
keptFaceDownSpec s registry = Spec.describe s "KeptFaceDown" $ do
  let label = Label.MkLabel . Text.pack
      idOf :: (Stack.HasCallStack) => String -> Staged.Staged -> m ObjectId.ObjectId
      idOf name built = maybe (Spec.assertFailure s ("no " <> name)) pure (Map.lookup (label name) (Staged.objects built))
      -- alice's main phase: Synthetic Wellspring Growth on `land`, `mine` beside
      -- it, `held` in hand, and `top` on three Pikers -- Thunderous Wrath unless
      -- said otherwise.
      board :: String -> [Placement.Placement] -> [(String, String)] -> Board.Board
      board = boardTopped "Thunderous Wrath"
      boardTopped :: (Stack.HasCallStack) => String -> String -> [Placement.Placement] -> [(String, String)] -> Board.Board
      boardTopped top land mine held =
        let alice =
              (S.battlefield S.alice ([S.ready (S.aliased "land" (S.permanent land)), (S.permanent "Synthetic Wellspring Growth") {Placement.attached = Just (label "land")}] <> mine))
                { Seat.hand = Seq.fromList (fmap (\(alias, name) -> S.aliased alias (S.cardSetup name)) held),
                  Seat.library = Seq.fromList (S.cardSetup top : replicate 3 (S.cardSetup "Goblin Piker"))
                }
         in S.board (alice :| [S.battlefield S.bob [S.aliased "victim" (S.permanent "Goblin Piker")]]) S.alice S.precombatMain
      -- Pays with `source` alone, discards a card `pick` names if one is offered,
      -- aims at the first legal recipient, takes every reveal, and reverses the
      -- mana abilities of a reversed cast whenever it is asked.
      answerer :: ObjectId.ObjectId -> (ObjectId.ObjectId -> Bool) -> Prompt.Prompt r -> r
      answerer source pick p = case p of
        Prompt.ChooseManaSource _ _ _ sources _ -> if elem source sources then Just source else Nothing
        Prompt.ChooseDiscard _ _ cards n _ -> take (Natural.toIntSaturating n) (filter pick cards <> filter (not . pick) cards)
        Prompt.ChooseTargets _ _ _ slots -> fmap (Set.take 1 . snd) slots
        Prompt.OfferedMiracleReveal {} -> OptionalDecision.Exercises
        Prompt.ReverseManaAbilities {} -> OptionalDecision.Exercises
        _ -> S.identityAnswer p
      named name gs oid = Set.member (CardName.MkCardName (Text.pack name)) (Game.namesOf oid gs)
      wrathIn zone gs = filter (named "Thunderous Wrath" gs) (Game.zoneMembers zone S.alice gs)
      isMiracleReveal event = case event of
        GameEvent.Revealed revealed -> case Revealed.cause revealed of
          RevealCause.ForMiracle _ -> True
          _ -> False
        _ -> False
      isMiracle keyword = case keyword of
        Keyword.Miracle _ -> True
        _ -> False
      isSpellCast event = case event of
        GameEvent.SpellCast _ -> True
        _ -> False
      isDiscard event = case event of
        GameEvent.Discarded {} -> True
        _ -> False
      -- Both indices, the first strictly earlier.
      loggedBefore :: (Stack.HasCallStack) => String -> (GameEvent.GameEvent -> Bool) -> (GameEvent.GameEvent -> Bool) -> GameState.GameState -> m ()
      loggedBefore label' first second gs = case (List.findIndex first (S.eventsOf gs), List.findIndex second (S.eventsOf gs)) of
        (Just a, Just b) -> Spec.assertBool s (a < b) label'
        found -> Spec.assertFailure s (label' <> ": expected both events, got " <> show found)
  Spec.it s "CR 121.8 Thunderous Wrath drawn while Magmatic Insight is paid for is offered its miracle reveal only once Insight becomes cast" $ do
    built <- S.buildBoardOrFail s registry (board "Mountain" [] [("insight", "Magmatic Insight"), ("forest", "Forest"), ("plains", "Plains")])
    land <- idOf "land" built
    forest <- idOf "forest" built
    insight <- idOf "insight" built
    let after = S.runPure (answerer land (== forest)) (Staged.state built) (S.cast S.alice insight)
    loggedBefore "the miracle reveal is logged after CR 601.2i's cast, not during CR 601.2g's payment" isSpellCast isMiracleReveal after
    loggedBefore "and after CR 601.2h discarded the Forest" isDiscard isMiracleReveal after
    Spec.assertEqWith s "the Wrath is face up again: CR 121.8's mark is gone" (Scratch.keptFaceDown (GameState.scratch after)) Nothing
  -- CR 734.1: the {R} is unpaid with only the Forest's {G}{G}, so the cast is
  -- reversed after the draw. The draw is an action CR 734.1 never reverses, and
  -- CR 121.8 offers the reveal only "after the spell becomes cast", which never
  -- comes. The answerer asks for every reversal it is offered.
  Spec.it s "CR 121.8 / 734.1 a reversed cast keeps the drawn Thunderous Wrath in hand, face up and unrevealed" $ do
    built <- S.buildBoardOrFail s registry (board "Forest" [S.ready (S.permanent "Mountain")] [("insight", "Magmatic Insight"), ("forest", "Forest")])
    land <- idOf "land" built
    insight <- idOf "insight" built
    let after = S.runPure (answerer land (const False)) (Staged.state built) (S.cast S.alice insight)
        wrath = wrathIn Zone.Hand after
    Spec.assertEqWith s "no miracle reveal: the spell never became cast" (filter isMiracleReveal (S.eventsOf after)) []
    Spec.assertEqWith s "CR 734.1: the draw stands, so the Wrath is in alice's hand" (length wrath) 1
    Spec.assertBool s (any (named "Magmatic Insight" after) (Game.zoneMembers Zone.Hand S.alice after)) "and Magmatic Insight is back in hand"
    Spec.assertEqWith s "the Wrath has its characteristics back: its miracle keyword projects" (fmap (any isMiracle . Map.keys . flip Projection.keywordsOf after) wrath) [True]
  Spec.it s "CR 121.8 Thunderous Wrath drawn while Netter en-Dal's ability is paid for is offered its miracle reveal only once the ability is activated" $ do
    built <- S.buildBoardOrFail s registry (board "Plains" [S.ready (S.aliased "netter" (S.permanent "Netter en-Dal"))] [("piker", "Goblin Piker")])
    land <- idOf "land" built
    piker <- idOf "piker" built
    netter <- idOf "netter" built
    let gs = Staged.state built
    case Activatable.abilitiesFor netter gs of
      [ability] -> do
        let after = S.runPure (answerer land (== piker)) gs (Activate.activateAbility S.alice netter ability)
        loggedBefore "the miracle reveal is logged after CR 601.2h discarded the Piker for the cost" isDiscard isMiracleReveal after
      abilities -> Spec.assertFailure s ("expected one ability on Netter en-Dal, got " <> show (length abilities))
  -- CR 121.8 bars the face-down card only from a cost "that would require the
  -- card to have specific characteristics"; Netter en-Dal's "Discard a card"
  -- asks none.
  Spec.it s "CR 121.8 the face-down Thunderous Wrath can still be discarded to Netter en-Dal's discard a card" $ do
    built <- S.buildBoardOrFail s registry (board "Plains" [S.ready (S.aliased "netter" (S.permanent "Netter en-Dal"))] [("piker", "Goblin Piker")])
    land <- idOf "land" built
    piker <- idOf "piker" built
    netter <- idOf "netter" built
    let gs = Staged.state built
    case Activatable.abilitiesFor netter gs of
      [ability] -> do
        let after = S.runPure (answerer land (/= piker)) gs (Activate.activateAbility S.alice netter ability)
        Spec.assertEqWith s "the Wrath was the card discarded" (length (wrathIn Zone.Graveyard after)) 1
        Spec.assertEqWith s "and the Piker stayed in hand" (Game.zoneMembers Zone.Hand S.alice after) [piker]
      abilities -> Spec.assertFailure s ("expected one ability on Netter en-Dal, got " <> show (length abilities))
  -- CR 121.8's "no characteristics" reaches the abilities a card states for a
  -- hand: Progenitus's "would be put into a graveyard from anywhere" row. Drawn
  -- face down and discarded to Netter en-Dal's cost, it has no such row, so it
  -- stays in the graveyard; the control holds it from the start, where the row
  -- shuffles it into the library.
  let progenitusIn zone gs = filter (named "Progenitus" gs) (Game.zoneMembers zone S.alice gs)
      discardProgenitus top held = do
        built <- S.buildBoardOrFail s registry (boardTopped top "Plains" [S.ready (S.aliased "netter" (S.permanent "Netter en-Dal"))] held)
        land <- idOf "land" built
        piker <- idOf "piker" built
        netter <- idOf "netter" built
        let gs = Staged.state built
        case Activatable.abilitiesFor netter gs of
          [ability] -> pure (S.runPure (answerer land (/= piker)) gs (Activate.activateAbility S.alice netter ability))
          abilities -> Spec.assertFailure s ("expected one ability on Netter en-Dal, got " <> show (length abilities))
  Spec.it s "CR 121.8 a face-down Progenitus discarded mid-activation has no graveyard replacement" $ do
    after <- discardProgenitus "Progenitus" [("piker", "Goblin Piker")]
    Spec.assertEqWith s "Progenitus stays in alice's graveyard: with no characteristics it had no row to apply" (length (progenitusIn Zone.Graveyard after)) 1
  Spec.it s "CR 121.8 a face-down Progenitus discarded mid-activation has no graveyard replacement (control)" $ do
    after <- discardProgenitus "Goblin Piker" [("piker", "Goblin Piker"), ("progenitus", "Progenitus")]
    Spec.assertEqWith s "held from the start, Progenitus's row shuffles it into the library instead" (length (progenitusIn Zone.Library after), length (progenitusIn Zone.Graveyard after)) (1, 0)

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
spec s registry = Spec.describe s "Parun.Engine.Cast" $ do
  castSpec s registry
  sharedEnumerationSpec s registry
  castEngineSpec s registry
  stackSpec s registry
  discardSpec s registry
  sicknessSpec s registry
  magicalHackSpec s registry
  blazeSpec s registry
  vitalizingCascadeSpec s registry
  corrosiveGaleSpec s registry
  modalCastSpec s registry
  entwineSpec s registry
  escalateSpec s registry
  spreeSpec s registry
  kickerSpec s registry
  auraTargetSpec s registry
  fireboltSpec s registry
  flashbackCardTypeSpec s registry
  dashSpec s registry
  graveyardBlitzSpec s registry
  henzieSpec s registry
  grantedFlashbackSpec s registry
  pickpocketSpec s registry
  stormOfMemoriesSpec s registry
  arborTargetSpec s registry
  anyTypeSpec s registry
  jumpStartSpec s registry
  epicSpec s registry
  legendarySpellSpec s registry
  keptFaceDownSpec s registry
  announcedTopSpec s registry

-- Casts the first offered option, then declines (the loop re-offers until empty).
castFirstOption :: Prompt.Prompt r -> r
castFirstOption p = case p of
  Prompt.CastWhileSearching _ _ options -> case options of
    oid : _ -> Just oid
    [] -> Nothing
  _ -> S.identityAnswer p

-- Does the object with this id show this name? CR 709.3b: through Game.faceOf,
-- so a spell with a half singled out is matched on THAT half's name rather than
-- on CR 709.4's joined one. No caller passes a split card today, so the two
-- readings agree on every id this sees.
nameOnStack :: CardName.CardName -> GameState.GameState -> ObjectId.ObjectId -> Bool
nameOnStack wanted gs oid = case Game.lookupObject oid gs of
  Just o -> case Object.source o of
    Source.OfCard _ -> fmap Face.name (Game.faceOf oid gs) == Just wanted
    -- CR 713.5c: the combined back face's name, which Game.faceOf already
    -- resolves to. No caller reaches one -- CR 701.42a never puts it on the
    -- stack -- so this is the OfCard read rather than a second rule.
    Source.OfMeld _ -> fmap Face.name (Game.faceOf oid gs) == Just wanted
    -- CR 731.2a: the topmost component's name, which Game.faceOf already
    -- resolves to. No caller reaches one -- CR 731.2 merges onto the
    -- battlefield -- so this is the OfCard read rather than a second rule.
    Source.OfMerge _ -> fmap Face.name (Game.faceOf oid gs) == Just wanted
    Source.OfToken printingId -> fmap S.nameOf (Game.cardOfPrinting printingId gs) == Just wanted
    Source.OfAbility _ -> False
    Source.OfTrigger _ -> False
    Source.OfEmblem _ -> False
    -- CR 112.1a: a copy of a spell has a name, the copied spell's, and the same
    -- read finds it. No caller reaches one today.
    Source.OfSpellCopy _ -> fmap Face.name (Game.faceOf oid gs) == Just wanted
    -- CR 723.3c's copy the same way: the one face of its own printing is what
    -- Game.faceOf resolves to. No caller reaches one today.
    Source.OfCardCopy _ -> fmap Face.name (Game.faceOf oid gs) == Just wanted
    Source.OfInherentTrigger _ -> False
  Nothing -> False
