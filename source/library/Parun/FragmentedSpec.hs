{-# LANGUAGE GADTs #-}
{-# LANGUAGE Safe #-}
{-# OPTIONS_GHC -O0 #-}

-- Covers Parun.Engine.Fragmented and its call in
-- Parun.Engine.Engine.priorityLoop: CR 733.3's fragmented loop, out of
-- Synthetic Self Tapper ("{0}: Tap this creature") under alice and Synthetic
-- Rouser ("{0}: Untap target creature") under bob. No printing reaches that
-- pair: Scryfall `o:"{0}: untap"` and `o:"{0}: tap"`, 2026-10-03, answer only
-- untaps limited to one activation a turn or a game and Chimeric Idol, which
-- taps lands.
--
-- Nor does one reach the loop through an all-abilities removal, Synthetic
-- Hushing Adept's: MTGJSON AtomicCards, 2026-10-16, Oracle text matching
-- `loses? all abilities` on a line with {T} in its cost, answers Immovable Rod,
-- whose effect ends when it untaps, and Soul Sculptor, whose second activation
-- under Opalescence leaves its target no creature to aim at again (CR 613.8c,
-- data/scenarios/projection).
--
-- The loops on printed cards are scenarios under data/scenarios/fragmented. A
-- scenario cannot read why a move was undone (Bookkeeping.undone,
-- Undoing.RepeatedLoop): no check kind or View names it.
--
-- Two seats, so alice -- active, and involved -- is the named player by
-- construction. The answerer is test-local: it sequences two players through
-- one script and records each menu alice is offered, which the harness cannot.
module Parun.FragmentedSpec where

import qualified Control.Monad.Trans.State.Strict as State
import qualified Data.Bifunctor as Bifunctor
import qualified Data.Foldable as Foldable
import qualified Data.List.NonEmpty as NonEmpty
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Monoid as Monoid
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified Data.Word as Word
import qualified GHC.Stack as Stack
import qualified Parun.Engine.Engine as Engine
import qualified Parun.Engine.Event.Core as Event
import qualified Parun.Engine.Fragmented as Fragmented
import qualified Parun.Engine.Interchangeable as Interchangeable
import qualified Parun.Engine.Interchangeable.Mentions as Mentions
import qualified Parun.Engine.Production as Production
import qualified Parun.Engine.Setup as Setup
import qualified Parun.Engine.Turn as Turn
import qualified Parun.Extra.Word64 as Word64
import qualified Parun.Registry as Registry
import qualified Parun.Spec as Spec
import qualified Parun.Support as S
import qualified Parun.Types.Acquisition as Acquisition
import qualified Parun.Types.Action as Action
import qualified Parun.Types.ActivatedAbility as ActivatedAbility
import qualified Parun.Types.ActivePlayerEffect as ActivePlayerEffect
import qualified Parun.Types.AffectedPlayers as AffectedPlayers
import qualified Parun.Types.Asked as Asked
import qualified Parun.Types.AttackTarget as AttackTarget
import qualified Parun.Types.AttackerDeclared as AttackerDeclared
import qualified Parun.Types.Bookkeeping as Bookkeeping
import qualified Parun.Types.CardName as CardName
import qualified Parun.Types.Color as Color
import qualified Parun.Types.CombatStep as CombatStep
import qualified Parun.Types.CounterKind as CounterKind
import qualified Parun.Types.CounterLink as CounterLink
import qualified Parun.Types.CounterLinked as CounterLinked
import qualified Parun.Types.Countering as Countering
import qualified Parun.Types.DamageEvent as DamageEvent
import qualified Parun.Types.DamageKind as DamageKind
import qualified Parun.Types.Effect as Effect
import qualified Parun.Types.EntryLink as EntryLink
import qualified Parun.Types.EventGroup as EventGroup
import qualified Parun.Types.ExileLink as ExileLink
import qualified Parun.Types.Expended as Expended
import qualified Parun.Types.Expiry as Expiry
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.GameEvent as GameEvent
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.HistoryRead as HistoryRead
import qualified Parun.Types.Links as Links
import qualified Parun.Types.Mana as Mana
import qualified Parun.Types.ManaOption as ManaOption
import qualified Parun.Types.ManaType as ManaType
import qualified Parun.Types.ManaUnit as ManaUnit
import qualified Parun.Types.Measure as Measure
import qualified Parun.Types.Modal as Modal
import qualified Parun.Types.Mode as Mode
import qualified Parun.Types.Noted as Noted
import qualified Parun.Types.Object as Object
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.OptionalDecision as OptionalDecision
import qualified Parun.Types.Parity as Parity
import qualified Parun.Types.ParityOperand as ParityOperand
import qualified Parun.Types.PermanentWasSacrificed as PermanentWasSacrificed
import qualified Parun.Types.Phase as Phase
import qualified Parun.Types.PlayerCounterKind as PlayerCounterKind
import qualified Parun.Types.PlayerCountersRemoved as PlayerCountersRemoved
import qualified Parun.Types.PlayerEffect as PlayerEffect
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.Printing as Printing
import qualified Parun.Types.PrintingId as PrintingId
import qualified Parun.Types.Prompt as Prompt
import qualified Parun.Types.Recipient as Recipient
import qualified Parun.Types.Regenerated as Regenerated
import qualified Parun.Types.ReturnEnding as ReturnEnding
import qualified Parun.Types.ReturnWatch as ReturnWatch
import qualified Parun.Types.SacrificeCause as SacrificeCause
import qualified Parun.Types.Settle as Settle
import qualified Parun.Types.SpellWasCast as SpellWasCast
import qualified Parun.Types.StateDigest as StateDigest
import qualified Parun.Types.StepBegan as StepBegan
import qualified Parun.Types.StoredEffects as StoredEffects
import qualified Parun.Types.Timestamp as Timestamp
import qualified Parun.Types.TurnRegisters as TurnRegisters
import qualified Parun.Types.Zone as Zone

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
spec s registry = Spec.describe s "a fragmented loop (CR 733.3)" $ do
  Spec.it s "the active player may not repeat the action that returned the game to a state" $ do
    tapper <- S.printingOf s registry "Synthetic Self Tapper"
    rouser <- S.printingOf s registry "Synthetic Rouser"
    -- Alice taps her creature, bob untaps it, and the game is back where it
    -- began: her second offer there lacks the activation, and Pass remains.
    Spec.assertEqWith s "CR 733.3 alice's activation is withheld where the state recurs" (offers (loopBoard tapper rouser Nothing False)) [True, False]

  Spec.it s "a state that does not recur leaves the activation offered" $ do
    tapper <- S.printingOf s registry "Synthetic Self Tapper"
    rouser <- S.printingOf s registry "Synthetic Rouser"
    -- The control: bob untaps alice's OTHER creature, tapped at setup, so the
    -- lap ends in a state not seen before and alice may activate again. Only
    -- the lap after that one, whose untap is a no-op, recurs.
    Spec.assertEqWith s "CR 733.3 a new state is no loop" (offers (loopBoard tapper rouser Nothing True)) [True, True, False]

  Spec.it s "a card reading history the loop does not write leaves the loop detected" $ do
    tapper <- S.printingOf s registry "Synthetic Self Tapper"
    rouser <- S.printingOf s registry "Synthetic Rouser"
    ghoul <- S.printingOf s registry "Khabál Ghoul"
    harvest <- S.printingOf s registry "Ominous Harvest"
    -- CR 733.3's example: "nothing in the game cares how many times an ability
    -- has been activated". Khabál Ghoul, in alice's library, counts the
    -- turn's deaths off the log, and the lap kills nothing, so the state
    -- still recurs. Ominous Harvest reads the same deaths through the
    -- gravestorm trigger Parun.Engine.Keyword mints -- the card itself spells
    -- only the keyword.
    Spec.assertEqWith s "CR 733.3 Khabál Ghoul leaves alice's activation withheld" (offers (loopBoard tapper rouser (Just ghoul) False)) [True, False]
    Spec.assertEqWith s "CR 733.3 Ominous Harvest leaves alice's activation withheld" (offers (loopBoard tapper rouser (Just harvest) False)) [True, False]

  Spec.it s "a card reading history the loop writes keeps the loop's states distinct" $ do
    tapper <- S.printingOf s registry "Synthetic Self Tapper"
    rouser <- S.printingOf s registry "Synthetic Rouser"
    ashling <- S.printingOf s registry "Ashling the Pilgrim"
    weird <- S.printingOf s registry "Geometric Weird"
    Spec.assertEqWith s "CR 733.3 Geometric Weird, which reads the stack's fullest moment, keeps alice's activation offered" (take 2 (offers (loopBoard tapper rouser (Just weird) False))) [True, True]
    -- Ashling the Pilgrim, in alice's library, counts an ability's
    -- resolutions this turn off the log, and every lap resolves two. So a card
    -- can tell the recurring state from the first, and the answerer's budget
    -- is what stops her.
    Spec.assertEqWith s "CR 733.3 Ashling keeps every offer" (offers (loopBoard tapper rouser (Just ashling) False)) (replicate (budget + 1) True)

  Spec.it s "a first-time-each-turn declaration trigger reads the attacks a lap appends" $ do
    worm <- S.printingOf s registry "Desert Were-Worm"
    bears <- S.printingOf s registry "Grizzly Bears"
    -- A lap that declares alice's Grizzly Bears attacking appends one
    -- declaration to the log. Desert Were-Worm, in her library, asks of that
    -- log whether a 12-power attack is the turn's first (CR 508.3c), so the
    -- lap is read; without it, nothing reads the attacks.
    let lap reader =
          let (bearsId, gs1) = S.addPermanent bears S.alice (Setup.emptyGame S.bothPlayers)
              gs2 = maybe gs1 (\printing -> snd (S.addLibraryCard printing S.alice gs1)) reader
              declared = AttackerDeclared.MkAttackerDeclared bearsId S.bob (AttackTarget.OfPlayer S.bob) 1 S.alice (S.permanentSnapshot bearsId S.alice 2)
           in Fragmented.lapIsRead (Fragmented.digest gs2) (S.withEvents [GameEvent.AttackerDeclared declared] gs2)
    Spec.assertEqWith s "CR 733.3 Desert Were-Worm reads the lap's attack" (lap (Just worm)) True
    Spec.assertEqWith s "CR 733.3 with no reader the lap's attack is unread" (lap Nothing) False

  Spec.it s "a choice among the turn's casts reads the cast a lap appends" $ do
    backdraft <- S.printingOf s registry "Backdraft"
    bears <- S.printingOf s registry "Grizzly Bears"
    -- A lap in which alice casts a spell appends one cast to the log (CR
    -- 601.2i). Backdraft, in her library, chooses among the turn's casts (its
    -- ChooseCastSpell), so the lap is read; without it, nothing reads the casts.
    let lap reader =
          let (bearsId, gs1) = S.addPermanent bears S.alice (Setup.emptyGame S.bothPlayers)
              gs2 = maybe gs1 (\printing -> snd (S.addLibraryCard printing S.alice gs1)) reader
              cast = SpellWasCast.MkSpellWasCast S.alice bearsId S.emptyCharacteristics Set.empty (Just Zone.Hand) Nothing Nothing Map.empty Set.empty Nothing [] Nothing (Mana.MkMana []) False Set.empty False
           in Fragmented.lapIsRead (Fragmented.digest gs2) (S.withEvents [GameEvent.SpellCast cast] gs2)
    Spec.assertEqWith s "CR 733.3 Backdraft reads the lap's cast" (lap (Just backdraft)) True
    Spec.assertEqWith s "CR 733.3 with no reader the lap's cast is unread" (lap Nothing) False

  Spec.it s "an expend trigger reads the mana spent on the spell a lap casts" $ do
    slinger <- S.printingOf s registry "Teapot Slinger"
    bears <- S.printingOf s registry "Grizzly Bears"
    -- A lap in which alice pays {G} for a spell appends that payment to the log.
    -- Teapot Slinger, in her library, asks for the turn's total (CR 700.14), so
    -- the lap is read; without it, nothing reads the payment.
    let lap reader =
          let (bearsId, gs1) = S.addPermanent bears S.alice (Setup.emptyGame S.bothPlayers)
              gs2 = maybe gs1 (\printing -> snd (S.addLibraryCard printing S.alice gs1)) reader
              expended = Expended.MkExpended {Expended.player = S.alice, Expended.spell = bearsId, Expended.before = 0, Expended.after = 1}
           in Fragmented.lapIsRead (Fragmented.digest gs2) (S.withEvents [GameEvent.Expended expended] gs2)
    Spec.assertEqWith s "CR 733.3 Teapot Slinger reads the lap's payment" (lap (Just slinger)) True
    Spec.assertEqWith s "CR 733.3 with no reader the lap's payment is unread" (lap Nothing) False

  Spec.it s "a first-time damage trigger reads the damage a lap appends" $ do
    bears <- S.printingOf s registry "Grizzly Bears"
    hercules <- S.printingOf s registry "Hercules, Olympian Hero"
    stensia <- S.printingOf s registry "Stensia"
    -- A lap in which a Grizzly Bears deals bob 2 appends one damage event to
    -- the log (CR 120.1). Hercules and Stensia, in alice's library, each ask
    -- for the turn's first, so the lap is read; without them, nothing reads it.
    let lap reader =
          let (bearsId, gs1) = S.addPermanent bears S.alice (Setup.emptyGame S.bothPlayers)
              gs2 = maybe gs1 (\printing -> snd (S.addLibraryCard printing S.alice gs1)) reader
              hit = DamageEvent.MkDamageEvent bearsId (Recipient.ToPlayer S.bob) 2 0 False False False 0 Nothing Nothing mempty False mempty mempty mempty mempty Nothing mempty mempty mempty Nothing Nothing DamageKind.Noncombat False False False False False False False
           in Fragmented.lapIsRead (Fragmented.digest gs2) (S.withEvents [GameEvent.DamageDealt hit] gs2)
    Spec.assertEqWith s "CR 733.3 Hercules reads the lap's damage" (lap (Just hercules)) True
    Spec.assertEqWith s "CR 733.3 Stensia reads the lap's damage" (lap (Just stensia)) True
    Spec.assertEqWith s "CR 733.3 with no reader the lap's damage is unread" (lap Nothing) False

  Spec.it s "an ability reading whom a creature attacked this turn reads the attack a lap appends" $ do
    bears <- S.printingOf s registry "Grizzly Bears"
    bloodthirster <- S.printingOf s registry "Bloodthirster"
    angel <- S.printingOf s registry "Angel of Destiny"
    wanderglyph <- S.printingOf s registry "Unstable Glyphbridge"
    -- A lap in which a Grizzly Bears attacks bob appends one declaration to the
    -- log (CR 508.1a). Each reader, in alice's library, asks whom a creature or
    -- a player attacked this turn, so the lap is read; without them, nothing
    -- reads the attack.
    let lap reader =
          let (bearsId, gs1) = S.addPermanent bears S.alice (Setup.emptyGame S.bothPlayers)
              gs2 = maybe gs1 (\printing -> snd (S.addLibraryCard printing S.alice gs1)) reader
              attack = GameEvent.AttackerDeclared (AttackerDeclared.MkAttackerDeclared bearsId S.bob (AttackTarget.OfPlayer S.bob) 1 S.alice (S.permanentSnapshot bearsId S.alice 2))
           in Fragmented.lapIsRead (Fragmented.digest gs2) (S.withEvents [attack] gs2)
    Spec.assertEqWith s "CR 733.3 Bloodthirster reads the lap's attack" (lap (Just bloodthirster)) True
    Spec.assertEqWith s "CR 733.3 Angel of Destiny reads the lap's attack" (lap (Just angel)) True
    Spec.assertEqWith s "CR 733.3 Sandswirl Wanderglyph reads the lap's attack" (lap (Just wanderglyph)) True
    Spec.assertEqWith s "CR 733.3 with no reader the lap's attack is unread" (lap Nothing) False

  Spec.it s "a parity filter on the cast ordinal reads the turn's casts, by id" $ do
    -- A doctored filter: data/cards/, 2026-12-21, writes MeasureParity only of
    -- ManaValue and Power.
    let parityOf measure = Filter.MeasureParity measure (ParityOperand.Printed Parity.Odd)
        keyed = Mentions.filterNames (Interchangeable.unread (ObjectId.MkObjectId 1)) . parityOf
    Spec.assertEqWith s "CR 601.2i the cast ordinal reads the casts" (Mentions.filterNames Fragmented.historyReads (parityOf Measure.CastOrdinal)) (Set.singleton HistoryRead.Casts)
    Spec.assertEqWith s "CR 601.2i the cast ordinal might name an object" (Monoid.getAny (keyed Measure.CastOrdinal)) True
    Spec.assertEqWith s "a mana value names no object" (Monoid.getAny (keyed Measure.ManaValue)) False

  Spec.it s "a count of the turn's sacrifices reads the sacrifice a lap appends" $ do
    dargo <- S.printingOf s registry "Dargo, the Shipwrecker"
    bears <- S.printingOf s registry "Grizzly Bears"
    -- A lap in which alice sacrifices her Grizzly Bears appends one sacrifice
    -- to the log (CR 701.21a). Dargo, the Shipwrecker, in her library, costs
    -- less for it, so the lap is read; without it, nothing reads the
    -- sacrifices.
    let lap reader =
          let (bearsId, gs1) = S.addPermanent bears S.alice (Setup.emptyGame S.bothPlayers)
              gs2 = maybe gs1 (\printing -> snd (S.addLibraryCard printing S.alice gs1)) reader
              sacrificed = PermanentWasSacrificed.MkPermanentWasSacrificed S.alice bearsId SacrificeCause.Ordinary []
           in Fragmented.lapIsRead (Fragmented.digest gs2) (S.withEvents [GameEvent.PermanentSacrificed sacrificed] gs2)
    Spec.assertEqWith s "CR 733.3 Dargo reads the lap's sacrifice" (lap (Just dargo)) True
    Spec.assertEqWith s "CR 733.3 with no reader the lap's sacrifice is unread" (lap Nothing) False

  Spec.it s "a count of the turn's counterings reads the countering a lap appends" $ do
    trap <- S.printingOf s registry "Summoning Trap"
    bears <- S.printingOf s registry "Grizzly Bears"
    -- A lap in which bob counters alice's spell appends one countering to the
    -- log (CR 701.6a). Summoning Trap, in her library, costs {0} for it, so
    -- the lap is read; without it, nothing reads the counterings.
    let lap reader =
          let (bearsId, gs1) = S.addPermanent bears S.alice (Setup.emptyGame S.bothPlayers)
              gs2 = maybe gs1 (\printing -> snd (S.addLibraryCard printing S.alice gs1)) reader
              countering = Countering.MkCountering {Countering.countered = bearsId, Countering.source = bearsId, Countering.controller = S.bob, Countering.caster = Just S.alice, Countering.holder = S.alice}
           in Fragmented.lapIsRead (Fragmented.digest gs2) (S.withEvents [GameEvent.SpellCountered countering] gs2)
    Spec.assertEqWith s "CR 733.3 Summoning Trap reads the lap's countering" (lap (Just trap)) True
    Spec.assertEqWith s "CR 733.3 with no reader the lap's countering is unread" (lap Nothing) False

  Spec.it s "a count of the turn's regenerations reads the regeneration a lap appends" $ do
    starfish <- S.printingOf s registry "Spiny Starfish"
    bears <- S.printingOf s registry "Grizzly Bears"
    -- A lap in which alice's Grizzly Bears regenerates appends one
    -- regeneration to the log (CR 701.19a). Spiny Starfish, in her library,
    -- counts its own, so the lap is read; without it, nothing reads the
    -- regenerations.
    let lap reader =
          let (bearsId, gs1) = S.addPermanent bears S.alice (Setup.emptyGame S.bothPlayers)
              gs2 = maybe gs1 (\printing -> snd (S.addLibraryCard printing S.alice gs1)) reader
              regenerated = Regenerated.MkRegenerated {Regenerated.permanent = bearsId, Regenerated.resolution = Nothing}
           in Fragmented.lapIsRead (Fragmented.digest gs2) (S.withEvents [GameEvent.Regenerated regenerated] gs2)
    Spec.assertEqWith s "CR 733.3 Spiny Starfish reads the lap's regeneration" (lap (Just starfish)) True
    Spec.assertEqWith s "CR 733.3 with no reader the lap's regeneration is unread" (lap Nothing) False

  Spec.it s "a count of the turn's energy lost reads the energy a lap pays" $ do
    generatorium <- S.printingOf s registry "Izzet Generatorium"
    -- A lap in which alice pays one {E} appends one loss to the log (CR
    -- 107.14). Izzet Generatorium, in her library, counts the energy she lost,
    -- so the lap is read; without it, nothing reads the loss.
    let lap reader =
          let gs = maybe id (\printing -> snd . S.addLibraryCard printing S.alice) reader (Setup.emptyGame S.bothPlayers)
              removed = PlayerCountersRemoved.MkPlayerCountersRemoved S.alice PlayerCounterKind.Energy 1
           in Fragmented.lapIsRead (Fragmented.digest gs) (S.withEvents [GameEvent.PlayerCountersRemoved removed] gs)
    Spec.assertEqWith s "CR 733.3 Izzet Generatorium reads the lap's payment" (lap (Just generatorium)) True
    Spec.assertEqWith s "CR 733.3 with no reader the lap's payment is unread" (lap Nothing) False

  Spec.it s "an after-combat casting restriction reads the step beginnings a lap appends" $ do
    influence <- S.printingOf s registry "Jabari's Influence"
    -- alice is in her first combat's declare attackers step, and a lap ends
    -- that combat and reaches a second one's (CR 500.8), declaring no
    -- attackers: the same digest, but Jabari's Influence, in her hand, is
    -- castable only after the lap (CR 506.8d). It asks the step beginnings the
    -- lap appends, so the lap is read; without it, nothing reads them.
    let began step = GameEvent.StepBegan (StepBegan.MkStepBegan (Phase.Combat step) S.alice)
        board reader =
          let gs = Setup.emptyGame S.bothPlayers
              placed = maybe gs (\printing -> snd (S.addHandCard printing S.alice gs)) reader
           in placed {GameState.turn = (GameState.turn (inMain placed)) {TurnRegisters.phase = Phase.Combat CombatStep.DeclareAttackers}}
        first = S.withEvents (fmap began [CombatStep.BeginningOfCombat, CombatStep.DeclareAttackers])
        second = S.withEvents (fmap began [CombatStep.BeginningOfCombat, CombatStep.DeclareAttackers, CombatStep.EndOfCombat, CombatStep.BeginningOfCombat, CombatStep.DeclareAttackers])
        lap reader = Fragmented.lapIsRead (Fragmented.digest (first (board reader))) (second (board reader))
    Spec.assertEqWith s "CR 733.3 the lap returns to the same digest" (Fragmented.digest (second (board (Just influence))) == Fragmented.digest (first (board (Just influence)))) True
    Spec.assertEqWith s "CR 506.8d the first combat has not ended before the lap" (Turn.afterCombat (first (board (Just influence)))) False
    Spec.assertEqWith s "CR 506.8d the first combat has ended after the lap" (Turn.afterCombat (second (board (Just influence)))) True
    Spec.assertEqWith s "CR 733.3 Jabari's Influence reads the lap's step beginnings" (lap (Just influence)) True
    Spec.assertEqWith s "CR 733.3 with no reader the lap's step beginnings are unread" (lap Nothing) False

  Spec.it s "the game's first object is the same state under a later id" $ do
    island <- S.printingOf s registry "Island"
    -- alice's Island minted first, as object 0, and minted under a later id,
    -- as a re-created object is (CR 400.7), the card's identity carried: the
    -- digest's blank id supply ranks with neither.
    let blank = Setup.emptyGame S.bothPlayers
        (firstId, first) = S.addPermanent island S.alice blank
        (laterId, minted) = S.addPermanent island S.alice blank {GameState.bookkeeping = (GameState.bookkeeping blank) {Bookkeeping.nextObjectId = ObjectId.MkObjectId 5}}
        identity = Object.identity (GameState.objects first Map.! firstId)
        later = minted {GameState.objects = Map.adjust (\obj -> obj {Object.identity = identity}) laterId (GameState.objects minted)}
    Spec.assertEqWith s "the Island is minted as object 0" firstId (ObjectId.MkObjectId 0)
    Spec.assertEqWith s "CR 733.3 the Island under a later id is no new state" (Fragmented.digest later == Fragmented.digest first) True

  Spec.it s "a counter link is compared only where its source reads its own" $ do
    poppet <- S.printingOf s registry "Grim Poppet"
    tomb <- S.printingOf s registry "Cyclopean Tomb"
    island <- S.printingOf s registry "Island"
    -- One state with and without a link on alice's Island, its source her
    -- Grim Poppet, her Cyclopean Tomb, or that Tomb once it has died (CR
    -- 608.2h): only a Tomb can tell the two apart.
    let (tombId, gs1) = S.addPermanent tomb S.alice (Setup.emptyGame S.bothPlayers)
        (poppetId, gs2) = S.addPermanent poppet S.alice gs1
        (islandId, gs3) = S.addPermanent island S.alice gs2
        dead = S.runPure S.identityAnswer gs3 (Event.changeZone Settle.none tombId Zone.Graveyard)
        link source = CounterLink.MkCounterLink {CounterLink.source = source, CounterLink.acquisition = Acquisition.Own, CounterLink.moved = CounterLinked.PutWith CounterKind.PlusOnePlusOne}
        recurs source gs = Fragmented.digest gs {GameState.links = (GameState.links gs) {Links.counteredWith = Map.singleton islandId (Set.singleton (link source))}} == Fragmented.digest gs
    Spec.assertEqWith s "CR 733.3 a Grim Poppet's link is no new state" (recurs poppetId gs3) True
    Spec.assertEqWith s "CR 733.3 a Cyclopean Tomb's link is a new state" (recurs tombId gs3) False
    Spec.assertEqWith s "CR 733.3 a dead Cyclopean Tomb's link is a new state" (recurs tombId dead) False

  Spec.it s "a link keyed by an object that has left is no new state" $ do
    tomb <- S.printingOf s registry "Cyclopean Tomb"
    island <- S.printingOf s registry "Island"
    -- One state with and without a counter link, an exile link and a return
    -- watch on alice's Island, each her Cyclopean Tomb's, before and after the
    -- Island has left (CR 400.7, 610.3): nothing reads a row keyed by an id
    -- gone from the game.
    let (tombId, gs1) = S.addPermanent tomb S.alice (Setup.emptyGame S.bothPlayers)
        (islandId, here) = S.addPermanent island S.alice gs1
        gone = S.runPure S.identityAnswer here (Event.changeZone Settle.none islandId Zone.Graveyard)
        counterLink = CounterLink.MkCounterLink {CounterLink.source = tombId, CounterLink.acquisition = Acquisition.Own, CounterLink.moved = CounterLinked.PutWith CounterKind.PlusOnePlusOne}
        exileLink = ExileLink.MkExileLink {ExileLink.source = tombId, ExileLink.ability = Nothing, ExileLink.acquisition = Acquisition.Own, ExileLink.chosen = False, ExileLink.controller = Nothing, ExileLink.tokens = Set.empty, ExileLink.copies = Set.empty}
        countered gs = Fragmented.digest gs {GameState.links = (GameState.links gs) {Links.counteredWith = Map.singleton islandId (Set.singleton counterLink)}} == Fragmented.digest gs
        exiled gs = Fragmented.digest gs {GameState.links = (GameState.links gs) {Links.exiledWith = Map.singleton islandId exileLink}} == Fragmented.digest gs
        watch = ReturnWatch.MkReturnWatch {ReturnWatch.ending = ReturnEnding.Leaves tombId, ReturnWatch.zone = Zone.Battlefield, ReturnWatch.link = EntryLink.MkEntryLink {EntryLink.source = tombId, EntryLink.acquisition = Acquisition.Own, EntryLink.resolution = tombId}, ReturnWatch.putter = S.alice}
        watched gs = Fragmented.digest gs {GameState.links = (GameState.links gs) {Links.movedUntil = Map.singleton islandId watch}} == Fragmented.digest gs
    Spec.assertEqWith s "CR 733.3 a counter link on the Island is a new state" (countered here) False
    Spec.assertEqWith s "CR 733.3 a counter link on the departed Island is no new state" (countered gone) True
    Spec.assertEqWith s "CR 733.3 an exile link on the Island is a new state" (exiled here) False
    Spec.assertEqWith s "CR 733.3 an exile link on the departed Island is no new state" (exiled gone) True
    Spec.assertEqWith s "CR 733.3 a return watch on the Island is a new state" (watched here) False
    Spec.assertEqWith s "CR 733.3 a return watch on the departed Island is no new state" (watched gone) True

  Spec.it s "an exile link of a card that has left is a new state where its source counts it" $ do
    urn <- S.printingOf s registry "Colfenor's Urn"
    tomb <- S.printingOf s registry "Cyclopean Tomb"
    island <- S.printingOf s registry "Island"
    let (urnId, gs1) = S.addPermanent urn S.alice (Setup.emptyGame S.bothPlayers)
        (tombId, gs2) = S.addPermanent tomb S.alice gs1
        (islandId, here) = S.addPermanent island S.alice gs2
        gone = S.runPure S.identityAnswer here (Event.changeZone Settle.none islandId Zone.Graveyard)
        link source = ExileLink.MkExileLink {ExileLink.source = source, ExileLink.ability = Nothing, ExileLink.acquisition = Acquisition.Own, ExileLink.chosen = False, ExileLink.controller = Nothing, ExileLink.tokens = Set.empty, ExileLink.copies = Set.empty}
        recurs source = Fragmented.digest gone {GameState.links = (GameState.links gone) {Links.exiledWith = Map.singleton islandId (link source)}} == Fragmented.digest gone
    Spec.assertEqWith s "CR 733.3 one more card exiled with Colfenor's Urn is a new state" (recurs urnId) False
    Spec.assertEqWith s "CR 733.3 one more exiled with a Cyclopean Tomb is not" (recurs tombId) True

  Spec.it s "a note or exile relation keyed by an object that has left is no new state" $ do
    tomb <- S.printingOf s registry "Cyclopean Tomb"
    island <- S.printingOf s registry "Island"
    -- One state with and without each row keyed by alice's Island, before and
    -- after it has left (CR 400.7): a mana note (CR 607.2e), a noted card (CR
    -- 707.14), a chosen name (CR 707.13), a haunt (CR 702.55b), an encoding
    -- (CR 702.99b) and an exile pile (CR 406.4), each read only through an id
    -- the state still holds.
    let (tombId, gs1) = S.addPermanent tomb S.alice (Setup.emptyGame S.bothPlayers)
        (islandId, here) = S.addPermanent island S.alice gs1
        gone = S.runPure S.identityAnswer here (Event.changeZone Settle.none islandId Zone.Graveyard)
        adds what with = do
          Spec.assertEqWith s ("CR 733.3 " <> what <> " on the Island is a new state") (Fragmented.digest (with here) == Fragmented.digest here) False
          Spec.assertEqWith s ("CR 733.3 " <> what <> " on the departed Island is no new state") (Fragmented.digest (with gone) == Fragmented.digest gone) True
    adds "a mana note" (\gs -> gs {GameState.links = (GameState.links gs) {Links.notes = Map.singleton islandId (Map.singleton Acquisition.Own (Noted.NotedMana (Seq.singleton ManaType.Colorless)))}})
    adds "a number noted this turn" (\gs -> gs {GameState.turn = (GameState.turn gs) {TurnRegisters.notedThisTurn = Map.singleton islandId (Set.singleton (Acquisition.Own, 4))}})
    adds "a noted card" (\gs -> gs {GameState.links = (GameState.links gs) {Links.notedCards = Map.singleton islandId (PrintingId.MkPrintingId 0)}})
    adds "a chosen name" (\gs -> gs {GameState.links = (GameState.links gs) {Links.namedCopyChoices = Map.singleton islandId (Map.singleton Acquisition.Own (Set.singleton (CardName.MkCardName (Text.pack "Terror"))))}})
    adds "a haunt" (\gs -> gs {GameState.links = (GameState.links gs) {Links.haunting = Map.singleton islandId tombId}})
    adds "an encoding" (\gs -> gs {GameState.links = (GameState.links gs) {Links.encoded = Map.singleton islandId tombId}})
    adds "a hosting" (\gs -> gs {GameState.links = (GameState.links gs) {Links.hostedAt = Map.singleton islandId tombId}})
    adds "a phase-out" (\gs -> gs {GameState.links = (GameState.links gs) {Links.phasedOutWith = Map.singleton islandId (Set.singleton tombId)}})
    adds "an exile pile" (\gs -> gs {GameState.links = (GameState.links gs) {Links.exilePiles = Map.singleton islandId (Timestamp.MkTimestamp 0)}})

  Spec.it s "a player effect re-created in a later event group is no new state" $ do
    let here = Setup.emptyGame S.bothPlayers
        later = here {GameState.bookkeeping = (GameState.bookkeeping here) {Bookkeeping.nextEventGroup = EventGroup.next (Bookkeeping.nextEventGroup (GameState.bookkeeping here))}}
        silenced = S.addPlayerEffect Expiry.AtCleanup (AffectedPlayers.Named S.bob) PlayerEffect.CantCastSpells S.alice
        beganIn = fmap ActivePlayerEffect.began . StoredEffects.playerEffects . GameState.stored
    Spec.assertBool s (beganIn (silenced here) /= beganIn (silenced later)) "the two rows began in different groups"
    Spec.assertEqWith s "CR 733.3 the row is a new state" (Fragmented.digest (silenced here) == Fragmented.digest here) False
    Spec.assertEqWith s "CR 733.3 the row begun later is the same one" (Fragmented.digest (silenced later) == Fragmented.digest (silenced here)) True

  Spec.it s "a loop whose undo leaves a superseded keyword-family removal behind is detected" $ do
    spear <- S.printingOf s registry "Shadowspear"
    birds <- S.printingOf s registry "Birds of Paradise"
    rouser <- S.printingOf s registry "Synthetic Rouser"
    -- alice pays Shadowspear's {1} with her Birds of Paradise, and bob untaps
    -- them. Each resolution stores a removal of the hexproof family over bob's
    -- permanents (CR 702.11e, 611.2c), which the next one erases (CR 613.7);
    -- the second lap returns to the state the first left, so the third
    -- activation, paid the same way, is refused.
    Spec.assertEqWith s "CR 733.3 alice's third activation is refused" (spearAttempts spear birds rouser) [True, True, False]

  Spec.it s "a loop whose undo leaves a superseded all-abilities removal behind is detected" $ do
    adept <- S.printingOf s registry "Synthetic Hushing Adept"
    rouser <- S.printingOf s registry "Synthetic Rouser"
    bears <- S.printingOf s registry "Grizzly Bears"
    -- alice taps her Synthetic Hushing Adept at bob's Grizzly Bears, and bob
    -- untaps it. Each resolution stores a loss of all abilities (CR 613.1f),
    -- which the next one erases (CR 613.7); the second lap returns to the state
    -- the first left, so the third activation is refused.
    Spec.assertEqWith s "CR 733.3 alice's third activation is refused" (hushAttempts adept rouser bears) [True, True, False]

  Spec.it s "a card reading no history leaves the loop detected, whatever its name spells" $ do
    sorcerer <- S.printingOf s registry "Prodigal Sorcerer"
    collar <- S.printingOf s registry "Basilisk Collar"
    rouser <- S.printingOf s registry "Synthetic Rouser"
    serpopard <- S.printingOf s registry "Prowling Serpopard"
    -- alice's Prodigal Sorcerer, wearing Basilisk Collar, pings her, and its
    -- lifelink gives the life back (CR 702.15b); bob untaps it. Each lap logs
    -- the damage. Prowling Serpopard, in bob's library, reads no history,
    -- though its name spells a reader's keyword, prowl's: the state recurs,
    -- and alice's second activation is refused.
    Spec.assertEqWith s "CR 733.3 Prowling Serpopard leaves alice's repeated aim refused" (pingAttempts sorcerer collar rouser serpopard) [True, False]

  Spec.it s "a keyword the engine expands into a history reader keeps the loop's states distinct" $ do
    sorcerer <- S.printingOf s registry "Prodigal Sorcerer"
    collar <- S.printingOf s registry "Basilisk Collar"
    rouser <- S.printingOf s registry "Synthetic Rouser"
    vampire <- S.printingOf s registry "Bloodrage Vampire"
    -- The same loop, with Bloodrage Vampire in bob's library: its bloodthirst
    -- asks whether an opponent was dealt damage this turn (CR 702.54a), off
    -- the log the loop writes, though the card spells only the keyword. So
    -- the answerer's budget is what stops alice.
    Spec.assertEqWith s "CR 733.3 Bloodrage Vampire keeps every attempt" (pingAttempts sorcerer collar rouser vampire) (replicate budget True)

  Spec.it s "a state's fingerprint ignores its ids and stamps, and alike objects do not cancel" $ do
    island <- S.printingOf s registry "Island"
    -- The same board of Islands with every id and stamp it holds another, as
    -- a loop's re-created objects are: the same state (CR 400.7), so the same
    -- fingerprint. Two untapped Islands and two tapped ones are
    -- not four tapped ones, though an xor of alike objects would say so.
    let fingerprint = StateDigest.fingerprint . Fragmented.digest
        twoTapped = islands island 0 2
    Spec.assertEqWith s "CR 733.3 the renamed board is the same state" (StateDigest.canonical (Fragmented.digest (islands island 10 2))) (StateDigest.canonical (Fragmented.digest twoTapped))
    Spec.assertEqWith s "CR 733.3 and hashes alike" (fingerprint (islands island 10 2)) (fingerprint twoTapped)
    Spec.assertEqWith s "CR 733.3 another tap state hashes apart" (fingerprint (islands island 0 4) == fingerprint twoTapped) False

-- Four Islands under alice, the first `tapped` of them tapped, and every id and
-- stamp moved up by `by`.
islands :: Printing.Printing -> Word.Word64 -> Int -> GameState.GameState
islands island by tapped =
  let add (oids, gs) _ = Bifunctor.first (: oids) (S.addPermanent island S.alice gs)
      (added, placed) = Foldable.foldl' add ([], Setup.emptyGame S.bothPlayers) [1 :: Int .. 4]
      board = inMain (Foldable.foldl' (flip S.tapObject) placed (take tapped (reverse added)))
      moved oid = ObjectId.MkObjectId (ObjectId.unwrap oid + by)
      restamped obj = obj {Object.timestamp = Timestamp.MkTimestamp (Timestamp.unwrap (Object.timestamp obj) + Word64.toNatural by)}
   in board {GameState.objects = fmap restamped (Map.mapKeys moved (GameState.objects board)), GameState.battlefield = Set.map moved (GameState.battlefield board)}

-- How many times the answerer has the tapper activate before it passes
-- instead, since without CR 733.3 the loop never ends.
budget :: Int
budget = 3

-- Who taps, who untaps, the two permanents, the Rouser's target, the board.
type Lap = (PlayerId.PlayerId, PlayerId.PlayerId, ObjectId.ObjectId, ObjectId.ObjectId, ObjectId.ObjectId, GameState.GameState)

-- alice, active in her precombat main phase with an empty stack, controls two
-- Synthetic Self Tappers, the second tapped when `otherTapped`; bob controls a
-- Synthetic Rouser and aims it at the first, or at the second when
-- `otherTapped` -- so the two boards differ in exactly bob's target and the
-- second creature's tap state. Nothing is scheduled after this phase.
loopBoard :: Printing.Printing -> Printing.Printing -> Maybe Printing.Printing -> Bool -> Lap
loopBoard tapper rouser reader otherTapped =
  let base = Setup.emptyGame S.bothPlayers
      (first, gs1) = S.addPermanent tapper S.alice base
      (other, gs2) = S.addPermanent tapper S.alice gs1
      (rouserId, gs3) = S.addPermanent rouser S.bob gs2
      gs4 = maybe gs3 (\printing -> snd (S.addLibraryCard printing S.alice gs3)) reader
      placed = inMain gs4
   in if otherTapped
        then (S.alice, S.bob, first, rouserId, other, S.tapObject other placed)
        else (S.alice, S.bob, first, rouserId, first, placed)

inMain :: GameState.GameState -> GameState.GameState
inMain gs =
  gs
    { GameState.turn =
        (GameState.turn gs)
          { TurnRegisters.phase = Phase.PrecombatMain,
            TurnRegisters.remaining = Seq.empty,
            TurnRegisters.activePlayer = S.alice,
            TurnRegisters.priority = Just S.alice
          }
    }

-- Run one priority loop on the board and answer whether the tapper's
-- activation was on each menu they got at the head of a lap.
offers :: Lap -> [Bool]
offers (tapping, rousing, tapperId, rouserId, target, gs) =
  let ((_, _), (_, _, offered)) = State.runState (Engine.runGame (looping tapping rousing tapperId rouserId target) gs Engine.priorityLoop) (0, 0, [])
   in offered

-- One lap of the loop as a script, in stages: 0, the tapper at the lap's head
-- activates (within the budget) and the offer is recorded; 1, the other player
-- passes on the ability; 2, they activate the Rouser once it has resolved; 3,
-- the tapper passes on it. Every other prompt passes or declines.
looping :: PlayerId.PlayerId -> PlayerId.PlayerId -> ObjectId.ObjectId -> ObjectId.ObjectId -> ObjectId.ObjectId -> Prompt.Prompt r -> State.State (Int, Int, [Bool]) r
looping tapping rousing tapperId rouserId target p = case p of
  Prompt.ChooseAction _ pid actions -> do
    (stage, activations, offered) <- State.get
    let activationsOf oid = filter (activates oid) actions
    case (stage :: Int, activationsOf tapperId, activationsOf rouserId) of
      (0, own, _) | pid == tapping -> do
        let seen = offered <> [not (Foldable.null own)]
        case own of
          action : _ | activations < budget -> do
            State.put (1, activations + 1, seen)
            pure action
          _ -> do
            State.put (0, activations, seen)
            pure Action.Pass
      (1, _, _) | pid == rousing -> do
        State.put (2, activations, offered)
        pure Action.Pass
      (2, _, rouse) | pid == rousing -> case rouse of
        action : _ -> do
          State.put (3, activations, offered)
          pure action
        [] -> pure Action.Pass
      (3, _, _) | pid == tapping -> do
        State.put (0, activations, offered)
        pure Action.Pass
      _ -> pure Action.Pass
  -- FILTERED out of the offer, never built (CR 608.2b re-reads it).
  Prompt.ChooseTargets _ _ _ sets -> pure (fmap (Set.filter (== Recipient.ToCreature target) . snd) sets)
  _ -> pure (S.identityAnswer p)

activates :: ObjectId.ObjectId -> Action.Action -> Bool
activates oid action = case action of
  Action.Activate source _ -> source == oid
  _ -> False

-- The way of tapping a source that yields `wanted`, or the head of the offer.
yielding :: ManaType.ManaType -> NonEmpty.NonEmpty ManaOption.ManaOption -> ManaOption.ManaOption
yielding wanted candidates =
  Maybe.fromMaybe (NonEmpty.head candidates) (Foldable.find (Foldable.any ((== wanted) . ManaUnit.manaType) . Production.yieldUnits) (NonEmpty.toList candidates))

-- alice, active in her precombat main phase with an empty pool, controls
-- Shadowspear and Birds of Paradise; bob controls a Synthetic Rouser. alice
-- opens each lap with Shadowspear's {1} ability paid with the Birds, up to
-- `budget` times, and bob answers each that resolves by untapping the Birds.
-- Answers alice's attempts, each as whether it went on the stack.
spearAttempts :: Printing.Printing -> Printing.Printing -> Printing.Printing -> [Bool]
spearAttempts spear birds rouser =
  let (spearId, gs1) = S.addPermanent spear S.alice (Setup.emptyGame S.bothPlayers)
      (birdsId, gs2) = S.addPermanent birds S.alice gs1
      (rouserId, gs3) = S.addPermanent rouser S.bob gs2
      ((_, _), (_, _, _, made)) = State.runState (Engine.runGameAsked (spearing spearId birdsId rouserId) (inMain gs3) Engine.priorityLoop) (budget, False, True, [])
   in made

-- The activations alice has left, whether she has just attempted one,
-- whether the lap is hers to open, and her attempts so far.
type Spearing = (Int, Bool, Bool, [Bool])

spearing :: ObjectId.ObjectId -> ObjectId.ObjectId -> ObjectId.ObjectId -> Asked.Asked GameState.GameState r -> State.State Spearing r
spearing spearId birdsId rouserId asked = case Asked.prompt asked of
  Prompt.ChooseAction _ pid actions -> do
    (left, attempted, alicesLap, made) <- State.get
    let stacked = not (Foldable.null (TurnRegisters.stack (GameState.turn (Asked.game asked))))
        open recorded = case Foldable.find (losesFrom spearId) actions of
          Just action | left > 0 -> do
            State.put (left - 1, True, alicesLap, recorded)
            pure action
          _ -> do
            State.put (0, False, alicesLap, recorded)
            pure Action.Pass
    if pid == S.alice
      then
        if attempted
          then
            if stacked
              then do
                State.put (left, False, False, made <> [True])
                pure Action.Pass
              else do
                -- Refused (CR 734.1): the loop is over.
                State.put (0, False, alicesLap, made <> [False])
                pure Action.Pass
          else
            if not stacked && alicesLap
              then open made
              else pure Action.Pass
      else case Foldable.find (activates rouserId) actions of
        Just action | not stacked && not alicesLap -> do
          State.put (left, False, True, made)
          pure action
        _ -> pure Action.Pass
  -- FILTERED out of the offer, never built (CR 608.2b re-reads it).
  Prompt.ChooseTargets _ _ _ sets -> pure (fmap (Set.filter (== Recipient.ToCreature birdsId) . snd) sets)
  Prompt.ChooseManaSource _ _ _ candidates _ -> pure (Foldable.find (== birdsId) (NonEmpty.toList candidates))
  Prompt.ChooseExtraManaSource {} -> pure Nothing
  Prompt.ChooseManaYield _ _ _ candidates -> pure (yielding (ManaType.Colored Color.Green) candidates)
  Prompt.ReverseManaAbilities {} -> pure OptionalDecision.Exercises
  prompt -> pure (S.identityAnswer prompt)

-- alice, active in her precombat main phase, controls a Synthetic Hushing
-- Adept; bob controls a Synthetic Rouser and Grizzly Bears. alice opens each
-- lap with the Adept's ability at the Bears, up to `budget` times, and bob
-- answers each that resolves by untapping the Adept. Answers alice's
-- attempts, each as whether it went on the stack.
hushAttempts :: Printing.Printing -> Printing.Printing -> Printing.Printing -> [Bool]
hushAttempts adept rouser bears =
  let (adeptId, gs1) = S.addPermanent adept S.alice (Setup.emptyGame S.bothPlayers)
      (rouserId, gs2) = S.addPermanent rouser S.bob gs1
      (bearsId, gs3) = S.addPermanent bears S.bob gs2
      ((_, _), (_, _, _, made)) = State.runState (Engine.runGameAsked (lapping adeptId rouserId (Recipient.ToCreature bearsId)) (inMain gs3) Engine.priorityLoop) (budget, False, True, [])
   in made

-- alice, active in her precombat main phase, controls Prodigal Sorcerer
-- equipped with Basilisk Collar; bob controls a Synthetic Rouser, with
-- `reader` in his library. alice opens each lap pinging herself, up to
-- `budget` times, and bob answers each that resolves by untapping the
-- Sorcerer.
pingAttempts :: Printing.Printing -> Printing.Printing -> Printing.Printing -> Printing.Printing -> [Bool]
pingAttempts sorcerer collar rouser reader =
  let (sorcererId, gs1) = S.addPermanent sorcerer S.alice (Setup.emptyGame S.bothPlayers)
      (collarId, gs2) = S.addPermanent collar S.alice gs1
      (rouserId, gs3) = S.addPermanent rouser S.bob gs2
      (_, gs4) = S.addLibraryCard reader S.bob gs3
      board = inMain (S.attach collarId sorcererId gs4)
      ((_, _), (_, _, _, made)) = State.runState (Engine.runGameAsked (lapping sorcererId rouserId (Recipient.ToPlayer S.alice)) board Engine.priorityLoop) (budget, False, True, [])
   in made

-- One lap's script: alice opens it activating `tapperId` at `aim`, and bob
-- answers with his Rouser at the tapper once it has resolved. Answers alice's
-- attempts, each as whether it went on the stack.
lapping :: ObjectId.ObjectId -> ObjectId.ObjectId -> Recipient.Recipient -> Asked.Asked GameState.GameState r -> State.State Spearing r
lapping tapperId rouserId aim asked = case Asked.prompt asked of
  Prompt.ChooseAction _ pid actions -> do
    (left, attempted, alicesLap, made) <- State.get
    let stacked = not (Foldable.null (TurnRegisters.stack (GameState.turn (Asked.game asked))))
        open recorded = case Foldable.find (activates tapperId) actions of
          Just action | left > 0 -> do
            State.put (left - 1, True, alicesLap, recorded)
            pure action
          _ -> do
            State.put (0, False, alicesLap, recorded)
            pure Action.Pass
    if pid == S.alice
      then
        if attempted
          then
            if stacked
              then do
                State.put (left, False, False, made <> [True])
                pure Action.Pass
              else do
                -- Refused (CR 734.1): the loop is over.
                State.put (0, False, alicesLap, made <> [False])
                pure Action.Pass
          else
            if not stacked && alicesLap
              then open made
              else pure Action.Pass
      else case Foldable.find (activates rouserId) actions of
        Just action | not stacked && not alicesLap -> do
          State.put (left, False, True, made)
          pure action
        _ -> pure Action.Pass
  -- FILTERED out of the offer, never built (CR 608.2b re-reads it): alice's
  -- attempt at `aim`, bob's untap at the tapper.
  Prompt.ChooseTargets _ _ _ sets -> do
    (_, attempted, _, _) <- State.get
    let aimed = if attempted then aim else Recipient.ToCreature tapperId
    pure (fmap (Set.filter (== aimed) . snd) sets)
  Prompt.ChooseExtraManaSource {} -> pure Nothing
  prompt -> pure (S.identityAnswer prompt)

-- Shadowspear's loss among `actions`, told from its equip by its effect.
losesFrom :: ObjectId.ObjectId -> Action.Action -> Bool
losesFrom spearId action = case action of
  Action.Activate source ability ->
    source == spearId
      && not
        ( Foldable.null
            ( do
                mode <- Foldable.toList (Modal.modes (ActivatedAbility.modal ability))
                Effect.ModifyTarget _ <- Foldable.toList (Mode.allEffects mode)
                pure ()
            )
        )
  _ -> False
