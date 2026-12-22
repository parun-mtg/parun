{-# LANGUAGE GADTs #-}
{-# LANGUAGE RankNTypes #-}
{-# LANGUAGE Safe #-}
{-# OPTIONS_GHC -O0 #-}

-- Covers Parun.Engine.FaceDown, Parun.Engine.Card.faceDownFace, the
-- Effect.TurnFaceDown arm of Parun.Engine.Resolve, and the face-down arms
-- threaded through Parun.Engine.Game.faceOf, Parun.Engine.Cast,
-- Parun.Engine.Cost.costsFor, Parun.Engine.Event.Move.changeZoneFaceDown and
-- Parun.Engine.Stack -- rule 708 as far as morph reaches it, plus CR 708.3's
-- other producer, the EntryRiders.faceDown rider Event.changeZoneEntering reads.
--
-- Most of rule 708's gameplay cases are scenarios in data/scenarios/face-down;
-- what stays here is what a scenario cannot express (a unit call on a type, or
-- a state no card reaches). Defenestrated Phantom carries the half where a RULE
-- lists characteristics, and Soul Summons reaches rule 708 without a cast at all.
-- Manifest is no longer Soul Summons' alone: Cloudform manifests too, and
-- Parun.AuraSpec's GrantedEnchant group is where that one is proved. Manifest
-- Dread is the third, and the one that reaches CR 701.62 -- manifest of a card
-- CHOSEN from a looked-at group rather than off the top of the library.
--
-- Ainok Tracker is the SUBSTITUTION's card. {5}{R} Creature -- Dog Scout 3/3,
-- "First strike / Morph {4}{R}". Every axis CR 708.2a substitutes is observable
-- on it and none of them coincides with the face-down value: 3/3 against the
-- rule's 2/2, two subtypes against none, a keyword against none, a name against
-- none, and a mana value of 6 against CR 202.3a's 0. A 2/2 morph creature would
-- leave the headline assertion passing whether the substitution happened or not.
--
-- Break Open is the FILTER's card, and reaches rule 708 from the outside: it
-- turns nothing over itself that Showstopping Surprise above does not, but its
-- "target face-down creature an opponent controls" is the only reason CR 110.5's
-- face-up/face-down status has to be askable of one candidate at a time
-- (Filter.IsFaceDown). Its target cases are data/scenarios/face-down's.
--
-- Primal Whisperer is the COUNT's card, and the same atom's other half: {4}{G}
-- Creature -- Elf Soldier 2/2, "This creature gets +2/+2 for each face-down
-- creature on the battlefield. / Morph {3}{G}". Break Open asks the status of one
-- candidate at a time; the Whisperer asks it of every permanent on the
-- battlefield and turns the tally into a number, which is the read
-- Parun.Engine.Count answers and no target slot reaches.
--
-- Defenestrated Phantom is DISGUISE's card, and the reason the disguise group
-- below says the rest: {4}{W}{W} Creature -- Spirit 4/3, "Flying / Disguise
-- {4}{W}", the pool's plainest disguise creature. It is the only card here whose
-- face-down listing is not CR 708.2a's default, the ward {2} CR 702.168b names.
--
-- Soul Summons is MANIFEST's card, one of the two whose permanent never passes
-- through the stack (Manifest Dread, in data/scenarios/face-down, is the
-- other). {1}{W} Sorcery, "Manifest the top card of your library" (CR
-- 701.40a) -- one clause,
-- transcribed whole, and preferred over Write into Being, whose
-- look-at-two-and-choose prompt is beside CR 708.3.
-- Thragtusk is the card underneath it; summonsBoard says why that one, and
-- Ainok Tracker is the card underneath it again for CR 701.40c, where the
-- Tracker's {5}{R} against its morph {4}{R} is the only thing that tells the
-- rule's two turn-face-up procedures apart.
--
-- Ethereal Ambush is CR 701.40e's card, the one manifest here that moves more
-- than one card, and Synthetic Encircling Net is what makes "one at a time"
-- readable off a board; data/scenarios/face-down holds both.
--
-- Synthetic Veiled Witness is the watcher of CR 701.27b's turned-face-down
-- event: Scryfall `o:"turned face down" include:extras`, 2026-09-10, answers
-- Vesuvan Shapeshifter alone, whose clause is a duration (Expiry.OnEvent,
-- proved in data/scenarios/copy). Thraben Gargoyle is CR 712.13's double-faced
-- permanent. turnedFaceDownSpec has both.
--
-- Synthetic Unmasking Witness is the watcher of CR 708.9's departure reveal:
-- Scryfall `o:"face-down" o:/revealed/`, 2026-09-29, no hit. unmaskingSpec
-- says the rest.
module Parun.FaceDownSpec where

import qualified Control.Monad as Monad
import qualified Data.Foldable as Foldable
import qualified Data.List.NonEmpty as NonEmpty
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Engine.Action as Action
import qualified Parun.Engine.Activatable as Activatable
import qualified Parun.Engine.Activate as Activate
import qualified Parun.Engine.Cast as Cast
import qualified Parun.Engine.Departure as Departure
import qualified Parun.Engine.Engine as Engine
import qualified Parun.Engine.Event.Move as Event
import qualified Parun.Engine.Event.Outside as Event
import qualified Parun.Engine.FaceDown as FaceDown
import qualified Parun.Engine.Filter as Filter
import qualified Parun.Engine.Game as Game
import qualified Parun.Engine.Projection as Projection
import qualified Parun.Engine.Setup as Setup
import qualified Parun.Engine.Stack as Stack
import qualified Parun.Registry as Registry
import qualified Parun.Spec as Spec
import qualified Parun.Support as S
import qualified Parun.Types.Action as Action.Type
import qualified Parun.Types.CandidateCost as CandidateCost
import qualified Parun.Types.CardName as CardName
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.Color as Color
import qualified Parun.Types.Cost as Cost
import qualified Parun.Types.CounterKind as CounterKind
import qualified Parun.Types.Departure as Departure.Type
import qualified Parun.Types.EntryRiders as EntryRiders
import qualified Parun.Types.FaceDownCharacteristics as FaceDownCharacteristics
import qualified Parun.Types.FaceDownReason as FaceDownReason
import qualified Parun.Types.FaceDownState as FaceDownState
import qualified Parun.Types.Facing as Facing
import qualified Parun.Types.GameEvent as GameEvent
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.LibraryPosition as LibraryPosition
import qualified Parun.Types.ManaCost as ManaCost
import qualified Parun.Types.ManaSymbol as ManaSymbol
import qualified Parun.Types.ManaType as ManaType
import qualified Parun.Types.Object as Object
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.OutsideDestination as OutsideDestination
import qualified Parun.Types.Phase as Phase
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.Printing as Printing
import qualified Parun.Types.ProjectedCharacteristics as PC
import qualified Parun.Types.Prompt as Prompt
import qualified Parun.Types.Recipient as Recipient
import qualified Parun.Types.RevealCause as RevealCause
import qualified Parun.Types.Revealed as Revealed
import qualified Parun.Types.Settle as Settle
import qualified Parun.Types.Subtype as Subtype
import qualified Parun.Types.TurnRegisters as TurnRegisters
import qualified Parun.Types.TurnUpProcedure as TurnUpProcedure
import qualified Parun.Types.Ward as Ward
import qualified Parun.Types.Zone as Zone

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
spec s registry = Spec.describe s "FaceDown" $ do
  offerSpec s registry
  castSpec s registry
  turnFaceUpSpec s registry
  turnUpAgainSpec s registry
  turnedFaceDownSpec s registry
  manifestSpec s registry
  primalWhispererSpec s registry
  unmaskingSpec s registry
  disguiseSpec s registry

-- CR 708.2a's "no name", which a set says by being EMPTY: a face-down object
-- has no name for CR 709.4a's membership test to find, rather than one that
-- happens to match no printed card.
noNames :: Set.Set CardName.CardName
noNames = Set.empty

-- alice holds one card of a morph printing with `n` untapped lands in play, in
-- her own precombat main phase with priority. The land is a parameter because
-- the file needs two colours: Mountains for the two red morph cards and Plains
-- for CR 702.37b's white megamorph one.
morphBoard :: Printing.Printing -> Printing.Printing -> Int -> (GameState.GameState, ObjectId.ObjectId)
morphBoard land morph n = S.handOne morph (S.landsInPlay land n)

-- The permanent a move added to the battlefield between these two states, or
-- Nothing when it added none or several. Identifies the new incarnation without
-- asking what card is under it, which is the whole point on this board.
enteredOne :: GameState.GameState -> GameState.GameState -> Maybe ObjectId.ObjectId
enteredOne before after =
  case Set.toList (Set.difference (GameState.battlefield after) (GameState.battlefield before)) of
    [oid] -> Just oid
    _ -> Nothing

-- Cast the card with the given facing and let it resolve, returning the
-- permanent it became.
castAndResolve :: Printing.Printing -> Facing.Facing -> GameState.GameState -> ObjectId.ObjectId -> (GameState.GameState, Maybe ObjectId.ObjectId)
castAndResolve morph facing gs oid =
  let after =
        S.runPure
          S.identityAnswer
          gs
          (Cast.castSpell S.manaPerformer S.alice oid (S.printingName morph) facing >> Stack.resolveTop)
   in (after, enteredOne gs after)

-- alice with four untapped Islands -- {U}{U} for the Conversion and {1}{U} for
-- the Backslide, whose generic the auto-tapper also pays in blue -- five
-- Mountains for the Tracker's {4}{R} morph cost, both
-- spells in hand, and the Tracker and the Piker on the battlefield. Returns the
-- board, the Conversion, the Backslide, the victim and the bystander.
--
-- Every leg is stocked for the LONGEST of them, so no negative here can pass for
-- want of mana.
cyberBoard :: Printing.Printing -> Printing.Printing -> Printing.Printing -> Printing.Printing -> Printing.Printing -> Printing.Printing -> (GameState.GameState, ObjectId.ObjectId, ObjectId.ObjectId, ObjectId.ObjectId, ObjectId.ObjectId)
cyberBoard island mountain cyber backslide ainok piker =
  let (gs0, spell) = S.handOne cyber (S.landsFor mountain S.alice 5 (S.landsInPlay island 4))
      (gs1, slide) = S.handOne backslide gs0
      (victim, gs2) = S.addPermanent ainok S.alice gs1
      (bystander, gs3) = S.addPermanent piker S.alice gs2
   in (gs3, spell, slide, victim, bystander)

-- A target slot answered by FILTERING the offered set down to the named
-- permanent. Never by building a Recipient: the pool decides which constructor
-- the offer wears, and a hand-built one of another shape is a different
-- recipient that CR 608.2b's re-read at resolution drops silently.
aimAtByFiltering :: ObjectId.ObjectId -> Prompt.Prompt r -> r
aimAtByFiltering oid p = case p of
  Prompt.ChooseTargets _ _ _ sets -> fmap (\(_, offered) -> Set.filter (\r -> Recipient.objectOf r == Just oid) offered) sets
  _ -> S.identityAnswer p

-- CR 701.27b: Synthetic Veiled Witness, "Whenever a permanent you control is
-- turned face down, draw a card", watching every road over. alice's library
-- count is the observable: nothing else on these boards draws.
turnedFaceDownSpec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
turnedFaceDownSpec s registry = Spec.describe s "Turned face down" $ do
  -- THE PROVING TEST. The negative leg is the same Conversion from the same
  -- board at a Piker bob controls, which the Filter's "you control" refuses
  -- (CR 109.5).
  Spec.it s "CR 701.27b Synthetic Veiled Witness draws when Backslide turns the Tracker face down" $ do
    island <- S.printingOf s registry "Island"
    mountain <- S.printingOf s registry "Mountain"
    cyber <- S.printingOf s registry "Cyber Conversion"
    backslide <- S.printingOf s registry "Backslide"
    ainok <- S.printingOf s registry "Ainok Tracker"
    piker <- S.printingOf s registry "Goblin Piker"
    witness <- S.printingOf s registry "Synthetic Veiled Witness"
    let (board, spell, slide, victim, _, _) = witnessBoard island mountain cyber backslide ainok piker witness
        (theirs, gs) = S.addPermanent piker S.bob board
        after = castAtAndSettle backslide slide victim gs
        other = castAtAndSettle cyber spell theirs gs
    Spec.assertEqWith s "CR 701.27b the Witness drew one card" (libraryCount gs - libraryCount after) 1
    Spec.assertEqWith s "CR 109.5 bob's Piker turned face down draws nothing" (libraryCount gs - libraryCount other) 0
    Spec.assertBool s (isFaceDown victim after) "CR 708.2 the Tracker is face down"
    Spec.assertBool s (isFaceDown theirs other) "setup: bob's Piker is face down"

  -- CR 708.2b: a permanent already face down is not turned, so nothing is
  -- recorded. The pair runs from the same post-Backslide board with the same
  -- spell; only the target's facing differs.
  Spec.it s "CR 708.2b Synthetic Veiled Witness draws nothing off a permanent already face down" $ do
    island <- S.printingOf s registry "Island"
    mountain <- S.printingOf s registry "Mountain"
    cyber <- S.printingOf s registry "Cyber Conversion"
    backslide <- S.printingOf s registry "Backslide"
    ainok <- S.printingOf s registry "Ainok Tracker"
    piker <- S.printingOf s registry "Goblin Piker"
    witness <- S.printingOf s registry "Synthetic Veiled Witness"
    let (gs, spell, slide, victim, bystander, _) = witnessBoard island mountain cyber backslide ainok piker witness
        down = castAtAndSettle backslide slide victim gs
        again = castAtAndSettle cyber spell victim down
        control = castAtAndSettle cyber spell bystander down
    Spec.assertEqWith s "CR 708.2b the Conversion at the face-down Tracker draws nothing" (libraryCount down - libraryCount again) 0
    Spec.assertEqWith s "the Conversion at the face-up Piker draws one" (libraryCount down - libraryCount control) 1
    Spec.assertBool s (isFaceDown victim down) "setup: the Tracker was face down"

  -- CR 603.10: triggers are checked against the board after the event, when the
  -- Witness turned face down has no abilities (CR 708.2a). The control is the
  -- same cast from the same board at the Piker.
  Spec.it s "CR 603.10 the Witness turned face down itself draws nothing" $ do
    island <- S.printingOf s registry "Island"
    mountain <- S.printingOf s registry "Mountain"
    cyber <- S.printingOf s registry "Cyber Conversion"
    backslide <- S.printingOf s registry "Backslide"
    ainok <- S.printingOf s registry "Ainok Tracker"
    piker <- S.printingOf s registry "Goblin Piker"
    witness <- S.printingOf s registry "Synthetic Veiled Witness"
    let (gs, spell, _, _, bystander, watcher) = witnessBoard island mountain cyber backslide ainok piker witness
        self = castAtAndSettle cyber spell watcher gs
        control = castAtAndSettle cyber spell bystander gs
    Spec.assertEqWith s "CR 603.10 no card drawn" (libraryCount gs - libraryCount self) 0
    Spec.assertEqWith s "the Conversion at the Piker draws one" (libraryCount gs - libraryCount control) 1
    Spec.assertBool s (isFaceDown watcher self) "setup: the Witness is face down"

  -- CR 701.27b's own sentence: a transform is a different game action. The
  -- Gargoyle's {6} turns it over; the control is Cyber Conversion at the Piker
  -- from the transformed board.
  Spec.it s "CR 701.27b a permanent transforming draws nothing" $ do
    island <- S.printingOf s registry "Island"
    cyber <- S.printingOf s registry "Cyber Conversion"
    gargoyle <- S.printingOf s registry "Thraben Gargoyle"
    piker <- S.printingOf s registry "Goblin Piker"
    witness <- S.printingOf s registry "Synthetic Veiled Witness"
    let (gs, spell, dfc, bystander) = gargoyleBoard island cyber gargoyle piker witness
    case Activatable.abilitiesFor dfc gs of
      [ability] -> do
        let turned = S.runPure S.identityAnswer gs (Activate.activateAbility S.alice dfc ability >> Engine.priorityLoop)
            control = castAtAndSettle cyber spell bystander turned
        Spec.assertEqWith s "CR 701.27b no card drawn" (libraryCount gs - libraryCount turned) 0
        Spec.assertEqWith s "the Conversion at the Piker draws one" (libraryCount turned - libraryCount control) 1
        Spec.assertEqWith s "setup: CR 701.27a the Gargoyle transformed" (Projection.namesOf dfc turned) (Set.singleton (CardName.MkCardName (Text.pack "Stonewing Antagonizer")))
      abilities -> Spec.assertFailure s ("expected one activated ability, got " <> show (Foldable.length abilities))

  -- CR 712.13: a double-faced permanent can't be turned face down. The pair is
  -- one cast from one board at two targets, the Gargoyle and the one-faced Piker.
  Spec.it s "CR 712.13 Cyber Conversion does nothing to a double-faced permanent" $ do
    island <- S.printingOf s registry "Island"
    cyber <- S.printingOf s registry "Cyber Conversion"
    gargoyle <- S.printingOf s registry "Thraben Gargoyle"
    piker <- S.printingOf s registry "Goblin Piker"
    witness <- S.printingOf s registry "Synthetic Veiled Witness"
    let (gs, spell, dfc, bystander) = gargoyleBoard island cyber gargoyle piker witness
        after = castAtAndSettle cyber spell dfc gs
        control = castAtAndSettle cyber spell bystander gs
    Spec.assertEqWith s "CR 712.13 the Gargoyle is still face up" (fmap Object.facing (Game.lookupObject dfc after)) (Just Facing.FaceUp)
    Spec.assertEqWith s "CR 712.13 and still a Gargoyle, not a Cyberman" (Projection.subtypesOf dfc after) (Set.singleton Subtype.Gargoyle)
    Spec.assertEqWith s "nothing turned, so nothing drawn" (libraryCount gs - libraryCount after) 0
    Spec.assertBool s (isFaceDown bystander control) "the Conversion turns the Piker face down"

  -- CR 713.7: a meld card on the battlefield can't be turned face down either,
  -- though CR 713.1 no longer counts it double-faced. Same board and control.
  Spec.it s "CR 713.7 Cyber Conversion does nothing to a meld card" $ do
    island <- S.printingOf s registry "Island"
    cyber <- S.printingOf s registry "Cyber Conversion"
    garrison <- S.printingOf s registry "Hanweir Garrison"
    piker <- S.printingOf s registry "Goblin Piker"
    witness <- S.printingOf s registry "Synthetic Veiled Witness"
    let (gs, spell, meld, bystander) = gargoyleBoard island cyber garrison piker witness
        after = castAtAndSettle cyber spell meld gs
        control = castAtAndSettle cyber spell bystander gs
    Spec.assertEqWith s "CR 713.7 the Garrison is still face up" (fmap Object.facing (Game.lookupObject meld after)) (Just Facing.FaceUp)
    Spec.assertBool s (isFaceDown bystander control) "the Conversion turns the Piker face down"

  -- CR 701.27d's first Example read against CR 712.13: a Clone copying the Gargoyle is a
  -- one-faced card, so it CAN be turned face down. The tripwire for a guard that
  -- read the projection instead of the card.
  Spec.it s "CR 701.27d a Clone copying the Gargoyle is one-faced, so it turns face down" $ do
    island <- S.printingOf s registry "Island"
    cyber <- S.printingOf s registry "Cyber Conversion"
    gargoyle <- S.printingOf s registry "Thraben Gargoyle"
    piker <- S.printingOf s registry "Goblin Piker"
    witness <- S.printingOf s registry "Synthetic Veiled Witness"
    clone <- S.printingOf s registry "Clone"
    let (gs, spell, dfc, _) = gargoyleBoard island cyber gargoyle piker witness
        (_, staged) = S.spellOnStack clone S.alice gs
        cloned = S.runPure (copying dfc) staged (Stack.resolveTop >> Engine.settleForPriority)
    case enteredOne staged cloned of
      Nothing -> Spec.assertFailure s "the Clone did not reach the battlefield"
      Just copy -> do
        let after = castAtAndSettle cyber spell copy cloned
        Spec.assertBool s (isFaceDown copy after) "CR 701.27d the Clone is face down"
        Spec.assertEqWith s "CR 701.27b and the Witness drew one" (libraryCount cloned - libraryCount after) 1
        Spec.assertEqWith s "setup: the Clone copied the Gargoyle" (Projection.namesOf copy cloned) (Set.singleton (CardName.MkCardName (Text.pack "Thraben Gargoyle")))

-- cyberBoard with Synthetic Veiled Witness beside the Tracker and the Piker, and
-- alice's library stocked. Returns the board, the Conversion, the Backslide, the
-- Tracker, the Piker and the Witness.
witnessBoard :: Printing.Printing -> Printing.Printing -> Printing.Printing -> Printing.Printing -> Printing.Printing -> Printing.Printing -> Printing.Printing -> (GameState.GameState, ObjectId.ObjectId, ObjectId.ObjectId, ObjectId.ObjectId, ObjectId.ObjectId, ObjectId.ObjectId)
witnessBoard island mountain cyber backslide ainok piker witness =
  let (gs0, spell, slide, victim, bystander) = cyberBoard island mountain cyber backslide ainok piker
      (watcher, gs1) = S.addPermanent witness S.alice gs0
   in (stockLibrary piker gs1, spell, slide, victim, bystander, watcher)

-- alice's main phase with priority, eight Islands -- six for Thraben Gargoyle's
-- {6}, two for Cyber Conversion's {U}{U} -- the Conversion in hand, and the
-- Gargoyle, a Piker and the Witness on the battlefield. Returns the board, the
-- Conversion, the Gargoyle and the Piker.
gargoyleBoard :: Printing.Printing -> Printing.Printing -> Printing.Printing -> Printing.Printing -> Printing.Printing -> (GameState.GameState, ObjectId.ObjectId, ObjectId.ObjectId, ObjectId.ObjectId)
gargoyleBoard island cyber gargoyle piker witness =
  let (gs0, spell) = S.handOne cyber (S.landsInPlay island 8)
      (dfc, gs1) = S.addPermanent gargoyle S.alice gs0
      (bystander, gs2) = S.addPermanent piker S.alice gs1
      (_, gs3) = S.addPermanent witness S.alice gs2
   in ( stockLibrary
          piker
          gs3
            { GameState.turn =
                (GameState.turn gs3)
                  { TurnRegisters.priority = Just S.alice
                  }
            },
        spell,
        dfc,
        bystander
      )

-- Three cards in alice's library, so a draw is a count that moves.
stockLibrary :: Printing.Printing -> GameState.GameState -> GameState.GameState
stockLibrary card gs = Foldable.foldr (\_ g -> snd (S.addLibraryCard card S.alice g)) gs [1 .. 3 :: Int]

libraryCount :: GameState.GameState -> Int
libraryCount = Foldable.length . Game.zoneMembers Zone.Library S.alice

isFaceDown :: ObjectId.ObjectId -> GameState.GameState -> Bool
isFaceDown oid = maybe False (Facing.isFaceDown . Object.facing) . Game.lookupObject oid

-- Cast `spell` at `target`, resolve it, and run the priority loop so whatever
-- triggered is put on the stack and resolves (CR 603.3).
castAtAndSettle :: Printing.Printing -> ObjectId.ObjectId -> ObjectId.ObjectId -> GameState.GameState -> GameState.GameState
castAtAndSettle printing spell target gs =
  S.runPure (aimAtByFiltering target) gs (Cast.castSpell S.manaPerformer S.alice spell (S.printingName printing) Facing.FaceUp >> Stack.resolveTop >> Engine.priorityLoop)

-- Clone's as-enters copy choice, pinned to `original`.
copying :: ObjectId.ObjectId -> Prompt.Prompt r -> r
copying original p = case p of
  Prompt.ChooseCopyTarget {} -> Just original
  _ -> S.identityAnswer p

-- CR 702.37d: "You can't normally cast a card face down. A morph ability allows
-- you to do so." Two casts of one card, offered side by side and gated apart.
offerSpec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
offerSpec s registry = Spec.describe s "Offer" $ do
  -- CR 702.37a prices the face-down cast at {3} and CR 118.9's alternative
  -- replaces the mana cost, so three Mountains buy the morph cast and not the
  -- {5}{R} one. THE DISCRIMINATOR for Cost.faceDownCost: were the face-down
  -- candidate the card's printed cost, no cast at all would be offered here,
  -- and were it free the {5}{R} one would still be missing.
  Spec.it s "CR 702.37a a morph cast is offered for {3} where the printed cost is not" $ do
    mountain <- S.printingOf s registry "Mountain"
    ainok <- S.printingOf s registry "Ainok Tracker"
    let (gs, oid) = morphBoard mountain ainok 3
        offered = Action.legalActions S.alice gs
        name = S.printingName ainok
    Spec.assertBool s (Foldable.elem (Action.Type.Cast oid name (Facing.faceDown FaceDownReason.Morphed)) offered) "the face-down cast is offered"
    Spec.assertBool s (Foldable.notElem (Action.Type.Cast oid name Facing.FaceUp) offered) "the {5}{R} cast is not"

  -- Six Mountains pay either, so both actions stand on the menu at once and the
  -- player picks. The engine makes no choice here (docs/design.md's second
  -- invariant): nothing collapses the pair.
  Spec.it s "CR 702.37d both casts are offered when both are affordable" $ do
    mountain <- S.printingOf s registry "Mountain"
    ainok <- S.printingOf s registry "Ainok Tracker"
    let (gs, oid) = morphBoard mountain ainok 6
        offered = Action.legalActions S.alice gs
        name = S.printingName ainok
    Spec.assertBool s (Foldable.elem (Action.Type.Cast oid name (Facing.faceDown FaceDownReason.Morphed)) offered) "the face-down cast is offered"
    Spec.assertBool s (Foldable.elem (Action.Type.Cast oid name Facing.FaceUp) offered) "and so is the {5}{R} one"

  -- A card with no morph ability offers no face-down cast at all: the offer
  -- comes from CR 702.37a's keyword and not from the rules.
  Spec.it s "CR 702.37d a card without morph offers no face-down cast" $ do
    mountain <- S.printingOf s registry "Mountain"
    piker <- S.printingOf s registry "Goblin Piker"
    let (gs, oid) = morphBoard mountain piker 6
        offered = Action.legalActions S.alice gs
    Spec.assertBool s (Foldable.elem (Action.Type.Cast oid (S.printingName piker) Facing.FaceUp) offered) "the ordinary cast is offered"
    Spec.assertBool s (Foldable.notElem (Action.Type.Cast oid (S.printingName piker) (Facing.faceDown FaceDownReason.Morphed)) offered) "and no face-down one is"

-- CR 708.2a / 708.4: what the face-down spell and the permanent it becomes are.
castSpec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
castSpec s registry = Spec.describe s "Cast" $ do
  -- THE PROVING TEST. Every axis rule 708.2a substitutes, read off the
  -- permanent the morph cast produced, against a card that differs from the
  -- rule's values on all of them.
  Spec.it s "CR 708.2a a morph cast becomes a 2/2 with no name, no subtypes and no abilities" $ do
    mountain <- S.printingOf s registry "Mountain"
    ainok <- S.printingOf s registry "Ainok Tracker"
    let (gs, oid) = morphBoard mountain ainok 3
        (after, entered) = castAndResolve ainok (Facing.faceDown FaceDownReason.Morphed) gs oid
    case entered of
      Nothing -> Spec.assertFailure s "the morph cast did not reach the battlefield"
      Just permanent -> do
        Spec.assertEqWith s "CR 708.2a a 2/2, not the printed 3/3" (S.powerToughnessOf permanent after) (Just (2, 2))
        Spec.assertEqWith s "CR 708.2a no name" (Projection.namesOf permanent after) noNames
        Spec.assertEqWith s "CR 708.2a no subtypes, not Dog Scout" (Projection.subtypesOf permanent after) Set.empty
        Spec.assertBool s (not (Projection.hasKeyword Keyword.FirstStrike permanent after)) "CR 708.2a no text, so no first strike"
        -- CR 110.5 / 708.4's last sentence: the permanent the spell becomes is a
        -- face-down permanent, so the status survived the stack-to-battlefield
        -- move CR 400.7 would otherwise forget.
        Spec.assertEqWith s "CR 708.4 it is face down" (fmap Object.facing (Game.lookupObject permanent after)) (Just (Facing.faceDown FaceDownReason.Morphed))
    -- CR 702.37a: {3} was paid, not {5}{R}. Three Mountains were in play and all
    -- three are tapped, which is the whole board.
    Spec.assertEqWith s "CR 702.37a three mana paid" (S.tappedCount S.alice after) 3

  -- CR 202.3a through CR 708.2a's "no mana cost": a face-down object's mana
  -- value is 0, and not the 6 the card underneath prints. Read through the
  -- filter view every mana-value question goes through.
  Spec.it s "CR 708.2a / 202.3a a face-down permanent has mana value 0" $ do
    mountain <- S.printingOf s registry "Mountain"
    ainok <- S.printingOf s registry "Ainok Tracker"
    let (gs, oid) = morphBoard mountain ainok 3
        (after, entered) = castAndResolve ainok (Facing.faceDown FaceDownReason.Morphed) gs oid
    case entered of
      Nothing -> Spec.assertFailure s "the morph cast did not reach the battlefield"
      Just permanent ->
        Spec.assertEqWith
          s
          "mana value 0"
          (Filter.manaValue (Projection.viewOfObject permanent after))
          (Just 0)

  -- The face-up cast of the same card off the same fixture, so every assertion
  -- above is known to be about the FACING and not about the fixture: cast face
  -- up for {5}{R} and the permanent is the printed 3/3 Dog Scout with first
  -- strike.
  Spec.it s "CR 110.5b the ordinary cast of the same card is a 3/3 Dog Scout" $ do
    mountain <- S.printingOf s registry "Mountain"
    ainok <- S.printingOf s registry "Ainok Tracker"
    let (gs, oid) = morphBoard mountain ainok 6
        (after, entered) = castAndResolve ainok Facing.FaceUp gs oid
    case entered of
      Nothing -> Spec.assertFailure s "the ordinary cast did not reach the battlefield"
      Just permanent -> do
        Spec.assertEqWith s "the printed 3/3" (S.powerToughnessOf permanent after) (Just (3, 3))
        Spec.assertEqWith s "the printed name" (Projection.namesOf permanent after) (Set.singleton (S.printingName ainok))
        Spec.assertEqWith s "the printed subtypes" (Projection.subtypesOf permanent after) (Set.fromList [Subtype.Dog, Subtype.Scout])
        Spec.assertBool s (Projection.hasKeyword Keyword.FirstStrike permanent after) "and first strike"
        Spec.assertEqWith s "face up" (fmap Object.facing (Game.lookupObject permanent after)) (Just Facing.FaceUp)

-- CR 116.2b / 702.37e / 708.8: the special action.
turnFaceUpSpec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
turnFaceUpSpec s registry = Spec.describe s "Turning face up" $ do
  -- CR 702.37e: the morph cost is REQUIRED. Ainok Tracker's is {4}{R}, so four
  -- Mountains left untapped after the {3} cast are one short and the action is
  -- not offered; five are enough and it is. THE DISCRIMINATOR for the
  -- payability conjunct in FaceDown.canTurnFaceUp -- drop it and the four-land
  -- board offers the action too.
  Spec.it s "CR 702.37e the morph cost is required before the action is offered" $ do
    mountain <- S.printingOf s registry "Mountain"
    ainok <- S.printingOf s registry "Ainok Tracker"
    let short = faceDownWith mountain ainok 7
        enough = faceDownWith mountain ainok 8
    case (short, enough) of
      (Just (shortGs, shortId), Just (enoughGs, enoughId)) -> do
        -- Both boards really do carry a face-down permanent, so the empty
        -- answer below is the COST failing and not the permanent missing.
        Spec.assertEqWith s "the short board has a face-down permanent" (fmap Object.facing (Game.lookupObject shortId shortGs)) (Just (Facing.faceDown FaceDownReason.Morphed))
        Spec.assertEqWith s "four untapped Mountains cannot pay {4}{R}" (FaceDown.turnableFaceUp S.alice shortGs) []
        Spec.assertEqWith s "five can" (FaceDown.turnableFaceUp S.alice enoughGs) [(enoughId, TurnUpProcedure.Morph)]
      _ -> Spec.assertFailure s "the morph cast did not reach the battlefield"

  -- CR 702.37e / 708.8, in both directions off ONE board: the permanent is the
  -- face-down 2/2 before the action and the printed 3/3 Dog Scout with first
  -- strike after it, and the morph cost really was spent.
  Spec.it s "CR 702.37e turning face up regains the printed characteristics" $ do
    mountain <- S.printingOf s registry "Mountain"
    ainok <- S.printingOf s registry "Ainok Tracker"
    case faceDownWith mountain ainok 8 of
      Nothing -> Spec.assertFailure s "the morph cast did not reach the battlefield"
      Just (before, permanent) -> do
        Spec.assertEqWith s "a 2/2 before" (S.powerToughnessOf permanent before) (Just (2, 2))
        Spec.assertEqWith s "no subtypes before" (Projection.subtypesOf permanent before) Set.empty
        Spec.assertEqWith s "three lands tapped before" (S.tappedCount S.alice before) 3
        let after = S.runPure S.identityAnswer before (FaceDown.turnFaceUp S.manaPerformer S.alice TurnUpProcedure.Morph permanent)
        Spec.assertEqWith s "CR 708.8 the printed 3/3 after" (S.powerToughnessOf permanent after) (Just (3, 3))
        Spec.assertEqWith s "CR 708.8 the printed name after" (Projection.namesOf permanent after) (Set.singleton (S.printingName ainok))
        Spec.assertEqWith s "CR 708.8 the printed subtypes after" (Projection.subtypesOf permanent after) (Set.fromList [Subtype.Dog, Subtype.Scout])
        Spec.assertBool s (Projection.hasKeyword Keyword.FirstStrike permanent after) "CR 708.8 first strike after"
        Spec.assertEqWith s "CR 110.5 face up after" (fmap Object.facing (Game.lookupObject permanent after)) (Just Facing.FaceUp)
        -- CR 702.37e: "pay that cost". Five more Mountains went down for the
        -- {4}{R}, on top of the three the morph cast spent.
        Spec.assertEqWith s "CR 702.37e eight lands tapped after" (S.tappedCount S.alice after) 8

  -- CR 702.37e's "a face-down permanent YOU control": the opponent is never
  -- offered the action, whatever they could pay.
  Spec.it s "CR 702.37e only the controller may take the action" $ do
    mountain <- S.printingOf s registry "Mountain"
    ainok <- S.printingOf s registry "Ainok Tracker"
    case faceDownWith mountain ainok 8 of
      Nothing -> Spec.assertFailure s "the morph cast did not reach the battlefield"
      Just (gs, permanent) -> do
        Spec.assertEqWith s "alice may" (FaceDown.turnableFaceUp S.alice gs) [(permanent, TurnUpProcedure.Morph)]
        Spec.assertEqWith s "bob may not" (FaceDown.turnableFaceUp S.bob gs) []

  -- CR 708.8's "any effects that have been applied to the face-down permanent
  -- still apply to the face-up permanent", read where it changes an outcome: two
  -- damage is lethal to the face-down 2/2 (CR 704.5g) and is not lethal to the
  -- 3/3 it turns into, and the damage is still marked either way.
  Spec.it s "CR 708.8 damage marked on the 2/2 carries onto the 3/3" $ do
    mountain <- S.printingOf s registry "Mountain"
    ainok <- S.printingOf s registry "Ainok Tracker"
    case faceDownWith mountain ainok 8 of
      Nothing -> Spec.assertFailure s "the morph cast did not reach the battlefield"
      Just (gs, permanent) -> do
        let damaged = S.markDamage permanent 2 gs
            -- The control: left face down, CR 704.5g buries it.
            leftDown = S.settleSba damaged
            turned = S.runPure S.identityAnswer damaged (FaceDown.turnFaceUp S.manaPerformer S.alice TurnUpProcedure.Morph permanent)
            settled = S.settleSba turned
        Spec.assertBool s (not (S.onBattlefield permanent leftDown)) "CR 704.5g two damage is lethal to the face-down 2/2"
        Spec.assertBool s (S.onBattlefield permanent settled) "CR 708.8 the 3/3 survives the same two damage"
        Spec.assertEqWith s "CR 708.8 and the damage is still marked" (S.damageOf permanent settled) (Just 2)

  -- THE PROVING TEST for CR 702.37b's "if its MEGAMORPH cost was paid", and for
  -- CR 702.37e's choice between two morph costs. Synthetic Twice-Veiled Adept
  -- prints Morph {1}{G} and Megamorph {4}{G}; one board, cast face down for {3},
  -- then turned up twice, differing only in the cost the player picks. Eight
  -- Forests pay {3} and either cost, so both are offered and the prompt is real.
  --
  -- The counter is read first in each leg: it is the behaviour. The 3/3 against
  -- 4/4 and the tapped count (five against eight) say which cost was paid.
  Spec.it s "CR 702.37b turning Synthetic Twice-Veiled Adept face up puts a +1/+1 counter on it only for its megamorph cost" $ do
    forest <- S.printingOf s registry "Forest"
    adept <- S.printingOf s registry "Synthetic Twice-Veiled Adept"
    let green n = Cost.MkCost (Just (ManaCost.MkManaCost [ManaSymbol.Generic n, ManaSymbol.OfType (ManaType.Colored Color.Green)])) []
        paying :: Cost.Cost Keyword.Keyword -> Prompt.Prompt r -> r
        paying want p = case p of
          Prompt.ChooseCost _ _ _ offered _ _ -> Maybe.fromMaybe (S.identityAnswer p) (Foldable.find ((== want) . CandidateCost.cost) offered)
          _ -> S.identityAnswer p
        turnedFor want before permanent = S.runPure (paying want) before (FaceDown.turnFaceUp S.manaPerformer S.alice TurnUpProcedure.Morph permanent)
    case faceDownWith forest adept 8 of
      Nothing -> Spec.assertFailure s "the morph cast did not reach the battlefield"
      Just (before, permanent) -> do
        let plain = turnedFor (green 1) before permanent
            mega = turnedFor (green 4) before permanent
        Spec.assertEqWith s "CR 702.37b no counter for the plain morph cost" (S.counterOf CounterKind.PlusOnePlusOne permanent plain) 0
        Spec.assertEqWith s "CR 702.37b one counter for the megamorph cost" (S.counterOf CounterKind.PlusOnePlusOne permanent mega) 1
        Spec.assertEqWith s "CR 708.8 the printed 3/3 for the plain morph cost" (S.powerToughnessOf permanent plain) (Just (3, 3))
        Spec.assertEqWith s "CR 122.1a a 4/4 for the megamorph cost" (S.powerToughnessOf permanent mega) (Just (4, 4))
        Spec.assertEqWith s "CR 702.37e {3} then {1}{G}" (S.tappedCount S.alice plain) 5
        Spec.assertEqWith s "CR 702.37e {3} then {4}{G}" (S.tappedCount S.alice mega) 8

-- CR 701.40a / 708.3: a permanent PUT onto the battlefield face down, which is
-- the other half of rule 708 from the morph cast above -- the object never
-- passes through the stack, so nothing in castSpec's route touches it.
manifestSpec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
manifestSpec s registry = Spec.describe s "Manifest" $ do
  -- THE PRICE PAIR as a gate, so the six is the rule's and not the fixture's:
  -- five lands left after the sorcery pay {4}{R} and not {5}{R}, so only the
  -- morph procedure is offered; six pay either. Everything else is held fixed.
  Spec.it s "CR 701.40b the mana cost is required before the manifest procedure is offered" $ do
    ainok <- S.printingOf s registry "Ainok Tracker"
    (short, shortEntered) <- manifestedBoard s registry ainok 5
    (enough, enoughEntered) <- manifestedBoard s registry ainok 6
    case (shortEntered, enoughEntered) of
      (Just shortId, Just enoughId) -> do
        Spec.assertEqWith s "five lands buy the morph procedure alone" (FaceDown.turnableFaceUp S.alice short) [(shortId, TurnUpProcedure.Morph)]
        Spec.assertEqWith s "six buy both" (FaceDown.turnableFaceUp S.alice enough) [(enoughId, TurnUpProcedure.Morph), (enoughId, TurnUpProcedure.Manifest)]
      _ -> Spec.assertFailure s "the manifest did not reach the battlefield"

  -- THE REASON GUARD, which is the whole of what CR 701.40a's "that permanent is
  -- a MANIFESTED permanent" buys: the same card, face down on the battlefield for
  -- the same cost, offered only CR 702.37e's procedure because it got there by
  -- CR 702.37c's cast instead. Nine Mountains leave six untapped after the {3},
  -- which is exactly what {5}{R} would need -- so the manifest procedure is
  -- withheld for the REASON and demonstrably not for the money.
  Spec.it s "CR 702.37c a morph-cast creature is not offered the manifest procedure" $ do
    mountain <- S.printingOf s registry "Mountain"
    ainok <- S.printingOf s registry "Ainok Tracker"
    case faceDownWith mountain ainok 9 of
      Nothing -> Spec.assertFailure s "the morph cast did not reach the battlefield"
      Just (gs, permanent) -> do
        Spec.assertEqWith s "CR 702.37c it is face down, morphed" (fmap Object.facing (Game.lookupObject permanent gs)) (Just (Facing.faceDown FaceDownReason.Morphed))
        Spec.assertEqWith s "six lands are untapped, enough for {5}{R}" (S.tappedCount S.alice gs) 3
        Spec.assertEqWith s "CR 701.40b only the morph procedure is offered" (FaceDown.turnableFaceUp S.alice gs) [(permanent, TurnUpProcedure.Morph)]

  -- CR 701.40b asks about "the CARD representing that permanent", and Soul
  -- Summons' ruling says how: "revealing that it's a creature card (ignoring any
  -- copy effects or type-changing effects that might be applying to it) and
  -- paying its mana cost". Metamorphic Alteration makes the face-down permanent a
  -- copy of Grizzly Bears (CR 708.10), a creature card at {1}{G}; the card
  -- underneath is still what decides.
  --
  -- Lightning Bolt underneath, two Forests to pay the Bears' {1}{G}: the card is
  -- an instant, so the procedure is closed (CR 701.40b's parenthetical).
  Spec.it s "CR 701.40b a manifested instant under a copy of a creature is not offered the manifest procedure" $ do
    bolt <- S.printingOf s registry "Lightning Bolt"
    forest <- S.printingOf s registry "Forest"
    (gs, entered) <- alteredManifest s registry bolt forest 2
    case entered of
      Nothing -> Spec.assertFailure s "the manifest did not reach the battlefield"
      Just permanent -> do
        Spec.assertEqWith s "CR 701.40b no procedure is offered" (FaceDown.turnableFaceUp S.alice gs) []
        Spec.assertEqWith s "CR 708.10 the permanent carries the Bears' copiable values" (fmap PC.names (Game.copyStampOf =<< Game.lookupLayerOne permanent gs)) (Just (Set.singleton (CardName.MkCardName (Text.pack "Grizzly Bears"))))

  -- The same board with Ainok Tracker underneath and six Mountains: the card's
  -- {5}{R} is the price, which they pay, where the Bears' {1}{G} is one they
  -- cannot. CR 707.3's Wandering Ones example is why no morph procedure is
  -- offered beside it: the copy has no morph.
  Spec.it s "CR 701.40b a manifested creature under a copy is priced at its own card's mana cost" $ do
    ainok <- S.printingOf s registry "Ainok Tracker"
    mountain <- S.printingOf s registry "Mountain"
    (gs, entered) <- alteredManifest s registry ainok mountain 6
    case entered of
      Nothing -> Spec.assertFailure s "the manifest did not reach the battlefield"
      Just permanent -> Spec.assertEqWith s "CR 701.40b the manifest procedure is offered for {5}{R}" (FaceDown.turnableFaceUp S.alice gs) [(permanent, TurnUpProcedure.Manifest)]

-- alice manifests `top` off her library with Soul Summons, off two Plains and
-- `mountains` Mountains, returned as (the board with the manifested permanent on
-- it, that permanent). Resolved through Stack.resolveTop rather than the priority
-- loop, which is the narrowest path that reaches CR 701.40a and leaves the tapped
-- count answering for the sorcery alone.
--
-- The Piker under `top` keeps CR 104.3c off the board and leaves the library
-- non-empty, summonsBoard's reason.
--
-- The two Plains are the sorcery's own {1}{W} and are counted against it: the
-- board has `extra` + 2 lands and the cast takes two, so what is left for a
-- turn-face-up procedure is `extra` lands of the second colour either way the
-- auto-tapper spends the generic.
manifestedBoard :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> Printing.Printing -> Int -> m (GameState.GameState, Maybe ObjectId.ObjectId)
manifestedBoard s registry top extra = do
  mountain <- S.printingOf s registry "Mountain"
  manifestedWith s registry mountain top extra

-- manifestedBoard with the second colour named, for a manifested card whose own
-- costs are not red.
manifestedWith :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> Printing.Printing -> Printing.Printing -> Int -> m (GameState.GameState, Maybe ObjectId.ObjectId)
manifestedWith s registry land top extra = do
  summons <- S.printingOf s registry "Soul Summons"
  plains <- S.printingOf s registry "Plains"
  piker <- S.printingOf s registry "Goblin Piker"
  let (g1, summonsId) = S.handOne summons (S.landsFor land S.alice extra (S.landsInPlay plains 2))
      (_, g2) = S.addLibraryCard piker S.alice g1
      (_, before) = S.addLibraryCard top S.alice g2
      after = S.runPure S.identityAnswer before (S.cast S.alice summonsId >> Stack.resolveTop)
  pure (after, enteredOne before after)

-- manifestedWith's permanent made a copy of alice's Grizzly Bears by Metamorphic
-- Alteration, cast off two Islands at it while the Bears are the other creature
-- it could enchant. `n` untapped lands of `land` are added only after, so the
-- Aura's payment cannot spend them.
alteredManifest :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> Printing.Printing -> Printing.Printing -> Int -> m (GameState.GameState, Maybe ObjectId.ObjectId)
alteredManifest s registry top land n = do
  island <- S.printingOf s registry "Island"
  bears <- S.printingOf s registry "Grizzly Bears"
  alteration <- S.printingOf s registry "Metamorphic Alteration"
  (manifested, entered) <- manifestedWith s registry island top 0
  let (bearsId, g1) = S.addPermanent bears S.alice (S.landsFor island S.alice 2 manifested)
      (g2, auraId) = S.handOne alteration g1
      answer :: Prompt.Prompt r -> r
      answer p = case p of
        Prompt.ChooseTargets _ _ _ sets -> fmap (Set.filter ((==) entered . Recipient.objectOf) . snd) sets
        Prompt.ChoosePermanent _ _ _ candidates _ _ -> if Foldable.elem bearsId candidates then bearsId else NonEmpty.head candidates
        _ -> S.identityAnswer p
      resolved = S.runPure answer g2 (S.cast S.alice auraId >> Stack.resolveTop)
  pure (S.landsFor land S.alice n resolved, entered)

-- A resolved face-down permanent of a morph printing on a board of `n` lands,
-- three of which CR 702.37a's {3} has tapped. Nothing if the cast did not land.
faceDownWith :: Printing.Printing -> Printing.Printing -> Int -> Maybe (GameState.GameState, ObjectId.ObjectId)
faceDownWith land morph n =
  let (gs, oid) = morphBoard land morph n
      (after, entered) = castAndResolve morph (Facing.faceDown FaceDownReason.Morphed) gs oid
   in fmap (\permanent -> (after, permanent)) entered

-- Aim every target slot at `oid`. The boards below offer TWO creatures alice
-- controls, so the aim is a real choice and not a short-circuit.
aimedAt :: ObjectId.ObjectId -> Prompt.Prompt r -> r
aimedAt oid p = case p of
  Prompt.ChooseTargets _ _ _ sets -> S.preferring ((==) (Just oid) . Recipient.objectOf) sets
  _ -> S.identityAnswer p

-- One card from `pid`'s library onto the battlefield FACE DOWN under their own
-- control, through the EntryRiders.faceDown door putOntoBattlefield above takes
-- -- parameterized by the player, which that one is not. Settled rather than run
-- through the priority loop: CR 708.3 silences an enters trigger on a permanent
-- that entered face down, so there is nothing on the stack to resolve.
--
-- Nothing if the move did not land.
enterFaceDown :: Printing.Printing -> PlayerId.PlayerId -> GameState.GameState -> (GameState.GameState, Maybe ObjectId.ObjectId)
enterFaceDown printing pid gs =
  let (oid, g1) = S.addLibraryCard printing pid gs
      riders = EntryRiders.defaultValue {EntryRiders.faceDown = Just (FaceDownState.defaultFor FaceDownReason.Manifested)}
      (entered, moved) = Engine.runGamePure S.identityAnswer g1 (Event.changeZoneEntering Settle.none oid Zone.Battlefield LibraryPosition.defaultValue riders (Just pid))
   in (S.settleSba moved, Maybe.listToMaybe (Foldable.toList entered))

-- THE BOARD Primal Whisperer's count is read on, returned as (the board, the
-- Whisperer, Break Open in alice's hand, bob's face-down Ainok Tracker).
--
-- `faceDowns` says whether the three face-down permanents are placed. The two
-- boards it builds differ in that and in nothing else, which is what makes the
-- printed 2/2 case below a control rather than a second fixture.
--
-- Three face-down creatures, ONE under alice and TWO under bob, because the
-- card's scope is the whole battlefield: with them all on one side "on the
-- battlefield" and "you control" would agree, and Mutagen Connoisseur's
-- neighbouring JSON -- the payload this card's static ability is spelled after --
-- writes the HeldBy Controller You conjunct this one must not have.
--
-- Two face-up creatures beside them, the Whisperer itself and bob's Hill Giant,
-- because a filter that dropped the IsFaceDown conjunct would count every
-- creature instead. A board of only face-down creatures is this group's vacuity
-- trap: the two readings answer the same number.
--
-- Every misreading lands on a different power, and none coincides with 8: 3
-- face-down creatures doubled onto the printed 2 is 8, HeldBy Controller You answers
-- 4, HeldBy Controller Opponent 6, a dropped IsFaceDown conjunct 12 (five creatures),
-- and a single Count where the card prints Plus 5.
--
-- Thragtusk, Ainok Tracker and Goblin Piker go face down, and none of the three
-- is also on the board face up. CR 708.2a leaves a face-down permanent a 2/2 with
-- no name, so which card is underneath changes no count here and every case names
-- its permanent by id rather than by name.
--
-- Two Mountains, which is Break Open's {1}{R} exactly, and a Goblin Piker left in
-- each library so CR 104.3c has nothing to fire on.
whispererBoard :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> Bool -> m (GameState.GameState, ObjectId.ObjectId, ObjectId.ObjectId, Maybe ObjectId.ObjectId)
whispererBoard s registry faceDowns = do
  whisperer <- S.printingOf s registry "Primal Whisperer"
  breakOpen <- S.printingOf s registry "Break Open"
  mountain <- S.printingOf s registry "Mountain"
  giant <- S.printingOf s registry "Hill Giant"
  thragtusk <- S.printingOf s registry "Thragtusk"
  tracker <- S.printingOf s registry "Ainok Tracker"
  piker <- S.printingOf s registry "Goblin Piker"
  let (g1, spell) = S.handOne breakOpen (S.landsInPlay mountain 2)
      (mine, g2) = S.addPermanent whisperer S.alice g1
      (_, g3) = S.addPermanent giant S.bob g2
      (_, g4) = S.addLibraryCard piker S.alice g3
      (_, g5) = S.addLibraryCard piker S.bob g4
  if faceDowns
    then
      let (g6, _) = enterFaceDown thragtusk S.alice g5
          (g7, theirs) = enterFaceDown tracker S.bob g6
          (g8, _) = enterFaceDown piker S.bob g7
       in pure (g8, mine, spell, theirs)
    else pure (g5, mine, spell, Nothing)

-- CR 110.5 under a Quantity.Count: the same atom Break Open puts in a target
-- slot, asked of every permanent on the battlefield at once.
--
-- Primal Whisperer {4}{G} Creature -- Elf Soldier 2/2 (LGN), "This creature gets
-- +2/+2 for each face-down creature on the battlefield. / Morph {3}{G}" (name,
-- cost, type line, P/T and Oracle text checked against api.scryfall.com,
-- 2026-08-27). Transcribed whole: the morph is Pine Walker's shape and is not
-- what this group reads, but leaving it off would make parun's card stricter than
-- printed.
--
-- The pump is CR 613.4c layer 7c -- an ordinary ModifyPowerToughness on a printed
-- 2/2, NOT a characteristic-defining ability, so no Star box and no layer 7a.
--
-- The +2/+2 is Plus of two identical Counts: Parun.Types.Quantity has no
-- multiplicative arm by design, and Abomination of Llanowar already writes a Plus
-- of two Counts.
--
-- The HasCardType Creature conjunct beside IsFaceDown is transcription, not
-- discrimination: CR 708.2a makes every face-down permanent a creature, so no
-- board can separate the two readings. It is written because the card prints
-- "face-down creature".
--
-- Every case reads the Whisperer's PROJECTED power and toughness, which is what
-- CR 613.4c produces and what combat and CR 704.5f/704.5g go on to use.
primalWhispererSpec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
primalWhispererSpec s registry = Spec.describe s "Counting face-down creatures (CR 110.5)" $ do
  -- THE CONTROL, and the pair's other half: the same board with the three
  -- face-down permanents left out. The count is zero, so CR 613.4c's modifier is
  -- +0/+0 and the Whisperer is its printed 2/2 -- and the two face-up creatures
  -- are still there, which is what makes this the falsifier for a filter that
  -- counted creatures instead of face-down ones.
  Spec.it s "CR 613.4c with no face-down creature the Whisperer is its printed 2/2" $ do
    (board, mine, _, _) <- whispererBoard s registry False
    Spec.assertEqWith s "CR 613.4c the Whisperer counts none and stays 2/2" (S.powerToughnessOf mine board) (Just (2, 2))
    Spec.assertEqWith s "CR 110.5b and it is itself face up, as it entered" (fmap Object.facing (Game.lookupObject mine board)) (Just Facing.FaceUp)

  -- THE POSITIVE. Three face-down creatures across both battlefields, two face-up
  -- creatures beside them, and 8 is a power none of the misreadings the board
  -- comment above enumerates can land on.
  Spec.it s "CR 110.5 the Whisperer counts every face-down creature on the battlefield" $ do
    (board, mine, _, theirs) <- whispererBoard s registry True
    case theirs of
      Just victim -> do
        -- THE GAMEPLAY ASSERTION, first so no precondition can absorb a mutation.
        Spec.assertEqWith s "CR 613.4c the printed 2/2 plus +2/+2 for each of the three" (S.powerToughnessOf mine board) (Just (8, 8))
        Spec.assertEqWith s "CR 701.40a bob's Ainok Tracker is face down" (fmap Object.facing (Game.lookupObject victim board)) (Just (Facing.faceDown FaceDownReason.Manifested))
        Spec.assertEqWith s "CR 708.2a and it is a creature, which is why it counts" (Projection.cardTypesOf victim board) (Set.singleton CardType.Creature)
      Nothing -> Spec.assertFailure s "the face-down permanents did not reach the battlefield"

-- CR 702.168 disguise: rule 702.37's twin, and the one place rule 708.2's "no
-- characteristics other than those LISTED" has a keyword in the list.
--
-- Defenestrated Phantom is the card, {4}{W}{W} Creature -- Spirit 4/3, "Flying /
-- Disguise {4}{W}", transcribed whole. Chosen as the pool's plainest disguise
-- creature: MKM's others carry investigate, a trigger of their own (Basilica
-- Stalker's combat damage clause) or something that happens as they are turned
-- face up -- Bubble Smuggler's CR 614.1e counter clause, at the end of this
-- group, is one -- any of which would put a second observable event beside the
-- one these cases read. Its
-- printed values differ from CR 702.168b's listing on every axis the rule names
-- -- 4/3 against the 2/2, a Spirit against no subtypes, flying against ward {2},
-- a name against none, and a mana value of 6 against CR 202.3a's 0.
--
-- AINOK TRACKER IS THE PAIR, not a second fixture: the two cards differ in the
-- keyword and in nothing else that these cases read. Both are creature cards cast
-- face down for CR 702.37a's and CR 702.168a's shared {3}, both become 2/2s, and
-- only one of them lists ward {2}. Every case below that asserts something about
-- disguise asserts the same thing about morph on the same board.
disguiseSpec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
disguiseSpec s registry =
  let disguised = Facing.FaceDown FaceDownState.MkFaceDownState {FaceDownState.reason = FaceDownReason.Disguised, FaceDownState.listed = FaceDownCharacteristics.disguisedValue, FaceDownState.turnsUpBefore = Set.empty}
      morphed = Facing.faceDown FaceDownReason.Morphed
      -- CR 702.21a's ward {2}, written as the trigger's cost is written, so the
      -- assertion reads the listing rather than restating it.
      ward2 = Keyword.Ward (Ward.MkWard (NonEmpty.singleton (Cost.MkCost (Just (ManaCost.MkManaCost [ManaSymbol.Generic 2])) [])) Nothing)
   in Spec.describe s "Disguise" $ do
        -- CR 702.168a prices the disguise cast at {3} exactly as CR 702.37a prices
        -- the morph one, and CR 118.9's alternative replaces the mana cost -- so
        -- three Plains buy the face-down cast and not the {4}{W}{W} one.
        Spec.it s "CR 702.168a a disguise cast is offered for {3} where the printed cost is not" $ do
          plains <- S.printingOf s registry "Plains"
          phantom <- S.printingOf s registry phantomName
          let (gs, oid) = morphBoard plains phantom 3
              offered = Action.legalActions S.alice gs
              name = S.printingName phantom
          Spec.assertBool s (Foldable.elem (Action.Type.Cast oid name disguised) offered) "the disguise cast is offered"
          Spec.assertBool s (Foldable.notElem (Action.Type.Cast oid name Facing.FaceUp) offered) "the {4}{W}{W} cast is not"
          -- CR 702.168b's facing is the one the action carries, listing and all: a
          -- morph proposal of the same card would be a different action, and CR
          -- 708.2 makes it a different object.
          Spec.assertBool s (Foldable.notElem (Action.Type.Cast oid name morphed) offered) "and no morph cast is, the card having no morph ability"

        -- THE PAIR's other half, on the same fixture: Ainok Tracker offers the
        -- morph facing and never the disguise one, so the two proposals are told
        -- apart by the keyword rather than by the board.
        Spec.it s "CR 702.37c a morph card offers the morph facing and not the disguise one" $ do
          plains <- S.printingOf s registry "Plains"
          ainok <- S.printingOf s registry ainokName
          let (gs, oid) = morphBoard plains ainok 3
              offered = Action.legalActions S.alice gs
              name = S.printingName ainok
          Spec.assertBool s (Foldable.elem (Action.Type.Cast oid name morphed) offered) "the morph cast is offered"
          Spec.assertBool s (Foldable.notElem (Action.Type.Cast oid name disguised) offered) "and no disguise cast is"

        -- THE PROVING TEST for the listing. Every axis rule 702.168b names, read
        -- off the permanent the disguise cast produced -- including the one that
        -- makes this rule different from rule 702.37c, the ward {2} that survives
        -- CR 708.2a's "no text".
        Spec.it s "CR 702.168b a disguise cast becomes a 2/2 with ward {2}, no name and no subtypes" $ do
          plains <- S.printingOf s registry "Plains"
          phantom <- S.printingOf s registry phantomName
          let (gs, oid) = morphBoard plains phantom 3
              (after, entered) = castAndResolve phantom disguised gs oid
          case entered of
            Nothing -> Spec.assertFailure s "the disguise cast did not reach the battlefield"
            Just permanent -> do
              Spec.assertBool s (Projection.hasKeyword ward2 permanent after) "CR 702.168b ward {2}, which CR 708.2 leaves standing because the rule listed it"
              Spec.assertEqWith s "CR 702.168b a 2/2, not the printed 4/3" (S.powerToughnessOf permanent after) (Just (2, 2))
              Spec.assertEqWith s "CR 702.168b no name" (Projection.namesOf permanent after) noNames
              Spec.assertEqWith s "CR 702.168b no subtypes, not Spirit" (Projection.subtypesOf permanent after) Set.empty
              Spec.assertBool s (not (Projection.hasKeyword Keyword.Flying permanent after)) "CR 708.2 no flying: the printed keyword is not on the list"
              Spec.assertEqWith s "CR 708.6 it is face down, disguised, with the listing on it" (fmap Object.facing (Game.lookupObject permanent after)) (Just disguised)
          Spec.assertEqWith s "CR 702.168a three mana paid, not six" (S.tappedCount S.alice after) 3

        -- THE PAIR: the same cast of a morph card, whose rule lists nothing (CR
        -- 702.37c), so the 2/2 has no ward. Without this the ward assertion above
        -- could be passing because every face-down permanent had one.
        Spec.it s "CR 702.37c a morph cast becomes a 2/2 with NO ward" $ do
          plains <- S.printingOf s registry "Plains"
          ainok <- S.printingOf s registry ainokName
          let (gs, oid) = morphBoard plains ainok 3
              (after, entered) = castAndResolve ainok morphed gs oid
          case entered of
            Nothing -> Spec.assertFailure s "the morph cast did not reach the battlefield"
            Just permanent -> do
              Spec.assertBool s (not (Projection.hasKeyword ward2 permanent after)) "CR 702.37c the morph listing names no keyword"
              Spec.assertEqWith s "and it is the same 2/2" (S.powerToughnessOf permanent after) (Just (2, 2))

        -- CR 702.168d: the special action, at the disguise cost and at no other.
        -- Eight Plains -- three for the cast, five for {4}{W} -- and the whole
        -- board is tapped by the end, which is what tells rule 702.168d's price
        -- from CR 702.37e's and from CR 701.40b's {4}{W}{W}.
        Spec.it s "CR 702.168d the disguise procedure turns it face up for {4}{W}" $ do
          plains <- S.printingOf s registry "Plains"
          phantom <- S.printingOf s registry phantomName
          let (gs, oid) = morphBoard plains phantom 8
              (down, entered) = castAndResolve phantom disguised gs oid
          case entered of
            Nothing -> Spec.assertFailure s "the disguise cast did not reach the battlefield"
            Just permanent -> do
              -- ONE procedure and not three: CR 702.37e's asks for a morph ability
              -- this card has not got, and CR 701.40b's asks about the allower.
              Spec.assertEqWith s "CR 702.168d only the disguise procedure is open" (FaceDown.turnableFaceUp S.alice down) [(permanent, TurnUpProcedure.Disguise)]
              let up = S.runPure S.identityAnswer down (FaceDown.turnFaceUp S.manaPerformer S.alice TurnUpProcedure.Disguise permanent)
              Spec.assertEqWith s "CR 702.168d it regains its normal characteristics: the printed 4/3" (S.powerToughnessOf permanent up) (Just (4, 3))
              -- THE PAIR for Bubble Smuggler's case at the end of this group: the
              -- same procedure on a disguise card whose text has no CR 614.1e
              -- clause puts nothing on it, so the four counters there are the
              -- card's own text rather than something the road up does.
              Spec.assertEqWith s "CR 614.1e nothing to replace the turning-over, so no counter" (S.counterOf CounterKind.PlusOnePlusOne permanent up) 0
              Spec.assertBool s (Projection.hasKeyword Keyword.Flying permanent up) "CR 702.168d and its flying"
              Spec.assertBool s (not (Projection.hasKeyword ward2 permanent up)) "CR 702.168d the disguise effect ended, so the listed ward is gone"
              Spec.assertEqWith s "CR 110.5 it is face up" (fmap Object.facing (Game.lookupObject permanent up)) (Just Facing.FaceUp)
              Spec.assertEqWith s "CR 702.168d five more mana paid, eight in all" (S.tappedCount S.alice up) 8

        -- THE PROVING TEST for a card's every disguise cost. Synthetic
        -- Twice-Masked Envoy prints Disguise {1}{W} and Disguise {1}{U}; cast
        -- face down off three Forests, then a Forest and a Plains, or a Forest
        -- and an Island, arrive, so each board pays exactly one of the two.
        Spec.it s "CR 702.168d a card printing disguise twice turns face up for either cost" $ do
          forest <- S.printingOf s registry "Forest"
          plains <- S.printingOf s registry "Plains"
          island <- S.printingOf s registry "Island"
          envoy <- S.printingOf s registry "Synthetic Twice-Masked Envoy"
          let (gs, oid) = morphBoard forest envoy 3
              (cast, entered) = castAndResolve envoy disguised gs oid
              withLand land = snd (S.addPermanent forest S.alice (snd (S.addPermanent land S.alice cast)))
          case entered of
            Nothing -> Spec.assertFailure s "the disguise cast did not reach the battlefield"
            Just permanent -> do
              let upWith land = S.runPure S.identityAnswer (withLand land) (FaceDown.turnFaceUp S.manaPerformer S.alice TurnUpProcedure.Disguise permanent)
                  white = upWith plains
                  blue = upWith island
              Spec.assertEqWith s "CR 702.168d a Plains turns it face up for {1}{W}" (fmap Object.facing (Game.lookupObject permanent white)) (Just Facing.FaceUp)
              Spec.assertEqWith s "CR 702.168d an Island turns it face up for {1}{U}" (fmap Object.facing (Game.lookupObject permanent blue)) (Just Facing.FaceUp)
              Spec.assertEqWith s "CR 702.168d the printed 4/3" (S.powerToughnessOf permanent white) (Just (4, 3))
              Spec.assertEqWith s "{3} then {1}{W}" (S.tappedCount S.alice white) 5
              Spec.assertEqWith s "{3} then {1}{U}" (S.tappedCount S.alice blue) 5

        -- The negative on the same axis, differing in ONE Plains: seven buy the
        -- {3} cast and leave four, which is one short of {4}{W}, so the action is
        -- not offered at all. A cheaper price would put it back on the menu.
        Spec.it s "CR 702.168d four mana left is one short of the disguise cost" $ do
          plains <- S.printingOf s registry "Plains"
          phantom <- S.printingOf s registry phantomName
          let (gs, oid) = morphBoard plains phantom 7
              (down, entered) = castAndResolve phantom disguised gs oid
          case entered of
            Nothing -> Spec.assertFailure s "the disguise cast did not reach the battlefield"
            Just permanent -> do
              Spec.assertBool s (maybe False (Facing.isFaceDown . Object.facing) (Game.lookupObject permanent down)) "the permanent really is face down"
              Spec.assertEqWith s "CR 702.168d no procedure is affordable" (FaceDown.turnableFaceUp S.alice down) []

        -- THE PAIR: a morph card offers CR 702.37e's procedure and never CR
        -- 702.168d's, so the two special actions are told apart by the card's
        -- keyword rather than by the facing. Mountains rather than Plains, and
        -- that is the Tracker's {4}{R} rather than anything about the rule: eight
        -- of them pay the {3} cast and the morph cost, as eight Plains pay the {3}
        -- cast and the Phantom's {4}{W} above.
        Spec.it s "CR 702.37e a morph card offers the morph procedure and not the disguise one" $ do
          mountain <- S.printingOf s registry "Mountain"
          ainok <- S.printingOf s registry ainokName
          let (gs, oid) = morphBoard mountain ainok 8
              (down, entered) = castAndResolve ainok morphed gs oid
          case entered of
            Nothing -> Spec.assertFailure s "the morph cast did not reach the battlefield"
            Just permanent ->
              Spec.assertEqWith s "CR 702.37e the morph procedure alone" (FaceDown.turnableFaceUp S.alice down) [(permanent, TurnUpProcedure.Morph)]

        -- THE PAIR, and the case that makes the one above and
        -- data/scenarios/face-down/cr-702-21a-paying-the-listed-ward-cost-leaves-the-spell-to.json
        -- about the LISTING rather than about the board: the same three seats, the same Giant Growth, the
        -- same {3} face-down cast, with a morph card underneath. Rule 702.37c
        -- lists no ward, so nothing triggers and the Growth resolves off bob's one
        -- Forest.
        Spec.it s "CR 702.37c a morph cast has no ward, so the same spell resolves untouched" $ do
          board <- wardedBoard s registry ainokName morphed
          case board of
            Nothing -> Spec.assertFailure s "the morph cast did not reach the battlefield"
            Just (permanent, onStack) -> do
              Spec.assertEqWith s "only the Growth is on the stack" (Foldable.length (TurnRegisters.stack (GameState.turn onStack))) 1
              let after = S.runPure S.identityAnswer onStack (Stack.resolveTop >> Engine.settleForPriority)
              Spec.assertEqWith s "CR 702.37c the Growth resolved with nothing to counter it" (S.powerToughnessOf permanent after) (Just (5, 5))
              Spec.assertEqWith s "and bob spent only the Growth's Forest" (S.tappedCount S.bob after) 1

        -- THE PROVING TEST for a CARD-AUTHORED CR 614.1e counter clause; see #987.
        -- Bubble Smuggler is the card: {1}{U} Creature -- Octopus Fish 2/1,
        -- "Disguise {5}{U}" and "As this creature is turned face up, put four
        -- +1/+1 counters on it", transcribed whole.
        --
        -- Its road up is CR 702.168d's DISGUISE procedure, which is the point.
        -- Until #987 the engine gated every WithCounters turn-up rewrite on CR
        -- 702.37b's "if its megamorph cost was paid" -- a condition this card does
        -- not have -- so these four counters would have been refused. The
        -- condition now rides megamorph's own row (TurnUpR.requiring).
        --
        -- FOUR AND NOT ONE is what says the count is card data rather than
        -- megamorph's hard-coded 1, and the P/T separates three readings: the
        -- face-down 2/2, the printed 2/1, and the 6/5 the four counters make.
        --
        -- Nine Islands: {3} for the face-down cast (CR 702.168a) and {5}{U} for
        -- the disguise cost (CR 702.168d).
        Spec.it s "CR 614.1e Bubble Smuggler's own clause puts four +1/+1 counters on it as the disguise procedure turns it face up" $ do
          island <- S.printingOf s registry "Island"
          smuggler <- S.printingOf s registry smugglerName
          let (gs, oid) = morphBoard island smuggler 9
              (down, entered) = castAndResolve smuggler disguised gs oid
          case entered of
            Nothing -> Spec.assertFailure s "the disguise cast did not reach the battlefield"
            Just permanent -> do
              let up = S.runPure S.identityAnswer down (FaceDown.turnFaceUp S.manaPerformer S.alice TurnUpProcedure.Disguise permanent)
              -- THE BEHAVIOUR, ahead of every control below.
              Spec.assertEqWith s "CR 614.1e four +1/+1 counters, the card's own count and not megamorph's one" (S.counterOf CounterKind.PlusOnePlusOne permanent up) 4
              Spec.assertEqWith s "CR 614.1e a 6/5: the printed 2/1 under four counters, neither the 2/2 nor the 2/1" (S.powerToughnessOf permanent up) (Just (6, 5))
              -- The controls: it really was face down with no counters on it, and
              -- the road up really was the disguise one at its own price.
              Spec.assertEqWith s "no counter before it turned over" (S.counterOf CounterKind.PlusOnePlusOne permanent down) 0
              Spec.assertEqWith s "CR 702.168b it was the face-down 2/2" (S.powerToughnessOf permanent down) (Just (2, 2))
              Spec.assertEqWith s "CR 702.168d only the disguise procedure was open" (FaceDown.turnableFaceUp S.alice down) [(permanent, TurnUpProcedure.Disguise)]
              Spec.assertEqWith s "CR 110.5 and it is face up" (fmap Object.facing (Game.lookupObject permanent up)) (Just Facing.FaceUp)
              Spec.assertEqWith s "CR 702.168a/702.168d three for the cast and six for {5}{U}, nine in all" (S.tappedCount S.alice up) 9

-- The card whose face-down listing carries CR 702.168b's ward {2}.
phantomName :: String
phantomName = "Defenestrated Phantom"

-- The pool's one card writing CR 614.1e's counter clause in its own text; see #987.
smugglerName :: String
smugglerName = "Bubble Smuggler"

-- Its pair: the morph card whose rule lists nothing (CR 702.37c).
ainokName :: String
ainokName = "Ainok Tracker"

-- THREE SEATS and one face-down permanent, with bob holding the removal: alice
-- casts the named card face down for {3} off three Plains, and bob's Giant Growth
-- is cast at it off three Forests -- one for the Growth and two for the ward cost,
-- so a spell that survives did so because nothing triggered rather than because
-- bob could not have paid.
--
-- The face-down permanent is the board's only creature, so identityAnswer's target
-- choice is the only choice there is: nothing here searches for a target that
-- makes an assertion pass.
wardedBoard ::
  (Stack.HasCallStack, Monad m) =>
  Spec.Spec m n ->
  Registry.Registry m ->
  String ->
  Facing.Facing ->
  m (Maybe (ObjectId.ObjectId, GameState.GameState))
wardedBoard s registry name facing = do
  plains <- S.printingOf s registry "Plains"
  forest <- S.printingOf s registry "Forest"
  subject <- S.printingOf s registry name
  growth <- S.printingOf s registry "Giant Growth"
  let lands = S.landsFor forest S.bob 3 (S.landsFor plains S.alice 3 S.threePlayerGame)
      (card, withCard) = S.addHandCard subject S.alice lands
      (growthId, withGrowth) = S.addHandCard growth S.bob withCard
      ready =
        withGrowth
          { GameState.turn =
              (GameState.turn withGrowth)
                { TurnRegisters.phase = Phase.PrecombatMain,
                  TurnRegisters.activePlayer = S.alice,
                  TurnRegisters.priority = Just S.alice
                }
          }
      (down, entered) = castAndResolve subject facing ready card
  pure (fmap (\permanent -> (permanent, S.runPure S.identityAnswer (S.runPure S.identityAnswer down (S.cast S.bob growthId)) Engine.settleForPriority)) entered)

-- CR 708.9: Synthetic Unmasking Witness, "Whenever a face-down permanent is
-- revealed as it leaves the battlefield, draw a card". alice's library count is
-- the observable: nothing else on unmaskBoard draws.
unmaskingSpec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
unmaskingSpec s registry = Spec.describe s "Revealed as it leaves (CR 708.9)" $ do
  -- CR 708.9's third sentence and CR 800.4a: bob concedes a three-player game,
  -- so his permanents leave the game rather than the battlefield's zone. The
  -- negative leg is the same board with the same Forest face up.
  Spec.it s "CR 708.9 the Witness draws when a face-down permanent's owner leaves the game" $ do
    faceDownBoard <- departureBoard s registry True
    faceUpBoard <- departureBoard s registry False
    let concede board = S.runPure S.identityAnswer board (Departure.leaveGame Departure.Type.Conceded S.bob >> Engine.priorityLoop)
        left = concede faceDownBoard
        control = concede faceUpBoard
    Spec.assertEqWith s "CR 708.9 the Witness drew one card" (libraryCount faceDownBoard - libraryCount left) 1
    Spec.assertEqWith s "a face-up Forest leaving with bob draws nothing" (libraryCount faceUpBoard - libraryCount control) 0
    Spec.assertEqWith s "CR 708.9 bob, the owner, revealed it" (departureReveals left) [S.bob]

  -- CR 708.9's last sentence: at the end of each game every face-down permanent
  -- is revealed, whoever owns it. bob concedes with alice's face-down Ainok
  -- Tracker on the battlefield; on two seats that ends the game, on three it
  -- does not, and the legs differ in nothing else that reaches the Tracker.
  Spec.it s "CR 708.9 the end of the game reveals every face-down permanent" $ do
    tracker <- S.printingOf s registry "Ainok Tracker"
    let downOn seats =
          let (oid, placed) = S.addPermanent tracker S.alice (Setup.emptyGame seats)
           in (oid, placed {GameState.objects = Map.adjust (\o -> o {Object.facing = Facing.faceDown FaceDownReason.Morphed}) oid (GameState.objects placed)})
        concede board = S.runPure S.identityAnswer board (Departure.leaveGame Departure.Type.Conceded S.bob)
        reveals board = do
          GameEvent.Revealed r <- S.eventsOf board
          pure (Revealed.player r, Revealed.card r)
        (ended, endedBoard) = downOn S.bothPlayers
        (_, goesOn) = downOn S.threePlayers
    Spec.assertEqWith s "CR 708.9 the game ending reveals alice's face-down Tracker" (reveals (concede endedBoard)) [(S.alice, ended)]
    Spec.assertEqWith s "a game that goes on reveals nothing of hers" (reveals (concede goesOn)) []
    Spec.assertBool s (Maybe.isJust (GameState.result (concede endedBoard))) "setup: bob conceding ended the two-player game"

  -- CR 708.9's third sentence: a face-down SPELL owned by a departing player is
  -- revealed too. alice casts Ainok Tracker face down in a three-player game and
  -- concedes with it on the stack; the negative leg casts it face up.
  Spec.it s "CR 708.9 a face-down spell is revealed when its owner leaves the game" $ do
    (faceDown, spell) <- spellBoard s registry (Facing.faceDown FaceDownReason.Morphed)
    (faceUp, _) <- spellBoard s registry Facing.FaceUp
    let concede board = S.runPure S.identityAnswer board (Departure.leaveGame Departure.Type.Conceded S.alice)
    Spec.assertEqWith s "CR 708.9 alice revealed her face-down spell" (spellReveals (concede faceDown)) [(S.alice, spell)]
    Spec.assertEqWith s "a face-up spell leaving with her reveals nothing" (spellReveals (concede faceUp)) []
    Spec.assertEqWith s "setup: the spell left the game with her" (Game.lookupObject spell (concede faceDown)) Nothing

  -- CR 708.9's second sentence: a face-down spell moving from the stack to any
  -- zone but the battlefield is revealed as it moves. bob counters it with
  -- Cancel; the negative leg counters the same spell cast face up.
  Spec.it s "CR 708.9 a countered face-down spell is revealed" $ do
    (faceDown, spell) <- spellBoard s registry (Facing.faceDown FaceDownReason.Morphed)
    (faceUp, upSpell) <- spellBoard s registry Facing.FaceUp
    island <- S.printingOf s registry "Island"
    cancel <- S.printingOf s registry "Cancel"
    let counter board target =
          let (cancelId, armed) = S.addHandCard cancel S.bob (S.landsFor island S.bob 3 board)
           in S.runPure (aimedAt target) armed (Cast.castSpell S.manaPerformer S.bob cancelId (S.printingName cancel) Facing.FaceUp >> Stack.resolveTop)
        countered = counter faceDown spell
        control = counter faceUp upSpell
    Spec.assertEqWith s "CR 708.9 alice revealed her countered face-down spell" (spellReveals countered) [(S.alice, spell)]
    Spec.assertEqWith s "a countered face-up spell reveals nothing" (spellReveals control) []
    Spec.assertEqWith s "setup: both spells were countered" (fmap (Game.zoneMembers Zone.Stack S.alice) [countered, control]) [[], []]

  -- CR 708.9's first sentence over CR 730.4a's crossing: a subgame's wish takes
  -- bob's permanent, which moves from the main-game battlefield to a subgame
  -- zone. Event.leavingReveal shared with the departure case above; the
  -- negative leg is the same crossing with the Forest face up.
  Spec.it s "CR 708.9 the Witness draws when a subgame takes a face-down permanent" $ do
    faceDownBoard <- departureBoard s registry True
    faceUpBoard <- departureBoard s registry False
    let cross board = case Game.zoneMembers Zone.Battlefield S.bob board of
          [taken] ->
            let (_, crossedSub) = Event.bringInFrom (Event.arrivalOf OutsideDestination.Hand) S.bob taken (Setup.subgameStateFrom S.alice board)
             in S.runPure S.identityAnswer (Setup.applyCrossings crossedSub board) Engine.priorityLoop
          _ -> board
        crossed = cross faceDownBoard
        control = cross faceUpBoard
    Spec.assertEqWith s "CR 708.9 the Witness drew one card" (libraryCount faceDownBoard - libraryCount crossed) 1
    Spec.assertEqWith s "a face-up Forest crossing draws nothing" (libraryCount faceUpBoard - libraryCount control) 0
    Spec.assertEqWith s "CR 708.9 bob, the owner, revealed it" (departureReveals crossed) [S.bob]
    Spec.assertEqWith s "setup: the crossing took bob's permanent out of the main game" (fmap (Game.zoneMembers Zone.Battlefield S.bob) [crossed, control]) [[], []]

-- A three-player game in alice's main phase with priority: the Witness under
-- her, her library stocked, and a Forest under bob, face down (a manifest) when
-- `faceDown` holds and face up otherwise.
departureBoard :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> Bool -> m GameState.GameState
departureBoard s registry faceDown = do
  forest <- S.printingOf s registry "Forest"
  witness <- S.printingOf s registry "Synthetic Unmasking Witness"
  let (_, g1) = S.addPermanent witness S.alice S.threePlayerGame
      (g2, entered) = if faceDown then enterFaceDown forest S.bob g1 else faceUp (S.addPermanent forest S.bob g1)
      faceUp (oid, g) = (g, Just oid)
      board =
        stockLibrary
          forest
          g2
            { GameState.turn =
                (GameState.turn g2)
                  { TurnRegisters.priority = Just S.alice
                  }
            }
  case entered of
    Just _ -> pure board
    Nothing -> Spec.assertFailure s "bob's Forest did not reach the battlefield"

-- A three-player game in alice's main phase with priority: eight Mountains
-- under her and Ainok Tracker cast with `facing`, still on the stack. Returns
-- the board and the spell.
spellBoard :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> Facing.Facing -> m (GameState.GameState, ObjectId.ObjectId)
spellBoard s registry facing = do
  mountain <- S.printingOf s registry "Mountain"
  ainok <- S.printingOf s registry "Ainok Tracker"
  let (board, card) =
        S.handOne
          ainok
          ( S.landsFor
              mountain
              S.alice
              8
              S.threePlayerGame
                { GameState.turn =
                    (GameState.turn S.threePlayerGame)
                      { TurnRegisters.priority = Just S.alice
                      }
                }
          )
      cast = S.runPure S.identityAnswer board (Cast.castSpell S.manaPerformer S.alice card (S.printingName ainok) facing)
  case TurnRegisters.stack (GameState.turn cast) of
    [spell] -> pure (cast, spell)
    _ -> Spec.assertFailure s "Ainok Tracker did not reach the stack"

-- Each CR 708.9 face-down spell reveal on the log, by revealer and spell.
spellReveals :: GameState.GameState -> [(PlayerId.PlayerId, ObjectId.ObjectId)]
spellReveals gs = do
  GameEvent.Revealed r <- S.eventsOf gs
  Monad.guard (Revealed.cause r == RevealCause.FaceDownSpell)
  pure (Revealed.player r, Revealed.card r)

-- Who made each CR 708.9 departure reveal on the log, in order.
departureReveals :: GameState.GameState -> [PlayerId.PlayerId]
departureReveals gs = do
  GameEvent.Revealed r <- S.eventsOf gs
  Monad.guard (Revealed.cause r == RevealCause.LeavingFaceDown)
  pure (Revealed.player r)

-- Asking for the turn-up of a permanent that is already face up, which no
-- scenario move reaches (CR 702.37e: the action is then no longer offered), so
-- it stays a direct call. Parun.Engine.Event.Core's paid branch is what these two
-- prove is reached once and not on every ask.
turnUpAgainSpec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
turnUpAgainSpec s registry = Spec.describe s "Asking again" $ do
  Spec.it s "CR 708.11 asking again adds no second megamorph counter" $ do
    plains <- S.printingOf s registry "Plains"
    kirin <- S.printingOf s registry "Misthoof Kirin"
    case faceDownWith plains kirin 5 of
      Nothing -> Spec.assertFailure s "the megamorph cast did not reach the battlefield"
      Just (before, permanent) -> do
        let after = S.runPure S.identityAnswer before (FaceDown.turnFaceUp S.manaPerformer S.alice TurnUpProcedure.Morph permanent)
            again = S.runPure S.identityAnswer after (FaceDown.turnFaceUp S.manaPerformer S.alice TurnUpProcedure.Morph permanent)
        Spec.assertEqWith s "CR 702.37b one +1/+1 counter after the first turn-up" (S.counterOf CounterKind.PlusOnePlusOne permanent after) 1
        Spec.assertEqWith s "CR 708.11 asking again adds no second counter" (S.counterOf CounterKind.PlusOnePlusOne permanent again) 1
        Spec.assertEqWith s "and it is still a 3/2" (S.powerToughnessOf permanent again) (Just (3, 2))

  Spec.it s "CR 702.37e asking again turns nothing over and fires nothing" $ do
    mountain <- S.printingOf s registry "Mountain"
    marauder <- S.printingOf s registry "Skirk Marauder"
    case faceDownWith mountain marauder 6 of
      Nothing -> Spec.assertFailure s "the morph cast did not reach the battlefield"
      Just (before, permanent) -> do
        let aimAtBob :: Prompt.Prompt r -> r
            aimAtBob p = case p of
              Prompt.ChooseTargets _ _ _ sets -> fmap (const (Set.singleton (Recipient.ToPlayer S.bob))) sets
              _ -> S.identityAnswer p
            turnUp board = S.runPure aimAtBob board (FaceDown.turnFaceUp S.manaPerformer S.alice TurnUpProcedure.Morph permanent >> Engine.priorityLoop)
            after = turnUp before
            again = turnUp after
        Spec.assertEqWith s "CR 708.7 the first turn-up dealt 2" (S.lifeOf S.bob after) (Just 18)
        Spec.assertEqWith s "CR 702.37e asking again fires nothing" (S.lifeOf S.bob again) (Just 18)
