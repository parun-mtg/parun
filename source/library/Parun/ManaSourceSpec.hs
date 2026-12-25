{-# LANGUAGE GADTs #-}
{-# LANGUAGE RankNTypes #-}
{-# LANGUAGE Safe #-}
{-# OPTIONS_GHC -O0 #-}

-- Parun.Engine.Mana over mana sources and the costs that reach them (CR 605, CR
-- 601.2f): several sources over one creature, the cards from Treasonous Ogre to
-- Quirion Sentinel, and interchangeable sources. Split out of Parun.ManaSpec,
-- which keeps the machinery.
module Parun.ManaSourceSpec where

import qualified Control.Monad.Trans.State.Strict as State
import qualified Data.Foldable as Foldable
import Data.List.NonEmpty (NonEmpty ((:|)))
import qualified Data.List.NonEmpty as NonEmpty
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Numeric.Natural as Natural
import qualified Parun.CardSpec as CardSpec
import qualified Parun.Engine.Action as Action
import qualified Parun.Engine.Activate as Activate
import qualified Parun.Engine.Cast as Cast
import qualified Parun.Engine.Combat as Combat
import qualified Parun.Engine.Cost as Cost
import qualified Parun.Engine.Count as Count.Engine
import qualified Parun.Engine.Damage as Damage
import qualified Parun.Engine.Engine as Engine
import qualified Parun.Engine.Event.Core as Event
import qualified Parun.Engine.Event.Damage as Event
import qualified Parun.Engine.Event.Library as Event
import qualified Parun.Engine.FaceDown as FaceDown
import qualified Parun.Engine.Game as Game
import qualified Parun.Engine.Interchangeable as Interchangeable
import qualified Parun.Engine.Mana as Mana
import qualified Parun.Engine.Production as Production
import qualified Parun.Engine.Projection as Projection
import qualified Parun.Engine.Resolve.Common as Common
import qualified Parun.Engine.Room as Room
import qualified Parun.Engine.Setup as Setup
import qualified Parun.Engine.Stack as Stack
import qualified Parun.Engine.Turn as Turn
import qualified Parun.ManaSpec as ManaSpec
import qualified Parun.Registry as Registry
import qualified Parun.Spec as Spec
import qualified Parun.Support as S
import qualified Parun.Types.AbilityName as AbilityName
import qualified Parun.Types.Acquisition as Acquisition
import qualified Parun.Types.ActiveAttackProhibition as ActiveAttackProhibition
import qualified Parun.Types.ActiveBlockRequirement as ActiveBlockRequirement
import qualified Parun.Types.ActiveCopy as ActiveCopy
import qualified Parun.Types.ActiveEvasion as ActiveEvasion
import qualified Parun.Types.ActiveObjectProhibition as ActiveObjectProhibition
import qualified Parun.Types.Aggregation as Aggregation
import qualified Parun.Types.AttackTarget as AttackTarget
import qualified Parun.Types.AttackerDeclared as AttackerDeclared
import qualified Parun.Types.BecameBlocking as BecameBlocking
import qualified Parun.Types.BeginningStep as BeginningStep
import qualified Parun.Types.Binding as Binding
import qualified Parun.Types.BlockProducer as BlockProducer
import qualified Parun.Types.Card as Card.Type
import qualified Parun.Types.CardName as CardName
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.Color as Color
import qualified Parun.Types.Combat as Combat.Type
import qualified Parun.Types.Compares as Compares
import qualified Parun.Types.Comparison as Comparison
import qualified Parun.Types.Condition as Condition
import qualified Parun.Types.ContinuousEffect as ContinuousEffect
import qualified Parun.Types.ControlClock as ControlClock
import qualified Parun.Types.CopyCoverage as CopyCoverage
import qualified Parun.Types.Count as Count
import qualified Parun.Types.CounterKind as CounterKind
import qualified Parun.Types.DamageKind as DamageKind
import qualified Parun.Types.DelayedTrigger as DelayedTrigger
import qualified Parun.Types.Expiry as Expiry
import qualified Parun.Types.FaceDownReason as FaceDownReason
import qualified Parun.Types.Facing as Facing
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.GameEvent as GameEvent
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.Holder as Holder
import qualified Parun.Types.IgnoredAbility as IgnoredAbility
import qualified Parun.Types.InZone as InZone
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.LoggedEvent as LoggedEvent
import qualified Parun.Types.Mana as Mana.Type
import qualified Parun.Types.ManaCost as ManaCost
import qualified Parun.Types.ManaNarrowing as ManaNarrowing
import qualified Parun.Types.ManaRestriction as ManaRestriction
import qualified Parun.Types.ManaRetention as ManaRetention
import qualified Parun.Types.ManaSpending as ManaSpending
import qualified Parun.Types.ManaSymbol as ManaSymbol
import qualified Parun.Types.ManaType as ManaType
import qualified Parun.Types.ManaUnit as ManaUnit
import qualified Parun.Types.Modification as Modification
import qualified Parun.Types.ModifyPowerToughness as ModifyPowerToughness
import qualified Parun.Types.Object as Object
import qualified Parun.Types.ObjectChoices as ObjectChoices
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.ObjectSnapshot as ObjectSnapshot
import qualified Parun.Types.PaymentSubject as PaymentSubject
import qualified Parun.Types.Phase as Phase
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.Pool as Pool
import qualified Parun.Types.Printing as Printing
import qualified Parun.Types.ProductionTag as ProductionTag
import qualified Parun.Types.Prohibition as Prohibition
import qualified Parun.Types.ProjectedCharacteristics as PC
import qualified Parun.Types.Prompt as Prompt
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.Recipient as Recipient
import qualified Parun.Types.RequirementArity as RequirementArity
import qualified Parun.Types.RestrictedCreatures as RestrictedCreatures
import qualified Parun.Types.RoomHalf as RoomHalf
import qualified Parun.Types.Scope as Scope
import qualified Parun.Types.Settle as Settle
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.StoredEffects as StoredEffects
import qualified Parun.Types.TapState as TapState
import qualified Parun.Types.TargetSlot as TargetSlot
import qualified Parun.Types.Timestamp as Timestamp
import qualified Parun.Types.TurnRegisters as TurnRegisters
import qualified Parun.Types.TurnUpProcedure as TurnUpProcedure
import qualified Parun.Types.While as While
import qualified Parun.Types.WhileLimit as WhileLimit
import qualified Parun.Types.Zone as Zone

-- CR 118.3 on the supply side again, for a repeatable ability whose cost spends no
-- OBJECT. Treasonous Ogre ({3}{R} Creature -- Ogre Shaman, dethrone, "Pay 3 life:
-- Add {R}") is the pool's first: its cost holds no {T} for CR 107.5 to bar a
-- second activation and takes nothing out of a zone for the claims to count, so
-- what limits it is CR 119.4's life total and nothing else. Counting it once read a
-- cost only several activations could pay as unpayable, so the cast was never
-- offered (#1132).
--
-- The Ogre is the only mana source on every board below, so every mana comes
-- through it at 3 life apiece and no count here can be met another way. What
-- separates the halves of a case is ONE life, or ONE Ogre, and nothing else.
treasonousOgreSpec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
treasonousOgreSpec s registry = Spec.describe s "Treasonous Ogre" $ do
  -- ONE board for both halves, so what separates six red mana from seven is only
  -- how many activations CR 119.4 admits at 20 life: six, and not one and not
  -- seven.
  Spec.it s "CR 119.4 the life total is the ceiling" $ do
    board <- ogreBoard s registry 1 20
    Spec.assertBool s (ManaSpec.paysColors (replicate 6 Color.Red) board) "six activations pay 18 of her 20 life"
    Spec.assertBool s (not (ManaSpec.paysColors (replicate 7 Color.Red) board)) "and a seventh wants 21, which she does not have"

  -- What says the ceiling is arithmetic on the life total rather than some fixed
  -- number: one life is the whole difference between these two boards.
  Spec.it s "CR 119.4 three activations want nine life" $ do
    nine <- ogreBoard s registry 1 9
    eight <- ogreBoard s registry 1 8
    Spec.assertBool s (ManaSpec.paysColors (replicate 3 Color.Red) nine) "9 life is three activations exactly"
    Spec.assertBool s (not (ManaSpec.paysColors (replicate 3 Color.Red) eight)) "8 life is not"
    Spec.assertBool s (ManaSpec.paysColors (replicate 2 Color.Red) eight) "though it is still two"

  -- CR 118.3's "fully" across two sources, the life half of #1126's object half: a
  -- second Ogre adds no life to spend, so the pair is worth no more mana than one.
  Spec.it s "CR 118.3 two Ogres share one life total" $ do
    board <- ogreBoard s registry 2 20
    Spec.assertBool s (ManaSpec.paysColors (replicate 6 Color.Red) board) "six activations, however the two Ogres split them"
    Spec.assertBool s (not (ManaSpec.paysColors (replicate 7 Color.Red) board)) "and not a seventh: what a second Ogre cannot buy is more life"

  -- The gate rather than the payment, and the pair that pins it to one life: at 12
  -- the fourth activation pays her to exactly 0, which CR 119.4 allows.
  Spec.it s "CR 118.3 the cast is offered at 12 life and not at 11" $ do
    hillGiant <- S.printingOf s registry "Hill Giant"
    twelve <- ogreBoard s registry 1 12
    eleven <- ogreBoard s registry 1 11
    let offered board =
          let (withSpell, oid) = S.handOne hillGiant board
           in Foldable.any (S.isCastOf oid) (Action.legalActions S.alice withSpell)
    Spec.assertBool s (offered twelve) "12 life pays for four activations"
    Spec.assertBool s (not (offered eleven)) "11 pays for three, and {3}{R} wants four"

-- Alice at `life` life with `copies` Treasonous Ogres and nothing else.
ogreBoard :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> Int -> Integer -> m GameState.GameState
ogreBoard s registry copies life = do
  ogre <- S.printingOf s registry "Treasonous Ogre"
  pure (ManaSpec.atLife life (ManaSpec.alicePermanents (replicate copies ogre)))

-- CR 118.3's "fully" across TWO mana sources. Ashnod's Altar ("Sacrifice a
-- creature: Add {C}{C}") and Phyrexian Tower ("{T}: Add {C}", "{T}, Sacrifice a
-- creature: Add {B}{B}") both buy their mana with a creature, and the supply
-- model asked each of them alone against the untouched board -- so one Goblin
-- Piker was counted as a victim twice and the pair read as four mana (#1126).
--
-- Goblin Piker makes no mana, so every mana on these boards comes through the
-- Altar or the Tower and the counts below cannot be met any other way. What
-- separates the two halves of each case is ONE Piker and nothing else.
sharedVictimSpec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
sharedVictimSpec s registry = Spec.describe s "Two mana sources over one creature" $ do
  -- With one Piker the sacrifices are exclusive, so the best board is the
  -- Tower's free {C} beside the Altar's {C}{C}. Four wants both sacrifices.
  Spec.it s "CR 118.3 one creature cannot pay for both sacrifices" $ do
    board <- sharedVictimBoard s registry 1
    Spec.assertBool s (paysGeneric 3 board) "the Tower's {C} and one Altar activation pay {3}"
    Spec.assertBool s (not (paysGeneric 4 board)) "and nothing pays {4}"

  -- The same board with a second Piker, which is what says the refusal above is
  -- about the creature and not about the two sources.
  Spec.it s "CR 118.3 a second creature pays for the second sacrifice" $ do
    board <- sharedVictimBoard s registry 2
    Spec.assertBool s (paysGeneric 5 board) "the Tower's {C} and two Altar activations pay {5}"
    Spec.assertBool s (not (paysGeneric 6 board)) "and there is no third creature, so not {6}"

  -- The colours say WHICH activations a board is made of, where a generic count
  -- only says how many: {B}{B} is the Tower's sacrifice and {C} the Altar's, so
  -- this cost is payable exactly when both sacrifices are.
  Spec.it s "CR 118.3 {B}{B}{1} wants the Tower's sacrifice and the Altar's at once" $ do
    one <- sharedVictimBoard s registry 1
    two <- sharedVictimBoard s registry 2
    let cost = ManaCost.MkManaCost [ManaSymbol.OfType (ManaType.Colored Color.Black), ManaSymbol.OfType (ManaType.Colored Color.Black), ManaSymbol.Generic 1]
        pays = Mana.canPay Cost.manaActivations S.alice cost
    Spec.assertBool s (not (pays one)) "one creature buys the {B}{B} or the {1}, not both"
    Spec.assertBool s (pays two) "two creatures buy both"

  -- The gameplay-level proof (design.md section 4), and it has to be the OFFER
  -- rather than the outcome: an overstated supply and a correct one both leave
  -- the Arbiter uncast, since the payment that follows a bad offer just fails
  -- (CR 601.2h). What the bug really did was menu a cast that could not be paid.
  Spec.it s "CR 601.2g a {4} spell is not offered off one creature" $ do
    arbiter <- S.printingOf s registry "Silent Arbiter"
    one <- sharedVictimBoard s registry 1
    two <- sharedVictimBoard s registry 2
    let offered board =
          let (withSpell, oid) = S.handOne arbiter board
           in Foldable.any (S.isCastOf oid) (Action.legalActions S.alice withSpell)
    Spec.assertBool s (not (offered one)) "not offered"
    Spec.assertBool s (offered two) "offered once a second creature can pay for the second sacrifice"

-- Alice's Ashnod's Altar, her Phyrexian Tower and `victims` Goblin Pikers.
sharedVictimBoard :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> Int -> m GameState.GameState
sharedVictimBoard s registry victims = do
  altar <- S.printingOf s registry "Ashnod's Altar"
  tower <- S.printingOf s registry "Phyrexian Tower"
  piker <- S.printingOf s registry "Goblin Piker"
  pure (Foldable.foldr (\p gs -> snd (S.addPermanent p S.alice gs)) (Setup.emptyGame S.bothPlayers) (altar : tower : replicate victims piker))

-- Whether alice could pay {n} off this board.
paysGeneric :: Natural.Natural -> GameState.GameState -> Bool
paysGeneric n = Mana.canPay Cost.manaActivations S.alice (ManaCost.MkManaCost [ManaSymbol.Generic n])

-- CR 118.3's "fully" over the UNTAPPED permanents, which is sharedVictimSpec's
-- question on the other axis (Parun.Types.ClaimAxis). Two Springleaf Drums ("{T},
-- Tap an untapped creature you control: Add one mana of any color") beside ONE
-- untapped creature are one mana and not two: whichever Drum is activated first
-- taps the creature, and the other one's cost then has no candidate. Tapping
-- stated no claim, so the supply model counted the creature twice and menued a
-- two-mana cast (#1718).
--
-- Goblin Piker makes no mana, so every mana on these boards comes through a Drum.
-- What separates the halves of each case is ONE Piker and nothing else. Neither
-- Drum is a creature, so CR 302.6 gates nothing here and S.addPermanent settles
-- every permanent besides.
sharedTapSpec :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> n ()
sharedTapSpec s registry = Spec.describe s "Two tapping costs over one creature" $ do
  Spec.it s "CR 118.3 one creature cannot pay for both Drums" $ do
    one <- sharedTapBoard s registry 1
    two <- sharedTapBoard s registry 2
    -- The POSITIVES first: a refusal that came from the Drums not being sources at
    -- all would fail here, which is what keeps the negatives from passing
    -- vacuously.
    Spec.assertBool s (paysGeneric 1 one) "one creature buys one Drum's mana"
    Spec.assertBool s (paysGeneric 2 two) "a second creature buys the second Drum's"
    Spec.assertBool s (not (paysGeneric 2 one)) "and one creature does not buy both"
    Spec.assertBool s (not (paysGeneric 3 two)) "nor do two creatures make a third mana"

-- Alice's two Springleaf Drums and `creatures` Goblin Pikers.
sharedTapBoard :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> Int -> m GameState.GameState
sharedTapBoard s registry creatures = do
  drum <- S.printingOf s registry "Springleaf Drum"
  piker <- S.printingOf s registry "Goblin Piker"
  pure (ManaSpec.alicePermanents (drum : drum : replicate creatures piker))

-- CR 118.3's "fully" across the tapping components of ONE cost, which is
-- sharedTapSpec's question moved inside a single ability. Synthetic Crewed
-- Battery ("{T}, Tap an untapped creature you control, Tap any number of
-- untapped creatures you control with total power 2 or greater: Add {C}") beside
-- ONE Goblin Piker makes no mana: the counted tap and CR 702.122a's threshold tap
-- both want an untapped creature, and one creature pays one of them. The
-- threshold half stated no claim, so the two were counted against the same Piker
-- twice and the cost read as payable; see #1744.
--
-- SYNTHETIC because the shape it needs is one COST carrying a threshold tap
-- beside another tapping component, and the printed producers of a threshold tap
-- are crew (CR 702.122a; `data/cards/consulate-dreadnought.json` and
-- `data/cards/mobilizer-mech.json` are those in `data/cards/`) and Mossbridge
-- Troll, in each of which it is the whole of its ability's cost, so nothing
-- contends with it. Scryfall
-- `oracle:"total power" oracle:tap`, 2026-08-18, eight cards -- a printing whose
-- one cost taps for a total power AND taps something counted is what would
-- refute this and let the synthetic go.
--
-- The Battery's own {T} is a third claim, on a pool of one -- itself -- that no
-- other claim meets, so it neither pays nor blocks these two.
crewedBatterySpec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
crewedBatterySpec s registry = Spec.describe s "A threshold tap and a counted tap in one cost" $ do
  Spec.it s "CR 118.3 one creature cannot pay both tapping components" $ do
    one <- crewedBatteryBoard s registry 1
    two <- crewedBatteryBoard s registry 2
    -- The POSITIVE first, sharedTapSpec's posture: a refusal that came from the
    -- Battery not being a source at all would fail here.
    Spec.assertBool s (paysGeneric 1 two) "two creatures buy the Battery's mana"
    Spec.assertBool s (not (paysGeneric 1 one)) "and one creature does not"

  -- The OFFER, for sharedTapSpec's reason: a payment that follows a bad offer
  -- just fails at CR 601.2h, so what the bug does is menu an uncastable spell.
  -- Springleaf Drum is the pool's plain {1} artifact, and it is cast from HAND,
  -- so it adds nothing to either board.
  Spec.it s "CR 601.2g a {1} spell is not offered off one creature" $ do
    drum <- S.printingOf s registry "Springleaf Drum"
    one <- crewedBatteryBoard s registry 1
    two <- crewedBatteryBoard s registry 2
    Spec.assertBool s (offersCast drum two) "offered off two creatures"
    Spec.assertBool s (not (offersCast drum one)) "not off one"

-- Alice's Synthetic Crewed Battery and `creatures` Goblin Pikers. What separates
-- the halves of each case above is ONE Piker and nothing else; the Battery is no
-- creature, so CR 302.6 gates nothing and S.addPermanent settles the Pikers.
crewedBatteryBoard :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> Int -> m GameState.GameState
crewedBatteryBoard s registry creatures = do
  battery <- S.printingOf s registry "Synthetic Crewed Battery"
  piker <- S.printingOf s registry "Goblin Piker"
  pure (ManaSpec.alicePermanents (battery : replicate creatures piker))

-- CR 118.3's "fully" across a cost's OWN components and its mana SOURCES, which
-- is the same rule one level up from sharedVictimSpec. Village Rites ("{B}", "As
-- an additional cost to cast this spell, sacrifice a creature") beside Phyrexian
-- Tower and one Goblin Piker: the Piker buys the {B} or pays the additional cost,
-- never both, because CR 601.2g's mana window comes before CR 601.2h's payment
-- and both sacrifices happen. The two halves were asked apart, so the cast was
-- offered and the payment then rolled back (#1134).
villageRitesSpec :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> n ()
villageRitesSpec s registry = Spec.describe s "A cost's own sacrifice and its source's" $ do
  -- The same question at Cost.canPay, which is the gate CR 118.3 is asked at for
  -- an unlock, a morph's turn-up and an "unless that player pays" -- none of them
  -- reachable with an instant, so it is asked of the Rites' own cost directly.
  -- Read through costsFor so the cost is the one the engine would use.
  Spec.it s "CR 118.3 Cost.canPay asks it too" $ do
    rites <- S.printingOf s registry "Village Rites"
    tower <- S.printingOf s registry "Phyrexian Tower"
    piker <- S.printingOf s registry "Goblin Piker"
    let pays victims =
          let (gs, oid) = S.handOne rites (ManaSpec.alicePermanents (tower : replicate victims piker))
           in Foldable.any (\cost -> Cost.canPay (PaymentSubject.ForNeither Nothing ManaNarrowing.none) S.alice oid cost gs) (Cost.costsFor S.alice (S.printingName rites) oid gs)
    Spec.assertBool s (not (pays 1)) "one Piker is not enough"
    Spec.assertBool s (pays 2) "two are"

-- Whether alice is offered the cast of one card of this printing from her hand.
offersCast :: Printing.Printing -> GameState.GameState -> Bool
offersCast printing board =
  let (withSpell, oid) = S.handOne printing board
   in Foldable.any (S.isCastOf oid) (Action.legalActions S.alice withSpell)

-- One green mana with no production tags, plainRed's twin: what the Emissary's
-- trigger adds alongside it.
plainGreen :: ManaUnit.ManaUnit
plainGreen = ManaUnit.MkManaUnit {ManaUnit.manaType = ManaType.Colored Color.Green, ManaUnit.tags = Set.empty, ManaUnit.retention = ManaRetention.Ordinary, ManaUnit.restrictions = Set.empty, ManaUnit.rider = Nothing, ManaUnit.spendTrigger = Nothing, ManaUnit.sourceChoices = Nothing, ManaUnit.sourceLastExiled = Nothing, ManaUnit.producer = Nothing, ManaUnit.undecided = False}

-- plainGreen's twin, differing in EXACTLY one field: what Shizuko, Caller of
-- Autumn's trigger adds. The pair is what makes the group below discriminating
-- -- ManaUnit derives Eq, so an assertion naming both by name says which units
-- survived a sweep and not merely how many.
retainedGreen :: ManaUnit.ManaUnit
retainedGreen = plainGreen {ManaUnit.retention = ManaRetention.UntilEndOfTurn}

-- The units of one player's pool, poolUnits generalised over the seat -- three
-- seats being what tells "that player" from "the controller".
poolOf :: PlayerId.PlayerId -> GameState.GameState -> [ManaUnit.ManaUnit]
poolOf pid gs = case Game.poolOf pid gs of
  Mana.Type.MkMana units -> units

-- CR 106.4's retention on the INLINE road (CR 605.3b), the third clause a mana
-- ability's ManaAddition carries onto the units it adds -- the restriction above
-- and Boseiju's rider being the other two. Shizuko, Caller of Autumn is the same
-- clause on the stack road, and the pair is what proves the two roads agree.
--
-- SYNTHETIC, and by census rather than by accident: Scryfall
-- o:"as steps and phases end" returns 30 printings on 2026-09-02, and not one
-- puts the clause on an ACTIVATED ability -- they are player-axis statics
-- (Upwelling, Omnath, Leyline Tyrant), triggered abilities (Savage Ventmaw,
-- Shizuko, Branch of Vitu-Ghazi's turn-up trigger, whose own "{T}: Add {C}"
-- carries no rider) or spells (Rousing Refrain, Tundra Fumarole, The Last Agni
-- Kai). All of those resolve off the stack. Nothing in CR 605.1a forbids the
-- printing: its four criteria say nothing about how long the mana lasts.
--
-- Synthetic Lasting Spring ({2} Artifact, "{T}: Add {C}. Until end of turn, you
-- don't lose this mana as steps and phases end") is that card and nothing else,
-- so the only thing the case can read is the retention.
lastingSpringSpec :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> n ()
lastingSpringSpec s registry = Spec.describe s "Synthetic Lasting Spring" $ do
  -- Two boards differing in ONE permanent -- Serum Powder ({3} Artifact, "{T}:
  -- Add {C}") is the same tap for the same one colourless with no rider on it,
  -- and its mulligan action is unreachable from the battlefield. Both are tapped
  -- inline (Cost.tapForMana, the narrowest path to CR 605.3b), both cross the
  -- same upkeep step's end through Engine.runStep -- so the whole step runs,
  -- CR 500.5's sweep included, rather than Mana.emptiedManaPools being called --
  -- and both are then asked the same cast in the same later phase.
  --
  -- Sol Ring ({1}) is the gameplay reading: neither board has a land or any
  -- other mana source, so the floated {C} is the only way to pay, and the
  -- control's False says the sweep did run at that boundary.
  Spec.it s "CR 500.5 the inline mana survives the step's end, and an ordinary {C} does not" $ do
    spring <- S.printingOf s registry "Synthetic Lasting Spring"
    powder <- S.printingOf s registry "Serum Powder"
    solRing <- S.printingOf s registry "Sol Ring"
    let ran printing = aliceMain (S.runPure S.identityAnswer (tappedAtUpkeep printing) Engine.runStep)
        castsRing gs =
          let (ringId, withRing) = S.addHandCard solRing S.alice gs
           in S.castable S.alice ringId withRing
    Spec.assertBool s (castsRing (ran spring)) "alice casts a {1} spell in a later phase, off mana the step's end did not take"
    Spec.assertBool s (not (castsRing (ran powder))) "and cannot off an ordinary {C}, which that same step's end took"
    Spec.assertEqWith s "the pools say the same thing" (poolOf S.alice (ran spring), poolOf S.alice (ran powder)) ([retainedColorless], [])

-- `printing`'s one mana ability activated inline during alice's upkeep. The
-- schedule loses its head because Setup.emptyGame's `remaining` still begins
-- with the upkeep step, so a runStep-driven board would otherwise advance back
-- into the step it just ran.
tappedAtUpkeep :: Printing.Printing -> GameState.GameState
tappedAtUpkeep printing =
  let (oid, board) = S.addPermanent printing S.alice (Setup.emptyGame S.bothPlayers)
      upkeep =
        board
          { GameState.turn =
              (GameState.turn board)
                { TurnRegisters.phase = Phase.Beginning BeginningStep.Upkeep,
                  TurnRegisters.priority = Just (TurnRegisters.activePlayer (GameState.turn board)),
                  TurnRegisters.remaining = Seq.drop 1 (TurnRegisters.remaining (GameState.turn board))
                }
          }
   in S.runPure S.identityAnswer upkeep (S.tapForMana oid)

-- carolMain one seat over: alice active with priority in her own precombat main
-- phase, which is what a sorcery-speed cast of hers needs (CR 307.1 / 117.1a).
aliceMain :: GameState.GameState -> GameState.GameState
aliceMain gs =
  gs
    { GameState.turn =
        (GameState.turn gs)
          { TurnRegisters.activePlayer = S.alice,
            TurnRegisters.phase = Phase.PrecombatMain,
            TurnRegisters.priority = Just S.alice
          }
    }

-- plainOf's colourless twin, differing in EXACTLY one field: what the Spring's
-- ability adds and Serum Powder's does not. CR 106.3's artifact tag is no part of
-- what separates them: the Spring and the Powder are both artifacts, so either
-- board's mana would carry it.
retainedColorless :: ManaUnit.ManaUnit
retainedColorless = (plainOf ManaType.Colorless) {ManaUnit.retention = ManaRetention.UntilEndOfTurn, ManaUnit.tags = Set.singleton (ProductionTag.CardType CardType.Artifact)}

-- CR 106.6's OTHER subject, and the one no card in the pool reached before: a
-- restriction over ACTIVATIONS rather than over casts. Omen Hawker ({U} 1/1
-- Creature -- Octopus Advisor, "{T}: Add {C}{U}. Spend this mana only to
-- activate abilities") is the printing -- March of the Machine is the paper
-- set -- and it prints no cast half at all, which is why it is the producer: an
-- engine that still read the field as a cast filter cannot come out right here
-- by luck.
--
-- Nothing is omitted from the card, so parun's Omen Hawker is neither stricter
-- nor weaker than printed.
--
-- CR 602.2b is the rule that makes the two subjects different payments: an
-- ability's cost is paid under CR 601.2h as a spell's is, but the object it is
-- paid for is the ability's source and not a spell.
omenHawkerSpec :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> n ()
omenHawkerSpec s registry = Spec.describe s "Omen Hawker" $ do
  -- Kept in Haskell: no scenario view reads `Object.manaSpent` (missing check
  -- kind: a permanent's recorded mana spent). The Hawker's equip activation
  -- (data/scenarios/mana-source/cr-106-6-the-hawker-s-mana-pays-an-equip-cost-and-casts-no-spell.json)
  -- is the gameplay proof; this pins the BOUNDARY an activation's record must not
  -- cross. CR 400.7d's record on a PERMANENT is the mana that cast the spell it
  -- became, and the equip is an activation, whose units go on the CR 602.2a
  -- ability object instead (Cost.payMana's `record` argument). An implementation
  -- recording against the SOURCE would have overwritten the Bonesplitter's field.
  Spec.it s "CR 400.7d the equip records no mana spent on the Bonesplitter" $ do
    hawker <- S.printingOf s registry "Omen Hawker"
    bonesplitter <- S.printingOf s registry "Bonesplitter"
    let (_, g1) = S.addPermanent hawker S.alice (Setup.emptyGame S.bothPlayers)
        (equipId, g2) = S.addPermanent bonesplitter S.alice g1
        (g3, _) = S.handOne bonesplitter g2
    -- From the PROJECTION: Bonesplitter declares CR 702.6a's keyword and prints
    -- no activated ability of its own.
    case Projection.abilitiesOf equipId g3 of
      [] -> Spec.assertFailure s "Bonesplitter should offer rule 702.6a's minted equip ability"
      equipAbility : _ -> do
        let activated = S.runPure S.identityAnswer g3 (Activate.activateAbility S.alice equipId equipAbility)
            equipped = S.runPure S.identityAnswer activated Stack.resolveTop
        Spec.assertEqWith s "CR 400.7d the equip records no mana spent on the Bonesplitter" (fmap Object.manaSpent (Game.lookupObject equipId equipped)) (Just (Mana.Type.MkMana []))

-- One mana of `color` carrying no production tag, plainRed's and plainGreen's
-- generalisation: CR 107.4h reads the SOURCE, and a nonsnow source adds no tag.
plainColor :: Color.Color -> ManaUnit.ManaUnit
plainColor color = ManaUnit.MkManaUnit {ManaUnit.manaType = ManaType.Colored color, ManaUnit.tags = Set.empty, ManaUnit.retention = ManaRetention.Ordinary, ManaUnit.restrictions = Set.empty, ManaUnit.rider = Nothing, ManaUnit.spendTrigger = Nothing, ManaUnit.sourceChoices = Nothing, ManaUnit.sourceLastExiled = Nothing, ManaUnit.producer = Nothing, ManaUnit.undecided = False}

-- CR 601.2g's window offers one source per interchangeability class rather than
-- one per permanent (#217): three Llanowar Elves that nothing tells apart are one
-- option, and anything that does tell one apart puts it back on the menu.
--
-- Llanowar Elves is the issue's own fixture, and each negative below is a board
-- differing from the positive in exactly one thing. Bonesplitter is the owner's
-- minimal falsifier for collapsing by printed card -- tapping the equipped Elf
-- gives up a 3/1 attacker rather than a 1/1 -- and it separates them through the
-- projection. Elvish Hunter's "target creature doesn't untap during its
-- controller's next untap step" separates them where no projection can see it, on
-- Object.doesNotUntapFor.
interchangeableSourcesSpec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
interchangeableSourcesSpec s registry = Spec.describe s "Interchangeable mana sources" $ do
  Spec.it s "CR 106.6 the acquisition behind a choice does not split the mana baking it" $ do
    piker <- S.printingOf s registry "Goblin Piker"
    let (oid, board) = S.addPermanent piker S.alice (Setup.emptyGame S.bothPlayers)
        reading = Just (ManaRestriction.onlyCasts (Filter.HasChosenColor Nothing))
        chose acquisition = board {GameState.objects = Map.adjust (\o -> o {Object.acquisition = acquisition, Object.chosen = (Object.chosen o) {ObjectChoices.colors = Map.singleton acquisition (Set.singleton Color.Blue)}}) oid (GameState.objects board)}
    Spec.assertEqWith
      s
      "one unit either way"
      (Production.sourceChoicesOf reading (Acquisition.Copied (Timestamp.MkTimestamp 3)) oid (chose (Acquisition.Copied (Timestamp.MkTimestamp 3))))
      (Production.sourceChoicesOf reading Acquisition.Own oid (chose Acquisition.Own))

  Spec.it s "CR 601.2g three indistinguishable Elves are offered as one candidate" $ do
    elf <- S.printingOf s registry "Llanowar Elves"
    let (elves, board) = elfBoard elf 3
        (offers, paid, after) = greenWindow board
    Spec.assertEqWith s "asked once, and the three Elves are one candidate" (fmap Foldable.length offers) [1]
    Spec.assertBool s paid "the {G} was paid"
    Spec.assertEqWith s "off exactly one Elf" (tappedCount (NonEmpty.toList elves) after) 1

  -- Filter.BeforeMove's nest reads the record of what a card was and any slot
  -- naming that earlier id, so both tell two graveyard cards apart.
  Spec.it s "CR 400.7 Interchangeable.objects does not call cards alike whose earlier records differ or whose earlier id a slot names" $ do
    piker <- S.printingOf s registry "Goblin Piker"
    let (plain, g1) = S.addPermanent piker S.alice (Setup.emptyGame S.bothPlayers)
        (twin, g2) = S.addPermanent piker S.alice g1
        (grown, board) = S.addPermanent piker S.alice g2
        counted = board {GameState.objects = Map.adjust (\o -> o {Object.counters = Map.singleton CounterKind.PlusOnePlusOne 1}) grown (GameState.objects board)}
        moved = Foldable.foldl' (\g oid -> S.runPure S.identityAnswer g (Event.changeZone Settle.none oid Zone.Graveyard)) counted [plain, twin, grown]
        cardOf gs oid = Foldable.find (\card -> Count.Engine.departedAs gs card == Just oid) (Game.zoneMembers Zone.Graveyard S.alice gs)
        alike gs x y = Interchangeable.objects (Projection.projectAll gs) gs <$> cardOf gs x <*> cardOf gs y
        (holder, bound) = S.addPermanent piker S.alice moved
        naming = Common.bindObjectsSlot holder (SlotName.MkSlotName (Text.pack "sacrificed")) (Seq.singleton plain) bound
    Spec.assertEqWith s "the same record, with nothing naming either" (alike moved plain twin) (Just True)
    Spec.assertEqWith s "a counter on the record tells them apart" (alike moved plain grown) (Just False)
    Spec.assertEqWith s "the same record, with a slot naming one's earlier id" (alike naming plain twin) (Just False)

  -- A FromAnywhere ref finds the card a slot named before a shuffle re-minted it
  -- (Tempest Efreet), so the slot still tells it from its twin.
  Spec.it s "CR 701.24a Interchangeable.objects does not call library cards alike where a slot names the id one had before a shuffle" $ do
    piker <- S.printingOf s registry "Goblin Piker"
    let (first, g1) = S.addPermanent piker S.alice (Setup.emptyGame S.bothPlayers)
        (second, g2) = S.addPermanent piker S.alice g1
        moved = Foldable.foldl' (\g oid -> S.runPure S.identityAnswer g (Event.changeZone Settle.none oid Zone.Library)) g2 [first, second]
        (holder, board) = S.addPermanent piker S.alice moved
        shuffled gs = S.runPure S.identityAnswer gs (Event.shuffleLibrary S.alice)
        naming = Common.bindObjectsSlot holder (SlotName.MkSlotName (Text.pack "sacrificed")) (Seq.singleton first) board
        alike gs = case Game.zoneMembers Zone.Library S.alice gs of
          [x, y] -> Just (Interchangeable.objects (Projection.projectAll gs) gs x y)
          _ -> Nothing
    Spec.assertEqWith s "a slot naming what one was tells them apart" (alike (shuffled naming)) (Just False)
    Spec.assertEqWith s "with nothing naming either they are alike" (alike (shuffled board)) (Just True)

  -- CR 702.30a's window is read only by echo's own trigger, so it parts two
  -- Goblin Patrols and leaves two Swamps alike. The scenarios under
  -- data/scenarios/mana/ named for CR 601.2g's Swamps are the Swamps' gameplay
  -- half (#6721).
  Spec.it s "CR 702.30a the control clock parts two permanents with echo and no others" $ do
    patrol <- S.printingOf s registry "Goblin Patrol"
    swamp <- S.printingOf s registry "Swamp"
    let alike clock printing =
          let (older, g1) = S.addPermanent printing S.alice (Setup.emptyGame S.bothPlayers)
              (newer, board) = S.addPermanent printing S.alice g1
              clocked = board {GameState.objects = Map.adjust (\o -> o {Object.controlClock = clock}) newer (GameState.objects board)}
           in Interchangeable.objects (Projection.projectAll clocked) clocked older newer
        opened = Map.singleton S.alice ControlClock.Gained
    Spec.assertEqWith s "two Goblin Patrols, neither in its window" (alike Map.empty patrol) True
    Spec.assertEqWith s "two Goblin Patrols, one in its window" (alike opened patrol) False
    Spec.assertEqWith s "two Swamps, one in the window" (alike opened swamp) True

  -- The owner's minimal falsifier for collapsing by printed card: what the
  -- elision must not do is answer "which Elf" for a player whose Elves are a 3/1
  -- and a 1/1. It is caught twice over -- Bonesplitter's +2/+0 is in the
  -- projection, and the Equipment names its host through Object.attachedTo.
  Spec.it s "CR 601.2g an equipped Elf is a candidate of its own" $ do
    elf <- S.printingOf s registry "Llanowar Elves"
    splitter <- S.printingOf s registry "Bonesplitter"
    let (elves, plain) = elfBoard elf 3
        (weapon, armed) = S.addPermanent splitter S.alice plain
        board = S.attach weapon (NonEmpty.head elves) armed
        (offers, paid, after) = greenWindow board
    Spec.assertEqWith s "asked once, with the equipped Elf beside the two that are alike" (fmap Foldable.length offers) [2]
    Spec.assertBool s paid "the {G} was paid"
    Spec.assertEqWith s "off exactly one Elf" (tappedCount (NonEmpty.toList elves) after) 1

  -- CR 201.5a: Gutter Grime's Ooze names its creator in its own text
  -- (Projection.bakeCreator), so the Elf it names -- standing in for a creator
  -- that is a mana source -- is a candidate of its own, and nothing on the Elf
  -- itself says so. This turns Parun.Engine.Interchangeable's textNames
  -- from a regression fence into a proved behaviour.
  Spec.it s "CR 201.5a / 601.2g an Elf a token's text names as its creator is a candidate of its own" $ do
    elf <- S.printingOf s registry "Llanowar Elves"
    grime <- S.printingOf s registry "Gutter Grime"
    let (elves, plain) = elfBoard elf 3
        ooze = (Printing.card grime) {Card.Type.faces = NonEmpty.fromList (CardSpec.mintedFaces (S.combinedFace grime))}
        (_, board) = S.addToken (Projection.bakeCreator (NonEmpty.head elves) ooze) S.alice plain
        (offers, paid, after) = greenWindow board
    Spec.assertEqWith s "asked once, with the named Elf beside the two that are alike" (fmap Foldable.length offers) [2]
    Spec.assertBool s paid "the {G} was paid"
    Spec.assertEqWith s "off exactly one Elf" (tappedCount (NonEmpty.toList elves) after) 1

  -- Object.doesNotUntapFor, which Elvish Hunter writes. Nothing about the Elf's
  -- characteristics changes, so this is the case a projection-only test would
  -- collapse: tapping the frozen Elf costs nothing, tapping either other one
  -- costs a whole untap step.
  Spec.it s "CR 601.2g an Elf that will not untap is a candidate of its own" $ do
    elf <- S.printingOf s registry "Llanowar Elves"
    let (elves, plain) = elfBoard elf 3
        board = freeze (NonEmpty.head elves) plain
        (offers, paid, after) = greenWindow board
    Spec.assertEqWith s "asked once, with the frozen Elf beside the two that are alike" (fmap Foldable.length offers) [2]
    Spec.assertBool s paid "the {G} was paid"
    Spec.assertEqWith s "off exactly one Elf" (tappedCount (NonEmpty.toList elves) after) 1

  -- Object.bindings, the other half of what one object can say about another: a
  -- spell on the stack that took one Elf as its target (CR 601.2c) separates it
  -- from the two it is otherwise identical to, and neither the Elf's own record
  -- nor its projection carries a word about it.
  --
  -- Two steps, because a spell's targets reach Object.bindings only once CR
  -- 601.2i has finished the cast -- the window CR 601.2g opens for that same
  -- cast runs while they are still a local. The Forest pays for the Giant
  -- Growth, so all three Elves are still untapped for the window that follows.
  Spec.it s "CR 601.2g an Elf a spell on the stack targets is a candidate of its own" $ do
    elf <- S.printingOf s registry "Llanowar Elves"
    forest <- S.printingOf s registry "Forest"
    growth <- S.printingOf s registry "Giant Growth"
    let (elves, plain) = elfBoard elf 3
        (land, wooded) = S.addPermanent forest S.alice plain
        (board, spell) = S.handOne growth wooded
        aimed = NonEmpty.head elves
        casting :: Prompt.Prompt r -> r
        casting p = case p of
          Prompt.ChooseTargets _ _ _ offer -> S.preferring ((==) (Just aimed) . Recipient.objectOf) offer
          _ -> ManaSpec.prefersSource land p
        onStack = S.runPure casting board (S.cast S.alice spell)
        (offers, paid, after) = greenWindow onStack
    -- [1] is what a lost target or a rewound cast would leave, so this is also
    -- the guard that the two steps above did what they say.
    Spec.assertEqWith s "asked once, with the targeted Elf beside the two that are alike" (fmap Foldable.length offers) [2]
    Spec.assertBool s paid "the {G} was paid"
    Spec.assertEqWith s "off exactly one Elf" (tappedCount (NonEmpty.toList elves) after) 1

  -- Parun.Engine.Interchangeable.namedByStored SEARCHES a stored continuous
  -- effect for the two ids rather than requiring StoredEffects.continuousEffects
  -- empty. Here the effect sits on the Bonesplitter, which is attached to
  -- nothing, so it says nothing about any Elf and the three are still one
  -- option. The +0/+0 changes no projection, so the control below differs from
  -- this board in the row's affected set alone.
  Spec.it s "CR 611.2c a stored continuous effect that names no Elf leaves the elision standing" $ do
    elf <- S.printingOf s registry "Llanowar Elves"
    splitter <- S.printingOf s registry "Bonesplitter"
    let (elves, plain) = elfBoard elf 3
        (weapon, armed) = S.addPermanent splitter S.alice plain
        board = S.withEffect weapon nothingMore armed
        (offers, paid, after) = greenWindow board
    Spec.assertEqWith s "asked once, and the three Elves are one candidate" (fmap Foldable.length offers) [1]
    Spec.assertBool s paid "the {G} was paid"
    Spec.assertEqWith s "off exactly one Elf" (tappedCount (NonEmpty.toList elves) after) 1

  -- The control: CR 611.2c's affected set names ONE Elf. The +0/+0 leaves its
  -- projection the same as its neighbours', so only the search tells it apart --
  -- conservatively, since a row about an object is taken to matter to it.
  Spec.it s "CR 611.2c an Elf a stored continuous effect names is a candidate of its own" $ do
    elf <- S.printingOf s registry "Llanowar Elves"
    splitter <- S.printingOf s registry "Bonesplitter"
    let (elves, plain) = elfBoard elf 3
        (_, armed) = S.addPermanent splitter S.alice plain
        board = S.withEffect (NonEmpty.head elves) nothingMore armed
        (offers, paid, after) = greenWindow board
    Spec.assertEqWith s "asked once, with the named Elf beside the two that are alike" (fmap Foldable.length offers) [2]
    Spec.assertEqWith s "and the three Elves project identically" (fmap (\z -> S.powerToughnessOf z board) (NonEmpty.toList elves)) (replicate 3 (Just (1, 1)))
    Spec.assertBool s paid "the {G} was paid"
    Spec.assertEqWith s "off exactly one Elf" (tappedCount (NonEmpty.toList elves) after) 1

  -- CR 115.1: a target slot's chooser (TargetSlot.chooser) is searched too. The
  -- row is planted: a printed chooser's slot read is masked by its Mode's
  -- slot-key read, or is a granted ability's own and answers nothing, and
  -- HolderOfObject, the chooser naming an object outright, is baked only into
  -- quantities (Quantity.bakeBound). The row affects the Bonesplitter, so only
  -- the chooser can name an Elf.
  Spec.it s "CR 115.1 an Elf a stored target slot's chooser names is a candidate of its own" $ do
    elf <- S.printingOf s registry "Llanowar Elves"
    splitter <- S.printingOf s registry "Bonesplitter"
    let (elves, plain) = elfBoard elf 3
        (weapon, armed) = S.addPermanent splitter S.alice plain
        chosenFor oid = Modification.GainEnchant (TargetSlot.chosenBy (PlayerRef.HolderOfObject Holder.Controller oid) (TargetSlot.required Pool.Creatures Nothing))
        (offers, paid, after) = greenWindow (S.withEffect weapon (chosenFor (NonEmpty.head elves)) armed)
        (unnamed, _, _) = greenWindow (S.withEffect weapon (chosenFor weapon) armed)
    Spec.assertEqWith s "asked once, with the named Elf beside the two that are alike" (fmap Foldable.length offers) [2]
    Spec.assertEqWith s "and with the chooser naming the Bonesplitter, the three Elves are one candidate" (fmap Foldable.length unnamed) [1]
    Spec.assertBool s paid "the {G} was paid"
    Spec.assertEqWith s "off exactly one Elf" (tappedCount (NonEmpty.toList elves) after) 1

  -- CR 613.7a: an object's static abilities apply at its timestamp, so a
  -- layered row stamped between two Elves orders against them differently.
  -- The row names only bob's Bears; what moves between the two boards is its
  -- timestamp. Conservative: a Llanowar Elves has no static ability to order.
  Spec.it s "CR 613.7a a stored continuous effect stamped between two Elves parts them" $ do
    elf <- S.printingOf s registry "Llanowar Elves"
    bears <- S.printingOf s registry "Grizzly Bears"
    let (first, one) = S.addPermanent elf S.alice (Setup.emptyGame S.bothPlayers)
        (bear, withBears) = S.addPermanent bears S.bob one
        addTwo gs = let (second, g1) = S.addPermanent elf S.alice gs; (third, g2) = S.addPermanent elf S.alice g1 in ([first, second, third], g2)
        (elves, between) = addTwo (S.withEffect bear nothingMore withBears)
        (_, afterAll) = fmap (S.withEffect bear nothingMore) (addTwo withBears)
        (offers, paid, after) = greenWindow between
        (aligned, _, _) = greenWindow afterAll
    Spec.assertEqWith s "asked once, with the first Elf beside the two stamped after the row" (fmap Foldable.length offers) [2]
    Spec.assertEqWith s "and stamped after all three, the Elves are one candidate" (fmap Foldable.length aligned) [1]
    Spec.assertBool s paid "the {G} was paid"
    Spec.assertEqWith s "off exactly one Elf" (tappedCount elves after) 1

  -- CR 611.2b: "for as long as" carries a Condition, which the search reads
  -- through. One counting bob's Bears says nothing about the Elves; the same
  -- count baked down to one Elf (Filter.IsObject) parts that Elf from the two.
  Spec.it s "CR 611.2b a conditional duration that names no Elf leaves the elision standing" $ do
    elf <- S.printingOf s registry "Llanowar Elves"
    bears <- S.printingOf s registry "Grizzly Bears"
    let (elves, plain) = elfBoard elf 3
        (bear, withBears) = S.addPermanent bears S.bob plain
        board = S.withEffect bear nothingMore withBears
        lasting criterion = board {GameState.stored = (GameState.stored board) {StoredEffects.continuousEffects = fmap (\row -> row {ContinuousEffect.expiry = Expiry.While (While.MkWhile S.alice (onBattlefield criterion) Nothing WhileLimit.Unlimited)}) (StoredEffects.continuousEffects (GameState.stored board))}}
        (offers, paid, after) = greenWindow (lasting (Filter.HeldByPlayer Holder.Controller S.bob))
        (named, _, _) = greenWindow (lasting (Filter.IsObject (NonEmpty.head elves)))
    Spec.assertEqWith s "asked once, and the three Elves are one candidate" (fmap Foldable.length offers) [1]
    Spec.assertEqWith s "and lasting while one Elf is on the battlefield, that Elf is a candidate of its own" (fmap Foldable.length named) [2]
    Spec.assertBool s paid "the {G} was paid"
    Spec.assertEqWith s "off exactly one Elf" (tappedCount (NonEmpty.toList elves) after) 1

  -- CR 615.7: Mending Hands ({W} Instant, "Prevent the next 4 damage that would
  -- be dealt to any target this turn") stores a floating replacement, searched
  -- rather than required absent. Shielding bob's Bears says nothing about the
  -- Elves.
  Spec.it s "CR 615.7 Mending Hands shielding another creature leaves the elision standing" $ do
    (elves, shielded) <- mendingHandsBoard s registry (\_ bear -> bear)
    let (offers, paid, after) = greenWindow shielded
    Spec.assertBool s (not (Foldable.null (StoredEffects.replacements (GameState.stored shielded)))) "the shield is stored"
    Spec.assertEqWith s "asked once, and the three Elves are one candidate" (fmap Foldable.length offers) [1]
    Spec.assertBool s paid "the {G} was paid"
    Spec.assertEqWith s "off exactly one Elf" (tappedCount (NonEmpty.toList elves) after) 1

  -- The control: the shield on one Elf, which damage would tell apart and no
  -- projection shows.
  Spec.it s "CR 615.7 an Elf Mending Hands shields is a candidate of its own" $ do
    (elves, shielded) <- mendingHandsBoard s registry (\elves _ -> NonEmpty.head elves)
    let (offers, paid, after) = greenWindow shielded
    Spec.assertEqWith s "asked once, with the shielded Elf beside the two that are alike" (fmap Foldable.length offers) [2]
    Spec.assertBool s paid "the {G} was paid"
    Spec.assertEqWith s "off exactly one Elf" (tappedCount (NonEmpty.toList elves) after) 1

  -- CR 120.1 from the recipient's side: two of bob's Grizzly Bears dealt combat
  -- damage to two of alice's three Elves, 2/2 under Glorious Anthem so they
  -- live, and the combat is over (CR 511.3 clears its record, so nothing but the
  -- log remembers it). A damaged Elf's own view says only that it was dealt
  -- damage; WHICH Bears did it lives in the Bears' view, where Brine Hag's
  -- "dealt damage to it" reads it with the Elf as the source. Different Bears
  -- part the two Elves; one Bears damaging both leaves them alike. Damage dealt
  -- through the funnel rather than an activation, whose CR 602.2 log entry
  -- names its target and would part the Elves on its own.
  Spec.it s "CR 120.1 Elves damaged by different Bears are candidates of their own" $ do
    elf <- S.printingOf s registry "Llanowar Elves"
    anthem <- S.printingOf s registry "Glorious Anthem"
    bears <- S.printingOf s registry "Grizzly Bears"
    let (elves, plain) = elfBoard elf 3
        (_, anthemed) = S.addPermanent anthem S.alice plain
        (first, g1) = S.addPermanent bears S.bob anthemed
        (second, ready) = S.addPermanent bears S.bob g1
        (elfA, elfB) = case NonEmpty.toList elves of
          a : b : _ -> (a, b)
          _ -> (NonEmpty.head elves, NonEmpty.head elves)
        hit pairs gs = S.runPure S.identityAnswer gs (Damage.applyDamage Settle.none (fmap (\(source, victim) -> Event.damageEvent gs DamageKind.Combat Nothing source (Recipient.ToCreature victim) 1) pairs))
        apart = hit [(first, elfA), (second, elfB)] ready
        together = hit [(first, elfA), (first, elfB)] ready
        (offers, paid, after) = greenWindow apart
        (alike, _, _) = greenWindow together
    Spec.assertEqWith s "asked once, with each damaged Elf a candidate of its own beside the untouched one" (fmap Foldable.length offers) [3]
    Spec.assertEqWith s "and damaged by the same Bears, the two are one candidate" (fmap Foldable.length alike) [2]
    -- The premises, after the assertions above.
    Spec.assertEqWith s "CR 120.3e: one damage on each damaged Elf" (fmap (\z -> S.damageOf z apart) [elfA, elfB]) [Just 1, Just 1]
    Spec.assertEqWith s "and the same on the other board" (fmap (\z -> S.damageOf z together) [elfA, elfB]) [Just 1, Just 1]
    Spec.assertEqWith s "the Anthem keeps all three Elves 2/2" (fmap (\z -> S.powerToughnessOf z apart) (NonEmpty.toList elves)) (replicate 3 (Just (2, 2)))
    Spec.assertBool s paid "the {G} was paid"
    Spec.assertEqWith s "off exactly one Elf" (tappedCount (NonEmpty.toList elves) after) 1

  -- CR 120.1 / 608.2i: the same pair of boards with the damage dealt on a turn
  -- since finished, where only History.pastTurns holds it
  -- (Interchangeable.actedOnBy's Game.damageBeforeThisTurn half).
  Spec.it s "CR 120.1 Elves damaged by different Bears on an earlier turn are candidates of their own" $ do
    elf <- S.printingOf s registry "Llanowar Elves"
    anthem <- S.printingOf s registry "Glorious Anthem"
    bears <- S.printingOf s registry "Grizzly Bears"
    let (elves, plain) = elfBoard elf 3
        (_, anthemed) = S.addPermanent anthem S.alice plain
        (first, g1) = S.addPermanent bears S.bob anthemed
        (second, ready) = S.addPermanent bears S.bob g1
        (elfA, elfB) = case NonEmpty.toList elves of
          a : b : _ -> (a, b)
          _ -> (NonEmpty.head elves, NonEmpty.head elves)
        hit pairs gs = S.runPure S.identityAnswer gs (Damage.applyDamage Settle.none (fmap (\(source, victim) -> Event.damageEvent gs DamageKind.Combat Nothing source (Recipient.ToCreature victim) 1) pairs))
        apart = Engine.beginTurnOf S.bob (hit [(first, elfA), (second, elfB)] ready)
        together = Engine.beginTurnOf S.bob (hit [(first, elfA), (first, elfB)] ready)
        (offers, paid, after) = greenWindow apart
        (alike, _, _) = greenWindow together
        damageLogged = Foldable.length . Game.damageInLog . TurnRegisters.events . GameState.turn
    Spec.assertEqWith s "asked once, with each damaged Elf a candidate of its own beside the untouched one" (fmap Foldable.length offers) [3]
    Spec.assertEqWith s "and damaged by the same Bears, the two are one candidate" (fmap Foldable.length alike) [2]
    -- The premises, after the assertions above.
    Spec.assertEqWith s "the handoff cleared the log of the damage" (fmap damageLogged [apart, together]) [0, 0]
    Spec.assertEqWith s "and filed it under the finished turn" (fmap (Foldable.length . Game.damageBeforeThisTurn) [apart, together]) [2, 2]
    Spec.assertEqWith s "the same damage still marked on each damaged Elf, either board" (fmap (\z -> S.damageOf z apart) [elfA, elfB]) (fmap (\z -> S.damageOf z together) [elfA, elfB])
    Spec.assertBool s paid "the {G} was paid"
    Spec.assertEqWith s "off exactly one Elf" (tappedCount (NonEmpty.toList elves) after) 1

  -- CR 608.2i: two Elves that blocked the same Bears, one before bob's
  -- Glorious Anthem arrived and one after. A partner is judged as it was at the
  -- block (Count.blocksThisTurn, Time to Reflect's rulings), so a Filter on it
  -- can tell the two apart though both name the Bears' id.
  Spec.it s "CR 608.2i Elves that blocked the same Bears before and after it grew are candidates of their own" $ do
    elf <- S.printingOf s registry "Llanowar Elves"
    anthem <- S.printingOf s registry "Glorious Anthem"
    bears <- S.printingOf s registry "Grizzly Bears"
    let (elves, plain) = elfBoard elf 3
        (bear, ready) = S.addPermanent bears S.bob plain
        (elfA, elfB) = case NonEmpty.toList elves of
          a : b : _ -> (a, b)
          _ -> (NonEmpty.head elves, NonEmpty.head elves)
        block blocker = Combat.recordBecameBlocking (BecameBlocking.MkBecameBlocking blocker bear BlockProducer.Declared False Set.empty) blocker bear
        grow = snd . S.addPermanent anthem S.bob
        apart = block elfB (grow (block elfA ready))
        together = grow (block elfB (block elfA ready))
        (offers, paid, after) = greenWindow apart
        (alike, _, _) = greenWindow together
        partnerPowers gs = do
          GameEvent.BecameBlocking b <- fmap LoggedEvent.event (Foldable.toList (Turn.eventsThisTurn gs))
          let snapshot = BecameBlocking.attackerSnapshot b
          pure (PC.power (ObjectSnapshot.characteristics snapshot))
    Spec.assertEqWith s "asked once, with each blocking Elf a candidate of its own beside the untouched one" (fmap Foldable.length offers) [3]
    Spec.assertEqWith s "and having blocked the same Bears alike, the two are one candidate" (fmap Foldable.length alike) [2]
    -- The premises, after the assertions above.
    Spec.assertEqWith s "the Bears was 2/2 at the first block and 3/3 at the second" (partnerPowers apart) [Just 2, Just 3]
    Spec.assertEqWith s "and 2/2 at both on the other board" (partnerPowers together) [Just 2, Just 2]
    Spec.assertEqWith s "the Anthem stands on both boards" (fmap (S.powerToughnessOf bear) [apart, together]) [Just (3, 3), Just (3, 3)]
    Spec.assertBool s paid "the {G} was paid"
    Spec.assertEqWith s "off exactly one Elf" (tappedCount (NonEmpty.toList elves) after) 1

  -- CR 120.1 from the source's side: Elves that dealt bob damage, one 2 and one
  -- 1, agree on every View field but not on Quantity.DamageDealtThisTurn
  -- DealtBy, which Chandra, Fire of Kaladesh reads.
  Spec.it s "CR 120.1 Elves that dealt different amounts of damage are candidates of their own" $ do
    elf <- S.printingOf s registry "Llanowar Elves"
    let (elves, ready) = elfBoard elf 3
        (elfA, elfB) = case NonEmpty.toList elves of
          a : b : _ -> (a, b)
          _ -> (NonEmpty.head elves, NonEmpty.head elves)
        hit amounts gs = S.runPure S.identityAnswer gs (Damage.applyDamage Settle.none (fmap (\(source, amount) -> Event.damageEvent gs DamageKind.Noncombat Nothing source (Recipient.ToPlayer S.bob) amount) amounts))
        apart = hit [(elfA, 2), (elfB, 1)] ready
        together = hit [(elfA, 1), (elfB, 1)] ready
        (offers, paid, after) = greenWindow apart
        (alike, _, _) = greenWindow together
    Spec.assertEqWith s "asked once, with each Elf that dealt damage a candidate of its own beside the untouched one" (fmap Foldable.length offers) [3]
    Spec.assertEqWith s "and having dealt the same amount, the two are one candidate" (fmap Foldable.length alike) [2]
    Spec.assertBool s paid "the {G} was paid"
    Spec.assertEqWith s "off exactly one Elf" (tappedCount (NonEmpty.toList elves) after) 1

  -- The same Elves with one total, split otherwise between two players, which
  -- DamageExtent.GreatestPair and ObjectDamage.to tell apart.
  Spec.it s "CR 120.1 Elves that divided the same damage differently are candidates of their own" $ do
    elf <- S.printingOf s registry "Llanowar Elves"
    let (elves, ready) = elfBoard elf 3
        (elfA, elfB) = case NonEmpty.toList elves of
          a : b : _ -> (a, b)
          _ -> (NonEmpty.head elves, NonEmpty.head elves)
        hit dealings gs = S.runPure S.identityAnswer gs (Damage.applyDamage Settle.none (fmap (\(source, pid, amount) -> Event.damageEvent gs DamageKind.Noncombat Nothing source (Recipient.ToPlayer pid) amount) dealings))
        apart = hit [(elfA, S.alice, 1), (elfA, S.bob, 3), (elfB, S.alice, 2), (elfB, S.bob, 2)] ready
        together = hit [(elfA, S.alice, 1), (elfA, S.bob, 3), (elfB, S.alice, 1), (elfB, S.bob, 3)] ready
        offered gs = let (offers, _, _) = greenWindow gs in fmap Foldable.length offers
    Spec.assertEqWith s "asked once, with each Elf that dealt damage a candidate of its own beside the untouched one" (offered apart) [3]
    Spec.assertEqWith s "and having divided it alike, the two are one candidate" (offered together) [2]

  -- The same Elves dealing one Jace Beleren 2 each: at 3 loyalty the second is 1
  -- over, which ObjectDamage.excess tells apart, and at 4 neither is. No creature
  -- can show it, since Object.damageBySource names each source that marked it.
  Spec.it s "CR 120.10 Elves that dealt different excess damage are candidates of their own" $ do
    elf <- S.printingOf s registry "Llanowar Elves"
    jace <- S.printingOf s registry "Jace Beleren"
    let (elves, plain) = elfBoard elf 3
        (walker, ready) = S.addPermanent jace S.bob plain
        (elfA, elfB) = case NonEmpty.toList elves of
          a : b : _ -> (a, b)
          _ -> (NonEmpty.head elves, NonEmpty.head elves)
        hit source gs = S.runPure S.identityAnswer gs (Damage.applyDamage Settle.none [Event.damageEvent gs DamageKind.Noncombat Nothing source (Recipient.ToPlaneswalker walker) 2])
        offered loyalty =
          let (offers, _, _) = greenWindow (hit elfB (hit elfA (S.addCounter CounterKind.Loyalty loyalty walker ready)))
           in fmap Foldable.length offers
    Spec.assertEqWith s "asked once, with each Elf that dealt damage a candidate of its own beside the untouched one" (offered 3) [3]
    Spec.assertEqWith s "and with none of it excess, the two are one candidate" (offered 4) [2]

  -- CR 603.7c: Salt Road Skirmish ({3}{B} Sorcery, "Destroy target creature.
  -- Create two 1/1 red Warrior creature tokens. They gain haste until end of
  -- turn. Sacrifice them at the beginning of the next end step.") arms a delayed
  -- trigger whose bindings name the two tokens. A delayed trigger is searched
  -- rather than required absent, so the Elves are still alike.
  Spec.it s "CR 603.7c Salt Road Skirmish's delayed sacrifice leaves the elision standing" $ do
    (elves, armed) <- saltRoadBoard s registry
    let (offers, paid, after) = greenWindow armed
    Spec.assertEqWith s "the sacrifice is armed" (Seq.length (StoredEffects.delayedTriggers (GameState.stored armed))) 1
    Spec.assertEqWith s "asked once, and the three Elves are one candidate" (fmap Foldable.length offers) [1]
    Spec.assertBool s paid "the {G} was paid"
    Spec.assertEqWith s "off exactly one Elf" (tappedCount (NonEmpty.toList elves) after) 1

  -- The control: the same board with the delayed trigger's binding moved to one
  -- Elf, which its firing would sacrifice.
  Spec.it s "CR 603.7c an Elf a delayed trigger will sacrifice is a candidate of its own" $ do
    (elves, armed) <- saltRoadBoard s registry
    let aimed binding = binding {Binding.objects = Just (Seq.singleton (NonEmpty.head elves))}
        moved = armed {GameState.stored = (GameState.stored armed) {StoredEffects.delayedTriggers = fmap (\entry -> entry {DelayedTrigger.bindings = fmap aimed (DelayedTrigger.bindings entry)}) (StoredEffects.delayedTriggers (GameState.stored armed))}}
        (offers, paid, after) = greenWindow moved
    Spec.assertEqWith s "asked once, with the doomed Elf beside the two that are alike" (fmap Foldable.length offers) [2]
    Spec.assertBool s paid "the {G} was paid"
    Spec.assertEqWith s "off exactly one Elf" (tappedCount (NonEmpty.toList elves) after) 1

  -- CR 701.19c: a "can't be regenerated" row is one of the flat rows namedByStored
  -- searches. On bob's Bears it says nothing about the Elves.
  Spec.it s "CR 701.19c a can't-be-regenerated row on another creature leaves the elision standing" $ do
    elf <- S.printingOf s registry "Llanowar Elves"
    bears <- S.printingOf s registry "Grizzly Bears"
    let (elves, plain) = elfBoard elf 3
        (bear, withBears) = S.addPermanent bears S.bob plain
        (offers, paid, after) = greenWindow (unregeneratable bear bear withBears)
    Spec.assertEqWith s "asked once, and the three Elves are one candidate" (fmap Foldable.length offers) [1]
    Spec.assertBool s paid "the {G} was paid"
    Spec.assertEqWith s "off exactly one Elf" (tappedCount (NonEmpty.toList elves) after) 1

  -- The control: the row on an Elf, which regenerating would tell apart and no
  -- projection shows.
  Spec.it s "CR 701.19c an Elf that can't be regenerated is a candidate of its own" $ do
    elf <- S.printingOf s registry "Llanowar Elves"
    bears <- S.printingOf s registry "Grizzly Bears"
    let (elves, plain) = elfBoard elf 3
        (bear, withBears) = S.addPermanent bears S.bob plain
        (offers, paid, after) = greenWindow (unregeneratable bear (NonEmpty.head elves) withBears)
    Spec.assertEqWith s "asked once, with the marked Elf beside the two that are alike" (fmap Foldable.length offers) [2]
    Spec.assertBool s paid "the {G} was paid"
    Spec.assertEqWith s "off exactly one Elf" (tappedCount (NonEmpty.toList elves) after) 1

  -- The other flat rows namedByStored searches, each naming one Elf from bob's
  -- Bears, and each a difference no projection shows: the Elf a row names is a
  -- candidate of its own.
  Spec.it s "CR 508.1c an Elf that can't attack is a candidate of its own" $ do
    offers <- namedRowOffers s registry $ \bear elf gs ->
      let (ts, gs1) = Game.freshTimestamp gs
       in gs1 {GameState.stored = (GameState.stored gs1) {StoredEffects.attackProhibitions = [ActiveAttackProhibition.MkActiveAttackProhibition bear S.bob ts Expiry.AtCleanup (RestrictedCreatures.Named elf) Nothing]}}
    Spec.assertEqWith s "asked once, with the named Elf beside the two that are alike" offers [2]

  Spec.it s "CR 509.1c an Elf that must block the Bears is a candidate of its own" $ do
    offers <- namedRowOffers s registry $ \bear elf gs ->
      let (ts, gs1) = Game.freshTimestamp gs
       in gs1 {GameState.stored = (GameState.stored gs1) {StoredEffects.blockRequirements = [ActiveBlockRequirement.MkActiveBlockRequirement bear S.alice ts Expiry.AtCleanup (RestrictedCreatures.Named elf) (Just (RestrictedCreatures.Named bear)) RequirementArity.EachSubject]}}
    Spec.assertEqWith s "asked once, with the named Elf beside the two that are alike" offers [2]

  Spec.it s "CR 116.2d an Elf whose ability a player ignores is a candidate of its own" $ do
    offers <- namedRowOffers s registry $ \_ elf gs ->
      gs {GameState.stored = (GameState.stored gs) {StoredEffects.ignoredAbilities = [IgnoredAbility.MkIgnoredAbility S.bob elf (AbilityName.MkAbilityName (Text.pack "mana")) Expiry.AtCleanup]}}
    Spec.assertEqWith s "asked once, with the named Elf beside the two that are alike" offers [2]

  -- A copy of itself: CR 707.2's copiable values are the ones it already has, so
  -- only the row's object set tells it apart.
  Spec.it s "CR 707.2 an Elf a stored copy effect names is a candidate of its own" $ do
    offers <- namedRowOffers s registry $ \bear elf gs ->
      let (ts, gs1) = Game.freshTimestamp gs
       in gs1 {GameState.stored = (GameState.stored gs1) {StoredEffects.copyEffects = [ActiveCopy.MkActiveCopy bear ts Expiry.AtCleanup (CopyCoverage.These (Set.singleton elf)) (Projection.project elf gs) Nothing Nothing]}}
    Spec.assertEqWith s "asked once, with the named Elf beside the two that are alike" offers [2]

  -- CR 506.4: a combat in progress is searched rather than required empty. Bob's
  -- Bears attacking alice involves no Elf, so the three are still alike.
  Spec.it s "CR 506.4 a combat the Elves are not in leaves the elision standing" $ do
    elf <- S.printingOf s registry "Llanowar Elves"
    bears <- S.printingOf s registry "Grizzly Bears"
    let (elves, plain) = elfBoard elf 3
        (bear, withBears) = S.addPermanent bears S.bob plain
        (offers, paid, after) = greenWindow (inCombat bear Nothing withBears)
    Spec.assertEqWith s "asked once, and the three Elves are one candidate" (fmap Foldable.length offers) [1]
    Spec.assertBool s paid "the {G} was paid"
    Spec.assertEqWith s "off exactly one Elf" (tappedCount (NonEmpty.toList elves) after) 1

  -- The control: one Elf BLOCKS the Bears. Declaring a blocker taps nothing
  -- (CR 509.1), so the blocking Elf is equal whole and in projection to the two
  -- beside it, and only the combat record says otherwise -- tapping it for mana
  -- leaves it blocking, tapping another does not.
  Spec.it s "CR 509.1g a blocking Elf is a candidate of its own" $ do
    elf <- S.printingOf s registry "Llanowar Elves"
    bears <- S.printingOf s registry "Grizzly Bears"
    let (elves, plain) = elfBoard elf 3
        (bear, withBears) = S.addPermanent bears S.bob plain
        board = inCombat bear (Just (NonEmpty.head elves)) withBears
        (offers, paid, after) = greenWindow board
    Spec.assertEqWith s "asked once, with the blocking Elf beside the two that are alike" (fmap Foldable.length offers) [2]
    Spec.assertEqWith s "and the three Elves project identically" (fmap (\z -> S.powerToughnessOf z board) (NonEmpty.toList elves)) (replicate 3 (Just (1, 1)))
    Spec.assertBool s paid "the {G} was paid"
    Spec.assertEqWith s "off exactly one Elf" (tappedCount (NonEmpty.toList elves) after) 1

  -- CR 608.2i: "attacked this turn" is read off the turn's log, which neither the
  -- Elf's record nor its projection carries -- an Elf untapped after attacking
  -- is otherwise equal to one that never did. The log naming bob's Bears says
  -- nothing about the Elves.
  Spec.it s "CR 608.2i a creature that attacked this turn leaves the Elves alike" $ do
    elf <- S.printingOf s registry "Llanowar Elves"
    bears <- S.printingOf s registry "Grizzly Bears"
    let (elves, plain) = elfBoard elf 3
        (bear, withBears) = S.addPermanent bears S.bob plain
        (offers, paid, after) = greenWindow (attacked bear S.bob S.alice withBears)
    Spec.assertEqWith s "asked once, and the three Elves are one candidate" (fmap Foldable.length offers) [1]
    Spec.assertBool s paid "the {G} was paid"
    Spec.assertEqWith s "off exactly one Elf" (tappedCount (NonEmpty.toList elves) after) 1

  -- The control: the log names one Elf as an attacker this turn.
  Spec.it s "CR 608.2i an Elf that attacked this turn is a candidate of its own" $ do
    elf <- S.printingOf s registry "Llanowar Elves"
    bears <- S.printingOf s registry "Grizzly Bears"
    let (elves, plain) = elfBoard elf 3
        (_, withBears) = S.addPermanent bears S.bob plain
        (offers, paid, after) = greenWindow (attacked (NonEmpty.head elves) S.alice S.bob withBears)
    Spec.assertEqWith s "asked once, with the Elf that attacked beside the two that are alike" (fmap Foldable.length offers) [2]
    Spec.assertBool s paid "the {G} was paid"
    Spec.assertEqWith s "off exactly one Elf" (tappedCount (NonEmpty.toList elves) after) 1

-- Alice's `n` copies of one printing, and their ids in the order they arrived.
elfBoard :: Printing.Printing -> Int -> (NonEmpty.NonEmpty ObjectId.ObjectId, GameState.GameState)
elfBoard printing n =
  let (first, placed) = S.addPermanent printing S.alice (Setup.emptyGame S.bothPlayers)
      (rest, final) =
        Foldable.foldl'
          (\(oids, gs) _ -> let (oid, next) = S.addPermanent printing S.alice gs in (oids <> [oid], next))
          ([], placed)
          (replicate (n - 1) ())
   in (first :| rest, final)

-- Alice paying {G} out of CR 601.2g's window: what it offered, whether the cost
-- was paid, and the board it left.
greenWindow :: GameState.GameState -> ([[ObjectId.ObjectId]], Bool, GameState.GameState)
greenWindow = greenWindowOf S.alice

-- The same, paid by `payer`.
greenWindowOf :: PlayerId.PlayerId -> GameState.GameState -> ([[ObjectId.ObjectId]], Bool, GameState.GameState)
greenWindowOf payer board =
  let cost = ManaCost.MkManaCost [ManaSymbol.OfType (ManaType.Colored Color.Green)]
      ((paid, after), offers) = State.runState (Engine.runGame ManaSpec.recordingManaSources board (Cost.payMana S.manaPerformer (PaymentSubject.ForNeither Nothing ManaNarrowing.none) ManaSpending.AsProduced payer cost)) []
   in (offers, paid, after)

-- How many of these permanents are tapped.
tappedCount :: [ObjectId.ObjectId] -> GameState.GameState -> Int
tappedCount oids gs = Foldable.length (filter (\oid -> fmap Object.tapped (Game.lookupObject oid gs) == Just TapState.Tapped) oids)

-- A fixture write standing in for haunt's dies trigger (CR 702.55b): the row
-- saying which object a card already in exile haunts. Blind Hunter writing one
-- through the real trigger is Parun.ZoneTriggerSpec's "CR 702.55c whole card"
-- case; only the ROW matters here, and writing it by hand is what keeps the two
-- boards above one field apart.
haunts :: ObjectId.ObjectId -> ObjectId.ObjectId -> GameState.GameState -> GameState.GameState
haunts hauntingCard haunted gs =
  gs
    { GameState.haunting = Map.insert hauntingCard haunted (GameState.haunting gs)
    }

-- Alice casts this card from her hand at `aimed`, paying from `lands` alone,
-- and it resolves: the board CR 601.2g's window then opens on.
castResolving :: (Stack.HasCallStack) => Set.Set ObjectId.ObjectId -> Printing.Printing -> ObjectId.ObjectId -> GameState.GameState -> GameState.GameState
castResolving lands spell aimed board =
  let (inHand, card) = S.handOne spell board
      answer :: Prompt.Prompt r -> r
      answer p = case p of
        Prompt.ChooseTargets _ _ _ offer -> S.preferring ((==) (Just aimed) . Recipient.objectOf) offer
        Prompt.ChooseManaSource _ _ _ candidates _ -> Just (Maybe.fromMaybe (NonEmpty.head candidates) (Foldable.find (\x -> Set.member x lands) (NonEmpty.toList candidates)))
        _ -> S.identityAnswer p
   in S.runPure answer (S.runPure answer inHand (S.cast S.alice card)) Stack.resolveTop

-- Three Elves, bob's Bears and Mending Hands resolved at the creature `aim`
-- picks from the Elves and the Bears.
mendingHandsBoard :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> (NonEmpty.NonEmpty ObjectId.ObjectId -> ObjectId.ObjectId -> ObjectId.ObjectId) -> m (NonEmpty.NonEmpty ObjectId.ObjectId, GameState.GameState)
mendingHandsBoard s registry aim = do
  elf <- S.printingOf s registry "Llanowar Elves"
  bears <- S.printingOf s registry "Grizzly Bears"
  plains <- S.printingOf s registry "Plains"
  hands <- S.printingOf s registry "Mending Hands"
  let (elves, plain) = elfBoard elf 3
      (bear, withBears) = S.addPermanent bears S.bob plain
      (white, board) = S.addPermanent plains S.alice withBears
  pure (elves, castResolving (Set.singleton white) hands (aim elves bear) board)

-- Three Elves, and Salt Road Skirmish resolved at bob's Bears, paid from four
-- Swamps.
saltRoadBoard :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> m (NonEmpty.NonEmpty ObjectId.ObjectId, GameState.GameState)
saltRoadBoard s registry = do
  elf <- S.printingOf s registry "Llanowar Elves"
  bears <- S.printingOf s registry "Grizzly Bears"
  swamp <- S.printingOf s registry "Swamp"
  skirmish <- S.printingOf s registry "Salt Road Skirmish"
  let (elves, plain) = elfBoard elf 3
      (bear, withBears) = S.addPermanent bears S.bob plain
      (swamps, board) = Foldable.foldl' (\(oids, gs) _ -> let (oid, next) = S.addPermanent swamp S.alice gs in (Set.insert oid oids, next)) (Set.empty, withBears) (replicate 4 ())
  pure (elves, castResolving swamps skirmish bear board)

-- Whether a stored continuous effect grants an ability.
granted :: Modification.Modification ability -> Bool
granted modification = case modification of
  Modification.GainAbility _ -> True
  _ -> False

-- CR 611.2b's condition "while a permanent matching this is on the
-- battlefield".
onBattlefield :: Filter.Filter Keyword.Keyword -> Condition.Condition
onBattlefield criterion =
  Condition.Compares
    ( Compares.MkCompares
        (Quantity.Count (Count.MkCount (Scope.InZone (InZone.MkInZone Zone.Battlefield (PlayerRef.Relative PlayerRelation.AnyPlayer))) criterion Aggregation.Members))
        Comparison.AtLeast
        (Quantity.Literal 1)
    )

-- The lengths of what CR 601.2g's window offered on three Elves and bob's
-- Bears once `write` has stored a row about the Bears and the first Elf.
namedRowOffers :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> (ObjectId.ObjectId -> ObjectId.ObjectId -> GameState.GameState -> GameState.GameState) -> m [Int]
namedRowOffers s registry write = do
  elf <- S.printingOf s registry "Llanowar Elves"
  bears <- S.printingOf s registry "Grizzly Bears"
  let (elves, plain) = elfBoard elf 3
      (bear, withBears) = S.addPermanent bears S.bob plain
      (offers, _, _) = greenWindow (write bear (NonEmpty.head elves) withBears)
  pure (fmap Foldable.length offers)

-- A +0/+0: a stored continuous effect that changes no projection, so a board
-- carrying one differs from its control only in what the row names.
nothingMore :: Modification.Modification ability
nothingMore = Modification.ModifyPowerToughness (ModifyPowerToughness.MkModifyPowerToughness (Quantity.Literal 0) (Quantity.Literal 0))

-- A fixture write standing in for a "can't be regenerated this turn" rider's
-- resolution (CR 701.19c): the stored row, from this source, on this creature.
unregeneratable :: ObjectId.ObjectId -> ObjectId.ObjectId -> GameState.GameState -> GameState.GameState
unregeneratable source oid gs =
  let (ts, gs1) = Game.freshTimestamp gs
      row = ActiveObjectProhibition.MkActiveObjectProhibition {ActiveObjectProhibition.source = source, ActiveObjectProhibition.controller = S.alice, ActiveObjectProhibition.timestamp = ts, ActiveObjectProhibition.expiry = Expiry.AtCleanup, ActiveObjectProhibition.what = Prohibition.Regenerate, ActiveObjectProhibition.affected = RestrictedCreatures.Named oid}
   in gs1 {GameState.stored = (GameState.stored gs1) {StoredEffects.objectProhibitions = row : StoredEffects.objectProhibitions (GameState.stored gs1)}}

-- A fixture write standing in for Veiling Oddity's trigger resolving: the one
-- CR 509.1b row Parun.Engine.Resolve.Effect stores for ForbidBeingBlocked, over
-- this class, from this source, until end of turn.
evasion :: ObjectId.ObjectId -> Filter.Filter Keyword.Keyword -> GameState.GameState -> GameState.GameState
evasion source affected gs =
  let (ts, gs1) = Game.freshTimestamp gs
      row = ActiveEvasion.MkActiveEvasion {ActiveEvasion.source = source, ActiveEvasion.controller = S.alice, ActiveEvasion.timestamp = ts, ActiveEvasion.expiry = Expiry.AtCleanup, ActiveEvasion.affected = affected, ActiveEvasion.blockers = Filter.HasCardType CardType.Creature, ActiveEvasion.allowed = 0}
   in gs1 {GameState.stored = (GameState.stored gs1) {StoredEffects.evasions = row : StoredEffects.evasions (GameState.stored gs1)}}

-- Bob's attacker declared at alice and, when given, the creature blocking it
-- (CR 508.1, 509.1) -- the combat record, and nothing tapped or moved.
inCombat :: ObjectId.ObjectId -> Maybe ObjectId.ObjectId -> GameState.GameState -> GameState.GameState
inCombat attacker blocker gs =
  let blocking = maybe Set.empty Set.singleton blocker
   in gs
        { GameState.turn =
            (GameState.turn gs)
              { TurnRegisters.combat =
                  Combat.emptyCombat
                    { Combat.Type.attackers = Map.singleton attacker (AttackTarget.OfPlayer S.alice),
                      Combat.Type.declaredAttackers = Set.singleton attacker,
                      Combat.Type.blockers = Map.singleton attacker blocking,
                      Combat.Type.declaredBlockers = blocking,
                      Combat.Type.blockersDeclared = True
                    }
              }
        }

-- The turn's log holding one declaration (CR 508.1a): this creature attacked
-- the second player for the first.
attacked :: ObjectId.ObjectId -> PlayerId.PlayerId -> PlayerId.PlayerId -> GameState.GameState -> GameState.GameState
attacked attacker by against =
  S.withEvents [GameEvent.AttackerDeclared (AttackerDeclared.MkAttackerDeclared attacker against (AttackTarget.OfPlayer against) 1 by (S.permanentSnapshot attacker by 0))]

-- A fixture write standing in for Elvish Hunter's resolution, sicken's shape.
freeze :: ObjectId.ObjectId -> GameState.GameState -> GameState.GameState
freeze oid gs =
  gs
    { GameState.objects = Map.adjust (\o -> o {Object.doesNotUntapFor = 1}) oid (GameState.objects gs)
    }

-- One mana of one type carrying no production tag: what a basic land really puts
-- in a pool, and the unit other cases seat directly.
-- A unit as a creature source stamps it (Parun.Engine.Production.taggedCardTypes).
fromCreature :: ManaUnit.ManaUnit -> ManaUnit.ManaUnit
fromCreature unit = unit {ManaUnit.tags = Set.singleton (ProductionTag.CardType CardType.Creature)}

plainOf :: ManaType.ManaType -> ManaUnit.ManaUnit
plainOf manaType = ManaUnit.MkManaUnit {ManaUnit.manaType = manaType, ManaUnit.tags = Set.empty, ManaUnit.retention = ManaRetention.Ordinary, ManaUnit.restrictions = Set.empty, ManaUnit.rider = Nothing, ManaUnit.spendTrigger = Nothing, ManaUnit.sourceChoices = Nothing, ManaUnit.sourceLastExiled = Nothing, ManaUnit.producer = Nothing, ManaUnit.undecided = False}

plainRed :: ManaUnit.ManaUnit
plainRed = ManaUnit.MkManaUnit {ManaUnit.manaType = ManaType.Colored Color.Red, ManaUnit.tags = Set.empty, ManaUnit.retention = ManaRetention.Ordinary, ManaUnit.restrictions = Set.empty, ManaUnit.rider = Nothing, ManaUnit.spendTrigger = Nothing, ManaUnit.sourceChoices = Nothing, ManaUnit.sourceLastExiled = Nothing, ManaUnit.producer = Nothing, ManaUnit.undecided = False}

-- CR 106.6 naming a SPECIAL ACTION rather than a cast or an activation. Overgrown
-- Zealot ({1}{G} Creature -- Elf Druid 0/4, "{T}: Add one mana of any color." /
-- "{T}: Add two mana of any one color. Spend this mana only to turn permanents
-- face up.") is the printing, and its second ability is the sharp case: the whole
-- rider is CR 116.2b's action, so there is no cast half to fall back on.
--
-- Nothing is omitted from the card, so parun's Zealot is neither stricter nor
-- weaker than printed.
--
-- THE BOARD, one permanent at a time:
--
--   * a face-down Kadena's Silencer, put there by a real morph cast (CR 702.37a)
--     off three Islands, which the {3} taps. Its megamorph cost is {1}{U}, and
--     the Zealot's two mana are exactly that.
--   * the Zealot, added AFTER that cast so the cast's mana window cannot have
--     tapped it.
--
-- The Zealot's FIRST ability is unrestricted and adds ONE mana, so there is no
-- unrestricted route to {1}{U} on this board either way.
overgrownZealotSpec :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> n ()
overgrownZealotSpec s registry = Spec.describe s "Overgrown Zealot" $ do
  Spec.it s "CR 116.2b the Zealot's two mana turn a face-down creature face up" $ do
    board <- zealotBoard s registry
    case board of
      Nothing -> Spec.assertFailure s "the morph cast of Kadena's Silencer did not reach the battlefield"
      Just (before, zealot, permanent) -> do
        -- The controls on the fixture: it really is face down beforehand, and the
        -- three Islands really are spent, so nothing unrestricted is left to pay
        -- with.
        Spec.assertEqWith s "CR 708.2a face down before" (fmap Object.facing (Game.lookupObject permanent before)) (Just (Facing.faceDown FaceDownReason.Morphed))
        Spec.assertEqWith s "and the three Islands paid the morph cast" (S.tappedCount S.alice before) 3
        let after = S.runPure zealotPaying before (FaceDown.turnFaceUp S.manaPerformer S.alice TurnUpProcedure.Morph permanent)
        Spec.assertEqWith s "CR 110.5 the restricted mana turned it face up" (fmap Object.facing (Game.lookupObject permanent after)) (Just Facing.FaceUp)
        -- WHICH source paid: the Zealot's ability taps it, and it was the one
        -- untapped permanent alice had.
        Spec.assertEqWith s "CR 605.3b and the Zealot is what tapped for it" (fmap Object.tapped (Game.lookupObject zealot after)) (Just TapState.Tapped)
        -- CR 106.6's gate and its payment have to agree, or the action is never
        -- menued: this is the half Parun.Engine.Cost.canPay answers.
        Spec.assertEqWith s "CR 116.2b so the action is offered as well as payable" (FaceDown.turnableFaceUp S.alice before) [(permanent, TurnUpProcedure.Morph)]

-- Answers the mana window with the Zealot's SECOND yield -- two blue -- wherever
-- it is offered. `optionOfTypes` matches the whole yield, so the PAIR is what
-- picks the restricted ability over the unrestricted one mana, and blue over the
-- other four colours.
zealotPaying :: Prompt.Prompt r -> r
zealotPaying p = case p of
  Prompt.ChooseManaYield _ _ _ candidates -> ManaSpec.optionOfTypes (replicate 2 (ManaType.Colored Color.Blue)) candidates
  _ -> S.identityAnswer p

-- The board: the face-down permanent and the Zealot. Nothing else alice controls
-- is untapped.
zealotBoard :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> m (Maybe (GameState.GameState, ObjectId.ObjectId, ObjectId.ObjectId))
zealotBoard s registry = do
  island <- S.printingOf s registry "Island"
  silencer <- S.printingOf s registry "Kadena's Silencer"
  zealot <- S.printingOf s registry "Overgrown Zealot"
  let (handed, morphCard) = S.handOne silencer (S.landsInPlay island 3)
      down = S.runPure S.identityAnswer handed (Cast.castSpell S.manaPerformer S.alice morphCard (S.printingName silencer) (Facing.faceDown FaceDownReason.Morphed) >> Stack.resolveTop)
      entered = Set.toList (Set.difference (GameState.battlefield down) (GameState.battlefield handed))
      build permanent =
        let (zealotId, board) = S.addPermanent zealot S.alice down
         in (board, zealotId, permanent)
  pure $ case entered of
    [permanent] -> Just (build permanent)
    _ -> Nothing

-- CR 106.6 naming THREE payment kinds in one clause. Creeping Peeper ({1}{U}
-- Creature -- Eye 2/1, "{T}: Add {U}. Spend this mana only to cast an enchantment
-- spell, unlock a door, or turn a permanent face up.") is the printing, and it is
-- what says CR 116.2m's unlock and CR 116.2b's turn-up are two kinds rather than
-- one "special action": a card that meant one would not have to name both.
--
-- Nothing is omitted from the card, so parun's Peeper is neither stricter nor
-- weaker than printed.
--
-- THE BOARD: two Peepers, three Reliquary Towers ("{T}: Add {C}", the pool's
-- unrestricted colourless land) and a Roaring Furnace // Steaming Sauna with both
-- doors shut. Steaming Sauna's unlock cost is {3}{U}{U} (CR 709.5e: the locked
-- half's mana cost), which the three Towers and the two Peepers pay exactly --
-- and Roaring Furnace's {1}{R} is unpayable on it, so the offered list is one
-- door rather than two.
creepingPeeperSpec :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> n ()
creepingPeeperSpec s registry = Spec.describe s "Creeping Peeper" $ do
  Spec.it s "CR 116.2m the Peeper's mana pays an unlock cost" $ do
    (roomId, before) <- peeperBoard s registry
    -- The control on the fixture: both doors really are shut, so the assertion
    -- below is an unlock rather than a designation that was always there.
    Spec.assertEqWith s "CR 709.5 both doors shut before" (fmap Object.unlockedHalves (Game.lookupObject roomId before)) (Just Set.empty)
    -- CR 106.6's gate and its payment have to agree, or the action is never
    -- menued: this is the half Parun.Engine.Cost.canPay answers. The blue door
    -- alone, the red one being unpayable on this board.
    Spec.assertEqWith s "CR 709.5e so the blue door is on offer and the red one is not" (Room.unlockable S.alice before) [(roomId, steamingSauna)]
    let after = S.runPure S.identityAnswer before (Room.unlock S.manaPerformer S.alice roomId steamingSauna)
    Spec.assertEqWith s "CR 709.5e and the restricted mana opened it" (fmap Object.unlockedHalves (Game.lookupObject roomId after)) (Just (Set.singleton RoomHalf.RightHalf))

steamingSauna :: CardName.CardName
steamingSauna = CardName.MkCardName (Text.pack "Steaming Sauna")

-- Two Creeping Peepers, three Reliquary Towers and a Room with both doors shut,
-- in alice's precombat main phase with priority and an empty stack -- CR 709.5e's
-- window, which Parun.RoomSpec's own boards state the same way.
peeperBoard :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> m (ObjectId.ObjectId, GameState.GameState)
peeperBoard s registry = do
  peeper <- S.printingOf s registry "Creeping Peeper"
  tower <- S.printingOf s registry "Reliquary Tower"
  room <- S.printingOf s registry "Roaring Furnace"
  let (_, one) = S.addPermanent peeper S.alice (S.landsFor tower S.alice 3 (Setup.emptyGame S.bothPlayers))
      (_, two) = S.addPermanent peeper S.alice one
      (roomId, withRoom) = S.addPermanent room S.alice two
  pure
    ( roomId,
      withRoom
        { GameState.turn =
            (GameState.turn withRoom)
              { TurnRegisters.phase = Phase.PrecombatMain,
                TurnRegisters.activePlayer = S.alice,
                TurnRegisters.priority = Just S.alice
              }
        }
    )

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
spec s registry = Spec.describe s "Parun.Engine.Mana" $ do
  treasonousOgreSpec s registry
  sharedVictimSpec s registry
  sharedTapSpec s registry
  crewedBatterySpec s registry
  villageRitesSpec s registry
  lastingSpringSpec s registry
  omenHawkerSpec s registry
  overgrownZealotSpec s registry
  creepingPeeperSpec s registry
  interchangeableSourcesSpec s registry
