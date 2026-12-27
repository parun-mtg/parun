{-# LANGUAGE GADTs #-}
{-# LANGUAGE RankNTypes #-}
{-# LANGUAGE Safe #-}
{-# OPTIONS_GHC -O0 #-}

-- Covers Parun.Engine.Mana and Parun.Engine.Production: pools, production and
-- castability -- plus the CR 601.2g mana window, in Parun.Engine.Cost (payMana,
-- chooseSource, tapForMana) because CR 602.2b makes activating a mana ability a
-- cost payment. The window is tested here rather than in CostSpec: the subsystem
-- is mana, and CostSpec covers what a cost IS. CR 605.3a's OTHER window -- a mana
-- ability activated with priority and no payment in flight -- is here too, and
-- is reached through Parun.Engine.Action and Parun.Engine.Engine.
--
-- CR 118.13's announcement lives
-- here too (Mana.announce), so the cases that reach it through
-- Cast.castSpell, Activate.activateAbility and Resolve.payGatePaidBy are in this
-- spec rather than in CastSpec, ActivateSpec or ResolveSpec -- the module under
-- test is this one, and the three entry points are how the rule is reached.
module Parun.ManaSpec where

import qualified Control.Monad as Monad
import qualified Control.Monad.Trans.State.Strict as State
import qualified Data.Foldable as Foldable
import qualified Data.List as List
import qualified Data.List.NonEmpty as NonEmpty
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Numeric.Natural as Natural
import qualified Parun.DeckList as DeckList
import qualified Parun.Engine.Action as Action
import qualified Parun.Engine.Binding as Binding
import qualified Parun.Engine.Claim as Claim
import qualified Parun.Engine.Cost as Cost
import qualified Parun.Engine.Engine as Engine
import qualified Parun.Engine.Event.Core as Event
import qualified Parun.Engine.Game as Game
import qualified Parun.Engine.Mana as Mana
import qualified Parun.Engine.ManaAbility as ManaAbility
import qualified Parun.Engine.Mint as Mint
import qualified Parun.Engine.Production as Production
import qualified Parun.Engine.Projection as Projection
import qualified Parun.Engine.Projection.View as Projection
import qualified Parun.Engine.Replay as Replay
import qualified Parun.Engine.Resolve.Slots as Resolve
import qualified Parun.Engine.Setup as Setup
import qualified Parun.Engine.Stack as Stack
import qualified Parun.Engine.Subtype as SubtypeEngine
import qualified Parun.Registry as Registry
import qualified Parun.Scenario.Prompt as Scenario.Prompt
import qualified Parun.Spec as Spec
import qualified Parun.Support as S
import qualified Parun.Types.Action as Action.Type
import qualified Parun.Types.ActivatedAbility as ActivatedAbility
import qualified Parun.Types.Activator as Activator
import qualified Parun.Types.AffectedPlayers as AffectedPlayers
import qualified Parun.Types.BeginningStep as BeginningStep
import qualified Parun.Types.Card as Card.Type
import qualified Parun.Types.CardName as CardName
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.Claim as Claim.Type
import qualified Parun.Types.ClaimAxis as ClaimAxis
import qualified Parun.Types.Color as Color
import qualified Parun.Types.ColorAmong as ColorAmong
import qualified Parun.Types.ColorSpread as ColorSpread
import qualified Parun.Types.Copyability as Copyability
import qualified Parun.Types.Cost as Cost.Type
import qualified Parun.Types.CounterKind as CounterKind
import qualified Parun.Types.CounterName as CounterName
import qualified Parun.Types.DamagePart as DamagePart
import qualified Parun.Types.DealDamage as DealDamage
import qualified Parun.Types.Decider as Decider
import qualified Parun.Types.Deck as Deck
import qualified Parun.Types.Effect as Effect
import qualified Parun.Types.Expiry as Expiry
import qualified Parun.Types.Face as Face
import qualified Parun.Types.Filter as Filter.Type
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.GrantedAbility as GrantedAbility
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.Mana as Mana.Type
import qualified Parun.Types.ManaAddition as ManaAddition
import qualified Parun.Types.ManaCost as ManaCost
import qualified Parun.Types.ManaNarrowing as ManaNarrowing
import qualified Parun.Types.ManaOption as ManaOption
import qualified Parun.Types.ManaProduction as ManaProduction
import qualified Parun.Types.ManaRestriction as ManaRestriction
import qualified Parun.Types.ManaRetention as ManaRetention
import qualified Parun.Types.ManaSpending as ManaSpending
import qualified Parun.Types.ManaSymbol as ManaSymbol
import qualified Parun.Types.ManaType as ManaType
import qualified Parun.Types.ManaUnit as ManaUnit
import qualified Parun.Types.Object as Object
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.ObjectRef as ObjectRef
import qualified Parun.Types.PaymentDecision as PaymentDecision
import qualified Parun.Types.PaymentSubject as PaymentSubject
import qualified Parun.Types.Phase as Phase
import qualified Parun.Types.Player as Player
import qualified Parun.Types.PlayerCounterKind as PlayerCounterKind
import qualified Parun.Types.PlayerEffect as PlayerEffect
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.PlayerScope as PlayerScope
import qualified Parun.Types.Pool as Pool
import qualified Parun.Types.Printing as Printing
import qualified Parun.Types.ProductionTag as ProductionTag
import qualified Parun.Types.ProjectedCharacteristics as PC
import qualified Parun.Types.Prompt as Prompt
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.Recipient as Recipient
import qualified Parun.Types.Response as Response
import qualified Parun.Types.Sickness as Sickness
import qualified Parun.Types.SlotArity as SlotArity
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.Subtype as Subtype
import qualified Parun.Types.TapCause as TapCause
import qualified Parun.Types.TapState as TapState
import qualified Parun.Types.TargetSlot as TargetSlot
import qualified Parun.Types.TurnRegisters as TurnRegisters
import qualified Parun.Types.Zone as Zone

-- Answers Prompt.ChooseManaSource with `wanted` whenever it is on offer, and
-- defers everything else to S.identityAnswer.
prefersSource :: ObjectId.ObjectId -> Prompt.Prompt r -> r
prefersSource wanted p = case p of
  Prompt.ChooseManaSource _ _ _ candidates _ ->
    Just (if Foldable.elem wanted (NonEmpty.toList candidates) then wanted else NonEmpty.head candidates)
  _ -> S.identityAnswer p

poolSize :: PlayerId.PlayerId -> GameState.GameState -> Int
poolSize pid gs = case Game.poolOf pid gs of
  Mana.Type.MkMana units -> Foldable.length units

manaSpec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
manaSpec s registry = Spec.describe s "Mana" $ do
  Spec.it s "substituteX replaces each Variable with Generic X, keeping order" $
    let red = ManaSymbol.OfType (ManaType.Colored Color.Red)
        cost = ManaCost.MkManaCost [ManaSymbol.Variable, red]
     in Spec.assertEqWith
          s
          "X=3 -> {3}{R}"
          (Mana.substituteX 3 cost)
          (ManaCost.MkManaCost [ManaSymbol.Generic 3, red])

  Spec.it s "substituteX 0 leaves a Variable-free cost payable" $
    let red = ManaSymbol.OfType (ManaType.Colored Color.Red)
     in Spec.assertEqWith
          s
          "floor is {0}{R}"
          (Mana.substituteX 0 (ManaCost.MkManaCost [ManaSymbol.Variable, red]))
          (ManaCost.MkManaCost [ManaSymbol.Generic 0, red])

  Spec.it s "CR 305.6 a Mountain's red mana ability comes from its subtype" $
    Spec.assertEqWith
      s
      "red"
      (SubtypeEngine.subtypeMana Subtype.Mountain)
      (Just (ManaType.Colored Color.Red))

  Spec.it s "a Goblin grants no mana ability" $
    Spec.assertEqWith s "none" (SubtypeEngine.subtypeMana Subtype.Goblin) Nothing

  Spec.it s "CR 305.6 Island taps blue, Plains taps white" $ do
    Spec.assertEqWith s "island" (SubtypeEngine.subtypeMana Subtype.Island) (Just (ManaType.Colored Color.Blue))
    Spec.assertEqWith s "plains" (SubtypeEngine.subtypeMana Subtype.Plains) (Just (ManaType.Colored Color.White))

  Spec.it s "CR 205.3h: Aura is an enchantment type, so it has no CR 305.6 intrinsic mana" $
    Spec.assertEqWith s "no mana" (SubtypeEngine.subtypeMana Subtype.Aura) Nothing

  -- CR 305.6 grants its intrinsic ability to "an object with the land card
  -- type and A BASIC LAND TYPE", and CR 205.3i lists which of the land types
  -- those are: "Of that list, Forest, Island, Mountain, Plains, and Swamp are
  -- the basic land types." So a Desert is a land type with no mana of its own
  -- -- the one constructor where this answer and Parun.Engine.Subtype.isLandType's
  -- (asserted in Parun.ProjectionSpec) come apart, and the reason they are two
  -- functions.
  Spec.it s "CR 305.6 Desert is a land type but not a BASIC one, so it grants no mana" $
    Spec.assertEqWith s "no mana" (SubtypeEngine.subtypeMana Subtype.Desert) Nothing

  Spec.it s "an empty pool starts empty" $ do
    mountain <- S.printingOf s registry "Mountain"
    Spec.assertEqWith s "empty" (poolSize S.alice (S.landsInPlay mountain 2)) 0

  Spec.it s "CR 500.5 mana pools empty" $ do
    mountain <- S.printingOf s registry "Mountain"
    let gs = S.landsInPlay mountain 1
    case Game.zoneMembers Zone.Battlefield S.alice gs of
      [] -> Spec.assertFailure s "fixture should have one Mountain"
      oid : _ ->
        Spec.assertEqWith s "emptied" (poolSize S.alice (Mana.emptiedManaPools Map.empty (S.runPure S.identityAnswer gs (S.tapForMana oid)))) 0

  -- CR 305.6: the intrinsic mana ability comes with the land TYPE, whether
  -- the type was printed or added at layer 4 -- so an Ashaya-animated
  -- creature taps for green, and Blood Moon (CR 305.7) rewrites that to red
  -- by setting the same subtype it reads.
  Spec.it s "CR 305.6 a creature Ashaya made a Forest land taps for green" $ do
    piker <- S.printingOf s registry "Goblin Piker"
    ashaya <- S.printingOf s registry "Ashaya, Soul of the Wild"
    let base = Setup.emptyGame S.bothPlayers
        (pikerId, g1) = S.addPermanent piker S.alice base
        (_, gs) = S.addPermanent ashaya S.alice g1
    Spec.assertBool s (Foldable.elem (ManaType.Colored Color.Green) (Production.manaTypesOf pikerId gs)) "green available"
    Spec.assertBool s (Foldable.elem pikerId (Mana.manaSources Cost.manaActivations S.alice gs)) "and it is a mana source"

  -- Ashaya's reminder text: "(They're still affected by summoning sickness.)"
  -- CR 302.6 gates a CREATURE's {T} ability, and CR 205.1b's "in addition to
  -- their other types" keeps the creature type -- so gaining CR 305.6's mana
  -- ability does not hand a fresh creature a land's exemption. Nothing had to
  -- be built for this; it falls out of Mana.manaSources reading the PROJECTED
  -- card types.
  Spec.it s "CR 302.6 a summoning-sick creature Ashaya animated still cannot tap for mana" $ do
    piker <- S.printingOf s registry "Goblin Piker"
    ashaya <- S.printingOf s registry "Ashaya, Soul of the Wild"
    let base = Setup.emptyGame S.bothPlayers
        (pikerId, g1) = S.addPermanent piker S.alice base
        (_, g2) = S.addPermanent ashaya S.alice g1
        sick = g2 {GameState.objects = Map.adjust (\o -> o {Object.sickness = Sickness.Sick}) pikerId (GameState.objects g2)}
    Spec.assertBool s (Set.member CardType.Land (Projection.cardTypesOf pikerId sick)) "it is a land now"
    Spec.assertBool s (Projection.isCreatureOf pikerId sick) "and still a creature"
    Spec.assertBool s (Foldable.notElem pikerId (Mana.manaSources Cost.manaActivations S.alice sick)) "so the sick creature is no mana source"

  Spec.it s "CR 605.1a a {T}: Add {G} ability is a mana ability" $
    let ab =
          ActivatedAbility.MkActivatedAbility
            { ActivatedAbility.costChoices = [],
              ActivatedAbility.cost = Cost.Type.MkCost {Cost.Type.mana = Just (ManaCost.MkManaCost []), Cost.Type.components = []},
              ActivatedAbility.modal = Mint.oneMode (Seq.singleton (Effect.AddMana (ManaAddition.MkManaAddition (PlayerRef.Relative PlayerRelation.You) (ManaProduction.OfType (ManaType.Colored Color.Green)) (Quantity.Literal 1) ManaRetention.Ordinary Nothing Nothing Nothing False))),
              ActivatedAbility.maximumX = [],
              ActivatedAbility.definedX = Nothing,
              ActivatedAbility.restrictions = [],
              ActivatedAbility.activator = Activator.Related PlayerRelation.You,
              ActivatedAbility.condition = Nothing,
              ActivatedAbility.name = Nothing,
              ActivatedAbility.keyword = Nothing,
              ActivatedAbility.copyability = Copyability.Copyable,
              ActivatedAbility.chosenPlayer = Nothing
            }
     in Spec.assertBool s (ManaAbility.isManaAbility ab) "mana ability"

  Spec.it s "CR 605.1a an ability that targets is NOT a mana ability" $
    let ab =
          ActivatedAbility.MkActivatedAbility
            { ActivatedAbility.costChoices = [],
              ActivatedAbility.cost = Cost.Type.MkCost {Cost.Type.mana = Just (ManaCost.MkManaCost []), Cost.Type.components = []},
              ActivatedAbility.modal =
                Mint.oneModeTargeting
                  (Map.singleton (SlotName.MkSlotName (Text.pack "x")) (TargetSlot.required Pool.AnyTarget Nothing))
                  (Seq.singleton (Effect.AddMana (ManaAddition.MkManaAddition (PlayerRef.Relative PlayerRelation.You) (ManaProduction.OfType (ManaType.Colored Color.Green)) (Quantity.Literal 1) ManaRetention.Ordinary Nothing Nothing Nothing False))),
              ActivatedAbility.maximumX = [],
              ActivatedAbility.definedX = Nothing,
              ActivatedAbility.restrictions = [],
              ActivatedAbility.activator = Activator.Related PlayerRelation.You,
              ActivatedAbility.condition = Nothing,
              ActivatedAbility.name = Nothing,
              ActivatedAbility.keyword = Nothing,
              ActivatedAbility.copyability = Copyability.Copyable,
              ActivatedAbility.chosenPlayer = Nothing
            }
     in Spec.assertBool s (not (ManaAbility.isManaAbility ab)) "targets -> not mana"

  Spec.it s "CR 605.1a a damage ability is NOT a mana ability" $
    let ab =
          ActivatedAbility.MkActivatedAbility
            { ActivatedAbility.costChoices = [],
              ActivatedAbility.cost = Cost.Type.MkCost {Cost.Type.mana = Just (ManaCost.MkManaCost []), Cost.Type.components = []},
              ActivatedAbility.modal =
                Mint.oneModeTargeting
                  (Map.singleton (SlotName.MkSlotName (Text.pack "x")) (TargetSlot.required Pool.AnyTarget Nothing))
                  (Seq.singleton (Effect.DealDamage (DealDamage.MkDealDamage (Seq.singleton (DamagePart.MkDamagePart (ObjectRef.InSlot (SlotName.MkSlotName (Text.pack "x"))) (Quantity.Literal 1))) Nothing Nothing Nothing Nothing Nothing Nothing False))),
              ActivatedAbility.maximumX = [],
              ActivatedAbility.definedX = Nothing,
              ActivatedAbility.restrictions = [],
              ActivatedAbility.activator = Activator.Related PlayerRelation.You,
              ActivatedAbility.condition = Nothing,
              ActivatedAbility.name = Nothing,
              ActivatedAbility.keyword = Nothing,
              ActivatedAbility.copyability = Copyability.Copyable,
              ActivatedAbility.chosenPlayer = Nothing
            }
     in Spec.assertBool s (not (ManaAbility.isManaAbility ab)) "no mana produced -> not mana"

  -- The other half of the invariant: WHEN the window asks, counted directly --
  -- without which an implementation that never asks would still pass the test
  -- above's first half. Nothing is elided any more, so a lone Forest is asked
  -- about too: CR 118.3c makes declining an answer on every board (#218).
  --
  -- The two counters separate CR 118.3c's question from CR 601.2g's. One Forest
  -- pays {G} and then no source is left, so the second window has nothing to
  -- offer; three Forests leave two, so it opens once and is declined.
  Spec.it s "CR 118.3c/601.2g the window asks while short, then asks again once covered" $ do
    forest <- S.printingOf s registry "Forest"
    let green = ManaCost.MkManaCost [ManaSymbol.OfType (ManaType.Colored Color.Green)]
        countingAnswer :: Prompt.Prompt r -> State.State (Int, Int) r
        countingAnswer p = case p of
          Prompt.ChooseManaSource _ _ _ candidates _ -> do
            State.modify' (\(short, extra) -> (short + 1, extra))
            pure (Just (NonEmpty.head candidates))
          Prompt.ChooseExtraManaSource {} -> do
            State.modify' (\(short, extra) -> (short, extra + 1))
            pure Nothing
          _ -> pure (S.identityAnswer p)
        promptsFor g = State.execState (Engine.runGame countingAnswer g (Cost.payMana S.manaPerformer (PaymentSubject.ForNeither Nothing ManaNarrowing.none) ManaSpending.AsProduced S.alice green)) (0, 0)
    Spec.assertEqWith s "a lone Forest: asked once, and nothing left to float" (promptsFor (S.landsInPlay forest 1)) (1, 0)
    Spec.assertEqWith s "three Forests: asked once short, then offered the float" (promptsFor (S.landsInPlay forest 3)) (1, 1)

  -- FILTERED, NOT TRUSTED: an interpreter naming a source that was not offered
  -- must not be honoured. The fallback is CR 118.3c's refusal rather than the
  -- head candidate, because the alternative is the engine tapping a permanent
  -- nobody named; the payment then fails and CR 601.2h reverses it.
  Spec.it s "CR 601.2g an answer outside the offered set declines, it does not tap" $ do
    forest <- S.printingOf s registry "Forest"
    let green = ManaCost.MkManaCost [ManaSymbol.OfType (ManaType.Colored Color.Green)]
        bogus = ObjectId.MkObjectId 9999
        liar :: Prompt.Prompt r -> r
        liar p = case p of
          Prompt.ChooseManaSource {} -> Just bogus
          _ -> S.identityAnswer p
        gs = S.landsInPlay forest 3
        (paid, after) = S.runPureWith liar gs (Cost.payMana S.manaPerformer (PaymentSubject.ForNeither Nothing ManaNarrowing.none) ManaSpending.AsProduced S.alice green)
    Spec.assertBool s (not paid) "the cost goes unpaid"
    Spec.assertEqWith s "and no Forest was tapped in its name" (S.tappedCount S.alice after) 0

  -- Paying {0}{G}{U} against three Islands and six Forests was observed to tap
  -- FOUR lands where two suffice, see #1610. The payer is not over-tapping. CR
  -- 601.2g's window asks on every pass and taps exactly what the answer names,
  -- which is the first assertion: name the LAST Island and the LAST Forest --
  -- the two a head-taking payer would never reach -- and those two are the only
  -- lands tapped.
  --
  -- The four are the ANSWERER's, which is the second assertion: the tapped set
  -- equals the set of ids it named, one per pass. Replay.defaultAnswer takes the
  -- head because a Prompt.ChooseManaSource carries object ids, a Decider and
  -- the cost but no board, so a state-free fallback cannot tell an Island from
  -- a Forest, nor which colour the cost still wants. Three Islands
  -- named ahead of a Forest is a legal, wasteful line of play, and choosing it
  -- for a caller with no player attached is what that function is for.
  --
  -- WHICH lands, never how many: a count cannot tell a payer that spent a source
  -- nobody named from one that did not.
  Spec.it s "CR 601.2g paying {0}{G}{U} off nine lands taps exactly the ones the answer named" $ do
    forest <- S.printingOf s registry "Forest"
    island <- S.printingOf s registry "Island"
    let gs = S.landsFor forest S.alice 6 (S.landsInPlay island 3)
        lands = Game.zoneMembers Zone.Battlefield S.alice gs
        named nm oid = fmap Face.name (Game.faceOf oid gs) == Just (CardName.MkCardName (Text.pack nm))
        cost =
          ManaCost.MkManaCost
            [ ManaSymbol.Generic 0,
              ManaSymbol.OfType (ManaType.Colored Color.Green),
              ManaSymbol.OfType (ManaType.Colored Color.Blue)
            ]
        tappedLands g = Set.fromList (filter (\oid -> fmap Object.tapped (Game.lookupObject oid g) == Just TapState.Tapped) lands)
        -- The FIRST of each name, which is the one the window offers: nine
        -- indistinguishable lands are two candidates, one per name
        -- (Parun.Engine.Interchangeable.representatives), and an id that is not
        -- on offer reads as declining.
        firstNamed nm = case filter (named nm) lands of
          oid : _ -> oid
          [] -> S.noSource
        theIsland = firstNamed "Island"
        theForest = firstNamed "Forest"
        naming :: Prompt.Prompt r -> r
        naming p = case p of
          Prompt.ChooseManaSource _ _ _ candidates _ -> Foldable.find (\y -> Foldable.elem y (NonEmpty.toList candidates)) [theForest, theIsland]
          _ -> S.identityAnswer p
        (paid, chosen) = S.runPureWith naming gs (Cost.payMana S.manaPerformer (PaymentSubject.ForNeither Nothing ManaNarrowing.none) ManaSpending.AsProduced S.alice cost)
        heading :: Prompt.Prompt r -> State.State (Set.Set ObjectId.ObjectId) r
        heading p = case p of
          Prompt.ChooseManaSource _ _ _ candidates _ -> do
            State.modify' (Set.insert (NonEmpty.head candidates))
            pure (Just (NonEmpty.head candidates))
          _ -> pure (S.identityAnswer p)
        ((headPaid, headed), asked) = State.runState (Engine.runGame heading gs (Cost.payMana S.manaPerformer (PaymentSubject.ForNeither Nothing ManaNarrowing.none) ManaSpending.AsProduced S.alice cost)) Set.empty
    Spec.assertBool s paid "two lands pay the cost"
    Spec.assertEqWith s "and they are the two that were named" (tappedLands chosen) (Set.fromList [theIsland, theForest])
    Spec.assertBool s headPaid "the head-taking answer pays too"
    Spec.assertEqWith s "tapping every source it named, and no other" (tappedLands headed) asked

  Spec.it s "mana from a controlled permanent goes to its controller, not owner" $ do
    llanowarElves <- S.printingOf s registry "Llanowar Elves"
    let (oid, base) = S.addPermanent llanowarElves S.bob (Setup.emptyGame S.bothPlayers)
        gs0 = S.giveControl oid S.alice base
        after = S.runPure S.identityAnswer gs0 (S.tapForMana oid)
        manaUnitsOf pool = case pool of
          Mana.Type.MkMana units -> units
    Spec.assertBool s (not (Foldable.null (manaUnitsOf (Game.poolOf S.alice after)))) "alice received a mana unit"
    Spec.assertBool s (Foldable.null (manaUnitsOf (Game.poolOf S.bob after))) "bob received none"

-- Answers Prompt.ChooseManaYield with the ONE-UNIT yield of `wanted` whenever it
-- is on offer, and defers everything else to S.identityAnswer. The
-- ChooseManaYield sibling of prefersSource: a pair of tests differing only in
-- this colour proves the ANSWER decides what is produced, rather than the order
-- Mana.manaYieldsOf happens to return.
--
-- One unit, because a source whose yield is longer offers it whole (Sol Ring).
-- Overgrown Zealot's second ability both chooses a colour and adds twice, so this
-- answerer does not reach it; Parun.ManaSourceSpec's zealotPaying hands
-- optionOfTypes the pair instead.
prefersColor :: Color.Color -> Prompt.Prompt r -> r
prefersColor wanted p = case p of
  Prompt.ChooseManaYield _ _ _ candidates -> optionOfTypes [ManaType.Colored wanted] candidates
  _ -> S.identityAnswer p

-- S.optionYielding by mana TYPE rather than by whole unit. CR 106.3's production
-- tags are the engine's to stamp (Parun.Types.ProductionTag), so an answerer
-- choosing a COLOUR must not have to predict them: the same answerer serves Birds
-- of Paradise and Chromatic Star, whose units carry different
-- ProductionTag.CardType tags. S.optionYielding stays the whole-unit matcher, which is
-- what the Delighted Halfling scenario's cast `yields` need to tell a restricted
-- unit from an unrestricted one.
optionOfTypes :: [ManaType.ManaType] -> NonEmpty.NonEmpty ManaOption.ManaOption -> ManaOption.ManaOption
optionOfTypes wanted candidates =
  Maybe.fromMaybe
    (NonEmpty.head candidates)
    (Foldable.find ((==) wanted . fmap ManaUnit.manaType . Production.yieldUnits) (NonEmpty.toList candidates))

-- Alice holds `spell` on `board`; she casts it and resolves it, with every
-- prompt answered by `answer`.
castFrom :: (Stack.HasCallStack) => (forall r. Prompt.Prompt r -> r) -> GameState.GameState -> Printing.Printing -> GameState.GameState
castFrom answer board spell =
  let (withSpell, oid) = S.handOne spell board
      afterCast :: GameState.GameState
      afterCast = S.runPure answer withSpell (S.cast S.alice oid)
   in S.runPure answer afterCast Stack.resolveTop

-- The mana Alice's pool holds after tapping `oid` with every prompt answered by
-- `answer` -- the observable that says WHAT a source produced: which type, where
-- it offers several, and how much, where one activation adds more than one.
tappedFor :: (forall r. Prompt.Prompt r -> r) -> ObjectId.ObjectId -> GameState.GameState -> [ManaType.ManaType]
tappedFor answer oid gs = case Game.poolOf S.alice (S.runPure answer gs (S.tapForMana oid)) of
  Mana.Type.MkMana units -> fmap ManaUnit.manaType units

anyColorSpec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
anyColorSpec s registry = Spec.describe s "Mana of any color" $ do
  -- CR 105.4: "If a player is asked to choose a color, they must choose one of
  -- the five colors. 'Multicolored' is not a color. Neither is 'colorless.'"
  -- So AnyColor offers exactly five options, and {C} is not among them.
  Spec.it s "CR 105.4 Birds of Paradise offers the five colors and not colorless" $ do
    birds <- S.printingOf s registry "Birds of Paradise"
    let (birdsId, gs) = S.addPermanent birds S.alice (Setup.emptyGame S.bothPlayers)
    Spec.assertEqWith
      s
      "exactly the five colors"
      (Production.manaTypesOf birdsId gs)
      (fmap ManaType.Colored [Color.White, Color.Blue, Color.Black, Color.Red, Color.Green])
    Spec.assertBool s (Foldable.elem birdsId (Mana.manaSources Cost.manaActivations S.alice gs)) "it is a mana source"

  -- The elision side of the invariant: where the rules leave nothing to ask,
  -- do not ask. A Forest offers one yield, so no ChooseManaYield is raised.
  Spec.it s "CR 605 a single-yield source is not asked what to produce" $ do
    forest <- S.printingOf s registry "Forest"
    birds <- S.printingOf s registry "Birds of Paradise"
    let countingAnswer :: Prompt.Prompt r -> State.State Int r
        countingAnswer p = case p of
          Prompt.ChooseManaYield {} -> do
            State.modify (+ 1)
            pure (S.identityAnswer p)
          _ -> pure (S.identityAnswer p)
        asks printing =
          let (oid, gs) = S.addPermanent printing S.alice (Setup.emptyGame S.bothPlayers)
           in State.execState (Engine.runGame countingAnswer gs (S.tapForMana oid)) 0
    Spec.assertEqWith s "a Forest: nothing to ask" (asks forest) 0
    Spec.assertEqWith s "a Birds of Paradise: one real decision" (asks birds) 1

-- Alice controls one Forest and each printing in `alices`; bob controls one
-- Forest of his own. Both Forests are tapped for mana, so each player's pool
-- holds one unspent {G} and NOTHING has been spent -- the CR 106.4 "unspent
-- mana" the step end would take away.
--
-- Both seats float, because the symmetry is the assertion: Upwelling's scope is
-- CR 613.11 AnyPlayer, and a You-scoped implementation keeps only alice's.
--
-- Returns the ids of the `alices` printings, in the order given, so a caller can
-- destroy one without hunting the battlefield for it by name.
floatedPools :: [Printing.Printing] -> Printing.Printing -> ([ObjectId.ObjectId], GameState.GameState)
floatedPools alices forest =
  let addOne (ids, gs) printing =
        let (oid, gs1) = S.addPermanent printing S.alice gs
         in (ids <> [oid], gs1)
      (extras, withAlices) = Foldable.foldl' addOne ([], Setup.emptyGame S.bothPlayers) alices
      (aliceForest, g1) = S.addPermanent forest S.alice withAlices
      (bobForest, g2) = S.addPermanent forest S.bob g1
      g3 = S.runPure S.identityAnswer g2 (S.tapForMana aliceForest)
   in (extras, S.runPure S.identityAnswer g3 (S.tapForMana bobForest))

-- CR 500.5: "As a step or phase ends ... any unspent mana left in a player's
-- mana pool empties. This is a turn-based action that doesn't use the stack (see
-- rule 703.4q)." CR 106.4 says it from the mana side and supplies the wording
-- modern Oracle text uses: "the player is said to lose this mana."
--
-- Upwelling ({3}{G} Enchantment, "Players don't lose unspent mana as steps and
-- phases end.") is the card that stops it, and it stops it for EVERY player.
upwellingSpec :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> n ()
upwellingSpec s registry = Spec.describe s "Upwelling" $ do
  -- The control. Same board, same float, no Upwelling: both pools go.
  Spec.it s "CR 500.5 without Upwelling both players lose their unspent mana" $ do
    forest <- S.printingOf s registry "Forest"
    let (_, floated) = floatedPools [] forest
        ended = Mana.emptiedManaPools Map.empty floated
    Spec.assertEqWith s "alice floated one" (poolSize S.alice floated) 1
    Spec.assertEqWith s "bob floated one" (poolSize S.bob floated) 1
    Spec.assertEqWith s "alice lost it" (poolSize S.alice ended) 0
    Spec.assertEqWith s "bob lost it" (poolSize S.bob ended) 0

-- CR 605.3a's two windows, gated by the "activate only ..." rider CR 602.5 makes
-- a prohibition. Synthetic Ember Spring is the producer -- "{T}: Add {R}.
-- Activate only during your upkeep", CR 500.1's window under CR 102.1's scope --
-- and CR 605.1's own sentence is why a rider leaves it a mana ability: an
-- ability is one "regardless of ... what timing restrictions ... they may have".
--
-- SYNTHETIC because no printing reaches CR 500.1's window on the mana path, not
-- because none prints a rider there. Scryfall `o:"Activate only" o:"Add {"`,
-- 2026-08-21: Grinning Ignus is the one printing whose mana ability names a
-- STEP-or-phase window this vocabulary can say, and what it says is CR 307.5's
-- "activate only as a sorcery" rather than a step -- the scenario
-- scenarios/mana/cr-307-5-the-sorcery-speed-rider-offers-the-ability-only-in-her-main-phase
-- is where that card is exercised. Lavinia, Foil to Conspiracy is in the pool and
-- gates these same two windows, but through CR 102.1's turn axis alone
-- (scenarios/mana/cr-605-3a-the-payment-window-pays-a-wretch-s-cost-from-lavinia-on-bob-s-turn), so she leaves the phase axis unexercised. Vivi
-- Ornitier and every other hit ride on "only once each turn" -- which is
-- ActivationRestriction.TimesEachTurn and names no window either
-- (data/scenarios/mana is where that arm is exercised on this road) -- or on
-- "only if <condition>", which is its OnlyIf arm and names no window either
-- (nimbusMazeSpec below is where that arm is exercised on this road), so neither
-- kind reaches the phase axis this pair is about.
--
-- The two cases below are the SAME board at two moments, and the phase is the
-- one thing that differs. That is what makes the pair a proof about the rider
-- rather than about the fixture -- and the phase, unlike CR 307.5's sorcery
-- window, cannot change under a caster's feet between the offer and the payment
-- (CR 500.12). SorcerySpeed is the arm that CAN, since CR 601.2a's and CR
-- 602.2a's move puts an object on the stack between the two; the gates ask
-- Parun.Engine.ActivationRestriction.needsEmptyStack about that arm rather than
-- reading the stack of the wrong moment, and the scenarios
-- mana/cr-106-4-the-ignus-s-own-yield-is-no-supply-for-the-r-its-activation-eats and
-- mana/cr-602-2a-nor-is-an-activation-the-ability-going-on-the-stack-before-cr-602-2b-pays-for-it
-- are where both roads are proved.
riderWindowSpec :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> n ()
riderWindowSpec s registry = Spec.describe s "CR 605.3a a printed rider gates both windows" $ do
  -- CR 605.3a's other window: the same rider asked while a payment is in flight,
  -- reached through Cast.castSpell rather than through the action menu, so
  -- neither assertion here can be passing on the offer above.
  Spec.it s "CR 605.3a the payment window refuses the same source outside the rider's step" $ do
    spring <- S.printingOf s registry "Synthetic Ember Spring"
    bolt <- S.printingOf s registry "Lightning Bolt"
    let (inUpkeep, boltId) = springBoard spring bolt
        inMain =
          inUpkeep
            { GameState.turn =
                (GameState.turn inUpkeep)
                  { TurnRegisters.phase = Phase.PrecombatMain
                  }
            }
        afterCast gs = snd (Engine.runGamePure S.identityAnswer gs (S.cast S.alice boltId))
        inHand gs = Foldable.elem boltId (Game.zoneMembers Zone.Hand S.alice gs)
    Spec.assertBool s (not (inHand (afterCast inUpkeep))) "CR 601.2a inside the window the Bolt is cast, leaving her hand"
    Spec.assertBool s (inHand (afterCast inMain)) "CR 601.2h outside it the payment fails and the Bolt stays in her hand"
    Spec.assertEqWith s "the Spring paid inside the window" (S.tappedCount S.alice (afterCast inUpkeep)) 1
    Spec.assertEqWith s "and paid nothing outside it" (S.tappedCount S.alice (afterCast inMain)) 0
    Spec.assertEqWith s "nothing reached the stack outside it" (Foldable.length (TurnRegisters.stack (GameState.turn (afterCast inMain)))) 0
    -- The OFFER, asked of the same two boards: a cast the payment window cannot
    -- pay for is one the gate does not offer either. Both windows read
    -- Cost.manaActivations, so a divergence here would be a divergence in one
    -- predicate.
    Spec.assertEqWith s "CR 118.3 the cast gate agrees with the payment at both moments" (fmap (S.castable S.alice boltId) [inUpkeep, inMain]) [True, False]

-- alice, active, with one Synthetic Ember Spring untapped and one Lightning Bolt
-- in hand, in her upkeep and going nowhere -- an empty `remaining` pins the
-- phase, so the loop above cannot wander into a step the rider admits.
springBoard :: Printing.Printing -> Printing.Printing -> (GameState.GameState, ObjectId.ObjectId)
springBoard spring bolt =
  let (gs, oid) = S.boltInHand spring bolt 1 (Phase.Beginning BeginningStep.Upkeep)
   in ( gs
          { GameState.turn =
              (GameState.turn gs)
                { TurnRegisters.remaining = Seq.empty
                }
          },
        oid
      )

-- CR 602.5's board condition on the MANA path, which nothing in `data/cards/`
-- reached before Nimbus Maze: "{T}: Add {W}. Activate only if you control an
-- Island", beside an unridden "{T}: Add {C}" and a second ridden route on the
-- same land. Barbarian Ring carries the arm on an ability CR 605.1a makes no
-- mana ability, so ActivationRestriction.OnlyIf was asked at CR 605.3a's two
-- windows by no card at all.
--
-- TWO BOARDS one SUBTYPE apart -- an Island against a Swamp, alice's and TAPPED
-- on both, so the Maze is the only untapped source either board has and the
-- refusal is the rider's rather than the supply's. A tapped land still answers
-- CR 602.5's condition, which asks what she CONTROLS. Luminesce's printed cost
-- is exactly {W}, so the Maze's own {C} route -- live on both boards -- pays
-- nothing here.
--
-- NEITHER condition is one CR 601.2a's move can change: a card leaving a hand
-- for the stack changes no permanent alice controls. data/scenarios/mana holds
-- the board where it does.
nimbusMazeSpec :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> n ()
nimbusMazeSpec s registry = Spec.describe s "Nimbus Maze" $ do
  Spec.it s "CR 602.5 a board condition gates the ridden mana route at both of CR 605.3a's windows" $ do
    maze <- S.printingOf s registry "Nimbus Maze"
    luminesce <- S.printingOf s registry "Luminesce"
    island <- S.printingOf s registry "Island"
    swamp <- S.printingOf s registry "Swamp"
    let board other =
          let (otherId, withOther) = S.addPermanent other S.alice (S.landsInPlay maze 1)
           in S.handOne
                luminesce
                ( (S.tapObject otherId withOther)
                    { GameState.turn =
                        (GameState.turn (S.tapObject otherId withOther))
                          { TurnRegisters.phase = Phase.PrecombatMain,
                            TurnRegisters.remaining = Seq.empty
                          }
                    }
                )
        stillInHand other =
          let (gs, oid) = board other
           in Foldable.elem oid (Game.zoneMembers Zone.Hand S.alice (snd (Engine.runGamePure paysWithWhite gs (S.cast S.alice oid))))
        gate other = let (gs, oid) = board other in S.castable S.alice oid gs
    -- The gameplay-level assertions: CR 601.2h's payment found the {W} on the one
    -- board whose rider admits the route.
    Spec.assertBool s (not (stillInHand island)) "CR 601.2a controlling an Island the rider admits the {W} and Luminesce leaves her hand"
    Spec.assertBool s (stillInHand swamp) "CR 602.5 with a Swamp there instead the payment finds no {W} and it stays"
    -- The offer gate on the same two boards: a window that disagreed with the
    -- payment would show up as this list disagreeing with the pair above.
    Spec.assertEqWith s "CR 118.3 the cast gate agrees with the payment on both boards" (fmap gate [island, swamp]) [True, False]

-- CR 601.2g's two questions, asked while Luminesce's {W} is being paid: take the
-- source offered -- the Maze is the board's only untapped one -- and tap it for
-- the white yield. S.identityAnswer DECLINES a Prompt.ChooseManaSource, which
-- makes every board fail to pay and the negative above pass vacuously.
-- S.optionYielding falls back to the head of the offer, so a board that offers no
-- {W} pays nothing rather than being repaired here.
paysWithWhite :: Prompt.Prompt r -> r
paysWithWhite p = case p of
  Prompt.ChooseManaSource _ _ _ candidates _ -> Just (NonEmpty.head candidates)
  Prompt.ChooseManaYield _ _ _ candidates ->
    S.optionYielding
      (Mana.Type.MkMana [ManaUnit.MkManaUnit {ManaUnit.manaType = ManaType.Colored Color.White, ManaUnit.tags = Set.singleton (ProductionTag.CardType CardType.Land), ManaUnit.retention = ManaRetention.Ordinary, ManaUnit.restrictions = Set.empty, ManaUnit.rider = Nothing, ManaUnit.spendTrigger = Nothing, ManaUnit.sourceChoices = Nothing, ManaUnit.sourceLastExiled = Nothing, ManaUnit.producer = Nothing, ManaUnit.undecided = False}])
      candidates
  _ -> S.identityAnswer p

isManaActivation :: Action.Type.Action -> Bool
isManaActivation action = case action of
  Action.Type.ActivateManaAbility _ -> True
  Action.Type.Activate _ _ -> False
  Action.Type.Cast {} -> False
  Action.Type.Play {} -> False
  Action.Type.TurnFaceUp {} -> False
  Action.Type.Unlock _ _ -> False
  Action.Type.DiscardFromHand _ -> False
  Action.Type.PerformAsASorcery _ -> False
  Action.Type.TurnConspiracyFaceUp _ -> False
  Action.Type.Plot {} -> False
  Action.Type.Foretell _ -> False
  Action.Type.Suspend _ -> False
  Action.Type.PutCompanionIntoHand -> False
  Action.Type.RollPlanarDie -> False
  Action.Type.RepeatPass -> False
  Action.Type.PassUntilEmpty -> False
  Action.Type.RerollShownDie _ _ -> False
  Action.Type.Ignore _ _ -> False
  Action.Type.EndEffect {} -> False
  Action.Type.MakeLaterPayment {} -> False
  Action.Type.PayLifeForMana _ _ -> False
  Action.Type.Pass -> False

-- Activates a mana ability whenever one is offered, and passes once none is.
tapEverything :: Prompt.Prompt r -> r
tapEverything p = case p of
  Prompt.ChooseAction _ _ actions -> case filter isManaActivation actions of
    h : _ -> h
    [] -> Action.Type.Pass
  _ -> S.identityAnswer p

-- CR 118.3 on a source offering SEVERAL yields, one of which adds more than one
-- mana. Ashaya, Soul of the Wild ("Each nontoken creature you control is a Forest
-- land in addition to its other types") turns a Palladium Myr ({3} Artifact
-- Creature -- Myr, "{T}: Add {C}{C}") into exactly that: CR 305.6 gives the
-- Forest an intrinsic "{T}: Add {G}", so one permanent offers {G} OR {C}{C}, and
-- nothing else.
--
-- The pool's first such source, and the falsifier for the supply model that
-- TRANSPOSED a source's yields (#450): position by position that reads the first
-- mana as green-or-colorless and the second as colorless, so one Myr looked able
-- to make {G} AND a second mana -- a mix no single activation of it produces.
-- Both of the model's over-counts are here at once, because a Palladium Myr is
-- credited with the LONGER yield's two mana while keeping the SHORTER yield's
-- green.
--
-- CR 107.5 is why one yield per source is the exact reading: both of the Myr's
-- mana abilities include {T} in their activation cost, and "a permanent that's
-- already tapped can't be tapped again to pay the cost", so an untapped source
-- is tapped for mana at most once and adds what exactly one activation adds.
-- CR 105.4: "two mana of different colors" yields each pair of two colors
-- once, and no pair repeats a colour, so ten yields where any combination
-- would give fifteen. data/scenarios/mana/firemind-vessel-adds-two-mana-of-different-colors.json
-- takes one of them at the table.
firemindVesselSpec :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> n ()
firemindVesselSpec s registry =
  Spec.describe s "Firemind Vessel" . Spec.it s "CR 105.4 Firemind Vessel yields the ten pairs of different colors" $ do
    vessel <- S.printingOf s registry "Firemind Vessel"
    let (vesselId, gs) = S.addPermanent vessel S.alice (Setup.emptyGame S.bothPlayers)
        colors = [minBound .. maxBound] :: [Color.Color]
        pairs = do
          (a, i) <- zip colors [0 :: Int ..]
          (b, j) <- zip colors [0 ..]
          Monad.guard (i < j)
          pure [ManaType.Colored a, ManaType.Colored b]
    Spec.assertEqWith
      s
      "each pair once, no colour twice"
      (List.sort (fmap (List.sort . fmap ManaUnit.manaType . Mana.Type.unwrap) (Mana.manaYieldsOf vesselId gs)))
      (List.sort (fmap List.sort pairs))

palladiumMyrSpec :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> n ()
palladiumMyrSpec s registry = Spec.describe s "Palladium Myr" $ do
  -- The fixture fact everything below rests on: two yields, and they differ in
  -- TYPE as well as in length. Without Ashaya the Myr is Sol Ring's shape (one
  -- yield of two mana) and the transpose was exact.
  Spec.it s "CR 305.6 an Ashaya'd Palladium Myr offers {G} or {C}{C}, and nothing between" $ do
    ashaya <- S.printingOf s registry "Ashaya, Soul of the Wild"
    palladiumMyr <- S.printingOf s registry "Palladium Myr"
    let (_, g1) = S.addPermanent ashaya S.alice (Setup.emptyGame S.bothPlayers)
        (myrId, gs) = S.addPermanent palladiumMyr S.alice g1
        -- CR 106.3: the Myr is an artifact creature and, under Ashaya, a land
        -- whichever yield is taken, so both units carry all three card-type tags.
        artifactUnit t = ManaUnit.MkManaUnit {ManaUnit.manaType = t, ManaUnit.tags = Set.fromList [ProductionTag.CardType CardType.Artifact, ProductionTag.CardType CardType.Creature, ProductionTag.CardType CardType.Land], ManaUnit.retention = ManaRetention.Ordinary, ManaUnit.restrictions = Set.empty, ManaUnit.rider = Nothing, ManaUnit.spendTrigger = Nothing, ManaUnit.sourceChoices = Nothing, ManaUnit.sourceLastExiled = Nothing, ManaUnit.producer = Nothing, ManaUnit.undecided = False}
        green = artifactUnit (ManaType.Colored Color.Green)
        colorless = artifactUnit ManaType.Colorless
    Spec.assertEqWith
      s
      "the Forest's {G} and the artifact's {C}{C}"
      (Mana.manaYieldsOf myrId gs)
      [Mana.Type.MkMana [green], Mana.Type.MkMana [colorless, colorless]]

-- CR 700.2's SELECTION on a mana ability. Synthetic Prismatic Wellspring
-- (Land, "{T}: Choose two -- * Add {R}. * Add {G}. * Add {W}.") is the pool's
-- first mana ability whose selection is not "choose exactly one", and it is
-- what separates "which mode" from "which COMBINATION of modes" (#449). A
-- choose-two ability read one mode at a time under-counts its supply by half,
-- so a cost it can afford is refused.
--
-- SYNTHETIC, and legitimate on the rules: CR 700.2 makes an object modal by a
-- bulleted list plus an instruction to choose a NUMBER of those options, CR
-- 700.2a names activated abilities explicitly, CR 700.2d covers a selection of
-- more than one mode, and CR 605.1a admits any activated ability that doesn't
-- target, isn't a loyalty ability, and could add mana. Nothing there bounds a
-- mana ability's selection to one. Every component is printed separately -- a
-- modal activated ability (Bow of Nylea), "Choose two --" (Kozilek's Command),
-- a mana-adding mode inside a modal ability (Jeska's Will) -- and only the
-- composite is missing. A Scryfall search across paper, Arena, MTGO, playtest
-- and un-set printings finds no modal mana ability at all: a bulleted mode
-- beginning "Add" matches five cards, every one a spell or a non-mana triggered
-- ability, and a "{T}: Choose one/two/three" activated ability matches nine,
-- none of which adds mana.
wellspringSpec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
wellspringSpec s registry = Spec.describe s "SyntheticPrismaticWellspring" $ do
  -- THE case, and it is taken with the pool EMPTY and the ability unactivated,
  -- which is what makes it about the supply model rather than about the pool:
  -- CR 118.3 counts an untapped source as the mana it could make, and one
  -- activation of this one makes TWO. Activating first and asking afterwards
  -- would pass either way, since by then the mana is really in the pool.
  --
  -- {3} is the falsifier for a model that simply credited a modal source with
  -- all of its modes: three modes, but the selection demands two.
  Spec.it s "CR 118.3 a lone untapped Wellspring pays {2}, though it is not activated" $ do
    wellspring <- S.printingOf s registry "Synthetic Prismatic Wellspring"
    let gs = S.landsInPlay wellspring 1
    Spec.assertEqWith s "nothing is floating" (poolSize S.alice gs) 0
    Spec.assertBool s (Mana.canPay Cost.manaActivations S.alice (ManaCost.MkManaCost [ManaSymbol.Generic 2]) gs) "{2} is affordable"
    Spec.assertBool s (not (Mana.canPay Cost.manaActivations S.alice (ManaCost.MkManaCost [ManaSymbol.Generic 3]) gs)) "{3} is not"

  -- CR 700.2d: "If a player is allowed to choose more than one mode ... that
  -- player normally can't choose the same mode more than once." So the
  -- combinations are the size-two subsets and not the size-two sequences --
  -- {R}{G} is on offer, {R}{R} never is. This is what a model enumerating
  -- repetitions would fail, and it fails nothing else.
  Spec.it s "CR 700.2d two DIFFERENT modes, so a Wellspring pays {R}{G} but not {R}{R}" $ do
    wellspring <- S.printingOf s registry "Synthetic Prismatic Wellspring"
    let gs = S.landsInPlay wellspring 1
        red = ManaSymbol.OfType (ManaType.Colored Color.Red)
        green = ManaSymbol.OfType (ManaType.Colored Color.Green)
    Spec.assertBool s (Mana.canPay Cost.manaActivations S.alice (ManaCost.MkManaCost [red, green]) gs) "{R}{G} is affordable"
    Spec.assertBool s (not (Mana.canPay Cost.manaActivations S.alice (ManaCost.MkManaCost [red, red]) gs)) "{R}{R} is not"

  -- What one activation actually PUTS in the pool, which is the same
  -- enumeration read through the other door: CR 106.12's tap-for-mana adds a
  -- whole yield, and a chosen pair of modes is one yield of two mana (CR
  -- 608.2c orders them by mode). S.identityAnswer takes the first candidate,
  -- which is the first two modes.
  Spec.it s "CR 605.3b tapping a Wellspring adds two mana, one per chosen mode" $ do
    wellspring <- S.printingOf s registry "Synthetic Prismatic Wellspring"
    let (wellspringId, gs) = S.addPermanent wellspring S.alice (Setup.emptyGame S.bothPlayers)
    Spec.assertEqWith
      s
      "{R} and {G}, from one activation"
      (tappedFor S.identityAnswer wellspringId gs)
      [ManaType.Colored Color.Red, ManaType.Colored Color.Green]

-- CR 207.5: Cryptic Spires' "{T}: Add one mana of either of the circled
-- colors" reads the colours circled on its own copy as its deck was built
-- (Printing.circled). Two copies in one deck circling different pairs are what
-- tells a per-copy record from one hung off the card they share.
circledSpec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
circledSpec s registry = Spec.describe s "Mana of the circled colors (CR 207.5)" $ do
  Spec.it s "CR 207.5 two Cryptic Spires in one deck keep the colours each circled" $ do
    spires <- S.printingOf s registry "Cryptic Spires"
    let blueBlack = spires {Printing.circled = Set.fromList [Color.Blue, Color.Black]}
        redGreen = spires {Printing.circled = Set.fromList [Color.Red, Color.Green]}
        dealt = S.runPure S.identityAnswer (Setup.emptyGame S.bothPlayers) (Setup.createDeck S.alice (Deck.fromCards (Map.fromList [(blueBlack, 1), (redGreen, 1)])))
        circledIn gs = Set.fromList (fmap (\oid -> PC.circled (Projection.project oid gs)) (Game.zoneMembers Zone.Library S.alice gs))
        (blueBlackId, played) = S.addPermanent blueBlack S.alice (Setup.emptyGame S.bothPlayers)
        (redGreenId, both) = S.addPermanent redGreen S.alice played
    Spec.assertEqWith s "each card in the library carries its own pair" (circledIn dealt) (Set.fromList [Printing.circled blueBlack, Printing.circled redGreen])
    Spec.assertEqWith s "one taps for blue or black" (Production.manaTypesOf blueBlackId both) [ManaType.Colored Color.Blue, ManaType.Colored Color.Black]
    Spec.assertEqWith s "the other for red or green" (Production.manaTypesOf redGreenId both) [ManaType.Colored Color.Red, ManaType.Colored Color.Green]
    Spec.assertEqWith s "and the colour asked for reaches the pool" (tappedFor (prefersColor Color.Green) redGreenId both) [ManaType.Colored Color.Green]
  -- CR 207.5: a deck list records each copy's pair as an annotation, so two
  -- copies circling different pairs are two printings, each tapping for its
  -- own.
  Spec.it s "CR 207.5 a deck list's two Cryptic Spires tap for the colours each line circled" $ do
    listed <- DeckList.parse registry (Text.pack "1 Cryptic Spires {circled: W U}\n1 Cryptic Spires {circled: B R}\n") >>= either (S.brokenCorpus s) pure
    let brought = do
          (printing, n) <- Map.toList (Deck.cards (DeckList.deck listed))
          _ <- [1 .. n]
          pure printing
        board = Foldable.foldl' (\gs printing -> snd (S.addPermanent printing S.alice gs)) (Setup.emptyGame S.bothPlayers) brought
        tapsFor = List.sort (fmap (\x -> Production.manaTypesOf x board) (Game.zoneMembers Zone.Battlefield S.alice board))
    -- THE GAMEPLAY ASSERTION: each copy taps for its own pair alone.
    Spec.assertEqWith s "white or blue, and black or red" tapsFor [[ManaType.Colored Color.White, ManaType.Colored Color.Blue], [ManaType.Colored Color.Black, ManaType.Colored Color.Red]]
    Spec.assertEqWith s "no problem" (DeckList.problems listed) []

-- CR 602.2b sends an activation through CR 601.2b-i, so tapping for mana pays the
-- ability's whole cost -- which is not always just {T}. Mana Confluence (Land,
-- "{T}, Pay 1 life: Add one mana of any color") is the pool's first mana ability
-- charging anything beyond the tap, and Cost.tapForMana is where it is charged.
manaConfluenceSpec :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> n ()
manaConfluenceSpec s registry = Spec.describe s "Mana Confluence" $ do
  -- Two of ONE permanent's mana abilities adding the SAME mana for different
  -- costs, which the pool reaches by putting Urborg beside Mana Confluence: the
  -- land is a Swamp, so CR 305.6's intrinsic "{T}: Add {B}" sits beside the
  -- printed "{T}, Pay 1 life: Add {B}". The yield cannot tell those two apart,
  -- and an engine that offers the yield alone answers "which cost" itself (#1117).
  --
  -- Asked at the PROMPT and answered at the board, since neither is the whole
  -- fact: the payload is where the two candidates are visible, and the life total
  -- is what proves the answer decides which of them is paid for.
  Spec.it s "CR 305.6/602.2b an Urborg'd Mana Confluence's black is free or costs a life" $ do
    manaConfluence <- S.printingOf s registry "Mana Confluence"
    urborg <- S.printingOf s registry "Urborg, Tomb of Yawgmoth"
    let (confluenceId, g1) = S.addPermanent manaConfluence S.alice (Setup.emptyGame S.bothPlayers)
        (_, gs) = S.addPermanent urborg S.alice g1
        black = Mana.Type.MkMana [ManaUnit.MkManaUnit {ManaUnit.manaType = ManaType.Colored Color.Black, ManaUnit.tags = Set.singleton (ProductionTag.CardType CardType.Land), ManaUnit.retention = ManaRetention.Ordinary, ManaUnit.restrictions = Set.empty, ManaUnit.rider = Nothing, ManaUnit.spendTrigger = Nothing, ManaUnit.sourceChoices = Nothing, ManaUnit.sourceLastExiled = Nothing, ManaUnit.producer = Nothing, ManaUnit.undecided = False}]
        -- The offered black option that is CR 305.6's free one, or the printed
        -- one that charges the life -- `printed` picks which.
        buysBlack :: Bool -> Prompt.Prompt r -> r
        buysBlack printed p = case p of
          Prompt.ChooseManaYield _ _ _ candidates ->
            let wanted option = Production.yieldUnits option == Production.unitsOf black && (ManaOption.cost option /= Mint.intrinsicManaCost) == printed
             in Maybe.fromMaybe (NonEmpty.head candidates) (Foldable.find wanted (NonEmpty.toList candidates))
          _ -> S.identityAnswer p
        blacks = filter ((==) (Production.unitsOf black) . Production.yieldUnits) (optionsOffered confluenceId gs)
        free = S.runPure (buysBlack False) gs (S.tapForMana confluenceId)
        bought = S.runPure (buysBlack True) gs (S.tapForMana confluenceId)
    Spec.assertEqWith s "both ways of adding black are offered" (Foldable.length blacks) 2
    Spec.assertEqWith s "charging two different costs" (Set.size (Set.fromList (fmap ManaOption.cost blacks))) 2
    Spec.assertEqWith s "the free one: black in the pool" (poolTypes S.alice free) [ManaType.Colored Color.Black]
    Spec.assertEqWith s "the free one: and all 20 life" (S.lifeOf S.alice free) (Just 20)
    Spec.assertEqWith s "the bought one: the same black" (poolTypes S.alice bought) [ManaType.Colored Color.Black]
    Spec.assertEqWith s "the bought one: for 1 life" (S.lifeOf S.alice bought) (Just 19)

-- The question as ASKED, rather than as read off the pool afterwards: one entry
-- per candidate Prompt.ChooseManaYield offered, and none at all where the prompt
-- was elided. Prompt-level because that is the only level some of it is visible
-- at: two candidates a player can tell apart can still reach the same board.
optionsOffered :: ObjectId.ObjectId -> GameState.GameState -> [ManaOption.ManaOption]
optionsOffered oid gs =
  let step :: Prompt.Prompt r -> State.State [ManaOption.ManaOption] r
      step p = case p of
        Prompt.ChooseManaYield _ _ _ candidates -> do
          State.modify' (<> NonEmpty.toList candidates)
          pure (NonEmpty.head candidates)
        _ -> pure (S.identityAnswer p)
   in State.execState (Engine.runGame step gs (S.tapForMana oid)) []

-- CR 601.2h / 608.2h: Priest of Yawgmoth's "{T}, Sacrifice an artifact: Add an
-- amount of {B} equal to the sacrificed artifact's mana value" reads a slot its
-- own cost binds, so no offer can price it before the artifact is picked.
-- Krark's Thumb (mana value 2) and Crucible of Worlds (3) are the artifacts,
-- neither a mana source, so the Priest is the only supply on every board.
priestOfYawgmothSpec :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> n ()
priestOfYawgmothSpec s registry = Spec.describe s "Priest of Yawgmoth" $ do
  let artifacts = do
        priest <- S.printingOf s registry "Priest of Yawgmoth"
        thumb <- S.printingOf s registry "Krark's Thumb"
        crucible <- S.printingOf s registry "Crucible of Worlds"
        let (priestId, g1) = S.addPermanent priest S.alice (Setup.emptyGame S.bothPlayers)
            (thumbId, thumbOnly) = S.addPermanent thumb S.alice g1
            (crucibleId, both) = S.addPermanent crucible S.alice thumbOnly
        pure (priestId, thumbId, crucibleId, thumbOnly, both)
      black = ManaType.Colored Color.Black
      countOf name = S.countOnBattlefieldByName (CardName.MkCardName (Text.pack name)) S.alice

  Spec.it s "CR 608.2h it adds {B} equal to the mana value of the artifact it sacrificed" $ do
    (priestId, thumbId, crucibleId, _, board) <- artifacts
    Spec.assertEqWith s "sacrificing the Crucible of Worlds adds {B}{B}{B}" (tappedFor (sacrificing crucibleId) priestId board) [black, black, black]
    Spec.assertEqWith s "sacrificing the Krark's Thumb adds {B}{B}" (tappedFor (sacrificing thumbId) priestId board) [black, black]
    Spec.assertEqWith s "and the artifact goes" (countOf "Crucible of Worlds" (S.runPure (sacrificing crucibleId) board (S.tapForMana priestId))) 0

-- CR 406.2 / 608.2h / 105.4: Food Chain's "Exile a creature you control: Add X
-- mana of any one color, where X is 1 plus the exiled creature's mana value.
-- Spend this mana only to cast creature spells." The cost exiles, the count
-- reads the exiled creature as it last was, and the colour is chosen once the
-- count is known.
foodChainSpec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
foodChainSpec s registry = Spec.describe s "Food Chain" $ do
  let board = do
        chain <- S.printingOf s registry "Food Chain"
        stag <- S.printingOf s registry "Axebane Stag"
        myr <- S.printingOf s registry "Alpha Myr"
        let (chainId, g1) = S.addPermanent chain S.alice (Setup.emptyGame S.bothPlayers)
            (stagId, g2) = S.addPermanent stag S.alice g1
            (myrId, gs) = S.addPermanent myr S.alice g2
        pure (chainId, stagId, myrId, gs)
      countOf name = S.countOnBattlefieldByName (CardName.MkCardName (Text.pack name)) S.alice
      -- Exiles `victim`, and picks the yield all of `color`; every candidate the
      -- yield prompt offered is recorded.
      feeding :: ObjectId.ObjectId -> Color.Color -> Prompt.Prompt r -> State.State [[ManaType.ManaType]] r
      feeding victim color p = case p of
        Prompt.ChooseExiles _ _ _ candidates _ -> pure (Set.filter (== victim) (Set.fromList candidates))
        Prompt.ChooseManaYield _ _ _ candidates -> do
          State.modify' (<> fmap (fmap ManaUnit.manaType . Production.yieldUnits) (NonEmpty.toList candidates))
          pure (Maybe.fromMaybe (NonEmpty.head candidates) (Foldable.find (Foldable.all ((== ManaType.Colored color) . ManaUnit.manaType) . Production.yieldUnits) (NonEmpty.toList candidates)))
        _ -> pure (S.identityAnswer p)
      activated victim color chainId gs = State.runState (Engine.runGame (feeding victim color) gs (S.tapForMana chainId)) []

  Spec.it s "CR 608.2h exiling Axebane Stag adds eight mana of the colour chosen after it" $ do
    (chainId, stagId, _, gs) <- board
    let ((_, afterRed), asked) = activated stagId Color.Red chainId gs
        ((_, afterGreen), _) = activated stagId Color.Green chainId gs
    Spec.assertEqWith s "eight red, 1 plus the Stag's 7" (poolTypes S.alice afterRed) (replicate 8 (ManaType.Colored Color.Red))
    Spec.assertEqWith s "eight green when green is the answer" (poolTypes S.alice afterGreen) (replicate 8 (ManaType.Colored Color.Green))
    Spec.assertEqWith s "the five colours were offered at eight each, so the count was known when asked" asked (fmap (replicate 8 . ManaType.Colored) [Color.White, Color.Blue, Color.Black, Color.Red, Color.Green])
    Spec.assertEqWith s "and the Stag is gone" (countOf "Axebane Stag" afterRed) 0

  -- The wide board again, with a second claimant on the creatures: each makes
  -- Food Chain's group CONTESTED, so it may take fewer of them, yet the walk
  -- stays small. A case per rival, so the three run in parallel.
  Foldable.for_ ["Food Chain", "Blood Pet", "Ashnod's Altar"] $ \rivalName -> Spec.it s ("CR 118.3 Food Chain beside forty-five creatures and a rival for them, " <> rivalName <> ", still answers at once") $ do
    chain <- S.printingOf s registry "Food Chain"
    creatures <- traverse (S.printingOf s registry) ["Crimson Kobolds", "Aegis Turtle", "Alpha Myr", "Alaborn Trooper", "Axebane Beast", "Ancient Carp", "Alpha Tyrranax", "Axebane Stag", "Ancient Brontodon"]
    rival <- S.printingOf s registry rivalName
    progenitus <- S.printingOf s registry "Progenitus"
    let (held, oid) =
          S.handOne
            progenitus
            ( Game.overTurn
                ( \registers ->
                    registers
                      { TurnRegisters.phase = Phase.PrecombatMain,
                        TurnRegisters.remaining = Seq.empty
                      }
                )
                (alicePermanents (chain : rival : Foldable.concatMap (replicate 5) creatures))
            )
    Spec.assertBool s (S.castable S.alice oid held) "Progenitus is offered"

-- Answers Prompt.ChooseSacrifices with `victim` alone, and defers everything
-- else to S.identityAnswer.
-- CR 106.7 / 608.2h: Squandered Resources' "Sacrifice a land: Add one mana of
-- any type the sacrificed land could produce." The type is read off the land
-- the cost sacrificed, as it last was, and chosen once the cost is paid.
squanderedResourcesSpec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
squanderedResourcesSpec s registry = Spec.describe s "Squandered Resources" $ do
  let beside landName = do
        squandered <- S.printingOf s registry "Squandered Resources"
        land <- S.printingOf s registry landName
        let (squanderedId, g1) = S.addPermanent squandered S.alice (Setup.emptyGame S.bothPlayers)
            (landId, gs) = S.addPermanent land S.alice g1
        pure (squanderedId, landId, gs)
      countOf name = S.countOnBattlefieldByName (CardName.MkCardName (Text.pack name)) S.alice
      -- Sacrifices `victim`, picks the yield of `manaType`, and records every
      -- candidate the yield prompt offered.
      squandering :: ObjectId.ObjectId -> ManaType.ManaType -> Prompt.Prompt r -> State.State [[ManaType.ManaType]] r
      squandering victim manaType p = case p of
        Prompt.ChooseSacrifices _ _ _ candidates _ _ -> pure (Set.filter (== victim) (Set.fromList candidates))
        Prompt.ChooseManaYield _ _ _ candidates -> do
          State.modify' (<> fmap (fmap ManaUnit.manaType . Production.yieldUnits) (NonEmpty.toList candidates))
          pure (Maybe.fromMaybe (NonEmpty.head candidates) (Foldable.find (Foldable.all ((== manaType) . ManaUnit.manaType) . Production.yieldUnits) (NonEmpty.toList candidates)))
        _ -> pure (S.identityAnswer p)
      activated victim manaType oid gs = State.runState (Engine.runGame (squandering victim manaType) gs (S.tapForMana oid)) []
      blue = ManaType.Colored Color.Blue
      black = ManaType.Colored Color.Black

  Spec.it s "CR 106.7 sacrificing an Island adds {U}, and a Forest {G}" $ do
    (islandSource, island, islandBoard) <- beside "Island"
    (forestSource, forest, forestBoard) <- beside "Forest"
    Spec.assertEqWith s "the Island could produce {U}" (tappedFor (sacrificing island) islandSource islandBoard) [blue]
    Spec.assertEqWith s "the Forest could produce {G}" (tappedFor (sacrificing forest) forestSource forestBoard) [ManaType.Colored Color.Green]
    Spec.assertEqWith s "and the Island goes" (countOf "Island" (S.runPure (sacrificing island) islandBoard (S.tapForMana islandSource))) 0

  -- CR 105.4's choice comes after the cost: Underground Sea could produce {U}
  -- or {B}, and nothing could be offered before the land was picked.
  Spec.it s "CR 106.7 sacrificing Underground Sea asks between {U} and {B} once it is gone" $ do
    (source, sea, board) <- beside "Underground Sea"
    let ((_, afterBlack), asked) = activated sea black source board
        ((_, afterBlue), _) = activated sea blue source board
    Spec.assertEqWith s "{U} and {B} were offered" asked [[blue], [black]]
    Spec.assertEqWith s "{B} when {B} is the answer" (poolTypes S.alice afterBlack) [black]
    Spec.assertEqWith s "{U} when {U} is" (poolTypes S.alice afterBlue) [blue]
    Spec.assertEqWith s "and the Sea is gone" (countOf "Underground Sea" afterBlack) 0

  -- The card's ruling: a land that could produce no mana may still be
  -- sacrificed, and adds none (CR 106.5).
  Spec.it s "CR 106.5 sacrificing Evolving Wilds adds no mana, and the Wilds still goes" $ do
    (source, wilds, board) <- beside "Evolving Wilds"
    let after = S.runPure (sacrificing wilds) board (S.tapForMana source)
    Spec.assertEqWith s "no mana" (poolTypes S.alice after) []
    Spec.assertEqWith s "the Wilds was sacrificed" (countOf "Evolving Wilds" after) 0

-- CR 106.7 / 701.26b: Benthic Explorers' "{T}, Untap a tapped land an opponent
-- controls: Add one mana of any type that land could produce." The type is read
-- off the land the cost untapped, which stays on the battlefield.
benthicExplorersSpec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
benthicExplorersSpec s registry = Spec.describe s "Benthic Explorers" $ do
  let board lands = do
        explorers <- S.printingOf s registry "Benthic Explorers"
        let (explorersId, g0) = S.addPermanent explorers S.alice (Setup.emptyGame S.bothPlayers)
            place (ids, g) (name, owner, tapped) = do
              printing <- S.printingOf s registry name
              let (oid, g') = S.addPermanent printing owner g
              pure (ids <> [oid], if tapped then S.tapObject oid g' else g')
        (ids, gs) <- Foldable.foldlM place ([], g0) lands
        -- The i-th land placed; 999 names nothing, so a short list fails the
        -- assertion that reads it.
        let nth i = Maybe.fromMaybe (ObjectId.MkObjectId 999) (Maybe.listToMaybe (drop i ids))
        pure (explorersId, nth, gs)
      tapOf oid g = fmap Object.tapped (Game.lookupObject oid g)
      -- Untaps `land`, recording each prompt's kind and candidates.
      untapping :: ObjectId.ObjectId -> Prompt.Prompt r -> State.State [(Text.Text, [ObjectId.ObjectId])] r
      untapping land p = case p of
        Prompt.ChooseTaps _ _ _ _ candidates _ -> do
          State.modify' (<> [(Scenario.Prompt.kindOf p, candidates)])
          pure (Set.filter (== land) (Set.fromList candidates))
        _ -> pure (S.identityAnswer p)

  Spec.it s "CR 106.7 untapping Bob's tapped Island adds {U}, and the Island is untapped" $ do
    (explorers, nth, gs) <- board [("Island", S.bob, True)]
    let island = nth 0
        after = S.runPure S.identityAnswer gs (S.tapForMana explorers)
    Spec.assertEqWith s "{U}" (poolTypes S.alice after) [ManaType.Colored Color.Blue]
    Spec.assertEqWith s "the Island was untapped" (tapOf island after) (Just TapState.Untapped)
    Spec.assertEqWith s "the Explorers were tapped" (tapOf explorers after) (Just TapState.Tapped)

  -- CR 601.2h: the payer picks which land, out of the tapped lands an opponent
  -- controls alone, and that land's type is the one added.
  Spec.it s "CR 601.2h the land untapped is chosen among Bob's tapped lands, and the Swamp adds {B}" $ do
    (explorers, nth, gs) <- board [("Island", S.bob, True), ("Swamp", S.bob, True), ("Forest", S.bob, False), ("Plains", S.alice, True)]
    let (island, swamp) = (nth 0, nth 1)
        ((_, after), asked) = State.runState (Engine.runGame (untapping swamp) gs (S.tapForMana explorers)) []
    Spec.assertEqWith s "asked to untap one of the two" asked [(Text.pack "ChooseUntaps", List.sort [island, swamp])]
    Spec.assertEqWith s "{B}" (poolTypes S.alice after) [ManaType.Colored Color.Black]
    Spec.assertEqWith s "the Swamp was untapped" (tapOf swamp after) (Just TapState.Untapped)
    Spec.assertEqWith s "and the Island was not" (tapOf island after) (Just TapState.Tapped)

sacrificing :: ObjectId.ObjectId -> Prompt.Prompt r -> r
sacrificing victim p = case p of
  Prompt.ChooseSacrifices _ _ _ candidates _ _ -> Set.filter (== victim) (Set.fromList candidates)
  _ -> S.identityAnswer p

-- CR 118.3's "fully" over untapped-ness -- the resource CR 601.2f's "tapping
-- permanents" spends, and neither an object leaving a zone nor life nor a
-- counter. Heritage Druid ({G} Creature -- Elf Druid, Oracle text checked
-- against Scryfall: "Tap three untapped Elves you control: Add {G}{G}{G}.") is
-- the pool's first repeatable mana ability whose cost taps OTHER permanents: no
-- {T} on the Druid for CR 107.5 to bar a second activation, so nine untapped
-- Elves are three activations and nine mana. `uncountedCeiling` capped the
-- component at 1, so nine Elves supplied three mana and a cast two further
-- activations could have paid for was never offered; see #2173.
--
-- Glistener Elf is the fuel throughout and makes no mana, so every mana on these
-- boards comes through the Druid and no count below can be met any other way.
-- The Druid is itself an untapped Elf, so it is one of the nine and may be one
-- of the three its own cost taps.
heritageDruidSpec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
heritageDruidSpec s registry = Spec.describe s "Heritage Druid" $ do
  -- ONE board for both halves, so what separates {9} from {10} is only how many
  -- activations the supply model counted: three, and not one and not two.
  Spec.it s "CR 118.3 nine untapped Elves supply nine mana" $ do
    board <- heritageDruidBoard s registry 9
    let pays n = Mana.canPay Cost.manaActivations S.alice (ManaCost.MkManaCost [ManaSymbol.Generic n]) board
    Spec.assertBool s (pays 9) "three activations pay {9}"
    Spec.assertBool s (not (pays 10)) "and three is all nine Elves buy, so not {10}"

  -- The DIVISION rather than the pool's size: six Elves are two activations, not
  -- the six a ceiling reading the pool itself would have counted.
  Spec.it s "CR 118.3 six untapped Elves are two activations" $ do
    board <- heritageDruidBoard s registry 6
    let pays n = Mana.canPay Cost.manaActivations S.alice (ManaCost.MkManaCost [ManaSymbol.Generic n]) board
    Spec.assertBool s (pays 6) "{6} is what two activations add"
    Spec.assertBool s (not (pays 7)) "and two thirds of six leave no third activation, so not {7}"

-- Alice's Heritage Druid and as many Glistener Elves as make `elves` untapped
-- Elves in all, the Druid counted among them, and nothing else on the board.
heritageDruidBoard :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> Int -> m GameState.GameState
heritageDruidBoard s registry elves = do
  druid <- S.printingOf s registry "Heritage Druid"
  elf <- S.printingOf s registry "Glistener Elf"
  pure (alicePermanents (druid : replicate (elves - 1) elf))

-- CR 118.3's "fully" over CR 107.14's energy, the resource a player holds rather
-- than a permanent. Synthetic Dynamo Conduit ({2} Artifact, "Pay {E}: Add one
-- mana of any color.") is the pool's first mana ability whose cost spends energy
-- and nothing CR 107.5 bars repeating: Scryfall `o:"{E}" o:/: add/`, 2026-09-30,
-- every "Pay {E}: Add" printing also charges {T}. Three energy is three
-- activations and three mana, and two Conduits share the three rather than each
-- taking them.
--
-- Nothing else on these boards makes mana, so every count below comes through
-- a Conduit.
dynamoConduitSpec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
dynamoConduitSpec s registry = Spec.describe s "Synthetic Dynamo Conduit" $ do
  Spec.it s "CR 107.14 three energy supply three mana" $ do
    board <- dynamoConduitBoard s registry 1 3
    let pays n = Mana.canPay Cost.manaActivations S.alice (ManaCost.MkManaCost [ManaSymbol.Generic n]) board
    Spec.assertBool s (pays 3) "three activations pay {3}"
    Spec.assertBool s (not (pays 4)) "and three energy buy no fourth, so not {4}"

  -- The JOINT count (Mana.payableResolutionsGiven): each Conduit asked alone
  -- answers three, and the board has three energy between them.
  Spec.it s "CR 107.14 two Conduits share one count of energy" $ do
    board <- dynamoConduitBoard s registry 2 3
    let pays n = Mana.canPay Cost.manaActivations S.alice (ManaCost.MkManaCost [ManaSymbol.Generic n]) board
    Spec.assertBool s (pays 3) "the three energy pay {3} across the pair"
    Spec.assertBool s (not (pays 4)) "and not {4}: the second Conduit spends the same counters"

  -- The gameplay-level proof (design.md section 4). Crucible of Worlds is {3},
  -- all generic, and targets nothing, so the cast turns on the one Conduit being
  -- activated three times. The boards differ in the energy alone.
  Spec.it s "CR 605.3a Crucible of Worlds is cast off three activations of one Conduit" $ do
    crucible <- S.printingOf s registry "Crucible of Worlds"
    three <- dynamoConduitBoard s registry 1 3
    two <- dynamoConduitBoard s registry 1 2
    let resolved = castFrom S.identityAnswer three crucible
        short = castFrom S.identityAnswer two crucible
        countOf = S.countOnBattlefieldByName (CardName.MkCardName (Text.pack "Crucible of Worlds")) S.alice
    Spec.assertEqWith s "the Crucible resolved" (countOf resolved) 1
    Spec.assertEqWith s "with two energy there is no {3} and the cast fails" (countOf short) 0
    Spec.assertEqWith s "CR 107.14 all three energy paid for it" (S.playerCounterOf PlayerCounterKind.Energy S.alice resolved) 0
    Spec.assertEqWith s "and the failed cast spent none of the short board's" (S.playerCounterOf PlayerCounterKind.Energy S.alice short) 2

-- Alice with `conduits` Synthetic Dynamo Conduits, `energy` energy counters and
-- nothing else.
dynamoConduitBoard :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> Int -> Natural.Natural -> m GameState.GameState
dynamoConduitBoard s registry conduits energy = do
  conduit <- S.printingOf s registry "Synthetic Dynamo Conduit"
  pure (S.addPlayerCounter PlayerCounterKind.Energy energy S.alice (alicePermanents (replicate conduits conduit)))

-- CR 118.3's "fully" over CR 701.68a's blight, which spends nothing that runs
-- out: the creature blighted stays on the battlefield through CR 601.2g's mana
-- window, since CR 704.3 checks no state-based action there, and is blighted
-- again. Synthetic Withering Font ({2} Artifact, "Blight 1, Pay 1 life: Add
-- {C}.") is the pool's first mana ability whose cost blights and that nothing
-- caps at one activation: MTGJSON 2026-08-23 and Scryfall
-- `o:/blight [0-9X][^.]*: add/ include:extras`, 2026-09-30, no printing. The
-- life is the bound, so the boards differ in life alone.
--
-- The gameplay-level proof (design.md section 4). Crucible of Worlds is {3},
-- all generic, and targets nothing, so the cast turns on the Font being
-- activated three times, blighting the one Goblin Piker (2/1) each time.
witheringFontSpec :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> n ()
witheringFontSpec s registry =
  Spec.describe s "Synthetic Withering Font"
    . Spec.it s "CR 605.3a Crucible of Worlds is cast off three blights of one creature"
    $ do
      crucible <- S.printingOf s registry "Crucible of Worlds"
      (pikerId, board) <- witheringFontBoard s registry
      let resolved = castFrom S.identityAnswer (atLife 4 board) crucible
          short = castFrom S.identityAnswer (atLife 2 board) crucible
          countOf = S.countOnBattlefieldByName (CardName.MkCardName (Text.pack "Crucible of Worlds")) S.alice
      Spec.assertEqWith s "the Crucible resolved" (countOf resolved) 1
      Spec.assertEqWith s "with two life there is no {3} and the cast fails" (countOf short) 0
      Spec.assertEqWith s "CR 701.68a the one Piker was blighted three times" (S.counterOf CounterKind.MinusOneMinusOne pikerId resolved) 3
      Spec.assertEqWith s "and CR 119.4 three life paid for it" (S.lifeOf S.alice resolved) (Just 1)

-- Alice's Synthetic Withering Font and one Goblin Piker, whose id is answered.
witheringFontBoard :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> m (ObjectId.ObjectId, GameState.GameState)
witheringFontBoard s registry = do
  font <- S.printingOf s registry "Synthetic Withering Font"
  piker <- S.printingOf s registry "Goblin Piker"
  let (pikerId, withPiker) = S.addPermanent piker S.alice (Setup.emptyGame S.bothPlayers)
  pure (pikerId, snd (S.addPermanent font S.alice withPiker))

-- A cost tapping creatures for a TOTAL POWER, a threshold on an aggregate rather
-- than a count. Synthetic Muster Dynamo ({2} Artifact, "Tap any number of
-- untapped creatures you control with total power 3 or greater: Add {C}.") is
-- the pool's first such mana ability that nothing caps at one activation:
-- MTGJSON 2026-08-23 and Scryfall `o:/total power [0-9] or (greater|more): add/
-- include:extras`, 2026-09-30, no printing. Glistener Elf (1/1) and Goblin
-- Piker (2/1) are the fuel and make no mana.
musterDynamoSpec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
musterDynamoSpec s registry = Spec.describe s "Synthetic Muster Dynamo" $ do
  -- Two Pikers and four Elves total 8, and 2 + 1 is the fewest reaching 3. So
  -- two activations, not the three a division of the six by that fewest counts:
  -- the third would need two Elves, and 1 + 1 is short.
  Spec.it s "CR 118.3 two Pikers and four Elves are two activations" $ do
    board <- musterDynamoBoard s registry [("Goblin Piker", 2), ("Glistener Elf", 4)]
    let pays n = Mana.canPay Cost.manaActivations S.alice (ManaCost.MkManaCost [ManaSymbol.Generic n]) board
    Spec.assertBool s (pays 2) "two activations pay {2}"
    Spec.assertBool s (not (pays 3)) "and the Elves left over total 2, so not {3}"

  -- The gameplay-level proof (design.md section 4). Sapphire Medallion is {2},
  -- all generic, and targets nothing, so the cast turns on the Dynamo being
  -- activated twice. The boards differ in one Elf.
  Spec.it s "CR 605.3a Sapphire Medallion is cast off two activations of one Dynamo" $ do
    medallion <- S.printingOf s registry "Sapphire Medallion"
    six <- musterDynamoBoard s registry [("Glistener Elf", 6)]
    five <- musterDynamoBoard s registry [("Glistener Elf", 5)]
    let resolved = castFrom tapFirstElves six medallion
        short = castFrom tapFirstElves five medallion
        countOf = S.countOnBattlefieldByName (CardName.MkCardName (Text.pack "Sapphire Medallion")) S.alice
    Spec.assertEqWith s "the Medallion resolved" (countOf resolved) 1
    Spec.assertEqWith s "with five Elves there is no second activation and the cast fails" (countOf short) 0
    Spec.assertEqWith s "CR 601.2h all six Elves paid for it" (S.tappedCount S.alice resolved) 6
    Spec.assertEqWith s "and CR 601.2h left the short board's Elves untapped" (S.tappedCount S.alice short) 0

-- The first `threshold` Elves offered, each of power 1, where the default answer
-- taps every candidate and would spend all six on one activation. Test-local:
-- the harness has no vocabulary for ChooseForTotalPower.
tapFirstElves :: Prompt.Prompt r -> r
tapFirstElves p = case p of
  Prompt.ChooseForTotalPower _ _ _ _ candidates threshold -> Set.fromList (fmap fst (List.genericTake threshold candidates))
  _ -> S.identityAnswer p

-- Alice's Synthetic Muster Dynamo and, for each name, that many of the card.
musterDynamoBoard :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> [(String, Int)] -> m GameState.GameState
musterDynamoBoard s registry fuel = do
  dynamo <- S.printingOf s registry "Synthetic Muster Dynamo"
  creatures <- traverse (\(name, n) -> fmap (replicate n) (S.printingOf s registry name)) fuel
  pure (alicePermanents (dynamo : Foldable.concat creatures))

-- The half #1128 gave up: WHICH mana each of a repeatable source's activations
-- makes. Phyrexian Altar ({3} Artifact, "Sacrifice a creature: Add one mana of
-- any color") is the pool's first mana ability that is both repeatable and offers
-- a choice, so two creatures buy two mana of any two colours -- where one option
-- per yield offered "n of one colour" and read {R}{G} as unpayable (#1131).
--
-- Goblin Piker is the victim throughout and makes no mana, so every mana on these
-- boards comes through the Altar.
phyrexianAltarSpec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
phyrexianAltarSpec s registry = Spec.describe s "Phyrexian Altar" $ do
  -- ONE board for all three, so what separates {R}{R} from {R}{G} is only whether
  -- the two activations could pick different colours -- not how many there are.
  Spec.it s "CR 118.3 two activations of one Altar make two different colors" $ do
    board <- phyrexianAltarBoard s registry 2
    Spec.assertBool s (paysColors [Color.Red, Color.Red] board) "two of one colour, which never wanted a mix"
    Spec.assertBool s (paysColors [Color.Red, Color.Green] board) "and one of each, which does"
    Spec.assertBool s (not (paysColors [Color.Red, Color.Green, Color.Blue] board)) "and there is no third creature, so not three"

  Spec.it s "CR 118.3 a third creature buys a third color" $ do
    board <- phyrexianAltarBoard s registry 3
    Spec.assertBool s (paysColors [Color.Red, Color.Green, Color.Blue] board) "three activations, three colours"
    Spec.assertBool s (not (paysColors [Color.Red, Color.Green, Color.Blue, Color.White] board)) "and not a fourth"

  Spec.it s "CR 118.3 one creature is one mana of one color" $ do
    board <- phyrexianAltarBoard s registry 1
    Spec.assertBool s (paysColors [Color.Red] board) "the one activation's colour is the player's"
    Spec.assertBool s (not (paysColors [Color.Red, Color.Green] board)) "and one activation is one mana"

-- Alice's Phyrexian Altar and `victims` Goblin Pikers.
phyrexianAltarBoard :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> Int -> m GameState.GameState
phyrexianAltarBoard s registry victims = do
  altar <- S.printingOf s registry "Phyrexian Altar"
  piker <- S.printingOf s registry "Goblin Piker"
  pure (Foldable.foldr (\p gs -> snd (S.addPermanent p S.alice gs)) (Setup.emptyGame S.bothPlayers) (altar : replicate victims piker))

-- Whether alice could pay one mana of each of these colors off this board.
paysColors :: [Color.Color] -> GameState.GameState -> Bool
paysColors colors =
  Mana.canPay Cost.manaActivations S.alice (ManaCost.MkManaCost (fmap (ManaSymbol.OfType . ManaType.Colored) colors))

-- CR 601.2g before CR 601.2h, on a mana ability whose activation cost holds
-- MANA: Transmogrant Altar, "{B}, {T}, Sacrifice a creature: Add
-- {C}{C}{C}" ({3} Artifact). CR 602.2b routes an activation cost through rule
-- 601.2b-i, so the mana window opens BEFORE the cost is paid, and the creature
-- the cost eats is still there to be tapped for mana first.
--
-- The board is what makes the two orders differ, and it is built to leave no
-- other way through: Birds of Paradise is at once the only source of the {B} and
-- the only legal sacrifice, and alice controls no land. A Swamp, a second Birds
-- or a second creature would let BOTH orders succeed and prove nothing.
transmograntAltarSpec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
transmograntAltarSpec s registry = Spec.describe s "Transmogrant Altar" $ do
  -- CR 605.3a's in-payment window: a mana ability whose OWN cost holds mana may
  -- be activated inside it. Chromatic Star ("{1}, {T}, Sacrifice this artifact:
  -- Add one mana of any color") is that ability, the Plains pays its {1}, and the
  -- colour it mints is the Altar's {B}. The pool half is the scenario
  -- `data/scenarios/mana/cr-605-3a-a-mana-ability-whose-cost-holds-mana-may-be-activated-inside-the-windo.json`;
  -- what stays here is the window's candidate list, which no check kind reads.
  --
  -- CR 605.3c is what bounds it: the Altar's mana ability is mid-activation, so
  -- its own window and every window nested inside it are closed to that ability
  -- -- and it is the Altar's only one, so to the Altar.
  Spec.it s "CR 605.3a the Altar's window offers the Star, and the Star's own window then offers the Plains" $ do
    altar <- S.printingOf s registry "Transmogrant Altar"
    star <- S.printingOf s registry "Chromatic Star"
    piker <- S.printingOf s registry "Goblin Piker"
    plains <- S.printingOf s registry "Plains"
    let (altarId, g1) = S.addPermanent altar S.alice (Setup.emptyGame S.bothPlayers)
        (starId, g2) = S.addPermanent star S.alice g1
        (_, g3) = S.addPermanent piker S.alice g2
        (plainsId, g4) = S.addPermanent plains S.alice g3
        (_, g5) = S.addLibraryCard piker S.alice g4
        board =
          g5
            { GameState.turn =
                (GameState.turn g5)
                  { TurnRegisters.phase = Phase.PrecombatMain,
                    TurnRegisters.remaining = Seq.empty
                  }
            }
        asked = snd (State.execState (Engine.runGame (recordsSources altarId starId) board Engine.priorityLoop) (0 :: Int, []))
    Spec.assertEqWith s "CR 605.3a the Altar's window offers the Star, and the Star's own window then offers the Plains" asked [[starId, plainsId], [plainsId]]

  -- The window's own candidate list where nothing nested is on offer. CR 605.3c
  -- is the whole of the narrowing now: the Birds is mana-free and the Altar's
  -- only mana ability is mid-activation, so the Birds is the only candidate.
  -- Recorded rather than inferred, since the pool is the same whichever source
  -- the answerer would have declined. Not a scenario: a prompt's candidates
  -- cannot be asserted once its action's own `mana` answers it, and without
  -- `mana` the prompt has no scenario answer.
  Spec.it s "CR 605.3a the Altar's own window offers the Birds and not the Altar" $ do
    altar <- S.printingOf s registry "Transmogrant Altar"
    birds <- S.printingOf s registry "Birds of Paradise"
    let (altarId, g1) = S.addPermanent altar S.alice (Setup.emptyGame S.bothPlayers)
        (birdsId, g2) = S.addPermanent birds S.alice g1
        board =
          g2
            { GameState.turn =
                (GameState.turn g2)
                  { TurnRegisters.phase = Phase.PrecombatMain,
                    TurnRegisters.remaining = Seq.empty
                  }
            }
        asked = snd (State.execState (Engine.runGame (recordsSources altarId birdsId) board Engine.priorityLoop) (0 :: Int, []))
    Spec.assertEqWith s "one window, and the Birds is the only source its {B} may come from" asked [[birdsId]]

-- The board Parun.Benchmark's payable group times: every shape that keeps a source
-- plural in payableResolutions' search at once. Treasonous Ogre pays life,
-- Springleaf Drum's tap contends with every Llanowar Elves, and Transmogrant
-- Altar and Chromatic Star eat mana. Each assertion sits on a boundary of the
-- relaxation that refuses a cost before the search, so a relaxation tighter
-- than the boards reddens the payable half of a pair.
pluralBoardSpec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
pluralBoardSpec s registry = Spec.describe s "plural sources" $ do
  -- Six red from the Ogres, four green from the Elves, one from the Drum tapping
  -- an Ogre, and the Altar's {C}{C}{C} net of its {B} (CR 602.2b); the Star's
  -- {1} buys back exactly the one mana it makes. The Drum and the Star are the
  -- only blue.
  Spec.it s "CR 118.3 the plural board pays thirteen and two blue, and no more" $ do
    ogre <- S.printingOf s registry "Treasonous Ogre"
    drum <- S.printingOf s registry "Springleaf Drum"
    elves <- S.printingOf s registry "Llanowar Elves"
    altar <- S.printingOf s registry "Transmogrant Altar"
    star <- S.printingOf s registry "Chromatic Star"
    let gs = Foldable.foldl' (\board printing -> snd (S.addPermanent printing S.alice board)) (Setup.emptyGame S.bothPlayers) ([ogre, ogre, drum, altar, star] <> replicate 4 elves)
        pays = (\cost -> Mana.canPay Cost.manaActivations S.alice cost gs) . ManaCost.MkManaCost
        blues n = replicate n (ManaSymbol.OfType (ManaType.Colored Color.Blue))
    Spec.assertBool s (pays [ManaSymbol.Generic 13]) "CR 602.2b a {13}, every source at its best"
    Spec.assertBool s (not (pays [ManaSymbol.Generic 14])) "CR 118.3 but not a {14}"
    Spec.assertBool s (pays (blues 2)) "CR 106.1a the Drum and the Star make {U}{U}"
    Spec.assertBool s (not (pays (blues 3))) "CR 118.3 and nothing makes a third {U}"

  -- Parun.Benchmark's drum board: the Drum's tap takes one of the Elves (CR
  -- 118.3), so eight Elves and a Drum make eight mana. The relaxation counts the
  -- objects the claims contend for, so the {9} is refused before the walk; on
  -- twenty Elves that walk is 2^21 boards, which this would not outlive. A
  -- payable {20} or {30} walks until a board pays: the most activations first
  -- (Parun.Engine.Mana.sourceOptions), each board asked as a matching
  -- (Parun.Engine.Claim.countable) rather than over every subset; see #6413.
  Spec.it s "CR 118.3 a Springleaf Drum beside Llanowar Elves taps one of them" $ do
    drum <- S.printingOf s registry "Springleaf Drum"
    elves <- S.printingOf s registry "Llanowar Elves"
    let boardOf n = Foldable.foldl' (\board printing -> snd (S.addPermanent printing S.alice board)) (Setup.emptyGame S.bothPlayers) (drum : replicate n elves)
        pays n = Mana.canPay Cost.manaActivations S.alice (ManaCost.MkManaCost [ManaSymbol.Generic n])
    Spec.assertBool s (pays 8 (boardOf 8)) "eight Elves, or seven and the Drum, make {8}"
    Spec.assertBool s (not (pays 9 (boardOf 8))) "CR 118.3 but not a {9}"
    Spec.assertBool s (not (pays 21 (boardOf 20))) "nor twenty Elves a {21}"
    Spec.assertBool s (pays 20 (boardOf 20)) "while twenty Elves make {20}"
    Spec.assertBool s (pays 30 (boardOf 30)) "and thirty a {30}, each board a matching rather than 2^31 subsets"

  -- A Mountain buys one Rakdos Signet's {1} and each Signet's {R} the next's
  -- (CR 605.3c orders them), so forty Signets chain to forty {B} and an {R}.
  -- Without the Mountain no Signet's {1} is ever paid, which only the walk
  -- finds: interchangeable Signets are one class and one ordering, 41 boards
  -- rather than 2^40 times their 40! orderings, each a matching; see #9226.
  Spec.it s "CR 602.2b a Mountain and forty Rakdos Signets chain to forty {B}" $ do
    mountain <- S.printingOf s registry "Mountain"
    signet <- S.printingOf s registry "Rakdos Signet"
    let boardOf lands = Foldable.foldl' (\board printing -> snd (S.addPermanent printing S.alice board)) (Setup.emptyGame S.bothPlayers) (replicate lands mountain <> replicate 40 signet)
        pays lands blacks reds = Mana.canPay Cost.manaActivations S.alice (ManaCost.MkManaCost (replicate blacks (ManaSymbol.OfType (ManaType.Colored Color.Black)) <> replicate reds (ManaSymbol.OfType (ManaType.Colored Color.Red)))) (boardOf lands)
    Spec.assertBool s (pays 1 40 1) "CR 605.3c forty Signets in turn make forty {B} and an {R}"
    Spec.assertBool s (not (pays 1 41 0)) "CR 118.3 but not a forty-first {B}"
    Spec.assertBool s (not (pays 1 40 2)) "CR 118.3 nor a second {R}"
    Spec.assertBool s (not (pays 0 1 0)) "CR 602.2b and forty Signets alone make nothing"

-- Parun.Engine.Claim's matching on its own, on the shape the Drum board takes:
-- pools that meet, where the entry asked first takes an object a later one
-- needs, so only an augmenting path finds the assignment; see #6413.
claimMatchingSpec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
claimMatchingSpec s = Spec.describe s "claim matching" $ do
  let claimOf count oids = Claim.Type.MkClaim {Claim.Type.axis = ClaimAxis.Tapping, Claim.Type.pool = Set.fromList (fmap ObjectId.MkObjectId oids), Claim.Type.count = count, Claim.Type.selection = Nothing}
  Spec.it s "CR 118.3 a claim gives back the object a narrower one needs" $ do
    Spec.assertBool s (Claim.satisfiable [claimOf 1 [1, 2], claimOf 1 [1, 3], claimOf 1 [3]]) "the three take 2, 1 and 3"
    Spec.assertBool s (not (Claim.satisfiable [claimOf 1 [1, 2], claimOf 1 [1, 3], claimOf 2 [3]])) "but three objects cannot meet four"
  Spec.it s "CR 118.3 claims repeat as often as their tightest subset allows" $ do
    Spec.assertEqWith s "four objects meet the pair twice" (Claim.repeats [claimOf 1 [1, 2, 3, 4], claimOf 1 [1, 2]]) 2
    Spec.assertEqWith s "and a fifth does not free the narrower one" (Claim.repeats [claimOf 1 [1, 2, 3, 4, 5], claimOf 1 [1, 2]]) 2
    Spec.assertEqWith s "nothing claimed is limited elsewhere" (Claim.repeats [claimOf 0 [1]]) 1

-- Parun.Engine.Mana.freed on its own: what a land's mana triggers make between
-- them, as what each way fixes and how much of it is free. No printed board was
-- found where some runs have a free part and others none, as in the last case.
freedSpec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
freedSpec s = Spec.describe s "runs freed" $ do
  let runs each = Set.fromList (fmap List.sort each)
      colors = "bgruw"
      anyColor = Set.fromList colors
  Spec.it s "CR 106.1a two of any one color beside one of any is free in one" $ do
    Spec.assertEqWith s "a pair each, and one more" (Mana.freed (runs ((\x y -> [x, x, y]) <$> colors <*> colors))) (fmap (\x -> ([x, x], anyColor, 1)) colors)
  Spec.it s "CR 106.1a what every run holds stays fixed" $ do
    Spec.assertEqWith s "two green beside two of any" (Mana.freed (runs ((\x y -> ['g', 'g', x, y]) <$> colors <*> colors))) [("gg", anyColor, 2)]
  Spec.it s "CR 106.1a a run no free one reaches leaves none free" $ do
    Spec.assertEqWith s "each its own" (Mana.freed (runs ["rr", "rg", "ru", "gg"])) (fmap (\run -> (run, Set.fromList "rgu", 0)) ["gg", "gr", "rr", "ru"])

-- Mana.canPayCommittingGiven answers a cost demanding no mana ({T}, {0}) by the
-- board activating nothing, without payableResolutionsGiven's walk. The plural
-- board puts every kind of option beside it -- life (Treasonous Ogre),
-- a contending tap (Springleaf Drum), eaten mana (Transmogrant Altar, Chromatic
-- Star) -- and each case pins the shortcut to the walk's answer, on both sides
-- of every guard it keeps: CR 119.4's life, CR 107.14's energy and CR 118.3's
-- claims.
demandsNoManaSpec :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> n ()
demandsNoManaSpec s registry = Spec.describe s "a cost demanding no mana" $ do
  Spec.it s "CR 118.3 the board activating nothing answers what the walk answers" $ do
    ogre <- S.printingOf s registry "Treasonous Ogre"
    drum <- S.printingOf s registry "Springleaf Drum"
    elves <- S.printingOf s registry "Llanowar Elves"
    altar <- S.printingOf s registry "Transmogrant Altar"
    star <- S.printingOf s registry "Chromatic Star"
    let (elfId, g1) = S.addPermanent elves S.alice (Setup.emptyGame S.bothPlayers)
        gs = Foldable.foldl' (\board printing -> snd (S.addPermanent printing S.alice board)) g1 ([ogre, ogre, drum, altar, star] <> replicate 3 elves)
        pcs = Projection.projectAll gs
        sources = Mana.supplySourcesGiven Cost.manaActivations (Projection.controlGrants gs) pcs (Projection.projectOffBoard gs) S.alice gs
        clauses = Mana.costClausesFor ManaSpending.AsProduced (Mana.sourceClauses sources) S.alice (PaymentSubject.ForNeither Nothing ManaNarrowing.none) gs
        tapping = Claim.Type.MkClaim {Claim.Type.axis = ClaimAxis.Tapping, Claim.Type.pool = Set.singleton elfId, Claim.Type.count = 1, Claim.Type.selection = Nothing}
        ask life energy claims symbols =
          let cost = ManaCost.MkManaCost symbols
           in ( Mana.canPayCommittingGiven (PaymentSubject.ForNeither Nothing ManaNarrowing.none) ManaSpending.AsProduced clauses sources pcs S.alice life energy [] claims cost gs,
                not (Foldable.null (Mana.payableResolutionsGiven (PaymentSubject.ForNeither Nothing ManaNarrowing.none) ManaSpending.AsProduced clauses sources pcs S.alice life energy [] claims cost gs))
              )
    Spec.assertBool s (not (Foldable.null (Mana.sourceIds sources))) "the board offers sources for the walk to take"
    Spec.assertEqWith s "nothing committed pays" (ask 0 0 [] []) (True, True)
    Spec.assertEqWith s "and so does a {0}" (ask 0 0 [] [ManaSymbol.Generic 0]) (True, True)
    Spec.assertEqWith s "CR 119.4 twenty life pays at twenty" (ask 20 0 [] []) (True, True)
    Spec.assertEqWith s "CR 119.4 but not twenty-one" (ask 21 0 [] []) (False, False)
    Spec.assertEqWith s "CR 107.14 no energy pays none" (ask 0 1 [] []) (False, False)
    Spec.assertEqWith s "CR 118.3 one Elf taps once" (ask 0 0 [tapping] []) (True, True)
    Spec.assertEqWith s "CR 118.3 but not twice" (ask 0 0 [tapping, tapping] []) (False, False)

-- Mana.canPayCommittingGiven asks Mana.plainPayable before the walk: the pool
-- and the plain sources alone, every other group taken no times. Each case
-- pins the shortcut beside the walk's answer: where the shortcut says yes the
-- walk must too, and where it says no the walk still answers, out of
-- Springleaf Drum's tap of a creature or Treasonous Ogre's life.
plainSourcesSpec :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> n ()
plainSourcesSpec s registry = Spec.describe s "plain sources" $ do
  Spec.it s "CR 118.3 the plain sources alone answer no more than the walk" $ do
    mountain <- S.printingOf s registry "Mountain"
    forest <- S.printingOf s registry "Forest"
    birds <- S.printingOf s registry "Birds of Paradise"
    solRing <- S.printingOf s registry "Sol Ring"
    elves <- S.printingOf s registry "Llanowar Elves"
    drum <- S.printingOf s registry "Springleaf Drum"
    ogre <- S.printingOf s registry "Treasonous Ogre"
    let g0 = Setup.emptyGame S.bothPlayers
        (mountainId, g1) = S.addPermanent mountain S.alice g0
        (forestId, g2) = S.addPermanent forest S.alice g1
        (birdsId, g3) = S.addPermanent birds S.alice g2
        (solRingId, g4) = S.addPermanent solRing S.alice g3
        (elfId, g5) = S.addPermanent elves S.alice g4
        (drumId, g6) = S.addPermanent drum S.alice g5
        (ogreId, gs) = S.addPermanent ogre S.alice g6
        pcs = Projection.projectAll gs
        sources = Mana.supplySourcesGiven Cost.manaActivations (Projection.controlGrants gs) pcs (Projection.projectOffBoard gs) S.alice gs
        clauses = Mana.costClausesFor ManaSpending.AsProduced (Mana.sourceClauses sources) S.alice (PaymentSubject.ForNeither Nothing ManaNarrowing.none) gs
        tapping oid = Claim.Type.MkClaim {Claim.Type.axis = ClaimAxis.Tapping, Claim.Type.pool = Set.singleton oid, Claim.Type.count = 1, Claim.Type.selection = Nothing}
        ask life energy claims symbols =
          let cost = ManaCost.MkManaCost symbols
           in ( Mana.plainPayable (PaymentSubject.ForNeither Nothing ManaNarrowing.none) clauses sources S.alice life energy [] claims cost (Mana.resolutions ManaSpending.AsProduced cost) gs,
                not (Foldable.null (Mana.payableResolutionsGiven (PaymentSubject.ForNeither Nothing ManaNarrowing.none) ManaSpending.AsProduced clauses sources pcs S.alice life energy [] claims cost gs))
              )
        red = ManaSymbol.OfType (ManaType.Colored Color.Red)
        green = ManaSymbol.OfType (ManaType.Colored Color.Green)
        black = ManaSymbol.OfType (ManaType.Colored Color.Black)
    Spec.assertEqWith s "lands, mana creatures and Sol Ring are plain; the Drum and the Ogre are not" (Map.keysSet (Mana.sourcePlain sources)) (Set.fromList [mountainId, forestId, birdsId, solRingId, elfId])
    Spec.assertBool s (Foldable.all (\x -> Foldable.elem x (Mana.sourceIds sources)) [drumId, ogreId]) "the Drum and the Ogre are still sources for the walk"
    Spec.assertEqWith s "a red pays" (ask 0 0 [] [red]) (True, True)
    Spec.assertEqWith s "the Birds make the black beside the Forest's green" (ask 0 0 [] [green, black]) (True, True)
    Spec.assertEqWith s "a second black takes the Drum, which is the walk's" (ask 0 0 [] [black, black]) (False, True)
    Spec.assertEqWith s "Sol Ring's two count toward six" (ask 0 0 [] [ManaSymbol.Generic 6]) (True, True)
    Spec.assertEqWith s "a seventh takes the Ogre's life, which is the walk's" (ask 0 0 [] [ManaSymbol.Generic 7]) (False, True)
    Spec.assertEqWith s "CR 118.3 the cost tapping the Mountain leaves the Birds' red" (ask 0 0 [tapping mountainId] [red]) (True, True)
    Spec.assertEqWith s "CR 118.3 tapping the Birds too leaves the Ogre's red to the walk" (ask 0 0 [tapping mountainId, tapping birdsId] [red]) (False, True)
    Spec.assertEqWith s "CR 118.3 a claim no assignment meets pays nothing" (ask 0 0 [tapping mountainId, tapping mountainId] [red]) (False, False)
    Spec.assertEqWith s "CR 119.4 twenty life committed still pays" (ask 20 0 [] [red]) (True, True)
    Spec.assertEqWith s "CR 119.4 but not twenty-one" (ask 21 0 [] [red]) (False, False)
    Spec.assertEqWith s "CR 107.14 no energy pays none" (ask 0 1 [] [red]) (False, False)

-- Mana.canPayCommittingGiven asks Mana.ceilingAdmits before the walk: Hall's
-- condition against the pool and every group at its ceiling, the life each pays
-- and the type of what it eats dropped. Each case pins it beside the walk's
-- answer: where the ceiling says no the walk must too. Transmogrant Altar eats a
-- {B} for its {C}{C}{C}, which the ceiling counts as any one mana.
manaCeilingSpec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
manaCeilingSpec s registry = Spec.describe s "mana ceiling" $ do
  Spec.it s "#6552 CR 118.3 a cost the ceiling refuses the walk refuses too" $ do
    mountain <- S.printingOf s registry "Mountain"
    birds <- S.printingOf s registry "Birds of Paradise"
    drum <- S.printingOf s registry "Springleaf Drum"
    ogre <- S.printingOf s registry "Treasonous Ogre"
    altar <- S.printingOf s registry "Transmogrant Altar"
    piker <- S.printingOf s registry "Goblin Piker"
    cube <- S.printingOf s registry "Doubling Cube"
    let place printings gs = Foldable.foldl' (\g p -> snd (S.addPermanent p S.alice g)) gs printings
        board extra = place ([mountain, birds, drum, ogre, altar, piker] <> extra) (Setup.emptyGame S.bothPlayers)
        sweep gs = Mana.supplySourcesGiven Cost.manaActivations (Projection.controlGrants gs) (Projection.projectAll gs) (Projection.projectOffBoard gs) S.alice gs
        gs0 = board []
        ask = askCeiling gs0
        blue = ManaSymbol.OfType (ManaType.Colored Color.Blue)
        colorless = ManaSymbol.OfType ManaType.Colorless
        generics = fmap (\n -> (n, ask [ManaSymbol.Generic n])) [0 .. 20]
    Spec.assertBool s (Maybe.isJust (Mana.sourceCeiling (sweep gs0))) "the board has a ceiling"
    Spec.assertEqWith s "the Birds and the Drum make two blue" (ask [blue, blue]) (True, True)
    Spec.assertEqWith s "but not three" (ask [blue, blue, blue]) (False, False)
    Spec.assertEqWith s "the Altar's three colorless take its {B}, which the walk finds" (ask [colorless, colorless, colorless]) (True, True)
    Spec.assertEqWith s "and no source makes a fourth" (ask [colorless, colorless, colorless, colorless]) (False, False)
    Spec.assertEqWith
      s
      "no generic cost the ceiling refuses is one the walk pays"
      ( do
          (n, (False, True)) <- generics
          pure n
      )
      []
    Spec.assertBool s (Foldable.any (\(_, answer) -> answer == (False, False)) generics) "the ceiling refuses some generic cost"
    Spec.assertEqWith s "and it leaves to the walk two blue beside the Altar's three colorless, whose {B} one of them was" (ask [blue, blue, colorless, colorless, colorless]) (True, False)
    Spec.assertBool s (Maybe.isJust (Mana.sourceCeiling (sweep (board [cube])))) "Doubling Cube leaves the board a ceiling"
  -- Seven Mountains make seven red, or four doubled to eight under Doubling
  -- Cube's {3}: the doubling exceeds every group's ceiling, and still makes
  -- only red.
  Spec.it s "#6563 CR 701.10f a doubling bounds the types of mana, not the amount" $ do
    mountain <- S.printingOf s registry "Mountain"
    cube <- S.printingOf s registry "Doubling Cube"
    let gs = Foldable.foldl' (\g p -> snd (S.addPermanent p S.alice g)) (Setup.emptyGame S.bothPlayers) (cube : replicate 7 mountain)
        ask = askCeiling gs
        red = ManaSymbol.OfType (ManaType.Colored Color.Red)
        blue = ManaSymbol.OfType (ManaType.Colored Color.Blue)
    Spec.assertEqWith s "eight red, which the doubling alone reaches" (ask (replicate 8 red)) (True, True)
    Spec.assertEqWith s "but no blue" (ask [blue]) (False, False)
    Spec.assertEqWith s "no generic cost the ceiling refuses is one the walk pays" (filter (\n -> ask [ManaSymbol.Generic n] == (False, True)) [0 .. 12]) []
  -- One Island and Channel's colorless at 20 life.
  Spec.it s "#6563 CR 116.2c life for mana bounds the types of mana, not the amount" $ do
    island <- S.printingOf s registry "Island"
    let (_, g1) = S.addPermanent island S.alice (Setup.emptyGame S.bothPlayers)
        gs = S.addPlayerEffect Expiry.AtCleanup (AffectedPlayers.Scoped (PlayerScope.Related PlayerRelation.You)) (PlayerEffect.MayPayLifeForMana 1 ManaType.Colorless) S.alice g1
        ask = askCeiling gs
        blue = ManaSymbol.OfType (ManaType.Colored Color.Blue)
    Spec.assertEqWith s "fifteen generic, fourteen of them life" (ask [ManaSymbol.Generic 15]) (True, True)
    Spec.assertEqWith s "one blue" (ask [blue]) (True, True)
    Spec.assertEqWith s "but not two" (ask [blue, blue]) (False, False)
  -- Two Mountains and Wizard's Rockets, whose {X} eats what its X mana of any
  -- colors makes.
  Spec.it s "#6577 CR 601.2b a route announcing an X converts mana, adding none" $ do
    mountain <- S.printingOf s registry "Mountain"
    rockets <- S.printingOf s registry "Wizard's Rockets"
    let gs = Foldable.foldl' (\g p -> snd (S.addPermanent p S.alice g)) (Setup.emptyGame S.bothPlayers) [rockets, mountain, mountain]
        sources = Mana.supplySourcesGiven Cost.manaActivations (Projection.controlGrants gs) (Projection.projectAll gs) (Projection.projectOffBoard gs) S.alice gs
        ask = askCeiling gs
        red = ManaSymbol.OfType (ManaType.Colored Color.Red)
        black = ManaSymbol.OfType (ManaType.Colored Color.Black)
        colorless = ManaSymbol.OfType ManaType.Colorless
    Spec.assertBool s (Maybe.isJust (Mana.sourceCeiling sources)) "the Rockets leave the board a ceiling"
    Spec.assertEqWith s "two black, both Mountains paying the X" (ask [black, black]) (True, True)
    Spec.assertEqWith s "a black beside a red" (ask [black, red]) (True, True)
    Spec.assertEqWith s "but not three black" (ask [black, black, black]) (False, False)
    Spec.assertEqWith s "nor a colorless" (ask [colorless]) (False, False)
    Spec.assertEqWith s "no generic cost the ceiling refuses is one the walk pays" (filter (\n -> ask [ManaSymbol.Generic n] == (False, True)) [0 .. 6]) []
    Spec.assertEqWith s "a third generic is refused" (ask [ManaSymbol.Generic 3]) (False, False)

  -- Nykthos, both altars and three creatures: each altar could take all three,
  -- and Nykthos's {2} is all Black Knight's {B}{B} makes back.
  Spec.it s "#15295 CR 118.3 a creature feeds one altar, and a cost pays for what makes its mana" $ do
    nykthos <- S.printingOf s registry "Nykthos, Shrine to Nyx"
    ashnods <- S.printingOf s registry "Ashnod's Altar"
    phyrexian <- S.printingOf s registry "Phyrexian Altar"
    knight <- S.printingOf s registry "Black Knight"
    memnite <- S.printingOf s registry "Memnite"
    piker <- S.printingOf s registry "Goblin Piker"
    let gs = Foldable.foldl' (\g p -> snd (S.addPermanent p S.alice g)) (Setup.emptyGame S.bothPlayers) [nykthos, ashnods, phyrexian, knight, memnite, piker]
        ask = askCeiling gs
        blue = ManaSymbol.OfType (ManaType.Colored Color.Blue)
    Spec.assertEqWith s "seven generic, two a creature and Nykthos's {C}" (ask [ManaSymbol.Generic 7]) (True, True)
    Spec.assertEqWith s "but not eight" (ask [ManaSymbol.Generic 8]) (False, False)
    Spec.assertEqWith s "three blue, a creature each" (ask (replicate 3 blue)) (True, True)
    Spec.assertEqWith s "but not four" (ask (replicate 4 blue)) (False, False)
    Spec.assertEqWith s "two blue and three generic" (ask [blue, blue, ManaSymbol.Generic 3]) (True, True)
    Spec.assertEqWith s "a fourth generic only the walk refuses" (ask [blue, blue, ManaSymbol.Generic 4]) (True, False)
    Spec.assertEqWith s "no generic cost the ceiling refuses is one the walk pays" (filter (\n -> ask [ManaSymbol.Generic n] == (False, True)) [0 .. 12]) []

-- Mana.ceilingAdmits beside the walk it stands in front of, for alice paying
-- a cost of these symbols on this board.
askCeiling :: GameState.GameState -> [ManaSymbol.ManaSymbol] -> (Bool, Bool)
askCeiling gs symbols =
  let pcs = Projection.projectAll gs
      sources = Mana.supplySourcesGiven Cost.manaActivations (Projection.controlGrants gs) pcs (Projection.projectOffBoard gs) S.alice gs
      clauses = Mana.costClausesFor ManaSpending.AsProduced (Mana.sourceClauses sources) S.alice (PaymentSubject.ForNeither Nothing ManaNarrowing.none) gs
      cost = ManaCost.MkManaCost symbols
   in ( Mana.ceilingAdmits True ManaSpending.AsProduced clauses sources S.alice cost gs,
        not (Foldable.null (Mana.payableResolutionsGiven (PaymentSubject.ForNeither Nothing ManaNarrowing.none) ManaSpending.AsProduced clauses sources pcs S.alice 0 0 [] [] cost gs))
      )

-- Activates the ALTAR and nothing else, pays its {B} off the Birds, and asks the
-- Birds for black. Never the Birds at priority: floating the {B} before the
-- ability is announced would let both payment orders pay out of the pool, which
-- is the collapse this case is built to avoid. Never the Altar's second ability
-- either -- that one makes a token and is no mana ability (CR 605.1a).
takesAltar :: ObjectId.ObjectId -> ObjectId.ObjectId -> Prompt.Prompt r -> r
takesAltar altarId birdsId p = case p of
  Prompt.ChooseAction _ _ actions -> case filter (== Action.Type.ActivateManaAbility altarId) actions of
    h : _ -> h
    [] -> Action.Type.Pass
  Prompt.ChooseManaSource _ _ _ candidates _ -> Just (if Foldable.elem birdsId (NonEmpty.toList candidates) then birdsId else NonEmpty.head candidates)
  Prompt.ChooseExtraManaSource {} -> Nothing
  _ -> prefersColor Color.Black p

-- takesAltar recording every in-payment source prompt, and taking the Altar only
-- until one has been asked: an activation that fails leaves the board as it was
-- and would be offered again forever.
recordsSources :: ObjectId.ObjectId -> ObjectId.ObjectId -> Prompt.Prompt r -> State.State (Int, [[ObjectId.ObjectId]]) r
recordsSources altarId birdsId p = case p of
  Prompt.ChooseAction {} -> do
    (taken, _) <- State.get
    State.modify' (\(n, seen) -> (n + 1, seen))
    pure (if taken == 0 then takesAltar altarId birdsId p else Action.Type.Pass)
  Prompt.ChooseManaSource _ _ _ candidates _ -> do
    State.modify' (\(n, seen) -> (n, seen <> [NonEmpty.toList candidates]))
    pure (takesAltar altarId birdsId p)
  _ -> pure (takesAltar altarId birdsId p)

-- These printings on the battlefield under alice's control, untapped and settled.
alicePermanents :: [Printing.Printing] -> GameState.GameState
alicePermanents = Foldable.foldr (\p gs -> snd (S.addPermanent p S.alice gs)) (Setup.emptyGame S.bothPlayers)

-- S.identityAnswer, recording the candidates of every Prompt.ChooseManaSource --
-- the offers CR 601.2g's window made while the cost was still uncovered. A
-- Prompt.ChooseExtraManaSource is a different question and is not recorded.
recordingManaSources :: Prompt.Prompt r -> State.State [[ObjectId.ObjectId]] r
recordingManaSources p = case p of
  Prompt.ChooseManaSource _ _ _ candidates _ -> do
    State.modify' (<> [NonEmpty.toList candidates])
    pure (Replay.defaultAnswer p)
  _ -> pure (S.identityAnswer p)

-- CR 106.12a's "is tapped for mana" and CR 605.4a's off-stack resolution, on the
-- cheapest printing that needs both: Wild Growth, "{G} Enchantment -- Aura /
-- Enchant land / Whenever enchanted land is tapped for mana, its controller adds
-- an additional {G}".
--
-- The Aura is ALICE's and the land is BOB's, which is the board CR 605.1b's
-- recipient clause needs: "its controller" is the land's controller, and CR
-- 109.5's "you" would answer the Aura's. On one seat the two readings agree and
-- the test would prove nothing.
wildGrowthSpec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
wildGrowthSpec s registry = Spec.describe s "Wild Growth" $ do
  Spec.it s "CR 106.12a tapping the enchanted land adds the Aura's mana to the LAND's controller" $ do
    (aliceForest, bobForest, _, board) <- wildGrowthBoard s registry
    let after = S.runPure S.identityAnswer board (S.tapForMana bobForest)
        -- The same board differing in exactly one thing: which Forest was
        -- tapped. Alice's carries no Aura, so it must add one and only one.
        unenchanted = S.runPure S.identityAnswer board (S.tapForMana aliceForest)
        -- CR 605.4a from the other side: the next time the game settles for
        -- priority it scans the very event this tap recorded, and the ability
        -- must NOT be gathered onto the stack there -- it has already resolved.
        settled = resolveDown (S.runPure S.identityAnswer after Engine.settleForPriority)
    Spec.assertEqWith s "CR 106.12a bob's pool holds the land's {G} and the Aura's additional one" (poolTypes S.bob after) [ManaType.Colored Color.Green, ManaType.Colored Color.Green]
    Spec.assertEqWith s "CR 106.4 alice, who controls the Aura, is given none of it" (poolTypes S.alice after) []
    Spec.assertEqWith s "CR 605.4a and the triggered mana ability never reached the stack" (Foldable.length (TurnRegisters.stack (GameState.turn after))) 0
    Spec.assertEqWith s "CR 605.4a and settling for priority does not place a second copy of it to resolve" (poolTypes S.bob settled) [ManaType.Colored Color.Green, ManaType.Colored Color.Green]
    Spec.assertEqWith s "nor leave anything of it on the stack" (Foldable.length (TurnRegisters.stack (GameState.turn settled))) 0
    Spec.assertEqWith s "the control: the unenchanted Forest on the same board adds one" (poolTypes S.alice unenchanted) [ManaType.Colored Color.Green]
    Spec.assertEqWith s "and bob, whose land was not the one tapped, gets nothing there" (poolTypes S.bob unenchanted) []
  Spec.it s "CR 106.12 a tap that is not for mana leaves the Aura silent" $ do
    (_, bobForest, _, board) <- wildGrowthBoard s registry
    let after = S.runPure S.identityAnswer board (Event.tap TapCause.OtherTap S.bob bobForest >> Engine.settleForPriority)
    Spec.assertEqWith s "CR 106.12 nothing was tapped FOR MANA, so no mana was added" (poolTypes S.bob after) []
    Spec.assertEqWith s "nor did an ordinary triggered ability go on the stack" (Foldable.length (TurnRegisters.stack (GameState.turn after))) 0
    Spec.assertEqWith s "and the land really is tapped, so the boards differ in nothing else" (fmap Object.tapped (Game.lookupObject bobForest after)) (Just TapState.Tapped)

-- Resolve the whole stack down, so a board that placed a triggered mana ability
-- CR 605.4a forbids the stack reads differently from one that placed nothing: a
-- reading taken with the trigger still waiting could not tell them apart at
-- gameplay level.
resolveDown :: GameState.GameState -> GameState.GameState
resolveDown =
  let go n gs =
        if n <= 0 || Foldable.null (TurnRegisters.stack (GameState.turn gs))
          then gs
          else go (n - 1) (S.runPure S.identityAnswer gs Stack.resolveTop)
   in go (8 :: Int)

-- alice and bob hold one Forest each; alice controls a Wild Growth enchanting
-- BOB's. Returns alice's Forest, bob's Forest, the Aura and the board.
wildGrowthBoard :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> m (ObjectId.ObjectId, ObjectId.ObjectId, ObjectId.ObjectId, GameState.GameState)
wildGrowthBoard s registry = do
  forest <- S.printingOf s registry "Forest"
  growth <- S.printingOf s registry "Wild Growth"
  let base = S.landsFor forest S.bob 1 (S.landsInPlay forest 1)
  case (Game.zoneMembers Zone.Battlefield S.alice base, Game.zoneMembers Zone.Battlefield S.bob base) of
    ([aliceForest], [bobForest]) ->
      let (auraId, withAura) = S.addPermanent growth S.alice base
       in -- ToObject and not S.attach's ToCreature: "Enchant land" is a
          -- Pool.Permanents slot narrowed by a Land filter, so a cast would leave
          -- this tag (Parun.Support.attach says so of Convincing Mirage).
          pure (aliceForest, bobForest, auraId, S.attachTo auraId (Recipient.ToObject bobForest) withAura)
    _ -> Spec.assertFailure s "fixture should give each player exactly one Forest" >> pure (S.noSource, S.noSource, S.noSource, base)

-- One ordinary unit of a type, for a pool a fixture floats mana into directly.
unitOf :: ManaType.ManaType -> ManaUnit.ManaUnit
unitOf manaType =
  ManaUnit.MkManaUnit
    { ManaUnit.manaType = manaType,
      ManaUnit.tags = Set.empty,
      ManaUnit.retention = ManaRetention.Ordinary,
      ManaUnit.restrictions = Set.empty,
      ManaUnit.rider = Nothing,
      ManaUnit.spendTrigger = Nothing,
      ManaUnit.sourceChoices = Nothing,
      ManaUnit.sourceLastExiled = Nothing,
      ManaUnit.producer = Nothing,
      ManaUnit.undecided = False
    }

-- CR 605.1b's FIRST alternative, the trigger source the four groups above leave
-- untouched: Tyvar the Bellicose ({2}{B}{G} Legendary Creature -- Elf Warrior,
-- 5/4), whose second ability grants each creature you control "Whenever a mana
-- ability of this creature resolves, put a number of +1/+1 counters on it equal
-- to the amount of mana this creature produced. This ability triggers only once
-- each turn."
--
-- NOT a mana ability, CR 605.5a's third clause: the granted trigger could not
-- produce mana, so it uses the stack like any other -- which is what separates
-- this group from the Wild Growth one, where CR 605.4a keeps the trigger off it.
--
-- FOUR permanents can be tapped for mana on the one board, and each is the
-- others' control: alice's Palladium Myr ("{T}: Add {C}{C}") produces two mana,
-- her Llanowar Elves ("{T}: Add {G}") produces one, her Forest is a mana source
-- that is no creature and so was granted nothing, and bob's Llanowar Elves is
-- the first again under the other seat.
--
-- Tyvar's other ability, CR 508.3c's attack trigger, is Parun.CardTriggerSpec's
-- "Tyvar the Bellicose, attacking".
tyvarSpec :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> n ()
tyvarSpec s registry = Spec.describe s "Tyvar the Bellicose" $ do
  Spec.it s "CR 605.1b a creature's mana ability resolving puts a counter on it per mana it produced" $ do
    (myr, elves, forest, theirElves, board) <- tyvarBoard s registry
    let tapped = S.runPure S.identityAnswer board (S.tapForMana myr)
        -- CR 605.5a: the granted trigger could add no mana, so it waits on the
        -- stack rather than applying inline the way CR 605.4a's would.
        waiting = S.runPure S.identityAnswer tapped Engine.settleForPriority
        settled = resolveDown waiting
        -- The same board differing in exactly one thing: how much mana the
        -- activation produced. One Llanowar Elf's {G} against the Myr's {C}{C}.
        one = resolveDown (S.runPure S.identityAnswer (S.runPure S.identityAnswer board (S.tapForMana elves)) Engine.settleForPriority)
        -- And in exactly one other: a Forest is a mana source that is no
        -- creature, so Tyvar granted it nothing.
        land = resolveDown (S.runPure S.identityAnswer (S.runPure S.identityAnswer board (S.tapForMana forest)) Engine.settleForPriority)
        -- And in exactly one other again: whose creature it was.
        theirs = resolveDown (S.runPure S.identityAnswer (S.runPure S.identityAnswer board (S.tapForMana theirElves)) Engine.settleForPriority)
    Spec.assertEqWith s "CR 605.1b the Myr made two mana, so two +1/+1 counters went on it" (S.counterOf CounterKind.PlusOnePlusOne myr settled) 2
    Spec.assertEqWith s "the amount: one Llanowar Elf made one mana, so one counter" (S.counterOf CounterKind.PlusOnePlusOne elves one) 1
    Spec.assertEqWith s "the Filter: alice's Forest is no creature, so Tyvar granted it nothing" (S.counterOf CounterKind.PlusOnePlusOne forest land) 0
    Spec.assertEqWith s "the PlayerRelation: bob's Elf is no creature ALICE controls, so it gets nothing" (S.counterOf CounterKind.PlusOnePlusOne theirElves theirs) 0
    Spec.assertEqWith s "CR 605.5a the granted trigger went ON the stack, being no mana ability" (Foldable.length (TurnRegisters.stack (GameState.turn waiting))) 1
    Spec.assertEqWith s "and the Myr's own {C}{C} reached alice's pool" (poolTypes S.alice settled) [ManaType.Colorless, ManaType.Colorless]

-- alice controls a Tyvar the Bellicose, a Palladium Myr, a Llanowar Elves and a
-- Forest; bob controls a Llanowar Elves. Returns the Myr, alice's Elf, the
-- Forest, bob's Elf and the board.
--
-- Tyvar is placed FIRST, so the three permanents that follow are on the
-- battlefield beside a static ability already granting: CR 604.2's effect is
-- re-derived per projection, so the order is a readability choice rather than a
-- load-bearing one.
tyvarBoard :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> m (ObjectId.ObjectId, ObjectId.ObjectId, ObjectId.ObjectId, ObjectId.ObjectId, GameState.GameState)
tyvarBoard s registry = do
  tyvar <- S.printingOf s registry "Tyvar the Bellicose"
  myrPrinting <- S.printingOf s registry "Palladium Myr"
  elvesPrinting <- S.printingOf s registry "Llanowar Elves"
  forestPrinting <- S.printingOf s registry "Forest"
  let (_, withTyvar) = S.addPermanent tyvar S.alice (Setup.emptyGame S.bothPlayers)
      (myr, withMyr) = S.addPermanent myrPrinting S.alice withTyvar
      (elves, withElves) = S.addPermanent elvesPrinting S.alice withMyr
      (forest, withForest) = S.addPermanent forestPrinting S.alice withElves
      (theirElves, withBob) = S.addPermanent elvesPrinting S.bob withForest
  Spec.assertEqWith s "the fixture: Tyvar is on the battlefield" (S.countOnBattlefieldByName (CardName.MkCardName $ Text.pack "Tyvar the Bellicose") S.alice withBob) 1
  pure (myr, elves, forest, theirElves, withBob)

-- Rhystic Cave, Land: "{T}: Choose a color. Add one mana of that color unless
-- any player pays {1}. Activate only as an instant." CR 118.12a's gate on a mana
-- ability's clause, which CR 605.3b gives no stack object -- the source stands in
-- (Resolve.Effect.performManaPayGate) -- and CR 602.5e's rider, which keeps the
-- ability to the priority window: its ruling forbids activating it while
-- casting a spell or activating an ability, so a paid gate never leaves a
-- payment short.
--
-- THREE SEATS, every one holding an untapped Island, so a decline is never CR
-- 118.3's "can't" and the "any player" reading is told apart from the "each
-- player" one.
rhysticCaveSpec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
rhysticCaveSpec s registry =
  let paysFor :: Maybe PlayerId.PlayerId -> Prompt.Prompt r -> r
      paysFor who p = case p of
        Prompt.ChooseToPay (Decider.MkDecider d) player _ _ _ _
          | Just d == who && Just player == who -> PaymentDecision.Pays
        _ -> S.identityAnswer p
      payResponses = filter (\r -> case r of Response.ChoseToPay _ -> True; _ -> False)
      caveBoard aliceIslands = do
        island <- S.printingOf s registry "Island"
        cave <- S.printingOf s registry "Rhystic Cave"
        let lands = S.landsFor island S.carol 1 (S.landsFor island S.bob 1 (S.landsFor island S.alice aliceIslands S.threePlayerGame))
            (caveId, gs) = S.addPermanent cave S.alice lands
        pure
          ( caveId,
            gs
              { GameState.turn =
                  (GameState.turn gs)
                    { TurnRegisters.phase = Phase.PrecombatMain,
                      TurnRegisters.priority = Just S.alice
                    }
              }
          )
      -- CR 605.3a's priority window: the activation Engine.priorityLoop makes
      -- for Action.ActivateManaAbility.
      tapCave who = do
        (caveId, gs) <- caveBoard 1
        pure (caveId, gs, Replay.record (paysFor who) gs (S.tapForMana caveId))
   in Spec.describe s "CR 118.12a Rhystic Cave's unless any player pays" $ do
        Spec.it s "CR 118.12a bob pays {1}, so no mana is added" $ do
          (caveId, gs, ((_, after), transcript)) <- tapCave (Just S.bob)
          Spec.assertEqWith s "CR 118.12a: alice's pool is empty" (poolTypes S.alice after) []
          Spec.assertEqWith s "the Cave's {T} was paid" (Object.tapped <$> Game.lookupObject caveId after) (Just TapState.Tapped)
          Spec.assertEqWith s "bob's Island paid the {1}" (S.tappedCount S.bob after) 1
          Spec.assertEqWith s "setup: nothing was tapped before" (S.tappedCount S.bob gs) 0
          Spec.assertEqWith s "CR 101.4: alice declined, bob paid, carol declined" (payResponses transcript) [Response.ChoseToPay PaymentDecision.Declines, Response.ChoseToPay PaymentDecision.Pays, Response.ChoseToPay PaymentDecision.Declines]
        Spec.it s "CR 118.12a nobody pays, so one mana is added" $ do
          (_, _, ((_, after), transcript)) <- tapCave Nothing
          Spec.assertEqWith s "CR 118.12a: alice's pool holds one mana" (Foldable.length (poolTypes S.alice after)) 1
          Spec.assertEqWith s "all three declined" (payResponses transcript) (replicate 3 (Response.ChoseToPay PaymentDecision.Declines))
        -- CR 602.5e: the same Cave while a spell is being cast. It is alice's
        -- only land, so Sol Ring's {1} needs it -- any colour pays, so the
        -- colour answer cannot decide the case -- and the ruling forbids it,
        -- where at priority the Cave is offered.
        Spec.it s "CR 602.5e the Cave is offered at priority and not inside a cast's payment" $ do
          (caveId, board) <- caveBoard 0
          ring <- S.printingOf s registry "Sol Ring"
          let (gs, ringId) = S.handOne ring board
              afterCast = snd (Engine.runGamePure S.identityAnswer gs (S.cast S.alice ringId))
          Spec.assertEqWith s "CR 602.5e: Sol Ring stays in alice's hand" (Foldable.elem ringId (Game.zoneMembers Zone.Hand S.alice afterCast)) True
          Spec.assertEqWith s "and the Cave stays untapped" (Object.tapped <$> Game.lookupObject caveId afterCast) (Just TapState.Untapped)
          Spec.assertEqWith s "CR 118.3: the cast is not offered" (S.castable S.alice ringId gs) False
          Spec.assertEqWith s "CR 605.3a: at priority the Cave is offered" (Foldable.elem (Action.Type.ActivateManaAbility caveId) (Action.legalActions S.alice gs)) True

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
spec s registry = Spec.describe s "Parun.Engine.Mana" $ do
  manaSpec s registry
  anyColorSpec s registry
  rhysticCaveSpec s registry
  circledSpec s registry
  palladiumMyrSpec s registry
  firemindVesselSpec s registry
  upwellingSpec s registry
  riderWindowSpec s registry
  nimbusMazeSpec s registry
  wellspringSpec s registry
  manaConfluenceSpec s registry
  priestOfYawgmothSpec s registry
  foodChainSpec s registry
  squanderedResourcesSpec s registry
  benthicExplorersSpec s registry
  heritageDruidSpec s registry
  dynamoConduitSpec s registry
  witheringFontSpec s registry
  musterDynamoSpec s registry
  phyrexianAltarSpec s registry
  transmograntAltarSpec s registry
  pluralBoardSpec s registry
  demandsNoManaSpec s registry
  plainSourcesSpec s registry
  manaCeilingSpec s registry
  claimMatchingSpec s
  freedSpec s
  wildGrowthSpec s registry
  manaFlareSpec s registry
  omnathLocusOfAllSpec s
  tyvarSpec s registry
  almsEngineSpec s registry
  confluenceObeliskSpec s registry
  manaCacheSpec s registry
  recipientsSpec s registry
  genericBarSpec s

-- CR 605.3b's road has no ability object, so a mana addition excluding a
-- BINDING SLOT's players names nobody -- Mana.recipientsOf's own stated posture.
-- Function-level
-- because no card in data/cards/ pairs Parun.Types.PlayerRef's EachPlayerExcept
-- with an AddMana, and adding one to buy a gameplay board would be a card no
-- printing reaches (Scryfall o:"each other player adds", 2026-09-08, no hit;
-- Yurlok of Scorch Thrash's "each player adds" is the nearest, and it names no
-- slot).
--
-- EachPlayerExcept is the one such arm that could answer otherwise:
-- Count.playersFor reads "a slot naming nobody excludes nobody" off a LIVE
-- SOURCE, so a context carrying one would answer every player here and
-- manaSuppliesGiven would count the excluded seat's share as the payer's supply.
-- The board holds a live object precisely so that the difference is reachable.
recipientsSpec :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> n ()
recipientsSpec s registry = Spec.describe s "recipientsOf" $ do
  Spec.it s "CR 605.3b an off-stack mana ability's EachPlayerExcept names nobody" $ do
    forest <- S.printingOf s registry "Forest"
    let (_, board) = S.addPermanent forest S.alice S.threePlayerGame
        excepting = PlayerRef.EachPlayerExcept (SlotName.MkSlotName (Text.pack "x"))
    Spec.assertEqWith s "CR 605.3b the excluding reference resolves to no recipient at all" (Mana.recipientsOf S.alice Map.empty board excepting) []
    -- Behind the assertion above, and the guard against it passing because the
    -- board has no players to name: the slotless sibling names all three.
    Spec.assertEqWith s "CR 102.1 while the slotless Relative AnyPlayer beside it names the whole table" (Mana.recipientsOf S.alice Map.empty board (PlayerRef.Relative PlayerRelation.AnyPlayer)) [S.alice, S.bob, S.carol]

-- CR 106.4's other half, which no printing reaches: a mana ability whose mana
-- the ACTIVATOR can never get. "{T}: Each opponent adds {C}" -- one activated
-- mana ability, an addition naming Relative Opponent, nothing else. Legitimate
-- under CR 605.1a (a mana ability is one whose effect could add mana to "a
-- player's" pool -- not its controller's) and CR 106.4, with Yurlok of Scorch
-- Thrash as the printed sibling. Scryfall oracle:"opponent adds", 2026-09-07,
-- no hit; Spectral Searchlight and Valleymaker choose a player, so their
-- activator can name themself.
--
-- What only this shape can prove is the SUPPLY road: whether the offer counts a
-- route's mana as the payer's before the payment finds out it is not. Yurlok
-- cannot -- "each player" includes its controller, so its share is the whole
-- yield and both readings agree.
almsEngineSpec :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> n ()
almsEngineSpec s registry = Spec.describe s "Synthetic Alms Engine" $ do
  -- THREE seats, so "each opponent" cannot collapse onto the one other player
  -- and a route naming a set is told apart from one naming a seat.
  --
  -- The negative is a PAIR of boards differing in exactly one thing: the same
  -- alice, the same Meekstone, the same phase, and one {C} of her own in the
  -- pool on the second. So the cast being unoffered on the first is about whose
  -- mana the Engine makes and not about timing, the stack or the board.
  Spec.it s "CR 118.3 a route whose mana goes to somebody else supplies its activator nothing" $ do
    engine <- S.printingOf s registry "Synthetic Alms Engine"
    meekstone <- S.printingOf s registry "Meekstone"
    let (engineId, g1) = S.addPermanent engine S.alice S.threePlayerGame
        (stoneId, g2) = S.addHandCard meekstone S.alice g1
        board =
          g2
            { GameState.turn =
                (GameState.turn g2)
                  { TurnRegisters.phase = Phase.PrecombatMain,
                    TurnRegisters.remaining = Seq.empty
                  }
            }
        withOwn = Mana.addMana S.alice [unitOf ManaType.Colorless] board
        offers g = Foldable.length (filter (S.isCastOf stoneId) (Action.legalActions S.alice g))
        tapped = S.runPure S.identityAnswer board (S.tapForMana engineId)
    Spec.assertEqWith s "CR 118.3 the Meekstone is castable only off a {C} of her own, the Engine's being no supply of hers" (fmap offers [board, withOwn]) [0, 1]
    Spec.assertEqWith s "CR 106.4 and the {C} the Engine does make reaches each opponent instead" (fmap (\pid -> poolTypes pid tapped) [S.alice, S.bob, S.carol]) [[], [ManaType.Colorless], [ManaType.Colorless]]

-- CR 608.2c: a mana ability's clause gated by a printed "if" adds its mana only
-- when the "if" holds on the board. Synthetic Confluence Obelisk ({3} Artifact,
-- "{T}: Add {C}. If you control a Forest, add {G}. If you control an Island,
-- add {U}.") is ONE ability with two independent gates: no printing adds mana
-- from a gated clause without "instead" (MTGJSON dump of 2026-08-23, mana
-- ability lines matching "Add ... . If ... add", every hit an "instead").
--
-- Three boards differing one permanent at a time, bob's Island on all three so
-- "you control" cannot be read off the battlefield at large.
confluenceObeliskSpec :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> n ()
confluenceObeliskSpec s registry = Spec.describe s "Synthetic Confluence Obelisk" $ do
  Spec.it s "CR 608.2c each gated clause adds its mana only when its own condition holds" $ do
    obelisk <- S.printingOf s registry "Synthetic Confluence Obelisk"
    forest <- S.printingOf s registry "Forest"
    island <- S.printingOf s registry "Island"
    let (obeliskId, g1) = S.addPermanent obelisk S.alice (Setup.emptyGame S.bothPlayers)
        (_, bare) = S.addPermanent island S.bob g1
        (_, withForest) = S.addPermanent forest S.alice bare
        (_, withBoth) = S.addPermanent island S.alice withForest
        tapped g = List.sort (poolTypes S.alice (S.runPure S.identityAnswer g (S.tapForMana obeliskId)))
    Spec.assertEqWith
      s
      "CR 608.2c tapping the Obelisk adds {C}, then {G} with a Forest, then {U} too with an Island of alice's own"
      (fmap tapped [bare, withForest, withBoth])
      [ [ManaType.Colorless],
        List.sort [ManaType.Colorless, ManaType.Colored Color.Green],
        List.sort [ManaType.Colorless, ManaType.Colored Color.Green, ManaType.Colored Color.Blue]
      ]
    -- The OFFER reads the same gates before anything is paid (CR 106.7), which
    -- the pool above cannot show: the payment decides each clause again.
    Spec.assertEqWith
      s
      "CR 106.7 the Obelisk could produce only {C} without a Forest, and {C} or {G} with one"
      (fmap (List.sort . Production.manaTypesOf obeliskId) [bare, withForest])
      [[ManaType.Colorless], List.sort [ManaType.Colorless, ManaType.Colored Color.Green]]

-- The units of Alice's pool, so a test can look at a mana's TAGS and not only at
-- its type -- which is the whole of what CR 107.4h reads.
poolUnits :: GameState.GameState -> [ManaUnit.ManaUnit]
poolUnits gs = case Game.poolOf S.alice gs of
  Mana.Type.MkMana units -> units

-- Omnath, Locus of All's "add three mana in any combination of its colors"
-- reads the card its look bound; its behaviours are scenarios beside the card.
omnathLocusOfAllSpec :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> n ()
omnathLocusOfAllSpec s = Spec.describe s "Omnath, Locus of All" $ do
  -- The dataflow lint walks this read, as it does Mana Flare's below.
  Spec.it s "a production of the colours among a slot's cards reads that slot" $
    let looked = SlotName.MkSlotName (Text.pack "looked")
        among = ColorAmong.MkColorAmong (Filter.Type.IsBound looked) (Just ColorSpread.AnyCombination)
     in Spec.assertEqWith
          s
          "the read"
          (Resolve.slotsOf (Effect.AddMana (ManaAddition.MkManaAddition (PlayerRef.Relative PlayerRelation.You) (ManaProduction.ColorAmong among) (Quantity.Literal 3) ManaRetention.Ordinary Nothing Nothing Nothing False)))
          (Map.singleton looked SlotArity.Many)

-- Mana Flare (5ED, Oracle text checked on Scryfall, 2026-11-04): "Whenever a
-- player taps a land for mana, that player adds one mana of any type that land
-- produced." Its other behaviours are scenarios under data/scenarios/mana/.
manaFlareSpec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
manaFlareSpec s registry = Spec.describe s "Mana Flare" $ do
  -- What keeps the production out of an ability whose condition binds no tap:
  -- the dataflow lint walks this read (every slot a triggered ability reads).
  Spec.it s "a production of the tapped permanent's types reads the permanent's slot" $
    Spec.assertEqWith
      s
      "the read"
      (Resolve.slotsOf (Effect.AddMana (ManaAddition.MkManaAddition (PlayerRef.Relative PlayerRelation.You) ManaProduction.ProducedByTapped (Quantity.Literal 1) ManaRetention.Ordinary Nothing Nothing Nothing False)))
      (Map.singleton Binding.manaSource SlotArity.One)
  -- What a source's measure scans: the Flare, and not Young
  -- Pyromancer, whose trigger is no mana ability, nor the Forest it measures.
  Spec.it s "CR 605.1b a supply's trigger scan watches the Flare alone" $ do
    flare <- S.printingOf s registry "Mana Flare"
    pyromancer <- S.printingOf s registry "Young Pyromancer"
    forest <- S.printingOf s registry "Forest"
    let (flareId, g1) = S.addPermanent flare S.alice (Setup.emptyGame S.bothPlayers)
        (_, g2) = S.addPermanent pyromancer S.alice g1
        (_, board) = S.addPermanent forest S.alice g2
    Spec.assertEqWith s "the holders" (Mana.watchHolders (Mana.watchOf Map.empty (Projection.controlGrants board) board)) (Set.singleton flareId)

-- What is floating, as types in pool order -- poolSize's discriminating twin,
-- for a case where the SIZE is the same under either answer.
poolTypes :: PlayerId.PlayerId -> GameState.GameState -> [ManaType.ManaType]
poolTypes pid gs = case Game.poolOf pid gs of
  Mana.Type.MkMana units -> fmap ManaUnit.manaType units

-- alice at `n` life on a board that already has permanents on it, which aliceAt
-- cannot build.
atLife :: Integer -> GameState.GameState -> GameState.GameState
atLife n gs = gs {GameState.players = Map.adjust (\p -> p {Player.life = n}) S.alice (GameState.players gs)}

-- The single activated ability of a printing that has exactly one -- Moltensteel
-- Dragon's "{R/P}: This creature gets +1/+0 until end of turn." Total because
-- the spec needs a value; a printing with no ability would fail the assertions that
-- follow rather than this lookup.
theAbility :: Printing.Printing -> ActivatedAbility.ActivatedAbility Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card)
theAbility p = case Face.activatedAbilities (S.combinedFace p) of
  ab : _ -> ab
  [] -> ActivatedAbility.MkActivatedAbility (Cost.Type.MkCost (Just (ManaCost.MkManaCost [])) []) [] [] Nothing (Mint.oneMode Seq.empty) [] (Activator.Related PlayerRelation.You) Nothing Nothing Nothing Copyability.Copyable Nothing

-- CR 602.1b on a MANA ability: Mana Cache ({1}{R}{R} Enchantment, Oracle text
-- checked against Scryfall 2026-09-29): "At the beginning of each player's end
-- step, put a charge counter on this enchantment for each untapped land that
-- player controls. Remove a charge counter from this enchantment: Add {C}. Any
-- player may activate this ability but only during their turn before the end
-- step."
--
-- THREE SEATS, alice controlling the Cache on every board, so "their turn" can
-- be told apart from its controller's turn and from any one opponent's. The
-- Workhorse board is the control: alice's again, the same "Remove a counter:
-- Add {C}" shape, and no "any player" clause -- so what bob cannot do there is
-- CR 602.2's default rather than a want of mana.
manaCacheSpec :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> n ()
manaCacheSpec s registry = Spec.describe s "Mana Cache" $ do
  let charge = CounterKind.Named (CounterName.UnsafeMkCounterName (Text.pack "charge"))
      colorless n = replicate n ManaType.Colorless
      pools gs = fmap (\x -> poolTypes x gs) [S.alice, S.bob, S.carol]
      floated active phase = do
        cache <- S.printingOf s registry "Mana Cache"
        let (cacheId, gs) = cacheBoard cache charge active phase
        pure (cacheId, S.runPure tapEverything gs Engine.priorityLoop)

  -- CR 605.3a's priority window. The gameplay-level assertion is whose POOL
  -- the {C} lands in (CR 109.4a, CR 113.8: the activator controls the
  -- ability), and whose counters paid for it (CR 602.1a).
  Spec.it s "CR 602.1b the player whose turn it is activates alice's Cache and the mana is theirs" $ do
    (cacheId, onBob) <- floated S.bob Phase.PrecombatMain
    (_, onCarol) <- floated S.carol Phase.PrecombatMain
    (_, onAlice) <- floated S.alice Phase.PrecombatMain
    Spec.assertEqWith s "CR 113.8 on bob's turn all three {C} are bob's" (pools onBob) [[], colorless 3, []]
    Spec.assertEqWith s "CR 102.1 on carol's turn they are carol's, so this is not one opponent" (pools onCarol) [[], [], colorless 3]
    Spec.assertEqWith s "CR 602.2 and on alice's own turn hers" (pools onAlice) [colorless 3, [], []]
    Spec.assertEqWith s "CR 602.1a bob's activations spent the counters on alice's permanent" (S.counterOf charge cacheId onBob) 0

-- One `printing` under alice's control carrying three `kind` counters, at three
-- seats, on `active`'s turn in `phase`; an empty `remaining` pins the phase.
-- Nothing else is on the board, so every mana comes through this permanent.
cacheBoard :: Printing.Printing -> CounterKind.CounterKind Keyword.Keyword -> PlayerId.PlayerId -> Phase.Phase -> (ObjectId.ObjectId, GameState.GameState)
cacheBoard printing kind active phase =
  let (oid, gs) = S.addPermanent printing S.alice S.threePlayerGame
   in ( oid,
        (S.addCounter kind 3 oid gs)
          { GameState.turn =
              (GameState.turn (S.addCounter kind 3 oid gs))
                { TurnRegisters.activePlayer = active,
                  TurnRegisters.phase = phase,
                  TurnRegisters.remaining = Seq.empty
                }
          }
      )

-- CR 106.6 / 107.4b: Jegantha, the Wellspring's "can't be spent to pay generic
-- mana costs", asked of Mana.spend, which Parun.Engine.Cost's payment window
-- reads to decide whether the pool already covers the cost.
genericBarSpec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
genericBarSpec s = Spec.describe s "CR 107.4b mana barred from generic mana" $ do
  let unit restricted color =
        ManaUnit.MkManaUnit
          { ManaUnit.manaType = ManaType.Colored color,
            ManaUnit.tags = Set.empty,
            ManaUnit.retention = ManaRetention.Ordinary,
            ManaUnit.restrictions = if restricted then Set.singleton ManaRestriction.none {ManaRestriction.prohibits = True, ManaRestriction.paysGeneric = False} else Set.empty,
            ManaUnit.rider = Nothing,
            ManaUnit.spendTrigger = Nothing,
            ManaUnit.sourceChoices = Nothing,
            ManaUnit.sourceLastExiled = Nothing,
            ManaUnit.producer = Nothing,
            ManaUnit.undecided = False
          }
      jegantha = fmap (unit True) [Color.White, Color.Blue, Color.Black, Color.Red, Color.Green]
      spent cost pool = fmap (List.sort . Mana.Type.unwrap . fst) (Mana.spend [] ManaSpending.AsProduced 0 (ManaCost.MkManaCost cost) (Mana.Type.MkMana pool))
      green = ManaSymbol.OfType (ManaType.Colored Color.Green)
      red = ManaSymbol.OfType (ManaType.Colored Color.Red)
  Spec.it s "CR 107.4b five barred mana pay {G} and not the {1} beside it" $ do
    Spec.assertEqWith s "CR 107.4b: nothing pays {1}" (spent [ManaSymbol.Generic 1, green] jegantha) Nothing
    Spec.assertEqWith s "CR 107.4b: a plain red mana does" (spent [ManaSymbol.Generic 1, green] (unit False Color.Red : jegantha)) (Just (List.sort (fmap (unit True) [Color.White, Color.Blue, Color.Black, Color.Red])))
  -- The barred red must pay {R} so the plain one is left for {1}: the first
  -- assignment, taking the plain one for {R}, strands the generic.
  Spec.it s "CR 107.4b {R}{1} out of a plain red and a barred red spends the barred one on {R}" $
    Spec.assertEqWith s "CR 601.2h: both are spent" (spent [red, ManaSymbol.Generic 1] [unit False Color.Red, unit True Color.Red]) (Just [])
