{-# LANGUAGE GADTs #-}
{-# LANGUAGE RankNTypes #-}
{-# LANGUAGE Safe #-}
{-# OPTIONS_GHC -O0 #-}

-- Covers CR 702.140's mutate and CR 731's merged permanents: Parun.Types.Keyword's
-- Mutate arm, the target slot and cost Parun.Engine.Keyword mints from it,
-- Parun.Engine.Cast's CR 601.2b stamp and CR 601.2c target, Parun.Engine.Stack's
-- CR 702.140b/702.140c fork, Parun.Engine.Event.Merge.merge, Parun.Types.Source's
-- OfMerge arm and the projection read Parun.Engine.Projection.View's
-- withMergedAbilities adds for CR 702.140e. CR 731.2d's token components come
-- through Parun.Types.MergeComponent, whose arms are what a merged permanent's
-- token-ness and CR 731.3's departure each read -- and whose melded arm is what
-- lets a melded permanent be mutated onto at all.
--
-- Cubwarden is the producer: {3}{W} 3\/5 Creature -- Cat, "Mutate {2}{W}{W}",
-- lifelink, "Whenever this creature mutates, create two 1\/1 white Cat creature
-- tokens with lifelink". One existing keyword makes the topmost component's
-- ability observable, and the trigger makes rule 702.140d's own event
-- observable.
--
-- Misthoof Kirin is the FACE-DOWN host CR 731.2e's cases merge with: {2}{W} 2/1
-- Creature -- Kirin, flying, vigilance, "Megamorph {1}{W}". Cast face down for
-- CR 702.37a's {3} it is a nameless 2/2 with no abilities, so every reading of a
-- face-down component differs on it, and CR 702.37e's special action is what
-- turns the merged permanent back over.
--
-- Akki Lavarunner // Tok-Tok, Volcano Born is the FLIP host CR 731.2h needs, and
-- data/cards/'s only Flip printing: a {3}{R} 1/1 Goblin Warrior with haste whose
-- combat damage to an opponent flips it into the legendary 2/2 Goblin Shaman
-- Tok-Tok, Volcano Born. CR 710's own coverage of it is Parun.FlipSpec's.
--
-- Blightreaper Thallid // Blightsower Thallid is the DOUBLE-FACED host CR
-- 731.2i needs, turned over by its own activated ability.
--
-- Synthetic Graftling // Synthetic Graftbeast is the double-faced MUTATE card
-- CR 731.2i's two-component cases need (Scryfall `keyword:mutate is:dfc
-- include:extras`, 2026-10-12, no hit): a {1}{G} 2/2 Beast with "Mutate {G}" and "{2}{G}: Transform this
-- permanent. Activate only as a sorcery.", whose back face is a 4/4 Beast with
-- trample.
--
-- Falcon Abomination is the creature it merges with: {2}{U} 2\/2 Creature --
-- Bird Zombie, flying, "When this creature enters, create a 2\/2 black Zombie
-- creature token with decayed". Non-Human (CR 702.140a), a DIFFERENT name, box
-- and subtypes from Cubwarden (CR 731.2a), one keyword of its own (CR 702.140e)
-- and an enters-the-battlefield trigger whose token is what CR 731.2b's "isn't
-- considered to have just entered the battlefield" is read off. The two token
-- kinds are distinct, so one count can never stand in for the other.
module Parun.MutateSpec where

import qualified Control.Monad as Monad
import qualified Data.Foldable as Foldable
import Data.List.NonEmpty (NonEmpty ((:|)))
import qualified Data.List.NonEmpty as NonEmpty
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Engine.Activatable as Activatable
import qualified Parun.Engine.Activate as Activate
import qualified Parun.Engine.Cast as Cast
import qualified Parun.Engine.Combat as Combat
import qualified Parun.Engine.Cost as Cost
import qualified Parun.Engine.Engine as Engine
import qualified Parun.Engine.Event.Core as Event
import qualified Parun.Engine.Event.Destruction as Event
import qualified Parun.Engine.Game as Game
import qualified Parun.Engine.Projection as Projection
import qualified Parun.Engine.Setup as Setup
import qualified Parun.Engine.Stack as Stack
import qualified Parun.Registry as Registry
import qualified Parun.Spec as Spec
import qualified Parun.Support as S
import qualified Parun.Types.ActivatedAbility as ActivatedAbility
import qualified Parun.Types.CandidateCost as CandidateCost
import qualified Parun.Types.CardName as CardName
import qualified Parun.Types.Color as Color
import qualified Parun.Types.Combat as Combat.Type
import qualified Parun.Types.CombatStep as CombatStep
import qualified Parun.Types.CommandZoneDecision as CommandZoneDecision
import qualified Parun.Types.ComponentCard as ComponentCard
import qualified Parun.Types.Cost as Cost.Type
import qualified Parun.Types.EndingStep as EndingStep
import qualified Parun.Types.FaceDownReason as FaceDownReason
import qualified Parun.Types.Facing as Facing
import qualified Parun.Types.Filter as Filter.Type
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.ManaCost as ManaCost
import qualified Parun.Types.ManaSymbol as ManaSymbol
import qualified Parun.Types.ManaType as ManaType
import qualified Parun.Types.MergeComponent as MergeComponent
import qualified Parun.Types.MutateSide as MutateSide
import qualified Parun.Types.Object as Object
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.Phase as Phase
import qualified Parun.Types.Player as Player
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.Printing as Printing
import qualified Parun.Types.PrintingId as PrintingId
import qualified Parun.Types.ProjectedCharacteristics as PC
import qualified Parun.Types.Prompt as Prompt
import qualified Parun.Types.Protection as Protection
import qualified Parun.Types.Recipient as Recipient
import qualified Parun.Types.Regenerability as Regenerability
import qualified Parun.Types.Settle as Settle
import qualified Parun.Types.ShownComponent as ShownComponent
import qualified Parun.Types.Source as Source
import qualified Parun.Types.TurnRegisters as TurnRegisters
import qualified Parun.Types.Zone as Zone

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
spec s registry = Spec.describe s "Mutate" $ do
  -- CR 712.12a over the merge's turned reading: Synthetic Graftling merges OVER
  -- a manifested Blightreaper Thallid and transforms the pile by its own
  -- ability. The Graftling turns and the face-down Thallid does not, so the
  -- pile is a 4/4 Graftbeast with trample whose Thallid component still shows
  -- its front face. Face down, the Thallid gives the pile none of its
  -- activated ability before or after (CR 708.2).
  Spec.it s "CR 712.12a a face-down component stays unturned when the pile transforms" $ do
    forest <- S.printingOf s registry "Forest"
    thallid <- S.printingOf s registry "Blightreaper Thallid"
    graftling <- S.printingOf s registry "Synthetic Graftling"
    let base = S.landsFor forest S.alice 1 (Setup.emptyGame S.bothPlayers)
        (host, withHost) = S.addPermanent thallid S.alice base
        manifested = withHost {GameState.objects = Map.adjust (\o -> o {Object.facing = Facing.faceDown FaceDownReason.Manifested}) host (GameState.objects withHost)}
        (board, spellId) = S.handOne graftling manifested
        merged = merging MutateSide.Over host board spellId
        offered gs =
          Foldable.length
            ( Activatable.abilitiesFor
                host
                (S.landsFor forest S.alice 4 gs)
                  { GameState.turn =
                      (GameState.turn (S.landsFor forest S.alice 4 gs))
                        { TurnRegisters.phase = Phase.PrecombatMain,
                          TurnRegisters.activePlayer = S.alice,
                          TurnRegisters.priority = Just S.alice
                        }
                  }
            )
        reading gs = (Projection.namesOf host gs, S.powerToughnessOf host gs, Projection.hasKeyword Keyword.Trample host gs)
    case transformedBy forest host merged of
      Nothing -> Spec.assertFailure s "expected the pile to offer the Graftling's activated ability"
      Just after -> do
        Spec.assertEqWith s "CR 712.12a the Graftling turned and the face-down Thallid still shows its front" (shownFaces host after) [Just graftbeastName, Nothing]
        Spec.assertEqWith s "CR 731.2i the Graftling turned: a 4/4 Graftbeast with trample" (reading after) (Set.singleton graftbeastName, Just (4, 4), True)
        Spec.assertEqWith s "CR 708.2 the face-down Thallid gives the Graftbeast no activated ability" (offered after) 0
        Spec.assertEqWith s "CR 708.2 merged, the pile offered the Graftling's ability and not the face-down Thallid's" (offered merged) 1
  -- CR 731.2i with TWO double-faced components: Synthetic Graftling transforms
  -- by its own ability, unmerged, and a second Graftling then mutates OVER it.
  -- The pile shows the top card's front and the transformed card's trample (CR
  -- 702.140e); transforming it turns EACH component over, so the top shows its
  -- back and the one under it its front, and a second transform turns both
  -- back. The discriminator is a Clone's mana value: CR 712.6d makes a copy of
  -- a back face 0, so a pile read as showing one face for both components gets
  -- the copy of its top's FRONT face wrong.
  Spec.it s "CR 731.2i each double-faced component of a merged permanent turns over on its own" $ do
    forest <- S.printingOf s registry "Forest"
    graftling <- S.printingOf s registry "Synthetic Graftling"
    clone <- S.printingOf s registry "Clone"
    let base = S.landsFor forest S.alice 1 (Setup.emptyGame S.bothPlayers)
        (host, withHost) = S.addPermanent graftling S.alice base
        (board, spellId) = S.handOne graftling withHost
        cloneOf gs =
          let (_, staged) = S.spellOnStack clone S.alice gs
              copied = S.runPure (copying host) staged (Stack.resolveTop >> Engine.settleForPriority)
           in fmap (\copy -> (Projection.namesOf copy copied, PC.manaValue (Projection.project copy copied))) (cloneOn copied)
        reading gs = (Projection.namesOf host gs, S.powerToughnessOf host gs, Projection.hasKeyword Keyword.Trample host gs)
    case transformedBy forest host board of
      Nothing -> Spec.assertFailure s "expected the unmerged Graftling to offer exactly one activated ability"
      Just alone -> do
        let merged = merging MutateSide.Over host alone spellId
        case transformedBy forest host merged of
          Nothing -> Spec.assertFailure s "expected the merged permanent to offer exactly one activated ability"
          Just turned -> case transformedBy forest host turned of
            Nothing -> Spec.assertFailure s "expected the turned permanent to offer the bottom Graftling's activated ability"
            Just back -> do
              Spec.assertEqWith
                s
                "CR 731.2i/707.2 a Clone of the merged permanent copies its top's FRONT face, mana value 2 (CR 202.3)"
                (cloneOf merged)
                (Just (Set.singleton graftlingName, Just 2))
              Spec.assertEqWith s "CR 731.2i transformed, the top shows its back: a 4/4 Graftbeast with trample" (reading turned) (Set.singleton graftbeastName, Just (4, 4), True)
              Spec.assertEqWith
                s
                "CR 712.6d a Clone of it then copies a back face, mana value 0"
                (cloneOf turned)
                (Just (Set.singleton graftbeastName, Just 0))
              Spec.assertEqWith s "CR 731.2i transformed again, each component turns back" (reading back) (Set.singleton graftlingName, Just (2, 2), True)
              Spec.assertEqWith
                s
                "CR 613.7g/731.2i a merged permanent is no double-faced permanent, so it keeps its timestamp"
                (fmap Object.timestamp (Game.lookupObject host turned))
                (fmap Object.timestamp (Game.lookupObject host merged))
              Spec.assertEqWith s "setup: merged, a 2/2 Graftling with the transformed card's trample" (reading merged) (Set.singleton graftlingName, Just (2, 2), True)
              Spec.assertEqWith s "setup: CR 701.27a the unmerged Graftling transformed into a 4/4 Graftbeast" (reading alone) (Set.singleton graftbeastName, Just (4, 4), True)
              Spec.assertEqWith s "setup: two Graftlings represent one permanent" (componentNames host merged) [graftlingName, graftlingName]
  -- CR 731.2i over a merge onto a FACE-DOWN permanent: a manifested Blightreaper
  -- Thallid, Synthetic Graftling mutated UNDER it, so the pile stays face down
  -- (CR 731.2e); turned face up (CR 731.2f), the Graftling's ability transforms
  -- it, and both components turn over. The merge's turned reading was taken
  -- while the Thallid was face down, so a reading that refused a face-down turn
  -- (CR 712.12a) would leave the pile a 2/2 Blightreaper.
  Spec.it s "CR 731.2i a merged permanent that was face down transforms once turned face up" $ do
    forest <- S.printingOf s registry "Forest"
    thallid <- S.printingOf s registry "Blightreaper Thallid"
    graftling <- S.printingOf s registry "Synthetic Graftling"
    let base = S.landsFor forest S.alice 1 (Setup.emptyGame S.bothPlayers)
        (host, withHost) = S.addPermanent thallid S.alice base
        manifested = withHost {GameState.objects = Map.adjust (\o -> o {Object.facing = Facing.faceDown FaceDownReason.Manifested}) host (GameState.objects withHost)}
        (board, spellId) = S.handOne graftling manifested
        merged = merging MutateSide.Under host board spellId
        turnedUp = S.runPure S.identityAnswer merged (Event.performTurnFaceUp S.alice Nothing Nothing host)
        reading gs = (Projection.namesOf host gs, S.powerToughnessOf host gs, Projection.hasKeyword Keyword.Trample host gs)
    case transformedBy forest host turnedUp of
      Nothing -> Spec.assertFailure s "expected the pile to offer the Graftling's activated ability"
      Just after -> do
        Spec.assertEqWith s "CR 731.2i a 3/3 Blightsower Thallid with the turned Graftling's trample" (reading after) (Set.singleton blightsower, Just (3, 3), True)
        Spec.assertEqWith s "setup: turned face up, a 2/2 Blightreaper Thallid" (reading turnedUp) (Set.singleton (CardName.MkCardName (Text.pack "Blightreaper Thallid")), Just (2, 2), False)
        Spec.assertBool s (maybe False (Facing.isFaceDown . Object.facing) (Game.lookupObject host merged)) "setup: CR 731.2e the pile was face down after the merge"
  -- CR 202.3b over a merge a later copy effect replaced: Synthetic Graftling
  -- mutates over Unstable Shapeshifter, the pile transforms, and a Hill Giant
  -- entering makes it a copy of the Hill Giant through the trigger it carries
  -- from under (CR 702.140e). Its copiable values are the Hill Giant's now, not
  -- a back face, so a Clone of it has mana value 4.
  Spec.it s "CR 202.3b a Clone of a transformed pile that became a Hill Giant has mana value 4" $ do
    forest <- S.printingOf s registry "Forest"
    shapeshifter <- S.printingOf s registry "Unstable Shapeshifter"
    graftling <- S.printingOf s registry "Synthetic Graftling"
    hillGiant <- S.printingOf s registry "Hill Giant"
    clone <- S.printingOf s registry "Clone"
    let base = S.landsFor forest S.alice 1 (Setup.emptyGame S.bothPlayers)
        (host, withHost) = S.addPermanent shapeshifter S.alice base
        (board, spellId) = S.handOne graftling withHost
        merged = merging MutateSide.Over host board spellId
        entering gs =
          let (_, staged) = S.spellOnStack hillGiant S.alice gs
           in S.runPure S.identityAnswer staged (Monad.replicateM_ 3 (Stack.resolveTop >> Engine.settleForPriority))
        cloneOf gs =
          let (_, staged) = S.spellOnStack clone S.alice gs
              copied = S.runPure (copying host) staged (Stack.resolveTop >> Engine.settleForPriority)
           in fmap (\copy -> PC.manaValue (Projection.project copy copied)) (cloneOn copied)
    case transformedBy forest host merged of
      Nothing -> Spec.assertFailure s "expected the pile to offer the Graftling's activated ability"
      Just turned -> do
        let copied = entering turned
        Spec.assertEqWith s "CR 202.3b a Clone of it has the Hill Giant's mana value 4" (cloneOf copied) (Just (Just 4))
        Spec.assertEqWith s "setup: the pile became a copy of the Hill Giant" (Projection.namesOf host copied) (Set.singleton (CardName.MkCardName (Text.pack "Hill Giant")))
        Spec.assertEqWith s "setup: CR 712.6d before that, a Clone of the transformed pile copied a back face, mana value 0" (cloneOf turned) (Just (Just 0))
  -- CR 731.2h beside CR 731.2i: Synthetic Graftling mutates OVER an unflipped
  -- Akki Lavarunner, the pile connects and Akki's printed trigger flips it, and
  -- the Graftling's ability then transforms it. The flip component must stay
  -- flipped while the double-faced one turns over, so the pile is a 4/4
  -- Graftbeast with trample beside Tok-Tok's protection from red -- not the
  -- flipped 2/2 Graftling it was before the transform.
  Spec.it s "CR 731.2h/731.2i a flipped merged permanent transforms and stays flipped" $ do
    forest <- S.printingOf s registry "Forest"
    akki <- S.printingOf s registry "Akki Lavarunner"
    graftling <- S.printingOf s registry "Synthetic Graftling"
    let base = S.landsFor forest S.alice 1 (Setup.emptyGame S.bothPlayers)
        (host, withHost) = S.addPermanent akki S.alice base
        (board, spellId) = S.handOne graftling withHost
        merged = merging MutateSide.Over host board spellId
        flipped = S.runCombat S.aggressiveAnswer (intoCombat merged)
        reading gs = (Projection.namesOf host gs, S.powerToughnessOf host gs, Projection.hasKeyword Keyword.Trample host gs, Projection.hasKeyword protectionFromRed host gs)
    case transformedBy forest host flipped of
      Nothing -> Spec.assertFailure s "expected the flipped merged permanent to offer exactly one activated ability"
      Just after -> do
        Spec.assertEqWith
          s
          "CR 731.2h/731.2i a 4/4 Graftbeast with trample and the flipped Tok-Tok's protection from red"
          (reading after)
          (Set.singleton graftbeastName, Just (4, 4), True, True)
        Spec.assertEqWith s "setup: CR 110.5 still flipped" (fmap Object.flipped (Game.lookupObject host after)) (Just True)
        Spec.assertEqWith s "setup: flipped, a 2/2 Graftling with Tok-Tok's protection from red" (reading flipped) (Set.singleton graftlingName, Just (2, 2), False, True)
        Spec.assertEqWith s "setup: merged, a 2/2 Graftling without it" (reading merged) (Set.singleton graftlingName, Just (2, 2), False, False)
        Spec.assertEqWith s "setup: the Graftling over Akki Lavarunner" (componentNames host merged) [graftlingName, CardName.MkCardName (Text.pack "Akki Lavarunner")]
  -- CR 731.2i under a stored copy: Mirrorweave makes the Falcon Abomination a
  -- Hill Giant until end of turn, Synthetic Graftling mutates over it, and the
  -- Graftling's ability transforms the pile that same turn. The merge applies
  -- over Mirrorweave's copy (CR 613.7), so the turned-over Graftling shows at
  -- once -- a 4/4 Graftbeast with trample -- and once cleanup ends the copy, the
  -- Falcon Abomination's flying joins it from under.
  Spec.it s "CR 731.2i/613.7 a merged permanent transforms while Mirrorweave's copy stands" $ do
    plains <- S.printingOf s registry "Plains"
    forest <- S.printingOf s registry "Forest"
    falcon <- S.printingOf s registry "Falcon Abomination"
    hillGiant <- S.printingOf s registry "Hill Giant"
    graftling <- S.printingOf s registry "Synthetic Graftling"
    mirrorweave <- S.printingOf s registry "Mirrorweave"
    let base = S.landsFor plains S.alice 4 (Setup.emptyGame S.bothPlayers)
        (host, withHost) = S.addPermanent falcon S.alice base
        (giant, withGiant) = S.addPermanent hillGiant S.alice withHost
        (staged, weaveId) = S.handOne mirrorweave withGiant
        woven = S.runPure (mutatingAt MutateSide.Over giant) staged (S.cast S.alice weaveId >> Stack.resolveTop >> Engine.settleForPriority)
        (board, spellId) = S.handOne graftling (S.landsFor forest S.alice 1 woven)
        merged = merging MutateSide.Over host board spellId
        step g = S.runPure S.identityAnswer g Engine.runStep
        cleanedUp gs =
          step
            ( step
                ( step
                    gs
                      { GameState.turn =
                          (GameState.turn gs)
                            { TurnRegisters.remaining = Seq.fromList [Phase.Ending EndingStep.EndStep, Phase.Ending EndingStep.Cleanup]
                            }
                      }
                )
            )
        reading gs = (Projection.namesOf host gs, S.powerToughnessOf host gs, Projection.hasKeyword Keyword.Trample host gs, Projection.hasKeyword Keyword.Flying host gs)
    case transformedBy forest host merged of
      Nothing -> Spec.assertFailure s "expected the merged permanent to offer exactly one activated ability"
      Just turned -> do
        Spec.assertEqWith s "CR 731.2i/613.7 transformed under Mirrorweave's copy, it is a 4/4 Graftbeast with trample" (reading turned) (Set.singleton graftbeastName, Just (4, 4), True, False)
        Spec.assertEqWith s "CR 611.2a after cleanup it is still the Graftbeast, with the Falcon Abomination's flying from under" (reading (cleanedUp turned)) (Set.singleton graftbeastName, Just (4, 4), True, True)
        Spec.assertEqWith s "setup: merged under Mirrorweave's copy, a 2/2 Graftling with nothing from under" (reading merged) (Set.singleton graftlingName, Just (2, 2), False, False)
        Spec.assertEqWith s "setup: under Mirrorweave the Falcon Abomination was the Hill Giant" (Projection.namesOf host board) (Set.singleton (CardName.MkCardName (Text.pack "Hill Giant")))
  -- CR 903.9c's split names "the card that represents it and is a commander" --
  -- and CR 111.6's token is no card, so a merged commander's token component is
  -- put into the appropriate zone with every other non-commander component,
  -- whatever printing it was interned under.
  --
  -- HAND-BUILT, and the only case in this file that is: a card and a token
  -- under ONE printing is what makes the two readings of the split differ.
  -- Double Major's copy of a mutate spell builds that pile, and
  -- data/scenarios/mutate/cr-903-9c-111-6-a-merged-commander-s-copied-token-component-stays-out-of-the-command-zone.json
  -- drives it end to end, but CR 111.7 removes a token left in the command zone
  -- before any step a scenario reads, so only this case sees the split itself.
  Spec.it s "CR 903.9c/111.6 a merged commander's token component is not split off to the command zone" $ do
    cubwarden <- S.printingOf s registry "Cubwarden"
    let (oid, base) = S.addPermanent cubwarden S.alice (Setup.emptyGame S.bothPlayers)
    case Game.lookupObject oid base >>= (printingBehind . Object.source) of
      Nothing -> Spec.assertFailure s "the fixture did not put a card onto the battlefield"
      Just pid -> do
        let board =
              (asMergeOfCardAndToken oid pid base)
                { GameState.players = Map.adjust (\p -> p {Player.commander = Set.fromList (Maybe.maybeToList (Game.lookupObject oid base >>= Object.identity))}) S.alice (GameState.players (asMergeOfCardAndToken oid pid base))
                }
            after = snd (S.runPureWith returningCommander board (Event.changeZoneReturning Settle.none oid Zone.Hand))
        Spec.assertEqWith
          s
          "CR 903.9c one card goes to the command zone, and the token component interned under the same printing does not follow it"
          (Maybe.mapMaybe (\c -> fmap Object.source (Game.lookupObject c after)) (Set.toList (GameState.command after)))
          [Source.OfCard pid]
        -- The fixture facts, after it: the permanent really was a merge of a
        -- card and a token under one printing, and CR 903.9b's offer
        -- really was accepted.
        Spec.assertEqWith s "setup: the components were a card and a token under one printing" (fmap (Foldable.toList . Game.componentsOf . Object.source) (Game.lookupObject oid board)) (Just [MergeComponent.OfCard (ComponentCard.MkComponentCard pid (Game.lookupObject oid base >>= Object.identity) Nothing), MergeComponent.OfToken pid])
        Spec.assertEqWith s "setup: the merged permanent left the battlefield" (Game.lookupObject oid after) Nothing
  -- CR 731.3b over CR 731.3e's split: two Cubwardens under a Cat token are both
  -- exiled by bob's Leyline of the Void, so bob, its controller, orders their
  -- timestamps. Asking anyone else, or nobody, leaves the reversed run equal to
  -- the canonical one.
  Spec.it s "CR 731.3b/731.3e the controller of the row that exiled a token-topped permanent's cards orders them" $ do
    plains <- S.printingOf s registry "Plains"
    falcon <- S.printingOf s registry "Falcon Abomination"
    cubwarden <- S.printingOf s registry "Cubwarden"
    leyline <- S.printingOf s registry "Leyline of the Void"
    let base = S.landsFor plains S.alice 12 (Setup.emptyGame S.bothPlayers)
        (host, withHost) = S.addPermanent falcon S.alice base
        (firstBoard, firstSpell) = S.handOne cubwarden withHost
        catBoard = merging MutateSide.Over host firstBoard firstSpell
        cat = catId catBoard
        (secondBoard, secondSpell) = S.handOne cubwarden catBoard
        once = merging MutateSide.Under cat secondBoard secondSpell
        (thirdBoard, thirdSpell) = S.handOne cubwarden once
        twice = merging MutateSide.Under cat thirdBoard thirdSpell
        (_, withLeyline) = S.addPermanent leyline S.bob twice
        reversingFor :: Maybe PlayerId.PlayerId -> Prompt.Prompt r -> r
        reversingFor who p = case p of
          Prompt.OrderTimestamps _ pid oids | Just pid == who -> reverse (zipWith const [0 ..] oids)
          _ -> S.identityAnswer p
        dead who = S.runPure (reversingFor who) withLeyline (Event.destroy Settle.none Regenerability.Regenerable [cat] >> Engine.settleForPriority)
        stamps gs = fmap Object.timestamp (Maybe.mapMaybe (\x -> Game.lookupObject x gs) (Set.toAscList (GameState.exile gs)))
        canonical = dead Nothing
        reversed = dead (Just S.bob)
    Spec.assertEqWith s "setup: both Cubwardens sit under the Cat" (Foldable.length (filter (== CardName.MkCardName (Text.pack "Cubwarden")) (componentNames cat withLeyline))) 2
    Spec.assertEqWith s "setup: CR 731.3e both are exiled" (fmap Foldable.length [stamps canonical, stamps reversed]) [2, 2]
    Spec.assertEqWith s "CR 731.3b bob's order is the one their timestamps take" (stamps reversed) (reverse (stamps canonical))

-- The merged board moved to CR 508.1's declaration, on S.combatBoardOf's terms:
-- alice active, bob the defending player (CR 506.2), and the beginning of combat
-- step already past. The merge itself has to happen in a main phase, so the two
-- cannot come from one fixture.
intoCombat :: GameState.GameState -> GameState.GameState
intoCombat gs =
  gs
    { GameState.turn =
        (GameState.turn gs)
          { TurnRegisters.activePlayer = S.alice,
            TurnRegisters.phase = Phase.Combat CombatStep.DeclareAttackers,
            TurnRegisters.combat = Combat.emptyCombat {Combat.Type.defenders = [S.bob]},
            TurnRegisters.remaining = S.phasesAfter (Phase.Combat CombatStep.DeclareAttackers)
          }
    }

-- Synthetic Graftling's "{2}{G}: Transform this permanent. Activate only as a
-- sorcery." activated on `host` in alice's main phase, paid by three fresh
-- Forests, and the stack drained. Nothing unless `host` offers exactly one
-- activated ability at that {2}{G}.
transformedBy :: Printing.Printing -> ObjectId.ObjectId -> GameState.GameState -> Maybe GameState.GameState
transformedBy forest host gs =
  let armed =
        (S.landsFor forest S.alice 3 gs)
          { GameState.turn =
              (GameState.turn (S.landsFor forest S.alice 3 gs))
                { TurnRegisters.phase = Phase.PrecombatMain,
                  TurnRegisters.activePlayer = S.alice,
                  TurnRegisters.priority = Just S.alice
                }
          }
      graftTransform = ManaCost.MkManaCost [ManaSymbol.Generic 2, ManaSymbol.OfType (ManaType.Colored Color.Green)]
   in case filter ((== Just graftTransform) . Cost.Type.mana . ActivatedAbility.cost) (Activatable.abilitiesFor host armed) of
        [ability] ->
          let activated = S.runPure S.identityAnswer armed (Activate.activateAbility S.alice host ability)
           in Just (S.runPure S.identityAnswer activated (Monad.replicateM_ 4 (Stack.resolveTop >> Engine.settleForPriority)))
        _ -> Nothing

-- Synthetic Graftling's two faces.
graftlingName, graftbeastName :: CardName.CardName
graftlingName = CardName.MkCardName (Text.pack "Synthetic Graftling")
graftbeastName = CardName.MkCardName (Text.pack "Synthetic Graftbeast")

-- Blightreaper Thallid's back face.
blightsower :: CardName.CardName
blightsower = CardName.MkCardName (Text.pack "Blightsower Thallid")

-- CR 614.12a's as-enters copy choice answered with `victim`, PINNED to that id
-- rather than searched for, so a mutation cannot be repaired by an answerer that
-- finds another eligible creature.
copying :: ObjectId.ObjectId -> Prompt.Prompt r -> r
copying victim p = case p of
  Prompt.ChooseCopyTarget _ _ _ offered -> Foldable.find (== victim) offered
  _ -> S.identityAnswer p

-- The Clone permanent, found by the printing behind it rather than by the name
-- it now shows: a copy of Falcon Abomination answers Game.cardOf with the copied
-- card, so a name search would find the original instead.
cloneOn :: GameState.GameState -> Maybe ObjectId.ObjectId
cloneOn gs =
  Foldable.find
    (\oid -> fmap (S.nameOf . Printing.card) (Game.printingOfObject oid gs) == Just (CardName.MkCardName (Text.pack "Clone")))
    (Game.zoneMembers Zone.Battlefield S.alice gs)

-- mutateBoard's shape with a FACE-DOWN creature as the host, which is what CR
-- 731.2e's face-up-and-face-down mix needs. Misthoof Kirin -- {2}{W} 2/1
-- Creature -- Kirin, flying, vigilance, megamorph {1}{W} -- is cast face down for
-- CR 702.37a's {3} and resolves, and Cubwarden waits in hand. Nothing about the
-- host is written by hand: the permanent is face down because a morph cast put
-- it there, so CR 702.37e's special action can turn it back over.
--
-- TEN Plains, so all three actions are paid in one currency and none of them can
-- fail for want of mana: {3} for the morph cast, CR 702.140a's {2}{W}{W} for the
-- mutate, and CR 702.37b's megamorph {1}{W} for the turning over. Nothing here
-- reads the tapped count, so the slack costs no assertion.
--
-- Nothing when the morph cast did not land, which every caller reports rather
-- than asserting against a board it did not get.
faceDownBoard :: Printing.Printing -> Printing.Printing -> Printing.Printing -> Maybe (ObjectId.ObjectId, GameState.GameState, ObjectId.ObjectId)
faceDownBoard = faceDownBoardOn S.bothPlayers

-- `faceDownBoard` at these seats.
faceDownBoardOn :: NonEmpty.NonEmpty PlayerId.PlayerId -> Printing.Printing -> Printing.Printing -> Printing.Printing -> Maybe (ObjectId.ObjectId, GameState.GameState, ObjectId.ObjectId)
faceDownBoardOn seats plains kirin cubwarden =
  let base = S.landsFor plains S.alice 10 (Setup.emptyGame seats)
      (withKirin, kirinId) = S.handOne kirin base
      (board, spellId) = S.handOne cubwarden withKirin
      down =
        S.runPure
          S.identityAnswer
          board
          (Cast.castSpell S.manaPerformer S.alice kirinId (S.printingName kirin) (Facing.faceDown FaceDownReason.Morphed) >> Stack.resolveTop)
   in fmap (\host -> (host, down, spellId)) (faceDownOn down)

-- The one face-down permanent alice OWNS -- Game.zoneMembers indexes the
-- battlefield by owner (CR 108.3) -- found by its status rather than by a name:
-- CR 708.2a has left it with none to search for.
faceDownOn :: GameState.GameState -> Maybe ObjectId.ObjectId
faceDownOn gs =
  Foldable.find
    (\oid -> maybe False (Facing.isFaceDown . Object.facing) (Game.lookupObject oid gs))
    (Game.zoneMembers Zone.Battlefield S.alice gs)

-- Cast Cubwarden for its mutate cost at `host`, put it on `side`, and drain the
-- stack: the spell first, then CR 702.140d's trigger, which CR 603.3 puts on the
-- stack at the next time a player would receive priority.
merging :: (Stack.HasCallStack) => MutateSide.MutateSide -> ObjectId.ObjectId -> GameState.GameState -> ObjectId.ObjectId -> GameState.GameState
merging side host = mergingWith (mutatingAt side host)

-- `merging` under this answerer.
mergingWith :: (Stack.HasCallStack) => (forall r. Prompt.Prompt r -> r) -> GameState.GameState -> ObjectId.ObjectId -> GameState.GameState
mergingWith answer board spellId =
  let cast :: GameState.GameState
      cast = S.runPure answer board (S.cast S.alice spellId)
   in -- SIX passes over a stack of two, so every assertion reads a DRAINED
      -- stack: capping the resolutions at the expected count would let a
      -- trigger a wrong implementation added sit there unresolved, and the
      -- assertion that its effect did not happen would pass for that reason.
      -- Stack.resolveTop over an empty stack is a no-op.
      S.runPure answer cast (Monad.replicateM_ 6 (Engine.settleForPriority >> Stack.resolveTop) >> Engine.settleForPriority)

-- CR 601.2b's announcement answered by NAMING the mutate cost rather than an
-- index, and CR 601.2c's target by FILTERING the offered set rather than
-- building a recipient: an answerer that hands back a Recipient.ToObject of the
-- same permanent is a different recipient, and CR 608.2b's re-read drops it
-- silently. CR 702.140c's side is the one thing two runs of this differ by.
mutatingAt :: MutateSide.MutateSide -> ObjectId.ObjectId -> Prompt.Prompt r -> r
mutatingAt side host p = case p of
  Prompt.ChooseCost _ _ _ candidates _ _ ->
    Maybe.fromMaybe (Cost.firstOffered candidates) (Foldable.find ((\x -> Foldable.elem x [Just mutateCost, Just graftCost]) . Cost.Type.mana . CandidateCost.cost) candidates)
  Prompt.ChooseTargets _ _ _ sets -> fmap (Set.filter ((== Just host) . Recipient.objectOf) . snd) sets
  Prompt.ChooseMutateSide {} -> side
  _ -> S.identityAnswer p

-- Cubwarden's mutate cost, {2}{W}{W}, written as the announcement names it.
mutateCost :: ManaCost.ManaCost
mutateCost = ManaCost.MkManaCost [ManaSymbol.Generic 2, theWhite, theWhite]

-- Synthetic Graftling's, {G}.
graftCost :: ManaCost.ManaCost
graftCost = ManaCost.MkManaCost [ManaSymbol.OfType (ManaType.Colored Color.Green)]

theWhite :: ManaSymbol.ManaSymbol
theWhite = ManaSymbol.OfType (ManaType.Colored Color.White)

-- Tok-Tok, Volcano Born's printed keyword, which the flip cases read to tell the
-- alternative half apart from the normal one.
protectionFromRed :: Keyword.Keyword
protectionFromRed = Keyword.Protection Protection.MkProtection {Protection.quality = Filter.Type.HasColor Color.Red, Protection.spares = Nothing}

-- The cards representing one permanent, top first, by name -- CR 731.2's order,
-- read through the classifier CR 713.8 and CR 731.3 share.
componentNames :: ObjectId.ObjectId -> GameState.GameState -> [CardName.CardName]
componentNames oid gs =
  foldMap
    (Maybe.mapMaybe (\component -> fmap (S.nameOf . Printing.card) (Game.printingOf (Game.printingOfComponent component) gs)) . Foldable.toList . Game.componentsOf . Object.source)
    (Game.lookupObject oid gs)

-- CR 731.2i: the face each component of `oid`'s pile shows, top to bottom,
-- Nothing for a front.
shownFaces :: ObjectId.ObjectId -> GameState.GameState -> [Maybe CardName.CardName]
shownFaces oid gs = case fmap Object.source (Game.lookupObject oid gs) of
  Just (Source.OfMerge components) -> fmap ShownComponent.face (Foldable.toList components)
  _ -> []

-- The first of the two Cat tokens CR 702.140d's trigger created, which is the
-- token these cases merge with. By name, so nothing else on the board can stand
-- in for it.
catId :: GameState.GameState -> ObjectId.ObjectId
catId gs =
  Maybe.fromMaybe (ObjectId.MkObjectId 999) $
    Foldable.find
      (\oid -> fmap S.nameOf (Game.cardOf oid gs) == Just (CardName.MkCardName (Text.pack "Cat Token")))
      (Game.zoneMembers Zone.Battlefield S.alice gs)

-- The printing a source names when it is a bare card, and nothing otherwise --
-- what the commander case above needs before it can rebuild the source as a
-- merge of that same printing twice.
printingBehind :: Source.Source -> Maybe PrintingId.PrintingId
printingBehind source = case source of
  Source.OfCard pid -> Just pid
  _ -> Nothing

-- One permanent rewritten into a merged permanent holding a CARD and a TOKEN
-- under the SAME printing, which is what makes the two readings of rule
-- 903.9c's split differ. Written by hand because no card in data/cards/ mints a
-- token copy of a card, so no merge in this file's other cases can assemble the
-- pair.
asMergeOfCardAndToken :: ObjectId.ObjectId -> PrintingId.PrintingId -> GameState.GameState -> GameState.GameState
asMergeOfCardAndToken oid pid gs =
  gs
    { GameState.objects =
        Map.adjust
          (\o -> o {Object.source = Source.OfMerge (fmap (\c -> ShownComponent.MkShownComponent c Nothing Facing.FaceUp) (MergeComponent.OfCard (Game.componentCardOf o pid) :| [MergeComponent.OfToken pid]))})
          oid
          (GameState.objects gs)
    }

-- CR 903.9b's offer accepted, and nothing else answered: the move below raises
-- no other prompt, so an answerer that took one would be hiding a question.
returningCommander :: Prompt.Prompt r -> r
returningCommander p = case p of
  Prompt.ReturnCommander {} -> CommandZoneDecision.Returns
  _ -> S.identityAnswer p
