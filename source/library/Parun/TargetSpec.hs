{-# LANGUAGE GADTs #-}
{-# LANGUAGE Safe #-}
{-# LANGUAGE ScopedTypeVariables #-}
{-# OPTIONS_GHC -O0 #-}

-- Covers Parun.Engine.Target: CR 115 target legality, and the rule-702 TARGETING
-- RESTRICTIONS that narrow it. Shroud (CR 702.18) is the pool's first, printed
-- by Blurred Mongoose, and hexproof (CR 702.11) is the second, printed by
-- Slippery Bogle (their card cases are scenarios under data/scenarios/target). Their cases sit together because the pair is only interesting
-- together: the two rules differ in exactly one thing, whether the restriction
-- reads WHO is targeting. One case covers the other side of the
-- restriction/admission split -- Parun.Engine.Sba's CR 303.4c re-check, which
-- asks what an enchant slot ADMITS and must not ask a targeting question --
-- a group of them covers rule 702.11's "hexproof from [quality]" variant (CR
-- 702.11d and 702.11e), the only restriction here that reads what the SOURCE is
-- rather than who controls it, ending on Knight of Grace's printing -- and the
-- rest cover CR 115.2's two escape hatches from "only permanents are legal
-- targets": its clause (b) as Cancel and Stifle, its clause (a) as Raise Dead,
-- Withered Wretch, Riftsweeper and Dwell on the Past (the card cases of the rest
-- are scenarios under data/scenarios/target). (Those letters are prose
-- inside rule 115.2, not subrule numbers; there is no CR 115.2a.)
--
-- Raise Dead and Withered Wretch are the two halves of CR 400.1's per-player
-- axis -- "in your graveyard" against "from a graveyard" -- and the case that
-- reads their pools reads BOTH off one board, so neither is left to pass against
-- a pool that had stopped asking whose graveyard it was reading.
--
-- Riftsweeper is the other side of that same rule: exile is one of the zones CR
-- 400.1 says are "shared by all players", so its pool has no per-player axis at
-- all, and the case that reads it reads Withered Wretch's off the same board so
-- neither off-battlefield pool can swallow the other.
--
-- Dwell on the Past is the third reading of that axis, and the only one no
-- perspective answers: "their graveyard" is whoever the spell's OTHER slot
-- targets, so its case is about CR 601.2c's one announcement over two slots
-- rather than about the pool alone.
--
-- Three synthetics sit with it: Synthetic Exhume the Archive fixes its card count
-- at two, so a board splitting two cards between two graveyards has no coherent
-- announcement at all; Synthetic Recurring Reclamation puts the mode in CR
-- 700.2d's repeat, where the scope has to name its own occurrence's player slot
-- rather than the first occurrence's; and Synthetic Reclamation Engine is that
-- same repeat one object type over, on an ACTIVATED ability, which re-checks CR
-- 608.2b down a path of its own.
--
-- Fall of the Hammer is beside it because it is the other way one slot can
-- depend on another: not the POOL a slot draws from but the FILTER it is
-- narrowed by, which is a printed "another" between two slots of one
-- announcement. Its case reads the same union-offer plus joint-check pair
-- Dwell's does, and turns on an announcement the joint check has to reject.
-- Synthetic Hammer Refrain is that card under CR 700.2d's repeat, where the
-- filter's slot name has to follow the occurrence the way the pool's does, and
-- Itzquinth, Firstborn of Gishath is the same pair on the road no spell takes:
-- a CR 603.12 reflexive ability, whose announcement is judged as CR 603.3d puts
-- it on the stack rather than as CR 601.2c casts it.
--
-- Cancel and Stifle's case has a third beside it, on the same pool one rule
-- over: CR 115.5's self-exclusion for an ABILITY, which Adric, Mathematical
-- Genius is the first card in the pool to make reachable. It is a fence rather
-- than a proof -- Parun.Engine.Target.legalRecipients' own note says why.
--
-- The last case is hexproof's other axis: not who is targeting but WHETHER THE
-- KEYWORD IS THERE AT ALL. Dawnglade Regent grants it through a CR 604.2 "as
-- long as you're the monarch" clause, so the same Doom Blade answers both ways
-- across CR 726.5's no-monarch window.
--
-- The last group is the other side of the split again, and the only one about a
-- slot's own FILTER rather than about a restriction or a pool: Razorfin
-- Abolisher's "target creature with a counter on it" is CR 122.1 asked
-- kind-agnostically, and it is here because what it narrows is admission.
--
-- Gameplay-level: every target slot under test is read out of a committed card rather
-- than hand-built, and the cases that turn on an effect cast and resolve through
-- the stack.
module Parun.TargetSpec where

import qualified Control.Monad.Trans.State.Strict as State
import qualified Data.Foldable as Foldable
import Data.List.NonEmpty (NonEmpty ((:|)))
import qualified Data.List.NonEmpty as NonEmpty
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified Data.Word as Word
import qualified GHC.Stack as Stack
import qualified Numeric.Natural as Natural.Type
import qualified Parun.Engine.Action as Action
import qualified Parun.Engine.Activate as Activate
import qualified Parun.Engine.Binding as Binding
import qualified Parun.Engine.Engine as Engine
import qualified Parun.Engine.Filter as Filter
import qualified Parun.Engine.Game as Game
import qualified Parun.Engine.Modal as Modal
import qualified Parun.Engine.Projection as Projection
import qualified Parun.Engine.Resolve.Slots as Slots
import qualified Parun.Engine.Setup as Setup
import qualified Parun.Engine.Stack as Stack
import qualified Parun.Engine.Target as Target
import qualified Parun.Extra.Natural as Natural
import qualified Parun.Registry as Registry
import qualified Parun.Spec as Spec
import qualified Parun.Support as S
import qualified Parun.Types.Acquisition as Acquisition
import qualified Parun.Types.Action as A
import qualified Parun.Types.ActivatedAbility as ActivatedAbility
import qualified Parun.Types.Anchor as Anchor
import qualified Parun.Types.Card as Card.Type
import qualified Parun.Types.CardName as CardName
import qualified Parun.Types.Color as Color
import qualified Parun.Types.CounterKind as CounterKind
import qualified Parun.Types.Face as Face
import qualified Parun.Types.Filter as Filter.Type
import qualified Parun.Types.GameEvent as GameEvent
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.GrantedAbility as GrantedAbility
import qualified Parun.Types.Hop as Hop
import qualified Parun.Types.Label as Label
import qualified Parun.Types.LifeChange as LifeChange
import qualified Parun.Types.ManaType as ManaType
import qualified Parun.Types.Modal as Modal
import qualified Parun.Types.Object as Object
import qualified Parun.Types.ObjectChoices as ObjectChoices
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.PaymentDecision as PaymentDecision
import qualified Parun.Types.Phase as Phase
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.Printing as Printing
import qualified Parun.Types.Prompt as Prompt
import qualified Parun.Types.Quantity as Quantity.Type
import qualified Parun.Types.Recipient as Recipient
import qualified Parun.Types.Seat as Seat
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.StackObjectKind as StackObjectKind
import qualified Parun.Types.Staged as Staged
import qualified Parun.Types.TapState as TapState
import qualified Parun.Types.TargetCount as TargetCount
import qualified Parun.Types.TargetSlot as TargetSlot
import qualified Parun.Types.Trait as Trait
import qualified Parun.Types.TriggeredAbility as TriggeredAbility
import qualified Parun.Types.TurnRegisters as TurnRegisters
import qualified Parun.Types.XDecision as XDecision
import qualified Parun.Types.Zone as Zone

-- The one target slot a single-slot card or ability declares, read out of the
-- committed printing (S.spellTargetSlot's rationale) but keyed by COUNT rather
-- than by slot name: Cancel calls its slot "spell", not "target".
soleTargetSlot :: Modal.Modal Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card) -> Maybe TargetSlot.TargetSlot
soleTargetSlot modal = case Map.elems (Modal.allTargetSlots modal) of
  [only] -> Just only
  _ -> Nothing

-- soleTargetSlot, off the one TRIGGERED ability a printing declares rather than
-- off its spell. Same rationale: the slot is read out of the committed card, so
-- the case exercises the codec's parse and never a hand-built TargetSlot.
triggerTargetSlot :: Printing.Printing -> Maybe TargetSlot.TargetSlot
triggerTargetSlot printing = case Face.triggeredAbilities (S.combinedFace printing) of
  [ability] -> soleTargetSlot (TriggeredAbility.modal ability)
  _ -> Nothing

-- The one ACTIVATED ability of a printing that declares exactly one. Nothing for
-- any other printing, so a card that grew a second ability fails the case that
-- names it rather than silently picking whichever came first -- soleTargetSlot
-- above is the same shape for the same reason.
soleActivatedAbility :: Printing.Printing -> Maybe (ActivatedAbility.ActivatedAbility Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card))
soleActivatedAbility p = case Face.activatedAbilities (S.combinedFace p) of
  [only] -> Just only
  _ -> Nothing

-- Synthetic Counted Verdict's board: `n` Typhoid Rats for alice, a Goblin Piker
-- and a Hill Giant for bob, four Swamps, and the Verdict in alice's hand.
verdictBoard :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> Int -> (Printing.Printing -> [ObjectId.ObjectId] -> ObjectId.ObjectId -> ObjectId.ObjectId -> GameState.GameState -> ObjectId.ObjectId -> m a) -> m a
verdictBoard s registry n k = do
  swamp <- S.printingOf s registry "Swamp"
  rats <- S.printingOf s registry "Typhoid Rats"
  piker <- S.printingOf s registry "Goblin Piker"
  giant <- S.printingOf s registry "Hill Giant"
  verdict <- S.printingOf s registry "Synthetic Counted Verdict"
  let addRat (ids, gs) _ = let (oid, gs') = S.addPermanent rats S.alice gs in (ids <> [oid], gs')
      (ratIds, g1) = Foldable.foldl' addRat ([], S.landsInPlay swamp 4) [1 .. n]
      (pikerId, g2) = S.addPermanent piker S.bob g1
      (giantId, g3) = S.addPermanent giant S.bob g2
      (board, verdictId) = S.handOne verdict g3
  k verdict ratIds pikerId giantId board verdictId

-- A board for a Verdict named `name`: six Swamps and a creature of each
-- printing in `mine` for alice, one `theirs` for bob, and the Verdict in alice's
-- hand. `k` gets alice's creatures in order, then bob's.
countedBoard :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> String -> [String] -> String -> ([ObjectId.ObjectId] -> ObjectId.ObjectId -> GameState.GameState -> ObjectId.ObjectId -> m a) -> m a
countedBoard s registry name mine theirs k = do
  swamp <- S.printingOf s registry "Swamp"
  verdict <- S.printingOf s registry name
  minePrintings <- traverse (S.printingOf s registry) mine
  theirPrinting <- S.printingOf s registry theirs
  let add (ids, gs) printing = let (oid, gs') = S.addPermanent printing S.alice gs in (ids <> [oid], gs')
      (mineIds, g1) = Foldable.foldl' add ([], S.landsInPlay swamp 6) minePrintings
      (theirId, g2) = S.addPermanent theirPrinting S.bob g1
      (board, verdictId) = S.handOne verdict g2
  k mineIds theirId board verdictId

-- The victim slot's offer for a Verdict printing on this board.
offeredVictims :: Printing.Printing -> GameState.GameState -> Set.Set Recipient.Recipient
offeredVictims verdict board =
  let slots = Modal.allTargetSlots (Face.spell (S.combinedFace verdict))
   in Map.findWithDefault Set.empty (SlotName.MkSlotName (Text.pack "victim")) (Target.legalSets StackObjectKind.Spell Nothing [] (Just S.alice) False Map.empty S.noSource slots board)

-- Is the Verdict offered on this board?
verdictOffered :: ObjectId.ObjectId -> GameState.GameState -> Bool
verdictOffered verdictId board = Foldable.any (S.isCastOf verdictId) (Action.legalActions S.alice board)

-- Casts the Verdict and resolves it, announcing `x` for CR 601.2b's X,
-- `gauges` for its gauge slot and `victim` for its victim slot, the offered sets
-- FILTERED.
castVerdict :: (Stack.HasCallStack) => Natural.Type.Natural -> [ObjectId.ObjectId] -> ObjectId.ObjectId -> GameState.GameState -> ObjectId.ObjectId -> GameState.GameState
castVerdict x gauges victim board verdictId =
  let answer :: Prompt.Prompt r -> r
      answer p = case p of
        Prompt.ChooseX {} -> XDecision.Announces x
        Prompt.AnnounceTargets _ _ _ asked -> Map.mapWithKey (\slot (count, _) -> if slot == SlotName.MkSlotName (Text.pack "gauge") then Natural.length gauges else TargetCount.least count) asked
        Prompt.ChooseTargets _ _ _ asked ->
          Map.mapWithKey
            ( \slot (_, offered) ->
                let wanted = if slot == SlotName.MkSlotName (Text.pack "gauge") then gauges else [victim]
                 in Set.filter (maybe False (\y -> Foldable.elem y wanted) . Recipient.objectOf) offered
            )
            asked
        _ -> S.identityAnswer p
      cast :: GameState.GameState
      cast = S.runPure answer board (S.cast S.alice verdictId)
   in S.runPure answer cast Stack.resolveTop

tapStateIn :: GameState.GameState -> ObjectId.ObjectId -> Maybe TapState.TapState
tapStateIn gs oid = fmap Object.tapped (Game.lookupObject oid gs)

-- CR 607.2d: Pentarch Paladin's "{W}{W}, {T}: Destroy target permanent of the
-- chosen color" is linked to its "As this creature enters, choose a color", so
-- the slot reads the colour the Paladin chose (Oracle checked against Scryfall
-- on 2026-10-01). The choice is stamped rather than cast for; the entry road
-- that writes it is Painter's Servant's (Parun.ColorSpec).
--
-- bob holds a red Goblin Piker and a green Llanowar Elves, alice the Paladin
-- and two Plains, and the answerer PREFERS the Piker, falling back to whatever
-- else was offered. So each board shows what the engine offered by which
-- permanent dies.
pentarchPaladinSpec :: forall m n. (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
pentarchPaladinSpec s registry = Spec.describe s "Pentarch Paladin" $ do
  let paladinBoard :: (Stack.HasCallStack) => Color.Color -> m (Maybe (ObjectId.ObjectId, ObjectId.ObjectId, ObjectId.ObjectId, ObjectId.ObjectId, GameState.GameState))
      paladinBoard chosen = do
        paladin <- S.printingOf s registry "Pentarch Paladin"
        plains <- S.printingOf s registry "Plains"
        swamp <- S.printingOf s registry "Swamp"
        piker <- S.printingOf s registry "Goblin Piker"
        elves <- S.printingOf s registry "Llanowar Elves"
        murder <- S.printingOf s registry "Murder"
        let (paladinId, g0) = S.addPermanent paladin S.alice (S.landsFor swamp S.bob 3 (S.landsFor plains S.alice 2 S.threePlayerGame))
            (pikerId, g1) = S.addPermanent piker S.bob g0
            (elvesId, g2) = S.addPermanent elves S.bob g1
            (murderId, g3) = S.addHandCard murder S.bob g2
            chose = g3 {GameState.objects = Map.adjust (\o -> o {Object.chosen = (Object.chosen o) {ObjectChoices.colors = Map.singleton Acquisition.Own (Set.singleton chosen)}}) paladinId (GameState.objects g3)}
        case soleActivatedAbility paladin of
          Nothing -> Spec.assertFailure s "Pentarch Paladin should declare one activated ability" >> pure Nothing
          Just ability -> pure (Just (paladinId, pikerId, elvesId, murderId, S.runPure (aimAtCreature pikerId) chose (Activate.activateAbility S.alice paladinId ability)))
      resolve gs = S.runPure S.identityAnswer gs Stack.resolveTop
  -- A PAIR OF BOARDS differing only in the colour chosen: red reaches the Piker,
  -- green does not, so the same preference kills the Elves instead.
  Spec.it s "CR 607.2d the Paladin destroys only a permanent of the colour it chose" $ do
    red <- paladinBoard Color.Red
    green <- paladinBoard Color.Green
    case (red, green) of
      (Just (_, pikerId, elvesId, _, redActivated), Just (_, pikerId', elvesId', _, greenActivated)) -> do
        let redResolved = resolve redActivated
            greenResolved = resolve greenActivated
        Spec.assertBool s (not (S.onBattlefield pikerId redResolved)) "having chosen red, the Paladin destroys the red Piker"
        Spec.assertBool s (S.onBattlefield pikerId' greenResolved) "having chosen green, it cannot aim at the Piker"
        Spec.assertBool s (not (S.onBattlefield elvesId' greenResolved)) "and destroys the green Elves instead"
        Spec.assertBool s (S.onBattlefield elvesId redResolved) "while the red board left the Elves alone"
      _ -> pure ()
  -- CR 608.2b re-asks the slot at resolution, and CR 608.2h with CR 113.7a answer
  -- "the chosen color" for a source that has left from its last known
  -- information. bob Murders the Paladin in response; the ability still
  -- resolves against the red Piker it aimed at.
  Spec.it s "CR 608.2h the Paladin's ability still destroys its target after the Paladin dies in response" $ do
    red <- paladinBoard Color.Red
    case red of
      Just (paladinId, pikerId, _, murderId, activated) -> do
        let murdered =
              S.runPure
                (aimAtCreature paladinId)
                ( activated
                    { GameState.turn =
                        (GameState.turn activated)
                          { TurnRegisters.priority = Just S.bob
                          }
                    }
                )
                (S.cast S.bob murderId >> Stack.resolveTop)
            resolved = resolve murdered
        Spec.assertBool s (not (S.onBattlefield pikerId resolved)) "the Piker is destroyed by the dead Paladin's ability"
        Spec.assertBool s (not (S.onBattlefield paladinId murdered)) "because the Paladin had already left before it resolved"
      Nothing -> pure ()

-- CR 201.2b / 601.2c: an "up to" slot keeping names apart is offered at most
-- as many targets as there are names, which no scenario can see: the runner
-- refuses a count past the offer itself, and the joint check refuses one
-- within it (data/scenarios/target's Behold the Sinister Six! case).
beholdSpec :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> n ()
beholdSpec s registry = Spec.describe s "Behold the Sinister Six!" $ do
  Spec.it s "CR 601.2c four creature cards holding three names offer at most three targets" $ do
    swamp <- S.printingOf s registry "Swamp"
    bears <- S.printingOf s registry "Grizzly Bears"
    giant <- S.printingOf s registry "Hill Giant"
    wurm <- S.printingOf s registry "Craw Wurm"
    behold <- S.printingOf s registry "Behold the Sinister Six!"
    let lands = S.landsFor swamp S.alice 7 (Setup.emptyGame S.bothPlayers)
        (_, g1) = S.addObjectIn Zone.Graveyard bears S.alice lands
        (_, g2) = S.addObjectIn Zone.Graveyard bears S.alice g1
        (_, g3) = S.addObjectIn Zone.Graveyard giant S.alice g2
        (_, g4) = S.addObjectIn Zone.Graveyard wurm S.alice g3
        (board, spellId) = S.handOne behold g4
        slots = Modal.allTargetSlots (Face.spell (S.combinedFace behold))
        offered = Target.legalSets StackObjectKind.Spell Nothing [] (Just S.alice) False Map.empty spellId slots board
    Spec.assertEqWith s "all four are offered" (fmap Set.size (Map.elems offered)) [4]
    Spec.assertEqWith s "at most three are announced" (Map.elems (Target.aimingRanges Nothing (Just S.alice) spellId Nothing slots offered board)) [(0, 3)]

-- CR 601.2c: a slot whose targets share a toughness is offered at most as many
-- as one toughness has, beholdSpec's reason for reading it here.
vatsSpec :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> n ()
vatsSpec s registry = Spec.describe s "V.A.T.S." $ do
  Spec.it s "CR 601.2c five creatures, three of one toughness, offer at most three targets" $ do
    bears <- S.printingOf s registry "Grizzly Bears"
    warrior <- S.printingOf s registry "Elvish Warrior"
    piker <- S.printingOf s registry "Goblin Piker"
    vats <- S.printingOf s registry "V.A.T.S."
    let creatures = Foldable.foldl' (\g p -> snd (S.addPermanent p S.bob g)) (Setup.emptyGame S.bothPlayers) [bears, bears, bears, warrior, piker]
        (board, spellId) = S.handOne vats creatures
        slots = Modal.allTargetSlots (Face.spell (S.combinedFace vats))
        offered = Target.legalSets StackObjectKind.Spell Nothing [] (Just S.alice) False Map.empty spellId slots board
    Spec.assertEqWith s "all five are offered" (fmap Set.size (Map.elems offered)) [5]
    Spec.assertEqWith s "at most three are announced" (Map.elems (Target.aimingRanges Nothing (Just S.alice) spellId Nothing slots offered board)) [(0, 3)]

-- CR 115.5 / 115.7a: Grip of Chaos redraws the target of Azorius Guildmage's
-- "counter target activated ability", aimed at Prodigal Pyromancer's ability.
-- The Guildmage's ability is an illegal target for itself, so its lone legal
-- target is kept unasked (Grip's ruling of 2004-10-04). A local answerer pins
-- every draw to the offer's last candidate, where the Guildmage's later ability
-- would sit: a scenario's scheduled answer cannot name a prompt the rule elides.
-- Every candidate the Pyromancer's ability could be drawn onto shows a life or
-- damage change, so unchanged totals prove the counter.
gripOfChaosSpec :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> n ()
gripOfChaosSpec s registry = Spec.describe s "Grip of Chaos (CR 115.5)" $ do
  Spec.it s "CR 115.5 Grip of Chaos never redraws the Guildmage's ability onto itself, so the Pyromancer's ability is countered" $ do
    guildmage <- S.printingOf s registry "Azorius Guildmage"
    built <-
      S.buildBoardOrFail s registry $
        S.board
          ( (S.battlefield S.alice [S.settled "grip" "Grip of Chaos", S.settled "ag" "Azorius Guildmage"]) {Seat.manaPool = replicate 3 (ManaType.Colored Color.Blue)}
              :| [S.battlefield S.bob [S.settled "pyro" "Prodigal Pyromancer"]]
          )
          S.bob
          S.precombatMain
    let labelled name = Map.lookup (Label.MkLabel (Text.pack name)) (Staged.objects built)
        counter = fmap ActivatedAbility.cost (Maybe.listToMaybe (drop 1 (Face.activatedAbilities (S.combinedFace guildmage))))
        wanted who action = case action of
          A.Activate oid ability ->
            (who == S.bob && Just oid == labelled "pyro")
              || (who == S.alice && Just oid == labelled "ag" && Just (ActivatedAbility.cost ability) == counter)
          _ -> False
        answer :: Prompt.Prompt r -> r
        answer p = case p of
          Prompt.ChooseAction _ who actions -> Maybe.fromMaybe A.Pass (Foldable.find (wanted who) actions)
          Prompt.ChooseTargets _ _ _ offered -> fmap (const (Set.singleton (Recipient.ToPlayer S.alice))) offered
          Prompt.RandomTarget offered -> NonEmpty.last offered
          _ -> S.identityAnswer p
        after = S.runPure answer (Staged.state built) Engine.priorityLoop
    Spec.assertEqWith s "CR 115.5 the Pyromancer's ability is countered, so nobody is dealt damage" (fmap (\pid -> S.lifeOf pid after) [S.alice, S.bob], traverse (\oid -> S.damageOf oid after) (Maybe.catMaybes [labelled "pyro", labelled "ag"])) ([Just 20, Just 20], Just [0, 0])
    Spec.assertEqWith s "and the Pyromancer was activated" (S.tappedCount S.bob after) 1

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
spec s registry = Spec.describe s "Parun.Engine.Target" $ do
  beholdSpec s registry
  vatsSpec s registry
  gripOfChaosSpec s registry
  pentarchPaladinSpec s registry
  -- CR 110.2 / 601.2c: ControllerRelatesToBound against a sibling slot. A slot
  -- answered with a PLAYER compares against that player (Portal Manipulator's
  -- "their opponents control"); an "up to one" slot answered with none refuses.
  -- Only a slot nobody has answered yet is absent, where it widens.
  -- Binding.recipientsBySlot keys every slot the announcement bound to tell
  -- them apart.
  Spec.it s "CR 110.2 ControllerRelatesToBound reads a slot's player, refuses one answered with none and widens on an unanswered one" $ do
    piker <- S.printingOf s registry "Goblin Piker"
    let (pikerId, gs) = S.addPermanent piker S.bob (Setup.emptyGame S.bothPlayers)
        slot = SlotName.MkSlotName (Text.pack "who")
        context bindings = Target.slotContext Nothing (Just S.alice) False bindings Acquisition.Own S.noSource Nothing gs
        admits bindings = Filter.matches (context bindings) (Projection.viewOfObject pikerId gs) (Filter.Type.ControllerRelatesToBound PlayerRelation.You Hop.Itself slot)
    Spec.assertEqWith
      s
      "a slot holding bob admits bob's Piker, one holding alice or answered with none refuses it, and an unanswered slot admits it"
      (admits (Map.singleton slot (Binding.toPlayer S.bob)), admits (Map.singleton slot (Binding.toPlayer S.alice)), admits (Map.singleton slot (Binding.toRecipients Set.empty)), admits Map.empty)
      (True, False, False, True)
  -- The same keying for a COST's candidate pool, which reads the recipient map
  -- Parun.Engine.Cost carries (Projection.contextWithSlots): a slot the
  -- announcement answered with a player is read there too.
  Spec.it s "CR 110.2 a cost pool's ControllerRelatesToBound reads a slot holding a player" $ do
    piker <- S.printingOf s registry "Goblin Piker"
    let (pikerId, gs) = S.addPermanent piker S.bob (Setup.emptyGame S.bothPlayers)
        slot = SlotName.MkSlotName (Text.pack "who")
        admits slots = Filter.matches (Projection.contextWithSlots gs (Just S.alice) Nothing slots) (Projection.viewOfObject pikerId gs) (Filter.Type.ControllerRelatesToBound PlayerRelation.You Hop.Itself slot)
    Spec.assertEqWith
      s
      "a pool whose slot holds alice refuses bob's Piker, and one holding bob or with no such slot admits it"
      (admits (Map.singleton slot (Set.singleton (Recipient.ToPlayer S.alice))), admits (Map.singleton slot (Set.singleton (Recipient.ToPlayer S.bob))), admits Map.empty)
      (False, True, True)
  -- CR 701.10b's "that creature" under ModifyTarget's `each`: the slot is
  -- narrowed to one of its two targets per freeze, and every slot-derived field
  -- must follow it -- the names as much as the objects. Two Goblin Pikers and
  -- two Hill Giants, the slot naming one of each: narrowed to the Piker, the
  -- other Piker shares its name and the other Giant does not.
  Spec.it s "CR 701.10b a slot narrowed to one object answers that object's name alone" $ do
    piker <- S.printingOf s registry "Goblin Piker"
    giant <- S.printingOf s registry "Hill Giant"
    let (pikerA, g1) = S.addPermanent piker S.alice (Setup.emptyGame S.bothPlayers)
        (pikerB, g2) = S.addPermanent piker S.bob g1
        (giantA, g3) = S.addPermanent giant S.alice g2
        (giantB, gs) = S.addPermanent giant S.bob g3
        slot = SlotName.MkSlotName (Text.pack "each")
        legal = Map.singleton slot (Set.fromList [Recipient.ToObject pikerA, Recipient.ToObject giantA])
        context = Slots.effectContextNaming slot pikerA gs S.noSource S.alice S.noSource legal Map.empty
        sharesName oid = Filter.matches context (Projection.viewOfObject oid gs) (Filter.Type.Shares Trait.Name (Anchor.Bound Nothing slot))
    Spec.assertEqWith
      s
      "bob's Piker shares the narrowed Piker's name and bob's Giant does not"
      (sharesName pikerB, sharesName giantB)
      (True, False)

  -- The two cards once more, asked with NO caster: a question with no CR 109.5
  -- "you" in it. Shroud names no player (CR 702.18a), so Ivory Mask's scope,
  -- PlayerRelation.AnyPlayer, is perspective-free and still stops it; hexproof
  -- names the caster's relation to bob (CR 702.11c), which nobody stands in.
  -- Parun.Types.PlayerRelation.perspectiveFree is the line this pins.
  Spec.it s "CR 702.18a shroud stops a casterless targeting and CR 702.11c hexproof does not" $ do
    ivoryMask <- S.printingOf s registry "Ivory Mask"
    leyline <- S.printingOf s registry "Leyline of Sanctity"
    bolt <- S.printingOf s registry "Lightning Bolt"
    let bare = Setup.emptyGame S.bothPlayers
        (_, masked) = S.addPermanent ivoryMask S.bob bare
        (_, warded) = S.addPermanent leyline S.bob bare
    case S.spellTargetSlot bolt of
      Nothing -> Spec.assertFailure s "Lightning Bolt should declare a target slot"
      Just theSlot -> do
        let casterless = Target.legalRecipients StackObjectKind.Spell Nothing S.noSource theSlot
        Spec.assertBool s (not (Set.member (Recipient.ToPlayer S.bob) (casterless masked))) "CR 702.18a under Ivory Mask, bob is no casterless target"
        Spec.assertBool s (Set.member (Recipient.ToPlayer S.bob) (casterless warded)) "CR 702.11c under Leyline of Sanctity, he is"

  -- data/scenarios/target's Dwell on the Past narrowing, on the FLOOR rather
  -- than the ceiling, which is CR 601.2c's
  -- other half: "In some cases, the number of targets will be defined by the
  -- spell's text." A slot whose count is fixed at two has no announcement to
  -- narrow -- the whole spell is illegal to cast when no coherent answer exists,
  -- and CR 601.2e's reversal is a worse prompt than never offering the cast.
  --
  -- Synthetic Exhume the Archive {1}{G} Sorcery (data/cards/synthetic-exhume-the-archive.json):
  -- "Target player shuffles two target cards from their graveyard into their
  -- library." SYNTHETIC because every printing whose target slot draws from
  -- another slot's graveyard prints a minimum of zero -- Scryfall
  -- o:"cards from their graveyard" -o:"up to" -o:"any number", 2026-08-31, no
  -- hit with a targeted card slot; Dwell on the Past, Gaea's Blessing, Krosan
  -- Reclamation, Memory's Journey, Quandrix Command, Rite of Renewal, Stream of
  -- Consciousness and Witness the Future all say "up to", and Loaming Shaman says
  -- "any number". Nothing in the CR forbids the card: rule 601.2c's own "the
  -- number of targets will be defined by the spell's text" is exactly this shape.
  --
  -- TWO BOARDS differing in exactly one thing -- which graveyard the Bolt sits in
  -- -- with the same two Forests paying the same {1}{G} and the Piker in bob's
  -- graveyard both times.
  Spec.it s "CR 601.2c a spell demanding two cards from one graveyard is uncastable when no one graveyard holds two" $ do
    forest <- S.printingOf s registry "Forest"
    piker <- S.printingOf s registry "Goblin Piker"
    bolt <- S.printingOf s registry "Lightning Bolt"
    exhume <- S.printingOf s registry "Synthetic Exhume the Archive"
    let (_, g1) = S.addGraveyardCard piker S.bob (S.landsFor forest S.alice 2 S.threePlayerGame)
        boardWith pid = S.handOne exhume (snd (S.addGraveyardCard bolt pid g1))
        (together, togetherId) = boardWith S.bob
        (split, splitId) = boardWith S.carol
    Spec.assertBool s (S.castable S.alice togetherId together) "with both cards in bob's graveyard the spell has a coherent announcement"
    Spec.assertBool s (not (S.castable S.alice splitId split)) "split one apiece it has none, though the union still holds two"

  -- CR 601.2c's offer for a bound that COUNTS a sibling slot at EQUALITY: the
  -- only binding of the gauge slot that admits a candidate may name some but not
  -- all of the gauge's candidates, so neither the union nor any one candidate
  -- finds it.
  --
  -- Synthetic Counted Verdict {3}{B} Sorcery
  -- (data/cards/synthetic-counted-verdict.json): "Tap up to three target
  -- creatures you control, then destroy target creature with mana value equal to
  -- the number of those creatures." SYNTHETIC: Scryfall o:"mana value equal to
  -- the number of" o:target, 2026-10-08, finds no bound counting a sibling target.
  --
  -- alice's four Typhoid Rats (mana value 1) are the gauge's candidates and bob's
  -- Goblin Piker (mana value 2) the victim: against all four at once the bound is
  -- 4, against each alone 1, and only two of them make it 2. bob's Hill Giant
  -- (mana value 4) is what the union alone would admit, though no announcement of
  -- at most three gauges can.
  Spec.it s "CR 601.2c a bound counting a sibling slot is offered against every announcement that slot could make" $ do
    verdictBoard s registry 4 $ \verdict rats piker giant board verdictId -> do
      let victims = offeredVictims verdict board
          after = castVerdict 0 (take 2 rats) piker board verdictId
      Spec.assertBool s (Foldable.notElem piker (Game.zoneMembers Zone.Battlefield S.bob after)) "tapping two Rats, the mana value 2 Piker is destroyed"
      Spec.assertEqWith s "and exactly those two Rats are tapped" (fmap (tapStateIn after) rats) (fmap Just [TapState.Tapped, TapState.Tapped, TapState.Untapped, TapState.Untapped])
      Spec.assertBool s (Set.member (Recipient.ToCreature piker) victims) "the victim slot is offered the Piker"
      Spec.assertBool s (not (Set.member (Recipient.ToCreature giant) victims)) "and not the Hill Giant no announcement of three gauges reaches"
  -- The same on a WIDE board, which is what keeps the subsets bounded: eighteen
  -- Rats are 988 announcements of at most three, and the offer answers once per
  -- distinct bound rather than once per announcement.
  Spec.it s "CR 601.2c the sibling-count offer stays bounded on a wide board" $ do
    verdictBoard s registry 18 $ \_ rats piker _ board verdictId -> do
      let after = castVerdict 0 (take 2 rats) piker board verdictId
      Spec.assertBool s (Foldable.notElem piker (Game.zoneMembers Zone.Battlefield S.bob after)) "tapping two of eighteen Rats, the Piker is destroyed"
  -- Past Target.subsetBudget the bound is not enumerated: forty Rats are 10701
  -- announcements of at most three. A bare Members bound is still answered
  -- exactly (Target.membersBoundValues), so the Hill Giant no announcement reaches
  -- is not offered, and the joint check agrees.
  Spec.it s "CR 601.2c past the subset budget the sibling-count bound is answered exactly" $ do
    verdictBoard s registry 40 $ \verdict rats piker giant board verdictId -> do
      let victims = offeredVictims verdict board
          after = castVerdict 0 (take 2 rats) piker board verdictId
          refused = castVerdict 0 (take 2 rats) giant board verdictId
      Spec.assertBool s (Foldable.notElem piker (Game.zoneMembers Zone.Battlefield S.bob after)) "tapping two of forty Rats, the Piker is destroyed"
      Spec.assertBool s (Foldable.elem giant (Game.zoneMembers Zone.Battlefield S.bob refused)) "naming the Hill Giant against two Rats instead, it survives: the cast is refused"
      Spec.assertBool s (not (Set.member (Recipient.ToCreature giant) victims)) "the offer excludes the Hill Giant no announcement reaches"
      Spec.assertBool s (Set.member (Recipient.ToCreature piker) victims) "and includes the Piker"

  -- CR 601.2b: castability searches a gauge counted by X at every size, the X
  -- not yet being announced; the X=0 floor would refuse this cast.
  --
  -- Synthetic Announced Verdict {X}{3}{B} Sorcery
  -- (data/cards/synthetic-announced-verdict.json): "Tap X target creatures you
  -- control, then destroy target creature with mana value equal to the number of
  -- those creatures." SYNTHETIC for Counted Verdict's reason.
  --
  -- alice's Hill Giants (mana value 4) are the gauges, bob's Goblin Piker (mana
  -- value 2) the victim. With one Giant no X reaches 2.
  Spec.it s "CR 601.2b a sibling-count bound over X targets is searched at every X" $ do
    countedBoard s registry "Synthetic Announced Verdict" ["Hill Giant", "Hill Giant"] "Goblin Piker" $ \giants piker board verdictId -> do
      let after = castVerdict 2 giants piker board verdictId
      Spec.assertBool s (Foldable.notElem piker (Game.zoneMembers Zone.Battlefield S.bob after)) "announcing X=2 and tapping both Giants, the Piker is destroyed"
      Spec.assertBool s (verdictOffered verdictId board) "and the cast is offered"
    countedBoard s registry "Synthetic Announced Verdict" ["Hill Giant"] "Goblin Piker" $ \_ _ board verdictId ->
      Spec.assertBool s (not (verdictOffered verdictId board)) "with one Giant, no X has a legal announcement and the cast is not offered"

  -- CR 601.2c's joint check over an "any number" gauge: a bare Members bound is
  -- answered exactly at any width, any other bound within Target.subsetBudget.
  --
  -- Synthetic Wide Verdict {3}{B} Sorcery (data/cards/synthetic-wide-verdict.json):
  -- "Tap any number of target creatures you control, then destroy target creature
  -- an opponent controls with mana value equal to the number of those creatures
  -- that are black." SYNTHETIC for Counted Verdict's reason.
  --
  -- Typhoid Rats are black, Goblin Pikers red. bob's Rats (mana value 1) need one
  -- black gauge: five gauges are 32 announcements, all searched.
  Spec.it s "CR 601.2c an any-number sibling-count mode with no legal announcement is not offered" $ do
    countedBoard s registry "Synthetic Wide Verdict" (replicate 4 "Goblin Piker" <> ["Typhoid Rats"]) "Typhoid Rats" $ \_ _ board verdictId ->
      Spec.assertBool s (verdictOffered verdictId board) "with one black gauge among five, the cast is offered"
    countedBoard s registry "Synthetic Wide Verdict" (replicate 5 "Goblin Piker") "Typhoid Rats" $ \_ _ board verdictId ->
      Spec.assertBool s (not (verdictOffered verdictId board)) "with five red gauges, no announcement is legal and the cast is not offered"
  -- Thirty gauges are 2^30 announcements. bob's Hill Giant (mana value 4) needs
  -- four black gauges, which no announcement inside the cap holds, the first
  -- 1024 naming at most three.
  Spec.it s "CR 601.2c past the cap a sibling-count mode is judged exactly, and a witness there still resolves" $ do
    countedBoard s registry "Synthetic Wide Verdict" (replicate 26 "Goblin Piker" <> replicate 4 "Typhoid Rats") "Hill Giant" $ \mine giant board verdictId -> do
      let after = castVerdict 0 (drop 26 mine) giant board verdictId
      Spec.assertBool s (Foldable.notElem giant (Game.zoneMembers Zone.Battlefield S.bob after)) "tapping the four Rats, the Hill Giant is destroyed"
    countedBoard s registry "Synthetic Wide Verdict" (replicate 30 "Goblin Piker") "Goblin Piker" $ \_ _ board verdictId ->
      Spec.assertBool s (not (verdictOffered verdictId board)) "with thirty red gauges no announcement is legal, past the cap too, and the cast is not offered"

  -- Synthetic Paired Verdict {3}{B} Sorcery (data/cards/synthetic-paired-verdict.json):
  -- Wide Verdict destroying "two target creatures" an opponent controls, so one
  -- count must reach both. SYNTHETIC for Counted Verdict's reason.
  --
  -- Thirty gauges, four of them black, offer the Rats (mana value 1) and the Piker
  -- (2) each, but no count is both; two Hill Giants (4) need all four Rats, an
  -- announcement past the cap.
  Spec.it s "CR 601.2c a pair of victims must share one count, past the cap too" $ do
    piker <- S.printingOf s registry "Goblin Piker"
    giant <- S.printingOf s registry "Hill Giant"
    countedBoard s registry "Synthetic Paired Verdict" (replicate 26 "Goblin Piker" <> replicate 4 "Typhoid Rats") "Typhoid Rats" $ \_ _ board verdictId -> do
      let (_, mixed) = S.addPermanent piker S.bob board
      Spec.assertBool s (not (verdictOffered verdictId mixed)) "against a Rats and a Piker no count names both, and the cast is not offered"
    countedBoard s registry "Synthetic Paired Verdict" (replicate 26 "Goblin Piker" <> replicate 4 "Typhoid Rats") "Hill Giant" $ \_ _ board verdictId -> do
      let (_, paired) = S.addPermanent giant S.bob board
      Spec.assertBool s (verdictOffered verdictId paired) "against two Hill Giants the four Rats reach both, and the cast is offered"

  -- Synthetic Total Verdict {3}{B} Sorcery
  -- (data/cards/synthetic-total-verdict.json): "Tap any number of target
  -- creatures you control, then destroy target creature an opponent controls with
  -- mana value equal to the total power of those creatures." SYNTHETIC for
  -- Counted Verdict's reason.
  --
  -- Unprinted: an exact answer past the cap for a Total bound, which
  -- Parun.AbilitySlotLintSpec's "no card writes a sibling bound only the capped
  -- search answers" keeps out of every card but this one. Thirty Goblin Pikers
  -- (power 2) total only even numbers, never the Rats' mana value 1, yet the
  -- open bound offers the Rats and the gate passes past the cap.
  Spec.it s "CR 601.2c past the cap a non-Members sibling-count mode is offered, and the attempt is reversed" $ do
    verdict <- S.printingOf s registry "Synthetic Total Verdict"
    countedBoard s registry "Synthetic Total Verdict" (replicate 30 "Goblin Piker") "Hill Giant" $ \mine giant board verdictId -> do
      let after = castVerdict 0 (take 2 mine) giant board verdictId
      Spec.assertBool s (Foldable.notElem giant (Game.zoneMembers Zone.Battlefield S.bob after)) "tapping two Pikers, the Hill Giant is destroyed"
    countedBoard s registry "Synthetic Total Verdict" (replicate 30 "Goblin Piker") "Typhoid Rats" $ \mine rats board verdictId -> do
      let after = castVerdict 0 (take 1 mine) rats board verdictId
      Spec.assertBool s (Set.member (Recipient.ToCreature rats) (offeredVictims verdict board)) "the open bound offers the Rats"
      Spec.assertBool s (verdictOffered verdictId board) "and the cast is offered past the cap"
      Spec.assertBool s (Foldable.elem rats (Game.zoneMembers Zone.Battlefield S.bob after)) "the attempt is reversed: the Rats survive"
      Spec.assertBool s (Foldable.elem verdictId (Game.zoneMembers Zone.Hand S.alice after)) "the Verdict is back in alice's hand"
      Spec.assertBool s (Foldable.all ((/= Just TapState.Tapped) . tapStateIn after) mine) "and no gauge is tapped"

  -- Synthetic Divided Verdict {3}{B} Sorcery
  -- (data/cards/synthetic-divided-verdict.json): "Synthetic Divided Verdict deals
  -- 2 damage divided as you choose among any number of target creatures you
  -- control, then destroy target creature an opponent controls with mana value
  -- equal to the number of those creatures that are black." SYNTHETIC for
  -- Counted Verdict's reason.
  --
  -- Each gauge takes at least one damage, so at most two: four Rats among thirty
  -- gauges count two at most, never the Hill Giant's four.
  Spec.it s "CR 601.2d a divided gauge's bound stops at the division" $ do
    verdict <- S.printingOf s registry "Synthetic Divided Verdict"
    countedBoard s registry "Synthetic Divided Verdict" (replicate 26 "Goblin Piker" <> replicate 4 "Typhoid Rats") "Goblin Piker" $ \mine piker board verdictId -> do
      let after = castVerdict 0 (take 2 (drop 26 mine)) piker board verdictId
      Spec.assertBool s (Foldable.notElem piker (Game.zoneMembers Zone.Battlefield S.bob after)) "dividing the damage between two Rats, the Piker is destroyed"
    countedBoard s registry "Synthetic Divided Verdict" (replicate 26 "Goblin Piker" <> replicate 4 "Typhoid Rats") "Hill Giant" $ \_ giant board verdictId -> do
      Spec.assertBool s (not (Set.member (Recipient.ToCreature giant) (offeredVictims verdict board))) "the offer excludes the Hill Giant"
      Spec.assertBool s (not (verdictOffered verdictId board)) "and the cast is not offered"

  -- CR 122.1: "A counter is a marker placed on an object or player ...". Razorfin
  -- Abolisher's slot asks whether the candidate has one AT ALL, with no kind to
  -- look up -- Filter.HasCountersOfAnyKind, the kind-agnostic sibling of the
  -- HasCounters atom Renegade Krasis writes.
  --
  -- Razorfin Abolisher {2}{U} Creature -- Merfolk Wizard (EVE), "{1}{U}, {T}:
  -- Return target creature with a counter on it to its owner's hand." (name,
  -- cost, type line, P/T and Oracle text checked against api.scryfall.com,
  -- 2026-08-27). Nothing is omitted, so parun's card is neither stricter nor
  -- weaker than printed.
  --
  -- TWO candidates on bob's side, because one board cannot discriminate the atom
  -- alone:
  --
  --   * a Hill Giant carrying a STUN counter -- the only legal target. The kind is
  --     deliberately not +1/+1: a HasCounters PlusOnePlusOne written by mistake
  --     admits nothing here, so the case would fail rather than pass.
  --   * a Goblin Piker carrying none -- rejected by the atom alone. Without it the
  --     legal set is a singleton whatever the filter says, and "the Giant was
  --     returned" would prove nothing about counters.
  --
  -- Different names and different P/T, so which creature moved is read off the
  -- printed name in bob's hand. The Abolisher settles first: CR 302.6 makes its
  -- {T} illegal otherwise, and it is itself a third counterless creature the
  -- filter must keep out.
  razorfinSpec s registry
  -- CR 202.3's bound read off the BOARD rather than off the card, which no Filter
  -- could state before Parun.Types.TargetSlot grew its `amount`; see #2538.
  celestineSpec s registry
  -- And the SPELL's announcement: CR 601.2b's X, named one step before CR 601.2c
  -- chooses against it.
  stirTheGraveSpec s registry
  -- And the same announcement read TWICE, by the offer and by CR 601.2c's joint
  -- check: a slot whose bound reads that X and whose pool reads a sibling slot.
  borrowedExhumationSpec s registry
  -- And the bound at EQUALITY rather than order, which is a different atom and
  -- not a different reading of the one above: "with mana value X"; see #2989.
  -- The joint check on the road no spell takes: CR 603.3d's placement, where an
  -- announcement that fails it is asked again rather than reversed.
  itzquinthSpec s registry
  -- And the conjunct beside it on that road: rule 601.2c's NUMBER, which only an
  -- interpreter ignoring the offer can get wrong.
  ravenousRatsSpec s registry
  -- And CR 115.7d, a spell that is already on the stack given new targets.
  -- And its joint half, over a spell whose second slot reads its first.
  -- And CR 115.7a's stricter "change the target", over Deflection.
  deflectionSpec s registry
  -- And a slot of two reusing one of its own targets, over Goblin Flectomancer.
  -- CR 601.2c with one legal answer: bound unasked.
  forcedTargetSpec s registry

razorfinSpec :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> n ()
razorfinSpec s registry = Spec.describe s "HasCountersOfAnyKind (CR 122.1)" $ do
  Spec.it s "CR 122.1 Razorfin Abolisher returns the creature with a counter on it" $ do
    built <- razorfinBoard s registry
    giant <- S.printingOf s registry "Hill Giant"
    piker <- S.printingOf s registry "Goblin Piker"
    case built of
      Nothing -> Spec.assertFailure s "Razorfin Abolisher should print one activated ability"
      Just (board, ability, giantId, pikerId) -> do
        -- The fixture's own preconditions: the counter really is there, it is
        -- really not a +1/+1 one, and the other creature really has none -- so
        -- nothing below can pass because S.addCounter missed.
        Spec.assertEqWith s "CR 122.1 the Giant carries one stun counter" (S.counterOf CounterKind.Stun giantId board) 1
        Spec.assertEqWith s "and no +1/+1 counter, which is not the kind under test" (S.counterOf CounterKind.PlusOnePlusOne giantId board) 0
        Spec.assertEqWith s "with the Piker carrying none of either" (S.counterOf CounterKind.Stun pikerId board + S.counterOf CounterKind.PlusOnePlusOne pikerId board) 0
        let after = activateAt giantId board (abolisherOf board) ability
        -- THE GAMEPLAY ASSERTION.
        Spec.assertBool s (not (S.onBattlefield giantId after)) "CR 122.1 the creature with a counter on it left the battlefield"
        Spec.assertBool s (Foldable.elem (S.printingName giant) (namesInHand S.bob after)) "and CR 400.7's new object is in its OWNER's hand"
        Spec.assertBool s (S.onBattlefield pikerId after) "with the counterless creature untouched"
        Spec.assertBool s (Foldable.notElem (S.printingName piker) (namesInHand S.bob after)) "and nowhere near bob's hand"

-- Razorfin Abolisher's board: alice's settled Abolisher and two Islands for the
-- {1}{U}, bob's Hill Giant carrying a stun counter and his counterless Goblin
-- Piker. Nothing if the printing stopped declaring exactly one ability.
razorfinBoard :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> m (Maybe (GameState.GameState, ActivatedAbility.ActivatedAbility Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card), ObjectId.ObjectId, ObjectId.ObjectId))
razorfinBoard s registry = do
  abolisher <- S.printingOf s registry "Razorfin Abolisher"
  island <- S.printingOf s registry "Island"
  giant <- S.printingOf s registry "Hill Giant"
  piker <- S.printingOf s registry "Goblin Piker"
  pure $ case soleActivatedAbility abolisher of
    Nothing -> Nothing
    Just ability ->
      let (_, g1) = S.addPermanent abolisher S.alice (Setup.emptyGame S.bothPlayers)
          -- CR 302.6: the Abolisher's cost carries {T}, so it must have settled.
          settled = S.runPure S.identityAnswer g1 (Engine.settleAll S.alice)
          (_, g2) = S.addPermanent island S.alice settled
          (_, g3) = S.addPermanent island S.alice g2
          (giantId, g4) = S.addPermanent giant S.bob g3
          (pikerId, g5) = S.addPermanent piker S.bob g4
          board =
            Game.overTurn
              ( \registers ->
                  registers
                    { TurnRegisters.priority = Just S.alice
                    }
              )
              (S.addCounter CounterKind.Stun 1 giantId g5)
       in Just (board, ability, giantId, pikerId)

-- Activate `ability` off `srcId` aimed at `oid`, and resolve it. One answerer
-- serves both halves -- CR 602.2b's announcement and the resolution -- which is
-- the shape the Withered Wretch cases above already have.
activateAt :: ObjectId.ObjectId -> GameState.GameState -> ObjectId.ObjectId -> ActivatedAbility.ActivatedAbility Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card) -> GameState.GameState
activateAt oid board srcId ability =
  S.runPure (aimAtCreature oid) (S.runPure (aimAtCreature oid) board (Activate.activateAbility S.alice srcId ability)) Stack.resolveTop

-- The Abolisher on the battlefield, by printed name. Read off the board rather
-- than returned by the fixture, which keeps its tuple to the two candidates the
-- cases discriminate between. S.noSource when it is not there, which no case
-- reaches -- the fixture put it on the battlefield.
abolisherOf :: GameState.GameState -> ObjectId.ObjectId
abolisherOf gs =
  Maybe.fromMaybe
    S.noSource
    ( Foldable.find
        (\oid -> fmap Face.name (Game.faceOf oid gs) == Just (CardName.MkCardName (Text.pack "Razorfin Abolisher")))
        (Set.toList (GameState.battlefield gs))
    )

-- The printed names of the cards in `pid`'s hand. CR 400.7 makes the returned
-- permanent a new object, so an assertion about what moved reads the NAME.
namesInHand :: PlayerId.PlayerId -> GameState.GameState -> [CardName.CardName]
namesInHand pid gs = Maybe.mapMaybe (\oid -> fmap Face.name (Game.faceOf oid gs)) (Game.zoneMembers Zone.Hand pid gs)

-- Aim every target slot at one creature, falling back to the smallest legal
-- recipient when the offer does not hold it -- which is what makes "the engine
-- never offered it" observable as a different permanent moving.
aimAtCreature :: ObjectId.ObjectId -> Prompt.Prompt r -> r
aimAtCreature oid p = case p of
  Prompt.ChooseTargets _ _ _ sets -> S.preferring ((== Just oid) . Recipient.objectOf) sets
  _ -> S.identityAnswer p

-- alice's graveyard holds a Goblin Piker (mana value 2), a Russet Wolves (mana
-- value 4) and a Lightning Bolt (mana value 1), with `gained` life gained this
-- turn planted in the CR 608.2i log Game.lifeChangedIn folds.
--
-- Three DISTINCT mana values, and the Bolt is the one UNDER every bound the cases
-- use: it is kept out by the And's other conjunct alone, so a filter that had
-- stopped narrowing by card type would show up here rather than pass.
celestineGraveyard :: Printing.Printing -> Printing.Printing -> Printing.Printing -> Natural.Type.Natural -> (ObjectId.ObjectId, ObjectId.ObjectId, ObjectId.ObjectId, GameState.GameState)
celestineGraveyard piker wolves bolt gained =
  let (pikerId, g1) = S.addGraveyardCard piker S.alice (Setup.emptyGame S.bothPlayers)
      (wolvesId, g2) = S.addGraveyardCard wolves S.alice g1
      (boltId, g3) = S.addGraveyardCard bolt S.alice g2
   in (pikerId, wolvesId, boltId, S.withEvents [GameEvent.LifeGained (LifeChange.MkLifeChange S.alice gained True Nothing Nothing)] g3)

-- Celestine, the Living Saint ({4}{W} Legendary Creature -- Human Warrior 3/4,
-- Oracle text verified against Scryfall): "Flying, lifelink / Healing Tears -- At
-- the beginning of your end step, return target creature card with mana value X
-- or less from your graveyard to the battlefield, where X is the amount of life
-- you gained this turn."
--
-- THE card the computed mana-value bound was waiting for. CR 601.2c chooses the
-- target and CR 608.2b re-reads it, both through
-- Parun.Engine.Target.admittedGiven, which is the one site that fills
-- Filter.Context.slotAmount -- off the slot's own Quantity.LifeChanged.
--
-- The bound is NOT a printed literal, and the two cases below are what say so: a
-- card out of range on one board is in range on another that differs only in how
-- much life was gained, and a board with no gain at all admits nothing.
celestineSpec :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> n ()
celestineSpec s registry = Spec.describe s "EnclosingAmount (CR 202.3)" $ do
  -- CR 202.3's bound read off the ANNOUNCEMENT rather than off the board: a
  -- Quantity naming a SLOT. CR 601.2c matches the slot as the ability is
  -- announced -- CR 603.3d importing that rule for a trigger -- and slotContext
  -- evaluates the bound against CR 113.7's source, a permanent that carries no
  -- announcement binding, so the answer has to come from the environment the
  -- caller hands over (Filter.Context's boundAmounts).
  --
  -- Three boards differing in exactly one thing, the seed on the SAME slot over
  -- the SAME graveyard: an announcement of 2, one of 4, and one binding nothing.
  -- "thatMuch" is Parun.Engine.Binding.eventAmount, the name a triggered ability's
  -- own CR 603.2 event stamps -- the printed card, Venerable Warsinger, is the
  -- scenario data/scenarios/target/cr-603-2-whole-card-the-bound-is-the-damage-the-event-carried.json.
  Spec.it s "CR 603.2 a bound naming a slot reads the announcement's amount" $ do
    piker <- S.printingOf s registry "Goblin Piker"
    wolves <- S.printingOf s registry "Russet Wolves"
    bolt <- S.printingOf s registry "Lightning Bolt"
    celestine <- S.printingOf s registry "Celestine, the Living Saint"
    case triggerTargetSlot celestine of
      Nothing -> Spec.assertFailure s "Celestine should declare one triggered ability with one target slot"
      Just theSlot -> do
        -- No life gained, so the printed Quantity this slot replaces would admit
        -- nothing: every offer below is the seeded amount talking.
        let (pikerId, wolvesId, _, noGain) = celestineGraveyard piker wolves bolt 0
            (sourceId, board) = S.addPermanent piker S.alice noGain
            name = SlotName.MkSlotName (Text.pack "target")
            slotted = theSlot {TargetSlot.amount = Just (Quantity.Type.InSlot Binding.eventAmount)}
            offer seed = Map.findWithDefault Set.empty name (Target.legalSets StackObjectKind.Spell Nothing [] (Just S.alice) False seed sourceId (Map.singleton name slotted) board)
            announcing n = Map.singleton Binding.eventAmount (Binding.toAmount n)
        Spec.assertEqWith s "an announcement of 2 reaches the mana value 2 card alone" (offer (announcing 2)) (Set.singleton (Recipient.ToObject pikerId))
        Spec.assertEqWith s "and one of 4 reaches the mana value 4 card as well" (offer (announcing 4)) (Set.fromList [Recipient.ToObject pikerId, Recipient.ToObject wolvesId])
        Spec.assertEqWith s "while an announcement binding no amount admits nothing" (offer Map.empty) Set.empty
        Spec.assertBool s (not (Set.member (Recipient.ToObject sourceId) (offer (announcing 4)))) "the source itself is on the battlefield, so the graveyard pool leaves it out"

-- Stir the Grave ({X}{B} Sorcery, BOK, paper, Oracle text fetched from Scryfall
-- this session and transcribed whole): "Return target creature card with mana
-- value X or less from your graveyard to the battlefield."
--
-- The SPELL half of the announcement-read bound, where the Venerable Warsinger scenario is the
-- trigger half. The number is CR 601.2b's announced X rather than CR 603.2's event
-- amount, and the two roads differ in more than which slot the bound names:
--
--   * CR 601.2b names X one step BEFORE CR 601.2c chooses the target, so the
--     value exists when the offer is computed and Parun.Engine.Cast.castProposed
--     hands it over as the seed. That is the second case here.
--   * CR 700.2a's fillability gate runs EARLIER STILL -- before the mode choice
--     rule 601.2b lists first, and so before any X exists at all. A bound read
--     there states nothing, because rule 601.2b puts no ceiling on the value the
--     caster may name; the gate refuses the spell for what the announcement
--     cannot change and for nothing else. That is the first case, built as a PAIR
--     of graveyards differing in one card.
--
-- The gameplay case is Warsinger's board one rule over: alice's graveyard holds a
-- creature card at each of mana value 2, 3 and 4 plus a Lightning Bolt UNDER every
-- bound among them, and the answerer PREFERS every card the announced X excludes,
-- so a widened bound is observable as a different permanent arriving rather than as
-- nothing happening. The Bolt is what makes a filter that had stopped narrowing by
-- card type visible, since the fallback takes the smallest legal recipient either
-- way.
stirTheGraveSpec :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> n ()
stirTheGraveSpec s registry =
  let boardOf graveyard swamps = do
        stir <- S.printingOf s registry "Stir the Grave"
        swamp <- S.printingOf s registry "Swamp"
        cards <- traverse (S.printingOf s registry) graveyard
        let (gs0, stirId) = S.boltInHand swamp stir swamps Phase.PrecombatMain
            (ids, gs1) = Foldable.foldl' (\(acc, g) c -> let (oid, g2) = S.addGraveyardCard c S.alice g in (acc <> [oid], g2)) ([], gs0) cards
        pure (stirId, ids, gs1)
   in Spec.describe s "EnclosingAmount (CR 202.3)" $ do
        -- CR 700.2a asked before CR 601.2b exists, as a pair of boards differing in
        -- their one graveyard card: the same five Swamps either way, enough for X =
        -- 4 (CR 601.2e: a gate also asks the cost at that X), a mana value 4
        -- CREATURE card on one and an instant on the other. A gate that read the
        -- unannounced bound as a bound would refuse BOTH -- mana value 4 is not "4
        -- or less" of an X nobody has named -- and a gate that had stopped narrowing
        -- altogether would offer both. The negative half is carried by the slot's
        -- card-type conjunct rather than by the bound, which is the point: the
        -- permissive floor drops the bound and leaves everything else standing.
        Spec.it s "CR 601.2b the castability gate states no bound the announcement has not made" $ do
          (creatureBoard, _, withCreature) <- boardOf ["Russet Wolves"] 5
          (instantBoard, _, withInstant) <- boardOf ["Lightning Bolt"] 5
          Spec.assertBool s (S.castable S.alice creatureBoard withCreature) "the mana value 4 creature card is reachable by some X, so the cast is offered"
          Spec.assertBool s (not (S.castable S.alice instantBoard withInstant)) "and no X reaches an instant, so it is not"

-- Synthetic Borrowed Exhumation ({X}{B} Sorcery,
-- data/cards/synthetic-borrowed-exhumation.json): "Return target creature card
-- with mana value X or less from target player's graveyard to the battlefield."
--
-- SYNTHETIC, and the search that settled it: Scryfall, 2026-08-31, with a
-- User-Agent -- o:"mana value X or less" (95 printings), o:"power X or less"
-- (8), and o:/X or less/ minus those two (7), every one read. Every X-bounded
-- target slot Magic has printed draws from a pool no other slot names and
-- carries a filter naming none either, so no printing pairs the two halves. Stir
-- the Grave above is the bound alone; Dwell on the Past is the sibling-slot pool
-- alone. Nothing in CR 202.3 or 601.2c forbids one card printing both, which is
-- what makes the synthetic legitimate rather than a shape the rules exclude.
--
-- Those two halves on ONE slot are the whole point: the card slot is jointly
-- judged (Target.jointlyJudged, because its pool is CR 400.1's graveyard scoped
-- to whatever the player slot names) AND its CR 202.3 computed bound reads CR
-- 601.2b's announced X. The offer is computed against the seed carrying that X;
-- the joint check re-derives the same slot, and it is handed the same seed.
-- Given the chosen targets alone the bound reads no number, the EnclosingAmount
-- comparison is vacuously False, the card the caster was OFFERED is not in the
-- re-derived set, and CR 601.2e reverses a casting rule 601.2c allows; see
-- #2676.
--
-- THREE SEATS for Dwell on the Past's reason: with alice and bob alone, "bob's
-- graveyard" and "not the caster's graveyard" pick out the same cards.
--
-- The two runs differ in EXACTLY ONE thing: which graveyard the mana value 2
-- creature card sits in. Both announce X = 2, both name bob in the player slot,
-- both pay the same {2}{B} off the same three Swamps, off one board.
borrowedExhumationSpec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
borrowedExhumationSpec s registry = Spec.describe s "EnclosingAmount (CR 202.3)" $ do
  Spec.it s "CR 601.2c the joint check re-derives a jointly judged slot against the announced X" $ do
    swamp <- S.printingOf s registry "Swamp"
    piker <- S.printingOf s registry "Goblin Piker"
    wolves <- S.printingOf s registry "Russet Wolves"
    evangel <- S.printingOf s registry "Cabal Evangel"
    exhumation <- S.printingOf s registry "Synthetic Borrowed Exhumation"
    let (hisId, g1) = S.addGraveyardCard piker S.bob (S.landsFor swamp S.alice 3 S.threePlayerGame)
        (hisBigId, g2) = S.addGraveyardCard wolves S.bob g1
        (hersId, g3) = S.addGraveyardCard evangel S.carol g2
        (board, spellId) = S.handOne exhumation g3
        slots = Modal.allTargetSlots (Face.spell (S.combinedFace exhumation))
        -- The OFFER, taken through the same door Parun.Engine.Cast.castProposed
        -- takes it through and against the same seed: CR 601.2b's X and nothing
        -- else. It is what the two runs below are judged against, and it is
        -- insensitive to the joint check -- which is what lets the pair say the
        -- offer and the re-check agree rather than merely that something was
        -- rejected.
        offered = Target.legalSets StackObjectKind.Spell Nothing [] (Just S.alice) False (Binding.fromChoices Map.empty (Just 2) mempty) S.noSource slots board
        slotNamed name = Map.findWithDefault Set.empty (SlotName.MkSlotName (Text.pack name)) offered
        run oid =
          let cast = S.runPure (aimingExhumation 2 oid) board (S.cast S.alice spellId)
           in (cast, S.runPure (aimingExhumation 2 oid) cast Stack.resolveTop)
        (castAtBob, atBob) = run hisId
        (castAtCarol, _) = run hersId
    Spec.assertEqWith s "CR 601.2c the card slot is offered the UNION over the player slot, narrowed by the announced X" (slotNamed "card") (Set.fromList (fmap Recipient.ToObject [hisId, hersId]))
    Spec.assertEqWith s "and the player slot every player" (slotNamed "player") (Set.fromList (fmap Recipient.ToPlayer [S.alice, S.bob, S.carol]))
    -- THE GAMEPLAY ASSERTION, ahead of every proxy: the card the offer named came
    -- back, so the joint check read the same X the offer did.
    Spec.assertEqWith s "CR 202.3 naming bob and the mana value 2 card in HIS graveyard, that card is on the battlefield" (S.countOnBattlefieldByName (CardName.MkCardName (Text.pack "Goblin Piker")) S.bob atBob) 1
    Spec.assertEqWith s "CR 601.2h so the casting was not reversed: all three Swamps paid {2}{B}" (S.tappedCount S.alice atBob) 3
    Spec.assertEqWith s "with the mana value 4 card in the same graveyard left behind, unoffered" (S.countOnBattlefieldByName (CardName.MkCardName (Text.pack "Russet Wolves")) S.bob atBob) 0
    Spec.assertEqWith s "and his card gone from his graveyard (CR 400.7: a new object arrived)" (Game.zoneMembers Zone.Graveyard S.bob atBob) [hisBigId]
    Spec.assertEqWith s "CR 601.2e naming bob and a card in CAROL's graveyard, the joint check rejects and the whole cast is reversed" (Foldable.length (TurnRegisters.stack (GameState.turn castAtCarol))) 0
    Spec.assertEqWith s "so carol's card stayed in her graveyard" (Game.zoneMembers Zone.Graveyard S.carol castAtCarol) [hersId]
    Spec.assertBool s (Foldable.elem spellId (Game.zoneMembers Zone.Hand S.alice castAtCarol)) "and the spell is back in alice's hand"
    Spec.assertEqWith s "where naming his own card put it on the stack" (Foldable.length (TurnRegisters.stack (GameState.turn castAtBob))) 1
  -- The same announcement under bob's Kopala, Warden of Waves, whose tax reads
  -- the spell's targets: CR 601.2f's payability gate then prices every aiming
  -- (Parun.Engine.Cast.castAimable) and joint-checks each. That check is asked
  -- ahead of the X, as the gate's sets are, and over the real players rather
  -- than one stand-in for all three; either slip leaves no aiming of the card
  -- slot, and the cast is refused.
  Spec.it s "CR 601.2f under Kopala, the cost gate's joint check admits the Exhumation's own announcement" $ do
    swamp <- S.printingOf s registry "Swamp"
    piker <- S.printingOf s registry "Goblin Piker"
    kopala <- S.printingOf s registry "Kopala, Warden of Waves"
    exhumation <- S.printingOf s registry "Synthetic Borrowed Exhumation"
    let (hisId, g1) = S.addGraveyardCard piker S.bob (S.landsFor swamp S.alice 3 S.threePlayerGame)
        (_, g2) = S.addPermanent kopala S.bob g1
        (board, spellId) = S.handOne exhumation g2
        cast = S.runPure (aimingExhumation 2 hisId) board (S.cast S.alice spellId)
        after = S.runPure (aimingExhumation 2 hisId) cast Stack.resolveTop
    Spec.assertEqWith s "CR 202.3 the mana value 2 card in bob's graveyard is on the battlefield" (S.countOnBattlefieldByName (CardName.MkCardName (Text.pack "Goblin Piker")) S.bob after) 1
    Spec.assertEqWith s "CR 601.2h paid with all three Swamps" (S.tappedCount S.alice after) 3

-- CR 601.2c's whole announcement for Synthetic Borrowed Exhumation: bob in the
-- player slot and `oid` in the card slot, with CR 601.2b's X announced first.
--
-- PINNED rather than searched: the run naming carol's card
-- beside bob has to be rejected by the JOINT check, so an answerer that filtered
-- against the offer would hand back an empty slot and the announcement would
-- fail on its count instead -- passing for a reason the case is not about.
aimingExhumation :: Natural.Type.Natural -> ObjectId.ObjectId -> Prompt.Prompt r -> r
aimingExhumation x oid p = case p of
  Prompt.ChooseX {} -> XDecision.Announces x
  Prompt.AnnounceTargets _ _ _ offers -> fmap (const 1) offers
  Prompt.ChooseTargets _ _ _ asked ->
    Map.mapWithKey
      ( \slot _ ->
          if slot == SlotName.MkSlotName (Text.pack "player")
            then Set.singleton (Recipient.ToPlayer S.bob)
            else Set.singleton (Recipient.ToObject oid)
      )
      asked
  _ -> S.identityAnswer p

-- CR 603.3d: "The remainder of the process for putting a triggered ability on the
-- stack is identical to the process for casting a spell listed in rules
-- 601.2c-d." Rules 601.2c-d and no further, so CR 601.2e's return to before the
-- proposal is not a trigger's remedy: an announcement CR 601.2c refuses is asked
-- again, which data/scenarios/target's Itzquinth scenarios prove, and the
-- rule's own removal is reserved for the board where "no legal choices can be
-- made" at all.
--
-- Itzquinth, Firstborn of Gishath (data/cards/itzquinth-firstborn-of-gishath.json),
-- whose reflexive ability's dealer and victim slots are jointly judged. The case
-- below is what a scenario cannot say: it needs an interpreter whose answers
-- outside the offer are fresh each time, and the scenario runner refuses a
-- target the prompt did not offer before the engine sees it.
itzquinthSpec :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> n ()
itzquinthSpec s registry = Spec.describe s "Announcing a trigger's targets (CR 603.3d)" $ do
  -- The same board, and an interpreter that answers OUTSIDE the offer with a value
  -- it has never used before. Recipient is unbounded and Target.chooseTargets does
  -- not validate its answer, so keying the refused announcements on the raw answer
  -- would re-ask forever; Engine.placeBorne keys on the answer narrowed to the
  -- offer, which is drawn from a finite set.
  --
  -- The Wall is still there, so a coherent announcement EXISTS on this board: the
  -- removal below is the decider's refusal to make one and not CR 603.3d's own
  -- "no legal choices can be made", which the case above already covers.
  Spec.it s "CR 603.3d an announcement outside the offer, made afresh each time, is refused rather than asked forever" $ do
    mountain <- S.printingOf s registry "Mountain"
    wall <- S.printingOf s registry "Wall of Stone"
    itzquinth <- S.printingOf s registry "Itzquinth, Firstborn of Gishath"
    let (wallId, withWall) = S.addPermanent wall S.bob (S.landsInPlay mountain 2)
        (dinoId, together) = S.entersWithTrigger itzquinth S.alice withWall
        placed = S.runPure S.identityAnswer together Engine.settleForPriority
        ((_, ceased), asks) = State.runState (Engine.runGame (answeringItzquinthAfresh dinoId) placed (Stack.resolveTop >> Engine.settleForPriority)) 0
    -- The gameplay-level assertions first.
    Spec.assertEqWith s "the reflexive ability is removed from the stack rather than announced forever" (Foldable.length (TurnRegisters.stack (GameState.turn ceased))) 0
    Spec.assertEqWith s "so the Wall took no damage" (S.damageOf wallId ceased) (Just 0)
    Spec.assertEqWith s "and neither did Itzquinth" (S.damageOf dinoId ceased) (Just 0)
    -- The proxies last. The payment happened, so the removal is the announcement
    -- rather than a gate that skipped the reflexive ability entirely.
    Spec.assertEqWith s "alice paid {2}" (S.tappedCount S.alice ceased) 2
    Spec.assertEqWith s "and was asked exactly twice: the second fresh answer narrows to the same offer as the first" asks 2

-- CR 603.3d's announcement for Itzquinth's reflexive ability from an interpreter
-- that will not make a legal one: the dealer slot is filled out of the offer, and
-- the victim slot is named a FRESH object id -- one this board never held -- on every
-- call, so no two answers are equal.
answeringItzquinthAfresh :: ObjectId.ObjectId -> Prompt.Prompt r -> State.State Word.Word64 r
answeringItzquinthAfresh dealer p = case p of
  Prompt.ChooseToPay {} -> pure PaymentDecision.Pays
  Prompt.ChooseTargets _ _ _ asked -> do
    asked_ <- State.get
    State.modify' (+ 1)
    let fresh = Recipient.ToObject (ObjectId.MkObjectId (1000 + asked_))
        answer slot (_, offered) =
          if slot == SlotName.MkSlotName (Text.pack "dealer")
            then Set.filter ((==) (Just dealer) . Recipient.objectOf) offered
            else Set.singleton fresh
    pure (Map.mapWithKey answer asked)
  _ -> pure (S.identityAnswer p)

-- CR 603.3d imports rules 601.2c-d WHOLE, and rule 601.2c's first act is the
-- NUMBER: "if the spell has a variable number of targets, the player announces
-- how many targets they will choose before they announce those targets. In some
-- cases, the number of targets will be defined by the spell's text." A count the
-- slot's text refuses is therefore an illegal announcement on this road exactly
-- as it is on a cast's, and Engine.placeBorne asks Target.selectionLegal whole
-- rather than its joint conjunct alone.
--
-- Only an interpreter that ignores the offer can produce one: Target.chooseTargets
-- clamps the count it OFFERS into the slot's own range, so a decider answering
-- the prompt as posed never announces a number to refuse. That is what makes this
-- assertion an engine-level one -- no card in data/cards/ can force the
-- divergence, the announcement being the engine's own prompt in every printing.
--
-- Ravenous Rats {1}{B} Creature -- Rat 1/1 (data/cards/ravenous-rats.json): "When
-- this creature enters, target opponent discards a card." (name, cost, type line,
-- P/T and Oracle text checked against api.scryfall.com, 2026-09-13.) Nothing is
-- omitted, so parun's card is neither stricter nor weaker than printed.
--
-- THREE SEATS, which is what makes two opponents an over-count rather than the
-- one answer the slot allows; each of them holds exactly one card, so the discard
-- is visible as an empty hand and the two seats are told apart.
ravenousRatsSpec :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> n ()
ravenousRatsSpec s registry = Spec.describe s "A trigger's announced count (CR 603.3d)" $ do
  Spec.it s "CR 601.2c through CR 603.3d announcing two targets for a one-target slot is asked again" $ do
    rats <- S.printingOf s registry "Ravenous Rats"
    swamp <- S.printingOf s registry "Swamp"
    let (_, bobHolds) = S.addHandCard swamp S.bob S.threePlayerGame
        (_, held) = S.addHandCard swamp S.carol bobHolds
        (_, entered) = S.entersWithTrigger rats S.alice held
        ((_, after), asks) = State.runState (Engine.runGame overCounting entered (Engine.settleForPriority >> Stack.resolveTop)) 0
    -- The gameplay-level assertions first. The re-asked announcement is the one
    -- that stands, and it names bob alone; without the count conjunct the first
    -- answer stands and CAROL discards too, both hands reading zero.
    Spec.assertEqWith s "the re-asked announcement stands: bob, the one target it named, discarded" (S.handSize S.bob after) 0
    Spec.assertEqWith s "and carol, named only by the refused two-target answer, still holds her card" (S.handSize S.carol after) 1
    -- The proxies last. The trigger really resolved, so the hands above are the
    -- announcement and not an ability removed from the stack before it ran.
    Spec.assertEqWith s "the ability resolved rather than being removed from the stack" (TurnRegisters.stack (GameState.turn after)) []
    Spec.assertEqWith s "and alice was asked twice: the over-counted answer was refused and the announcement asked again" asks 2

-- CR 603.3d's announcement for Ravenous Rats from an interpreter that ignores the
-- offered count: the FIRST answer names every opponent the slot offers, which is
-- two for a slot whose text fixes one, and every answer after it takes the
-- announced number instead. Two answers rather than one, so what is proved is the
-- re-ask and not the removal a decider that never answers legally degrades to.
overCounting :: Prompt.Prompt r -> State.State Int r
overCounting p = case p of
  Prompt.ChooseTargets _ _ _ asked -> do
    asked_ <- State.get
    State.modify' (+ 1)
    pure (if asked_ == 0 then fmap snd asked else S.preferring (const True) asked)
  _ -> pure (S.identityAnswer p)

-- CR 601.2c over Doom Blade ("Destroy target nonblack creature."): alice casts
-- it with bob's Hill Giant and a second creature of bob's on the battlefield.
-- Her answerer records every ChooseTargets offer and answers it with nothing,
-- which the cast's CR 601.2e check reverses, so the Giant can die only where
-- the target was bound without asking. The asking half is
-- data/scenarios/target's "Doom Blade beside a second nonblack creature asks".
forcedTargetSpec :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> n ()
forcedTargetSpec s registry =
  let run other = do
        swamp <- S.printingOf s registry "Swamp"
        blade <- S.printingOf s registry "Doom Blade"
        giant <- S.printingOf s registry "Hill Giant"
        second <- S.printingOf s registry other
        let lands = S.landsFor swamp S.alice 2 (Setup.emptyGame S.bothPlayers)
            (withBlade, bladeId) = S.handOne blade lands
            (giantId, g1) = S.addPermanent giant S.bob withBlade
            (_, board) = S.addPermanent second S.bob g1
            ((_, cast), asked) = State.runState (Engine.runGame refusingTargets board (S.cast S.alice bladeId)) 0
        pure (giantId, asked, S.runPure S.identityAnswer cast Stack.resolveTop)
   in Spec.describe s "one legal target (CR 601.2c)" $ do
        Spec.it s "CR 601.2c Doom Blade beside a black creature takes the Giant unasked" $ do
          (giantId, asked, after) <- run "Scathe Zombies"
          Spec.assertBool s (not (S.onBattlefield giantId after)) "CR 601.2c Doom Blade destroyed the Giant"
          Spec.assertEqWith s "CR 601.2c no target was asked for" asked (0 :: Int)

-- forcedTargetSpec's answerer: counts the ChooseTargets prompts, answering each
-- with no recipients.
refusingTargets :: Prompt.Prompt r -> State.State Int r
refusingTargets p = case p of
  Prompt.ChooseTargets _ _ _ asked -> do
    State.modify' (+ 1)
    pure (Set.empty <$ asked)
  _ -> pure (S.identityAnswer p)

-- CR 115.7a over Giant Growth: alice aims it at her Goblin Piker (2/1), and
-- bob's Deflection changes its target. `others` are the other creatures on the
-- board, each controlled by the seat it names. bob's answerer asks for the Piker
-- back whenever it is offered and for carol's Llanowar Elves otherwise, so a
-- re-aim that offered the current target ("another legal target") would leave
-- Giant Growth where it was.
deflectionSpec :: forall m n. (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
deflectionSpec s registry =
  let run :: (Stack.HasCallStack) => [(PlayerId.PlayerId, String)] -> m (ObjectId.ObjectId, [ObjectId.ObjectId], GameState.GameState)
      run others = do
        forest <- S.printingOf s registry "Forest"
        island <- S.printingOf s registry "Island"
        piker <- S.printingOf s registry "Goblin Piker"
        growth <- S.printingOf s registry "Giant Growth"
        deflection <- S.printingOf s registry "Deflection"
        printings <- traverse (\(who, name) -> fmap ((,) who) (S.printingOf s registry name)) others
        let lands = S.landsFor island S.bob 4 (S.landsFor forest S.alice 1 S.threePlayerGame)
            (withGrowth, growthId) = S.handOne growth lands
            (deflectionId, g1) = S.addHandCard deflection S.bob withGrowth
            (pikerId, g2) = S.addPermanent piker S.alice g1
            place (ids, g) (who, printing) = let (oid, g') = S.addPermanent printing who g in (ids <> [oid], g')
            (otherIds, board) = Foldable.foldl' place ([], g2) printings
            cast = S.runPure (aimingAs S.alice (Recipient.ToCreature pikerId)) board (S.cast S.alice growthId)
        case topOfStack cast of
          Nothing -> Spec.assertFailure s "Giant Growth never reached the stack" >> pure (pikerId, otherIds, cast)
          Just spell -> do
            let bobCast = S.runPure (aimingAs S.bob (Recipient.ToObject spell)) cast (S.cast S.bob deflectionId)
                deflected = S.runPure (wantingBack pikerId otherIds) bobCast Stack.resolveTop
            pure (pikerId, otherIds, S.runPure S.identityAnswer deflected Stack.resolveTop)
   in Spec.describe s "Deflection (CR 115.7a)" $ do
        Spec.it s "CR 115.7a the target changes only to ANOTHER legal target, the controller's choice" $ do
          (pikerId, otherIds, after) <- run [(S.bob, "Hill Giant"), (S.carol, "Llanowar Elves")]
          case otherIds of
            [giantId, elvesId] -> do
              -- THE GAMEPLAY ASSERTION.
              Spec.assertEqWith s "CR 115.7a Giant Growth pumped the Elves bob chose" (S.powerToughnessOf elvesId after) (Just (4, 4))
              Spec.assertEqWith s "and not the Piker it was cast at" (S.powerToughnessOf pikerId after) (Just (2, 1))
              Spec.assertEqWith s "nor the Giant bob did not choose" (S.powerToughnessOf giantId after) (Just (3, 3))
            _ -> Spec.assertFailure s "the board should hold two other creatures"
        -- bob's answerer names neither the Piker nor the Elves here, so a prompt
        -- would be answered with nothing and rejected: the Giant can be reached
        -- only by the change being made without asking.
        Spec.it s "CR 115.7a with one other legal target the change is made, unasked" $ do
          (pikerId, otherIds, after) <- run [(S.bob, "Hill Giant")]
          Spec.assertEqWith s "CR 115.7a Giant Growth pumped the Giant" (traverse (\x -> S.powerToughnessOf x after) otherIds) (Just [(6, 6)])
          Spec.assertEqWith s "and not the Piker" (S.powerToughnessOf pikerId after) (Just (2, 1))
        -- A REGRESSION FENCE rather than a proven line: no mutation of
        -- changeTargetsFor reaches this board, since with nothing offered every
        -- answer is rejected anyway.
        Spec.it s "CR 115.7a with no other legal target the original target is unchanged" $ do
          (pikerId, _, after) <- run []
          Spec.assertEqWith s "CR 115.7a Giant Growth still pumped the Piker" (S.powerToughnessOf pikerId after) (Just (5, 4))
        -- Two boards differing in one thing: whether Twisted Fealty's second
        -- "target" names the same Hill Giant its first does. Deflection's ruling:
        -- "If a spell targets the same player or object multiple times, you can't
        -- target it with Deflection."
        Spec.it s "CR 601.2c a spell targeting one object through two instances of target does not have a single target" $ do
          fealtyCast <- traverse (deflectFealty s registry) [False, True]
          Spec.assertEqWith s "CR 601.2c Deflection reaches the stack over the single-target Fealty only" fealtyCast [2, 1]

-- bob's answer to Deflection's re-aim: the Piker back whenever it is offered,
-- otherwise the SECOND other creature (carol's Elves), filtered out of the offer.
wantingBack :: ObjectId.ObjectId -> [ObjectId.ObjectId] -> Prompt.Prompt r -> r
wantingBack piker otherIds p = case p of
  Prompt.ChooseTargets _ player _ asked
    | player == S.bob ->
        let back = Set.filter (== Recipient.ToCreature piker) . snd
            elves = Set.filter (\r -> Foldable.any (\oid -> Recipient.objectOf r == Just oid) (take 1 (drop 1 otherIds))) . snd
         in fmap (\offer -> if Set.null (back offer) then elves offer else back offer) asked
  _ -> S.identityAnswer p

-- alice's announcement of Twisted Fealty at `giantId`: one target in the Role
-- slot as well when `twice`, none otherwise.
aimFealty :: Bool -> ObjectId.ObjectId -> Prompt.Prompt r -> r
aimFealty twice giantId p = case p of
  Prompt.AnnounceTargets _ _ _ offers -> Map.mapWithKey (\slot _ -> if twice || slot == SlotName.MkSlotName (Text.pack "target") then 1 else 0) offers
  Prompt.ChooseTargets _ _ _ asked -> fmap (Set.filter (== Recipient.ToCreature giantId) . snd) asked
  _ -> S.identityAnswer p

-- Twisted Fealty cast by alice at bob's Hill Giant, its up-to-one Role slot left
-- empty or aimed at the same Giant, then bob's Deflection cast at it with the
-- same four Islands either way. Answers the stack depth afterwards.
deflectFealty :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> Bool -> m Int
deflectFealty s registry twice = do
  mountain <- S.printingOf s registry "Mountain"
  island <- S.printingOf s registry "Island"
  giant <- S.printingOf s registry "Hill Giant"
  fealty <- S.printingOf s registry "Twisted Fealty"
  deflection <- S.printingOf s registry "Deflection"
  let lands = S.landsFor island S.bob 4 (S.landsFor mountain S.alice 3 S.threePlayerGame)
      (withFealty, fealtyId) = S.handOne fealty lands
      (deflectionId, g1) = S.addHandCard deflection S.bob withFealty
      (giantId, board) = S.addPermanent giant S.bob g1
      cast = S.runPure (aimFealty twice giantId) board (S.cast S.alice fealtyId)
  case topOfStack cast of
    Nothing -> Spec.assertFailure s "Twisted Fealty never reached the stack" >> pure 0
    Just spell -> pure (Foldable.length (TurnRegisters.stack (GameState.turn (S.runPure (aimingAs S.bob (Recipient.ToObject spell)) cast (S.cast S.bob deflectionId)))))

-- Answer every target prompt put to `who` by FILTERING the offered set down to
-- `recipient`; a target prompt put to another seat gets the identity answer.
aimingAs :: PlayerId.PlayerId -> Recipient.Recipient -> Prompt.Prompt r -> r
aimingAs who recipient p = case p of
  Prompt.ChooseTargets _ player _ asked | player == who -> fmap (\(_, offered) -> Set.filter (== recipient) offered) asked
  _ -> S.identityAnswer p

topOfStack :: GameState.GameState -> Maybe ObjectId.ObjectId
topOfStack = Maybe.listToMaybe . (TurnRegisters.stack . GameState.turn)
