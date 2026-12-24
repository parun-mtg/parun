{-# LANGUAGE GADTs #-}
{-# LANGUAGE Safe #-}
{-# OPTIONS_GHC -O0 #-}

-- Covers modal casting: Parun.Engine.Cast mode selection, Parun.Engine.Resolve chosen-mode
-- resolution.
module Parun.ModalSpec where

import qualified Data.Foldable as Foldable
import qualified Data.Map.Strict as Map
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Engine.Activate as Activate
import qualified Parun.Engine.Engine as Engine
import qualified Parun.Engine.Event.Core as Event
import qualified Parun.Engine.Game as Game
import qualified Parun.Engine.Goad as Goad
import qualified Parun.Engine.Mint as Mint
import qualified Parun.Engine.Modal as Modal
import qualified Parun.Engine.Stack as Stack
import qualified Parun.Engine.Target as Target
import qualified Parun.Registry as Registry
import qualified Parun.Spec as Spec
import qualified Parun.Support as S
import qualified Parun.Types.Card as Card.Type
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.ChooseBetween as ChooseBetween
import qualified Parun.Types.CombatStep as CombatStep
import qualified Parun.Types.CounterKind as CounterKind
import qualified Parun.Types.Draw as Draw
import qualified Parun.Types.Effect as Effect
import qualified Parun.Types.Face as Face
import qualified Parun.Types.Filter as Filter.Type
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.GrantedAbility as GrantedAbility
import qualified Parun.Types.Modal as ModalT
import qualified Parun.Types.Mode as Mode
import qualified Parun.Types.ModeIndex as ModeIndex
import qualified Parun.Types.ModeInstance as ModeInstance
import qualified Parun.Types.ModeMemory as ModeMemory
import qualified Parun.Types.ModeSelection as ModeSelection
import qualified Parun.Types.Object as Object
import qualified Parun.Types.Phase as Phase
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.Pool as Pool
import qualified Parun.Types.Prompt as Prompt
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.Recipient as Recipient
import qualified Parun.Types.Settle as Settle
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.StackObjectKind as StackObjectKind
import qualified Parun.Types.TargetSlot as TargetSlot
import qualified Parun.Types.TriggeredAbility as TriggeredAbility
import qualified Parun.Types.TurnRegisters as TurnRegisters
import qualified Parun.Types.Zone as Zone

-- Chaos Charm's three modes, in printed order (CR 700.2 / data/cards/chaos-charm.json):
--   0. destroy target Wall
--   1. deal 1 damage to target creature
--   2. target creature gains haste until end of turn
-- An answerer that always chooses `idx` and, when asked for a target, aims
-- every slot at `recipient` -- Chaos Charm's modes each have exactly one slot,
-- so a single fixed recipient is unambiguous. Everything else defers to
-- S.identityAnswer.
chooseModeAt :: ModeIndex.ModeIndex -> Recipient.Recipient -> Prompt.Prompt r -> r
chooseModeAt idx recipient p = case p of
  Prompt.ChooseModes {} -> Seq.singleton idx
  Prompt.ChooseTargets _ _ _ sets -> fmap (const (Set.singleton recipient)) sets
  _ -> S.identityAnswer p

-- Kept in Haskell: a scenario has no check kind for the damage log (S.damageEventsOf),
-- and a Chaos Charm scenario cannot tell a fizzle from a resolve on a gone target.
fizzleSpec :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> n ()
fizzleSpec s registry = Spec.describe s "Fizzle" $ do
  Spec.it s "CR 608.2b the damage mode fizzles when its only target leaves before resolution" $ do
    chaosCharm <- S.printingOf s registry "Chaos Charm"
    mountain <- S.printingOf s registry "Mountain"
    piker <- S.printingOf s registry "Goblin Piker"
    let (gs0, oid) = S.handOne chaosCharm (S.landsInPlay mountain 1)
        (pikerOid, gs1) = S.addPermanent piker S.bob gs0
        answer :: Prompt.Prompt r -> r
        answer = chooseModeAt (ModeIndex.MkModeIndex 1) (Recipient.ToCreature pikerOid)
        cast = snd (Engine.runGamePure answer gs1 (S.cast S.alice oid))
        -- CR 400.7: leaving the battlefield mints a new incarnation, so
        -- pikerOid's chosen recipient no longer names a legal target.
        gone = S.runPure S.identityAnswer cast (Event.changeZone Settle.none pikerOid Zone.Graveyard)
        after = snd (Engine.runGamePure answer gone Stack.resolveTop)
    Spec.assertEqWith s "Chaos Charm in alice's graveyard, unresolved" (Foldable.length (Game.zoneMembers Zone.Graveyard S.alice after)) 1
    Spec.assertEqWith s "no damage was dealt" (S.damageEventsOf after) []
    Spec.assertEqWith s "stack empty" (Foldable.length (TurnRegisters.stack (GameState.turn after))) 0

-- M4h task 1: Aether Channeler's "another nonland permanent" slot as data --
-- Pool.Permanents narrowed by Not (HasCardType Land), with the printed
-- "another" as the Not IsSource conjunct (#163). This proves the target slot
-- and the exclusion in isolation; the wiring to a consumer is a later M4h task.
nonlandPermanentTargetSpec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
nonlandPermanentTargetSpec s registry = Spec.describe s "M4h NonlandPermanentTarget" $ do
  Spec.it s "NonlandPermanentTarget excludes lands (CR 109.2/110.4)" $ do
    piker <- S.printingOf s registry "Goblin Piker"
    mindslaver <- S.printingOf s registry "Mindslaver"
    mountain <- S.printingOf s registry "Mountain"
    let gs = S.boardWithCreatureArtifactLand piker mindslaver mountain
        got = Target.legalRecipients StackObjectKind.Spell Nothing S.noSource (TargetSlot.required Pool.Permanents (Just (Filter.Type.Not (Filter.Type.HasCardType CardType.Land)))) gs
    Spec.assertEqWith
      s
      "two nonland permanents, no land"
      got
      (Set.fromList [Recipient.ToObject (S.creatureId gs), Recipient.ToObject (S.artifactId gs)])

  Spec.it s "Not IsSource drops the source (CR \"another\")" $ do
    piker <- S.printingOf s registry "Goblin Piker"
    mindslaver <- S.printingOf s registry "Mindslaver"
    mountain <- S.printingOf s registry "Mountain"
    let gs = S.boardWithCreatureArtifactLand piker mindslaver mountain
        nonlandOther = Filter.Type.And [Filter.Type.Not (Filter.Type.HasCardType CardType.Land), Filter.Type.Not Filter.Type.IsSource]
        slots = Map.singleton (SlotName.MkSlotName (Text.pack "x")) (TargetSlot.required Pool.Permanents (Just nonlandOther))
        got = Target.legalSets StackObjectKind.Spell Nothing [] Nothing False Map.empty (S.creatureId gs) slots gs
    Spec.assertEqWith
      s
      "source excluded from its own set"
      got
      (Map.singleton (SlotName.MkSlotName (Text.pack "x")) (Set.singleton (Recipient.ToObject (S.artifactId gs))))

-- M4h task 2: the mode-scoped reader folds, lifted off Parun.Engine.Card onto
-- Parun.Engine.Modal (a card-free Modal card -> ... shape shared by the spell and,
-- later, both ability types). Card.Type.Card just fixes the ambiguous `card`
-- type parameter -- these two Modes never mention a card value.
modalReaderSpec :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> n ()
modalReaderSpec s = Spec.describe s "M4h Modal reader" $ do
  Spec.it s "modesEffects reads only chosen modes, ModeIndex order" $ do
    let m =
          ModalT.MkModal
            ( Seq.fromList
                [ Mode.MkMode (Seq.singleton (Mint.mandatory (Seq.singleton (Effect.Draw (Draw.MkDraw (PlayerRef.Relative PlayerRelation.You) (Quantity.Literal 1) Nothing Nothing Nothing Nothing))))) Map.empty,
                  Mode.MkMode (Seq.singleton (Mint.mandatory (Seq.singleton (Effect.Draw (Draw.MkDraw (PlayerRef.Relative PlayerRelation.You) (Quantity.Literal 2) Nothing Nothing Nothing Nothing))))) Map.empty
                ]
            )
            (ModeSelection.ChooseExactly 1)
            ModeMemory.NoMemory
            Seq.empty ::
            ModalT.Modal Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card)
        chosen = Seq.singleton (ModeIndex.MkModeIndex 1)
    Spec.assertEqWith s "only mode 1's effect" (Modal.modesEffects chosen m) [Effect.Draw (Draw.MkDraw (PlayerRef.Relative PlayerRelation.You) (Quantity.Literal 2) Nothing Nothing Nothing Nothing)]
    Spec.assertEqWith s "an exact instruction's two bounds are its count" (Modal.leastOf (ModalT.selection m), Modal.mostOf (ModalT.selection m)) (1, Just 1)

-- M4h task 4: CR 602.2b -- the activation path prompts ChooseModes exactly like
-- Cast.castSpell does, gated by a synthetic modal activated ability (no real one
-- exists in the pool yet: data/cards/synthetic-modal-activated.json, a {2} 2/2
-- whose lone {1} ability is ChooseExactly 1 over two CreatureTarget modes --
-- deal 1 damage, or put a +1/+1 counter). Both modes' target sets are nonempty
-- with just the activator and one victim on the battlefield (CreatureTarget
-- does not self-exclude), so `legal = {0,1}` and `count = 1`: a real prompt,
-- not the forced/single-mode path.
activationModalSpec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
activationModalSpec s registry = Spec.describe s "M4h activation modal (CR 602.2b)" $ do
  Spec.it s "activating a modal ability prompts the mode; only the chosen mode resolves" $ do
    syntheticModalActivated <- S.printingOf s registry "Synthetic Modal Activator"
    mountain <- S.printingOf s registry "Mountain"
    piker <- S.printingOf s registry "Goblin Piker"
    case Face.activatedAbilities (S.combinedFace syntheticModalActivated) of
      [ability] ->
        let gs0 = S.landsInPlay mountain 1
            (srcId, gs1) = S.addPermanent syntheticModalActivated S.alice gs0
            (victimId, gs2) = S.addPermanent piker S.bob gs1
            answer :: Prompt.Prompt r -> r
            answer = chooseModeAt (ModeIndex.MkModeIndex 0) (Recipient.ToCreature victimId)
            activated = snd (Engine.runGamePure answer gs2 (Activate.activateAbility S.alice srcId ability))
            resolved = snd (Engine.runGamePure answer activated Stack.resolveTop)
         in case Game.lookupObject victimId resolved of
              Nothing -> Spec.assertFailure s "the victim vanished"
              Just obj -> do
                Spec.assertEqWith s "victim took 1 damage (mode 0 only)" (S.damageOf victimId resolved) (Just 1)
                Spec.assertEqWith s "no +1/+1 counter (mode 1 never resolved)" (Map.lookup CounterKind.PlusOnePlusOne (Object.counters obj)) Nothing
      _ -> Spec.assertFailure s "the fixture must have exactly one activated ability"

  Spec.it s "CR 608.2b the chosen mode fizzles when its only target leaves before resolution" $ do
    syntheticModalActivated <- S.printingOf s registry "Synthetic Modal Activator"
    mountain <- S.printingOf s registry "Mountain"
    piker <- S.printingOf s registry "Goblin Piker"
    case Face.activatedAbilities (S.combinedFace syntheticModalActivated) of
      [ability] ->
        let gs0 = S.landsInPlay mountain 1
            (srcId, gs1) = S.addPermanent syntheticModalActivated S.alice gs0
            (victimId, gs2) = S.addPermanent piker S.bob gs1
            answer :: Prompt.Prompt r -> r
            answer = chooseModeAt (ModeIndex.MkModeIndex 0) (Recipient.ToCreature victimId)
            activated = snd (Engine.runGamePure answer gs2 (Activate.activateAbility S.alice srcId ability))
            -- CR 400.7: leaving the battlefield mints a new incarnation, so
            -- victimId's chosen recipient no longer names a legal target.
            gone = S.runPure S.identityAnswer activated (Event.changeZone Settle.none victimId Zone.Graveyard)
            resolved = snd (Engine.runGamePure answer gone Stack.resolveTop)
         in do
              Spec.assertEqWith s "no damage was dealt" (S.damageEventsOf resolved) []
              Spec.assertEqWith s "stack empty" (Foldable.length (TurnRegisters.stack (GameState.turn resolved))) 0
      _ -> Spec.assertFailure s "the fixture must have exactly one activated ability"

-- CR 700.2d's exception, "some modal spells include the instruction 'You may
-- choose the same mode more than once' ... If a particular mode is chosen
-- multiple times, the spell is treated as if that mode appeared that many times
-- in sequence." The Confluences are PRINTINGS of it; the
-- synthetics writing the same instruction over slots that read each other are in
-- Parun.TargetSpec's CR 700.2d cases and in the two synthetic groups below.
repeatedModeSpec :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> n ()
repeatedModeSpec s registry = Spec.describe s "RepeatedModes (CR 700.2d)" $ do
  -- CR 700.2d's exception on a TRIGGERED ability, which is the case the two
  -- printings cannot reach: every printing of "you may choose the same
  -- mode more than once" is an instant or a sorcery (Scryfall
  -- o:"the same mode more than once", 2026-09-01, 22 cards, all instants and
  -- sorceries), so only a synthetic puts the repeat where CR 603.2's event
  -- bindings exist at all. Synthetic Goading Refrain {2}{R} Creature -- Goblin
  -- Rogue 2/2 (data/cards/synthetic-goading-refrain.json) is Seifer, Balamb
  -- Rival's second line under that instruction: "Whenever you attack a player,
  -- choose two. You may choose the same mode more than once. -- Goad target
  -- creature that player controls. -- Draw a card."
  --
  -- What it discriminates: "that player" is CR 603.2's bound `thatPlayer`, which
  -- is NOT one of the mode's own slots, so CR 700.2d's per-occurrence rename must
  -- leave it alone. Renaming it makes occurrence 1's atom name `thatPlayer#1`,
  -- which no binding is keyed by: announcement offers bob's Giants (the
  -- announcement path bakes before it renames) and CR 608.2b then admits nobody,
  -- so the second Giant is silently dropped and goes ungoaded (#2835).
  --
  -- TWO GIANTS rather than two printings: the occurrences are then
  -- indistinguishable except by slot, so identity is the only thing separating
  -- them, and alice's own attacker beside them is what says the atom is read at
  -- all rather than every creature admitted.
  Spec.it s "CR 700.2d a repeated mode on a trigger keeps reading the trigger's own bound player" $ do
    elvesPrinting <- S.printingOf s registry "Llanowar Elves"
    refrainPrinting <- S.printingOf s registry "Synthetic Goading Refrain"
    giantPrinting <- S.printingOf s registry "Hill Giant"
    let (gs, mine, theirs) = S.combatBoardOf [elvesPrinting, refrainPrinting] [giantPrinting, giantPrinting]
    case (mine, theirs) of
      ([elvesId, _], [firstGiant, secondGiant]) -> do
        -- Both goads are pinned by slot name and FILTERED out of what the engine
        -- offered, so a recipient CR 608.2b would drop cannot pass for the right
        -- one and an answerer hunting for something legal cannot repair a
        -- mutation.
        let answer :: Prompt.Prompt r -> r
            answer p = case p of
              Prompt.DeclareAttackers _ _ ids -> filter (== elvesId) ids
              Prompt.ChooseModes {} -> Seq.replicate 2 goadMode
              Prompt.ChooseTargets _ _ _ sets ->
                Map.mapWithKey
                  (\slot (_, offered) -> Set.filter ((== Just (if slot == victimSlot then firstGiant else secondGiant)) . Recipient.objectOf) offered)
                  sets
              _ -> S.aggressiveAnswer p
            after = S.runToStep (Phase.Combat CombatStep.DeclareBlockers) answer gs
        Spec.assertEqWith s "CR 701.15a occurrence 1's Giant is goaded by alice" (Goad.goadedBy secondGiant after) (Set.singleton S.alice)
        Spec.assertEqWith s "CR 700.2d and occurrence 0's is too, both targets surviving CR 608.2b" (Goad.goadedBy firstGiant after) (Set.singleton S.alice)
        Spec.assertEqWith s "and alice's own attacker is not goaded: 'that player' is bob" (Goad.goadedBy elvesId after) Set.empty
        Spec.assertEqWith
          s
          "CR 601.2c the repeat really declared two slots"
          (fmap (Map.keys . Modal.modesTargetSlots (Seq.replicate 2 goadMode) . TriggeredAbility.modal) (Face.triggeredAbilities (S.combinedFace refrainPrinting)))
          [[victimSlot, SlotName.MkSlotName (Text.pack "victim#1")]]
      _ -> Spec.assertFailure s "fixture should give alice an Elves and a Refrain, and bob two Giants"

goadMode :: ModeIndex.ModeIndex
goadMode = ModeIndex.MkModeIndex 0

victimSlot :: SlotName.SlotName
victimSlot = SlotName.MkSlotName (Text.pack "victim")

-- Vandalize's two modes, in printed order (CR 700.2 / data/cards/vandalize.json),
-- under "Choose one or both --":
--   0. destroy target artifact -- slot "artifact"
--   1. destroy target land     -- slot "land"
vandalizeModes :: Set.Set ModeIndex.ModeIndex
vandalizeModes = Set.fromList (fmap ModeIndex.MkModeIndex [0, 1])

destroyArtifact, destroyLand :: ModeIndex.ModeIndex
destroyArtifact = ModeIndex.MkModeIndex 0
destroyLand = ModeIndex.MkModeIndex 1

-- CR 700.2's range instruction: "Choose one or both --" (Vandalize), the first
-- selection in the pool whose size is not fixed by the card. One mode, the other,
-- or both are three answers, so the prompt is real; fewer than one and a repeat are
-- not, so the announcement is rejected.
chooseOneOrBothSpec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
chooseOneOrBothSpec s = Spec.describe s "ChooseOneOrBoth (CR 700.2)" $ do
  -- pool can observe it: this range ends at the printed mode count, so any answer
  -- above it repeats a mode and CR 700.2d's default rejects it for that instead. A
  -- narrower printed range -- "choose one or two" of three modes -- would need this
  -- conjunct, and until one exists it is a fence rather than a proven behaviour.
  Spec.it s "CR 700.2 an answer above the range's ceiling does not satisfy it" $ do
    let both = Seq.fromList [destroyArtifact, destroyLand]
    Spec.assertBool s (Modal.selectionSatisfiedBy vandalizeModes (ModeSelection.ChooseBetween (ChooseBetween.MkChooseBetween 1 2)) both) "both modes satisfy one-or-both"
    Spec.assertBool s (not (Modal.selectionSatisfiedBy vandalizeModes (ModeSelection.ChooseBetween (ChooseBetween.MkChooseBetween 0 1)) both)) "two modes do not satisfy a zero-to-one range"

  -- "You may choose two" (Shadrix Silverquill) read directly. Zero or two,
  -- never one (its ruling); and where fewer than two modes are legal, choosing
  -- none is the only answer, so it is forced and CR 603.3c removes the ability
  -- unasked: data/scenarios' shadrix-silverquill-asks-nothing-where-no-player-can-be-targeted
  -- on a board.
  Spec.it s "CR 700.2 'you may choose two' admits none or two, and forces none below two legal modes" $ do
    let optional = ModeSelection.ChooseOptionally (ModeSelection.ChooseExactly 2)
        modes = Seq.fromList . fmap ModeIndex.MkModeIndex
        three = Set.fromList (fmap ModeIndex.MkModeIndex [0, 1, 2])
    Spec.assertEqWith s "the sizes" (fmap (Modal.selectionSatisfiedBy three optional . modes) [[], [0], [0, 1], [0, 1, 2]]) [True, False, True, False]
    Spec.assertEqWith s "the answers" (Modal.selections three optional) (fmap modes [[], [0, 1], [0, 2], [1, 2]])
    Spec.assertEqWith s "a real choice over three" (Modal.forcedSelection three optional) Nothing
    Spec.assertEqWith s "none, over one" (Modal.forcedSelection (Set.singleton (ModeIndex.MkModeIndex 0)) optional) (Just Seq.empty)
    Spec.assertEqWith s "none, over none" (Modal.forcedSelection Set.empty optional) (Just Seq.empty)
    Spec.assertBool s (Modal.selectionPossible Set.empty optional) "declining is always possible"

  -- "Choose X. You may choose the same mode more than once." (Doomsday
  -- Confluence) before and after X is known.
  Spec.it s "CR 601.2b 'choose X' with repeats fixes no size until X does, and its modes fix X" $ do
    let chooseX = ModeSelection.ChooseExactlyWithRepeats (Quantity.InSlot (SlotName.MkSlotName (Text.pack "X")))
        modes = Seq.fromList . fmap ModeIndex.MkModeIndex
        two = Set.fromList (fmap ModeIndex.MkModeIndex [0, 1])
        settledAt n = Modal.settle (const False) (const n) chooseX
        admitted selection = fmap (Modal.selectionSatisfiedBy two selection . modes) [[], [0], [0, 0], [0, 0, 1]]
    Spec.assertEqWith s "unsettled" (admitted (settledAt Nothing)) [True, True, True, True]
    Spec.assertEqWith s "settled at two" (admitted (settledAt (Just 2))) [False, False, True, False]
    Spec.assertEqWith s "one legal mode is still a choice of how many" (Modal.forcedSelection (Set.singleton (ModeIndex.MkModeIndex 0)) chooseX) Nothing
    Spec.assertEqWith s "the X three modes leave" (Modal.announcedX chooseX (modes [0, 0, 1])) (Just 3)

-- Modal.combinations' two halves, side by side: the same inputs under CR 700.2d's
-- default and under its exception. The enumeration Parun.Engine.Mana reads when a
-- mana ability has several modes: Synthetic Prismatic Wellspring is the pool's
-- carrier, and Parun.ManaSpec's wellspringSpec drives it through a card. What is
-- checked directly here is only the boundary that card cannot show -- fewer
-- options than the count.
combinationsSpec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
combinationsSpec s = Spec.describe s "Combinations (CR 700.2d)" $ do
  Spec.it s "without repeats, size-2 sublists of three options" $
    Spec.assertEq s (Modal.combinations 2 "abc") ["ab", "ac", "bc"]

  Spec.it s "with repeats, the multisubsets, printed order kept" $
    Spec.assertEq s (Modal.combinationsWithRepeats 2 "abc") ["aa", "ab", "ac", "bb", "bc", "cc"]

  -- The boundary that matters: fewer options than the count. The default has no
  -- selection at all; the exception has exactly one.
  Spec.it s "one option satisfies any count only under the exception" $ do
    Spec.assertEqWith s "default: none" (Modal.combinations 3 "a") []
    Spec.assertEqWith s "exception: one" (Modal.combinationsWithRepeats 3 "a") ["aaa"]

  -- CR 608.2c / 700.2d: the shared clauses' view reads every chosen instance of
  -- their own text under its printed name, and no spliced card's. Call Damage
  -- Control's scenario drives occurrence 0; a repeated instance and a splice
  -- (CR 702.47d) are what no pool card brings with shared clauses.
  Spec.it s "the shared instance reads every chosen instance under its printed name" $ do
    let name = SlotName.MkSlotName . Text.pack
        slot = TargetSlot.required Pool.Creatures Nothing
        allSlots = Map.fromList [(name "target", slot), (name "target#1", slot), (name "target#splice1", slot)]
        env = Map.fromList [(name "target", Set.singleton (1 :: Int)), (name "target#1", Set.singleton 2), (name "target#splice1", Set.singleton 3), (name "x", Set.singleton 9)]
        shared = ModeInstance.MkModeInstance 0 (ModeIndex.MkModeIndex 1) 0 True
    Spec.assertEqWith s "main text" (Map.fromList [(name "target", Set.fromList [1, 2]), (name "x", Set.singleton 9)]) (Modal.instanceView allSlots shared Map.empty env)
    Spec.assertEqWith s "spliced text" (Map.fromList [(name "target", Set.singleton 3), (name "x", Set.singleton 9)]) (Modal.instanceView allSlots shared {ModeInstance.splice = 1} Map.empty env)

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
spec s registry = Spec.describe s "Parun.Engine.Modal" $ do
  fizzleSpec s registry
  nonlandPermanentTargetSpec s registry
  modalReaderSpec s
  activationModalSpec s registry
  repeatedModeSpec s registry
  chooseOneOrBothSpec s
  combinationsSpec s
