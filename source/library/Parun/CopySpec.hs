{-# LANGUAGE GADTs #-}
{-# LANGUAGE RankNTypes #-}
{-# LANGUAGE Safe #-}
{-# OPTIONS_GHC -O0 #-}

-- Covers: Parun.Engine.Replacement's EntryR AsCopy arm (the CR 614.12a copy choice, run
-- from inside Parun.Engine.Event's changeZone) and its CR 707.9 exceptions
-- (Replacement.applyCopyExceptions -- CR 707.9b's Quicksilver Gargantuan and
-- Phyrexian Metamorph, the second of which is where CR 707.9d's carve-out keeps
-- the copied characteristic-defining ability, and CR
-- 707.9a's Dack's Duplicate and Omni-Changeling, the second of which is where CR
-- 604.3a makes the gained ability characteristic-defining, and CR 707.9b's
-- Sakashima the Impostor, whose name and additive supertype clauses are read
-- together by CR 704.5j, and CR 707.9a's quoted ability, Mercurial Pretender,
-- which a Clone of the copy keeps), its CR 707.5 eligible set
-- (Replacement.legalCopyTargets, Copy Enchantment's "any enchantment" against Clone's
-- "any creature", and Clever Impersonator's negated "any nonland permanent"), the
-- P2 copy gate (Clone), and
-- Parun.Engine.Resolve's CreateCopy arm (CR 707.2's token copy, Cackling
-- Counterpart and Watchful Radstag; its count, and the simultaneous entry that
-- count buys, kicked Rite of Replication; CR 122.6's entry rider on it,
-- Littjara Mirrorlake; its tap and attack riders and its bound slot, Flamerush
-- Rider; and CR 707.9b's exception riding it, Multiversal
-- Recruitment's "except it isn't legendary" read by CR 704.5j; CR 702.128a's
-- embalm and CR 702.129a's eternalize, whose colour, mana-cost, subtype and P/T
-- exceptions a Clone of the token keeps -- data/scenarios/copy) and its BecomeCopy arm (CR 707.4's
-- change of a permanent already on the battlefield, and CR 707.9a's "except it
-- has this ability" riding it -- Unstable Shapeshifter, which copies twice
-- because of it, and whose token copy copies again because CR 707.9a put the
-- ability in the copiable values; and CR 707.9c's decline-to-copy exception
-- riding both roads at once -- Vesuvan Doppelganger, whose copy keeps its own
-- colour on entry and keeps it again when the ability it quoted copies a second
-- creature), and CR 611.2a's stated DURATION riding it -- Mirrorweave, whose
-- copy ends in the cleanup step while a token copy taken under it keeps the
-- values (CR 707.2b), and under which a Clone's own stamp is masked and then
-- revealed again.
-- Gameplay-level: Clone enters via the zone-change funnel, the Counterpart is
-- cast and resolved, the Radstag evolves and the Shapeshifter's trigger resolves,
-- and their projected characteristics are asserted.
--
-- Also CR 305.7's copiable-effects clause, where a copy meets the layer system:
-- Vesuva is played as a land, copies Mutavault, and a Blood Moon arriving after
-- takes the copied abilities with the printed ones
-- (Parun.Engine.Projection.setLandSubtypeTo) -- plus the other order, where CR
-- 614.12 leaves Vesuva no copy ability to apply at all.
--
-- And CR 707.2's copiable values at the two BATTLEFIELD-WIDE SHORT-CIRCUITS that
-- decide whether a walk is needed at all -- Parun.Engine.Projection's
-- copiableReplacementsOf, anyCopiableKeyword and copiableMintsType, in
-- replacementsAffecting's baseHas, and Parun.Engine.CombatRestriction's
-- baseCouldMint -- on a board that has been left holding the only copy of the
-- departed original's text, whether an Unstable Shapeshifter or a Copy
-- Enchantment / Clever Impersonator put it there (data/scenarios/copy).
--
-- And Parun.Engine.Resolve's CopyStackObject arm (CR 707.10's copy of a spell on the
-- stack, Twincast) with the CR 707.10c re-target prompt it raises -- including
-- the announcement that prompt's offer is judged inside, CR 707.10's copied X
-- read by a copied Stir the Grave's own target slot (data/scenarios/copy) -- the CR
-- 704.5e state-based action in Parun.Engine.Sba that removes the resolved copy,
-- and Parun.Engine.Stack's OfSpellCopy resolution arm.
--
-- And that arm's two answers to the rest of CR 707.10's sentence: who puts the
-- copy onto the stack, where the effect names somebody other than its own
-- controller (Meletis Charlatan, whose copy is the copied spell's controller's
-- and who is therefore CR 707.10c's chooser), and CR 707.9's "except ..." clause
-- riding it (Double Major's "except it isn't legendary", read by CR 704.5j over
-- the token CR 707.10f mints).
--
-- And that same arm over CR 707.10's other two nouns -- an activated and a
-- triggered ability on the stack, copied by Lithoform Engine, where CR 707.10b
-- keeps the original's source (data/scenarios/copy).
--
-- And CR 613.2b's ordering of the two halves of layer 1, where a permanent is
-- both a copy and face down: CR 708.2's listed characteristics win over what the
-- copy effect stamped, read off an attack declaration a copied Silent Arbiter
-- would otherwise bound and off the projected 2/2 (data/scenarios/copy).
--
-- And CR 707.10d's and CR 707.10e's answers whole, end to end: Zada, Hedron
-- Grinder's one copy per candidate and Ivy, Gleeful Spellthief's one copy on a
-- stated new target, the second of which is where "the copy isn't created" is
-- read off an illegal one. Radiate's candidates include players, and Precursor
-- Golem's "other" is not its source (all data/scenarios/copy).
--
-- And CR 707.12's copy of a CARD, made in the zone that card is in and then cast
-- (Parun.Engine.Resolve.Common's castableCopy, under Parun.Types.OfferCast's
-- `copied`): Mizzix's Mastery, whose exiled instant stays in exile while the copy
-- goes on the stack, and whose declined copy is swept by CR 704.5e
-- (data/scenarios/copy).
--
-- And CR 702.99's cipher, whose granted trigger casts a CR 707.12 copy of the
-- encoded card: Last Thoughts (data/scenarios/copy).
--
-- And CR 707.13's copy of a card defined by NAME, created outside the game and
-- then cast: Garth One-Eye (data/scenarios/copy, and garthSpec's unknown name).
--
-- And CR 707.14's copy of a card noted as it went face down: Magar of the
-- Magic Strings (data/scenarios/copy).
module Parun.CopySpec where

import qualified Data.Foldable as Foldable
import qualified Data.List as List
import qualified Data.List.NonEmpty as NonEmpty
import qualified Data.Map as Map
import qualified Data.Maybe as Maybe
import qualified Data.Ord as Ord
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Engine.Activatable as Activatable
import qualified Parun.Engine.Activate as Activate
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
import qualified Parun.Types.CardName as CardName
import qualified Parun.Types.CounterKind as CounterKind
import qualified Parun.Types.Face as Face
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.KickerDecision as KickerDecision
import qualified Parun.Types.Object as Object
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.OptionalDecision as OptionalDecision
import qualified Parun.Types.Phase as Phase
import qualified Parun.Types.PlayerChoice as PlayerChoice
import qualified Parun.Types.Printing as Printing
import qualified Parun.Types.Prompt as Prompt
import qualified Parun.Types.Recipient as Recipient
import qualified Parun.Types.Regenerability as Regenerability
import qualified Parun.Types.Settle as Settle
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.Source as Source
import qualified Parun.Types.Subtype as Subtype
import qualified Parun.Types.TapState as TapState
import qualified Parun.Types.TurnRegisters as TurnRegisters
import qualified Parun.Types.Zone as Zone

-- The battlefield objects whose PRINTED card has this name (a printed card is
-- unchanged by copying -- only the object's projected characteristics change).
printedOnBattlefield :: String -> GameState.GameState -> [ObjectId.ObjectId]
printedOnBattlefield name gs =
  let isIt oid = maybe False (\f -> Face.name f == CardName.MkCardName (Text.pack name)) (Game.faceOf oid gs)
   in filter isIt (Set.toList (GameState.battlefield gs))

-- Whether an object is still on the battlefield -- what a destroy is read
-- through, where printedOnBattlefield above answers by PRINTED name and so
-- cannot tell two copies of one card apart.
onBattlefield :: ObjectId.ObjectId -> GameState.GameState -> Bool
onBattlefield oid gs = Set.member oid (GameState.battlefield gs)

clonesOnBattlefield :: GameState.GameState -> [ObjectId.ObjectId]
clonesOnBattlefield = printedOnBattlefield "Clone"

cloneOnBattlefield :: GameState.GameState -> Maybe ObjectId.ObjectId
cloneOnBattlefield = Maybe.listToMaybe . clonesOnBattlefield

-- The highest-id (most recently entered) object in a list. Total (no partial
-- `maximum`): sort descending by Down, take the head via listToMaybe.
newest :: [ObjectId.ObjectId] -> Maybe ObjectId.ObjectId
newest = Maybe.listToMaybe . List.sortOn Ord.Down

-- Answers the as-enters copy choice with ONE NAMED object, whatever else is
-- legal, and delegates every other prompt to S.identityAnswer. Pinned rather
-- than searched (copyNewest's posture below) so that a mutation cannot be
-- repaired by the answerer finding some other legal source.
--
-- The same function serves the #222 case with an id that is not legal at all --
-- the lying interpreter. legalCopyTargets is the ONLY thing enforcing CR
-- 614.12a's same-batch exclusion, so an unchecked answer would let a Clone copy
-- something it may not.
copyNamed :: ObjectId.ObjectId -> Prompt.Prompt r -> r
copyNamed wanted p = case p of
  Prompt.ChooseCopyTarget {} -> Just wanted
  Prompt.OrderTriggers _ _ entries -> zipWith const [0 ..] entries
  Prompt.OrderDamage _ _ events -> zipWith const [0 ..] events
  _ -> S.identityAnswer p

copyNewest :: Prompt.Prompt r -> r
copyNewest p = case p of
  Prompt.ChooseCopyTarget _ _ _ legal -> newest legal
  Prompt.OrderTriggers _ _ entries -> zipWith const [0 ..] entries
  Prompt.OrderDamage _ _ events -> zipWith const [0 ..] events
  _ -> S.identityAnswer p

-- Aims a spell's one target slot at ONE PINNED id, whatever else is legal, and
-- orders any trigger batch as it arrives. Pinned rather than searched, `rites`'
-- posture: an answerer that looked for a legal creature would find the other one
-- after a mutation and repair the assertion.
targeting :: ObjectId.ObjectId -> Prompt.Prompt r -> r
targeting victim p = case p of
  Prompt.ChooseTargets _ _ _ sets -> Map.map (const (Set.singleton (Recipient.ToCreature victim))) sets
  Prompt.OrderTriggers _ _ entries -> zipWith const [0 ..] entries
  Prompt.OrderDamage _ _ events -> zipWith const [0 ..] events
  _ -> S.identityAnswer p

settle :: (forall r. Prompt.Prompt r -> r) -> GameState.GameState -> GameState.GameState
settle answer gs = snd (Engine.runGamePure answer gs Engine.settleForPriority)

-- Resolve the stack top (a permanent enters -- the copy choice is now made INSIDE
-- that resolution, CR 614.12a) AND run the settle boundary (so a 0/0 Clone with
-- nothing to copy dies to the CR 704.5f state-based action), under the given
-- answerer.
resolveAndSettle :: (forall r. Prompt.Prompt r -> r) -> GameState.GameState -> GameState.GameState
resolveAndSettle answer gs =
  snd (Engine.runGamePure answer gs (Stack.resolveTop >> Engine.settleForPriority))

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
spec s registry = Spec.describe s "Parun.Engine.Copy" $ do
  -- #222: an interpreter naming an id that was never offered must be refused --
  -- the Clone enters as a 0/0 and dies exactly as it does when it declines.
  --
  -- The Piker is on the board so the prompt is REALLY RAISED and really answered
  -- with the phantom; on an empty board there would be nothing eligible, the
  -- prompt would be skipped (#1512's elision), and this test would pass without
  -- the refusal ever running. The board is the "Clone copies a creature" scenario's board
  -- (data/scenarios/copy), so the only variable is the answer.
  Spec.it s "#222 a copy target that was never offered is refused" $ do
    piker <- S.printingOf s registry "Goblin Piker"
    clone <- S.printingOf s registry "Clone"
    let gs0 = Setup.emptyGame S.bothPlayers
        (_, board) = S.addPermanent piker S.alice gs0
        (_, staged) = S.spellOnStack clone S.alice board
        phantom = ObjectId.MkObjectId 9999
        resolved = resolveAndSettle (copyNamed phantom) staged
    Spec.assertEqWith s "the Clone copied nothing and died as a 0/0" (cloneOnBattlefield resolved) Nothing

  -- CR 303.4g's stack branch, as a pair differing in ONE thing: whether bob
  -- controls a creature. Bob's Betrayal ("enchant creature an opponent
  -- controls") is on alice's Balemurk Leech, so a copy alice controls can
  -- enchant only a creature of bob's. With none, the copy "is put into its
  -- owner's graveyard instead of entering the battlefield": the Leech's
  -- enchantment-enters trigger never fires and bob keeps his life. With one, the
  -- copy enters attached to it and the Leech drains bob.
  let betrayalBoard withBobCreature = do
        leech <- S.printingOf s registry "Balemurk Leech"
        betrayal <- S.printingOf s registry "Betrayal"
        piker <- S.printingOf s registry "Goblin Piker"
        copyEnchantment <- S.printingOf s registry "Copy Enchantment"
        let gs0 = Setup.emptyGame S.bothPlayers
            (leechId, withLeech) = S.addPermanent leech S.alice gs0
            (betrayalId, withBetrayal) = S.addPermanent betrayal S.bob withLeech
            attached = S.attach betrayalId leechId withBetrayal
            (bobPikerId, board) =
              if withBobCreature
                then let (pikerId, withPiker) = S.addPermanent piker S.bob attached in (Just pikerId, withPiker)
                else (Nothing, attached)
            (spellId, staged) = S.spellOnStack copyEnchantment S.alice board
            once = resolveAndSettle (copyNamed betrayalId) staged
            drained = if Foldable.null (TurnRegisters.stack (GameState.turn once)) then once else resolveAndSettle (copyNamed betrayalId) once
        pure (bobPikerId, spellId, staged, drained)
  Spec.it s "CR 303.4g Copy Enchantment copying Betrayal with nothing to enchant goes to the graveyard without entering" $ do
    (_, spellId, staged, after) <- betrayalBoard False
    Spec.assertEqWith s "the Leech never saw an enchantment enter: bob keeps his life" (S.lifeOf S.bob after) (S.lifeOf S.bob staged)
    Spec.assertEqWith s "Copy Enchantment is in alice's graveyard" (fmap (\oid -> fmap Face.name (Game.faceOf oid after)) (Game.zoneMembers Zone.Graveyard S.alice after)) [Just (CardName.MkCardName (Text.pack "Copy Enchantment"))]
    Spec.assertEqWith s "and the spell is gone from the stack" (Foldable.elem spellId (TurnRegisters.stack (GameState.turn after))) False
  Spec.it s "CR 303.4f Copy Enchantment copying Betrayal over a creature of bob's enters on it and the Leech drains" $ do
    (bobPikerId, _, staged, after) <- betrayalBoard True
    Spec.assertEqWith s "the Leech saw an enchantment enter: bob loses 1" (S.lifeOf S.bob after) (fmap (subtract 1) (S.lifeOf S.bob staged))
    Spec.assertEqWith
      s
      "the copy enchants bob's Piker"
      (fmap (\oid -> Game.lookupObject oid after >>= Object.attachedTo >>= Recipient.objectOf) (printedOnBattlefield "Copy Enchantment" after))
      [bobPikerId]

  Spec.it s "a copy of a copy resolves to the underlying creature (self-reference)" $ do
    piker <- S.printingOf s registry "Goblin Piker"
    clone <- S.printingOf s registry "Clone"
    let gs0 = Setup.emptyGame S.bothPlayers
        (_, board) = S.addPermanent piker S.alice gs0
        (_, stagedA) = S.spellOnStack clone S.alice board
        afterA = resolveAndSettle copyNewest stagedA
        (_, stagedB) = S.spellOnStack clone S.alice afterA
        afterB = resolveAndSettle copyNewest stagedB
        -- Both Clones now name "Clone"; the newest (highest id) is B.
        afterBId = newest (clonesOnBattlefield afterB)
    case afterBId of
      Nothing -> Spec.assertFailure s "no Clones on the battlefield"
      Just bId -> do
        Spec.assertEqWith s "the copy-of-a-copy is a 2/1" (Projection.powerOf bId afterB) $ Just 2
        Spec.assertBool s (Projection.isCreatureOf bId afterB) "the copy-of-a-copy is a creature"

  Spec.it s "a copy survives its source leaving the battlefield (CR 707.5 lock)" $ do
    piker <- S.printingOf s registry "Goblin Piker"
    clone <- S.printingOf s registry "Clone"
    let gs0 = Setup.emptyGame S.bothPlayers
        (pikerId, board) = S.addPermanent piker S.alice gs0
        (_, staged) = S.spellOnStack clone S.alice board
        resolved = resolveAndSettle copyNewest staged
        afterKill = S.runPure S.identityAnswer resolved (Event.destroy Settle.none Regenerability.Regenerable [pikerId])
    case cloneOnBattlefield afterKill of
      Nothing -> Spec.assertFailure s "Clone should survive the source's death"
      Just cloneId -> do
        Spec.assertEqWith s "the source is gone" (Set.member pikerId (GameState.battlefield afterKill)) False
        Spec.assertEqWith s "the Clone is still a 2/1" (Projection.powerOf cloneId afterKill) $ Just 2
        Spec.assertEqWith s "the Clone is still 1 toughness" (Projection.toughnessOf cloneId afterKill) $ Just 1

-- Answer a ChooseTargets by FILTERING the offered set down to one recipient,
-- never by building one: CR 608.2b re-reads what was chosen, and a hand-built
-- Recipient.ToObject of the same permanent is a different recipient that the
-- re-read drops with no error.
pinTarget :: Recipient.Recipient -> Prompt.Prompt r -> r
pinTarget recipient p = case p of
  Prompt.ChooseTargets _ _ _ asked -> fmap (\(_, offered) -> Set.filter (== recipient) offered) asked
  _ -> S.identityAnswer p

-- Promises a gift to carol, FILTERED out of the offer: bob heads it, so carol
-- is the answer the fallback would not give.
promisesCarol :: Prompt.Prompt r -> r
promisesCarol p = case p of
  Prompt.ChooseKicker {} -> KickerDecision.Pays 1
  Prompt.ChooseOpponent _ _ _ (Just PlayerChoice.Promised {}) offered -> Maybe.fromMaybe (NonEmpty.head offered) (Foldable.find (== S.carol) (NonEmpty.toList offered))
  _ -> S.identityAnswer p

-- The stack's top object, which after a cast is the spell just cast.
topOfStack :: GameState.GameState -> Maybe ObjectId.ObjectId
topOfStack = Maybe.listToMaybe . (TurnRegisters.stack . GameState.turn)

-- Resolve one object and settle: CR 704 runs between resolutions, which is
-- where CR 704.5e removes a resolved copy.
resolveOne :: (forall r. Prompt.Prompt r -> r) -> GameState.GameState -> GameState.GameState
resolveOne answer gs = snd (Engine.runGamePure answer gs (Stack.resolveTop >> Engine.settleForPriority))

-- Synthetic Mimicry's announcement, pinned per slot name and FILTERED out of the
-- offered set for pinTarget's reason: `subject` becomes a copy of `original`.
aimMimicry :: ObjectId.ObjectId -> ObjectId.ObjectId -> Prompt.Prompt r -> r
aimMimicry subjectId originalId p = case p of
  Prompt.ChooseTargets _ _ _ asked ->
    Map.mapWithKey
      ( \slot (_, offered) ->
          let wanted = if slot == SlotName.MkSlotName (Text.pack "subject") then subjectId else originalId
           in Set.filter ((==) (Just wanted) . Recipient.objectOf) offered
      )
      asked
  _ -> S.identityAnswer p

copySpellSpec :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> n ()
copySpellSpec s registry = Spec.describe s "Parun.Engine.Copy" $ do
  -- CR 707.2 with CR 702.174a: the opponent a gift was promised to is a choice
  -- made when casting, so a Divination that becomes a copy of Crumb and Get It
  -- promised to carol gives carol the copy's Food too.
  Spec.it s "CR 707.2 a spell that becomes a copy of a promised Crumb and Get It gives the same opponent a Food" $ do
    island <- S.printingOf s registry "Island"
    plains <- S.printingOf s registry "Plains"
    divination <- S.printingOf s registry "Divination"
    crumb <- S.printingOf s registry "Crumb and Get It"
    bears <- S.printingOf s registry "Grizzly Bears"
    mimicry <- S.printingOf s registry "Synthetic Mimicry"
    let lands = S.landsFor plains S.alice 1 (S.landsFor island S.alice 5 S.threePlayerGame)
        withBears = snd (S.addPermanent bears S.alice lands)
        (withDivination, divinationId) = S.handOne divination withBears
        (crumbId, withCrumb) = S.addHandCard crumb S.alice withDivination
        (mimicryId, board) = S.addHandCard mimicry S.alice withCrumb
        cast1 = snd (Engine.runGamePure S.identityAnswer board (S.cast S.alice divinationId))
        cast2 = snd (Engine.runGamePure promisesCarol cast1 (S.cast S.alice crumbId))
        foods gs = Foldable.length (filter (\o -> Set.member Subtype.Food (Projection.subtypesOf o gs)) (Game.zoneMembers Zone.Battlefield S.carol gs))
    case (topOfStack cast1, topOfStack cast2) of
      (Just divinationSpell, Just crumbSpell) | divinationSpell /= crumbSpell -> do
        let cast3 = snd (Engine.runGamePure (aimMimicry divinationSpell crumbSpell) cast2 (S.cast S.alice mimicryId))
            -- Mimicry, then Crumb and Get It, then the copy.
            afterCrumb = resolveOne S.identityAnswer (resolveOne S.identityAnswer cast3)
            after = resolveOne S.identityAnswer afterCrumb
        Spec.assertEqWith s "CR 702.174d carol created the copy's Food as well as the original's" (foods after) 2
        Spec.assertEqWith s "the original alone gave her one" (foods afterCrumb) 1
      _ -> Spec.assertFailure s "the spells never reached the stack"

-- Resolve until the stack is empty. The two readings of a copy's targets put
-- DIFFERENT numbers of objects on the stack -- one ward trigger more under the
-- rule -- so a fixed count of resolutions would leave the two boards at
-- different depths and the assertion would be reading two different moments.
drainStack :: (forall r. Prompt.Prompt r -> r) -> GameState.GameState -> GameState.GameState
drainStack answer =
  let go fuel gs
        | fuel <= 0 || Foldable.null (TurnRegisters.stack (GameState.turn gs)) = gs
        | otherwise = go (fuel - 1) (resolveOne answer gs)
   in go (10 :: Int)

-- CR 115.1's "targets only a single ..." NARROWED by a description of the one
-- target, end to end: Leyline of Resonance {2}{R}{R} Enchantment, "If this card
-- is in your opening hand, you may begin the game with it on the battlefield.
-- Whenever you cast an instant or sorcery spell that targets only a single
-- creature you control, copy that spell. You may choose new targets for the
-- copy." (data/cards/leyline-of-resonance.json, Oracle text verified
-- 2026-09-05.)
--
-- The spell alice casts is Angelic Edict, whose slot names CR 110.1's PERMANENT
-- pool, so its one target is a Recipient.ToObject. That is deliberate: the
-- condition is answered off the TARGET's own view, so a "target permanent" spell
-- aimed at a creature satisfies "a single creature" exactly as a "target
-- creature" spell does, which is what the printed template asks and what the
-- recipient tag alone could not say.
--
-- Two boards differing in ONE thing -- which creature the Edict names -- carry
-- the "you control" half: alice's own Spider on one, bob's Piker on the other,
-- with carol sitting out so the three roles stay apart.
leylineOfResonanceSpec :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> n ()
leylineOfResonanceSpec s registry =
  let boardOf = do
        plains <- S.printingOf s registry "Plains"
        leyline <- S.printingOf s registry "Leyline of Resonance"
        spider <- S.printingOf s registry "Giant Spider"
        berserkers <- S.printingOf s registry "Berserkers of Blood Ridge"
        piker <- S.printingOf s registry "Goblin Piker"
        edict <- S.printingOf s registry "Angelic Edict"
        let lands = S.landsFor plains S.alice 5 S.threePlayerGame
            (_, g1) = S.addPermanent leyline S.alice lands
            (spiderId, g2) = S.addPermanent spider S.alice g1
            (berserkersId, g3) = S.addPermanent berserkers S.alice g2
            (pikerId, g4) = S.addPermanent piker S.bob g3
            (edictId, g5) = S.addHandCard edict S.alice g4
        pure (spiderId, berserkersId, pikerId, edictId, g5)
      -- Pin one announcement by FILTERING the offered set, never by building a
      -- recipient: CR 608.2b re-reads what was chosen. Reaches the cast and CR
      -- 707.10c's re-target prompt alike, so each phase below is run with its
      -- own.
      aimAt :: ObjectId.ObjectId -> Prompt.Prompt r -> r
      aimAt oid p = case p of
        Prompt.ChooseTargets _ _ _ asked -> fmap (\(_, offered) -> Set.filter ((== Just oid) . Recipient.objectOf) offered) asked
        Prompt.ChooseOptional {} -> OptionalDecision.Exercises
        _ -> S.identityAnswer p
      -- alice casts the Edict at `victim`, CR 603.3b puts any trigger above it,
      -- and that trigger alone resolves -- the moment the copy either exists or
      -- does not. CR 707.10c's prompt then aims the copy at `newTarget`.
      afterTrigger victim newTarget edictId board =
        let cast =
              snd
                ( Engine.runGamePure
                    (aimAt victim)
                    board
                      { GameState.turn =
                          (GameState.turn board)
                            { TurnRegisters.priority = Just S.alice
                            }
                      }
                    (S.cast S.alice edictId)
                )
         in resolveOne (aimAt newTarget) (snd (Engine.runGamePure S.identityAnswer cast Engine.settleForPriority))
   in Spec.describe s "Parun.Engine.Copy" . Spec.it s "CR 115.1 the trigger reads the one target's own description, not the pool its slot named" $ do
        (spiderId, berserkersId, pikerId, edictId, board) <- boardOf
        let ownRun = drainStack S.identityAnswer (afterTrigger spiderId berserkersId edictId board)
            othersRun = drainStack S.identityAnswer (afterTrigger pikerId berserkersId edictId board)
            standing gs = (onBattlefield spiderId gs, onBattlefield berserkersId gs, onBattlefield pikerId gs)
        -- The fixture's own precondition: all three creatures are on the
        -- battlefield to start with, so every read below is of a change.
        Spec.assertEqWith s "all three creatures start on the battlefield" (standing board) (True, True, True)
        Spec.assertEqWith s "CR 115.1 alice's Spider is one creature she controls, so the copy exiled the Berserkers too" (standing ownRun) (False, False, True)
        Spec.assertEqWith s "CR 115.1 bob's Piker is not, so no copy was made and both of alice's creatures stand" (standing othersRun) (True, True, False)
        Spec.assertBool s (spiderId /= berserkersId && berserkersId /= pikerId) "the three creatures are distinct objects"

-- CR 707.13 on Garth One-Eye {W}{U}{B}{R}{G}, "{T}: Choose a card name that
-- hasn't been chosen from among Disenchant, Braingeyser, Terror, Shivan Dragon,
-- Regrowth, and Black Lotus. Create a copy of the card with the chosen name. You
-- may cast the copy. (You still pay its costs.)" (Oracle text and rulings checked
-- on Scryfall, 2026-09-23). The cast, declined and spent-name cases are
-- data/scenarios/copy/cr-707-13-*; this one answers CR 108.1's lookup from a
-- reference lacking the name, which no scenario's card data does.
garthSpec :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> n ()
garthSpec s registry = Spec.describe s "GarthOneEye" $ do
  Spec.it s "CR 707.13 a name the reference does not know makes no copy" $ do
    garth <- S.printingOf s registry "Garth One-Eye"
    let (garthId, board) = garthBoard garth (Setup.emptyGame S.bothPlayers)
        unknown = activateGarth (naming [] lotusName OptionalDecision.Exercises) garthId board
        copies gs = filter (\o -> case Object.source o of Source.OfCardCopy _ -> True; _ -> False) (Map.elems (GameState.objects gs))
    Spec.assertEqWith s "unknown: nothing was cast" (Foldable.length (TurnRegisters.stack (GameState.turn unknown)), Foldable.length (copies unknown)) (0, 0)

lotusName :: CardName.CardName
lotusName = CardName.MkCardName (Text.pack "Black Lotus")

-- alice's settled Garth in her main phase, with priority.
garthBoard :: Printing.Printing -> GameState.GameState -> (ObjectId.ObjectId, GameState.GameState)
garthBoard garth gs =
  let (garthId, withGarth) = S.addPermanent garth S.alice gs
   in ( garthId,
        withGarth
          { GameState.turn =
              (GameState.turn withGarth)
                { TurnRegisters.phase = Phase.PrecombatMain,
                  TurnRegisters.activePlayer = S.alice,
                  TurnRegisters.priority = Just S.alice
                }
          }
      )

-- Activates Garth's one ability and resolves it.
activateGarth :: (forall r. Prompt.Prompt r -> r) -> ObjectId.ObjectId -> GameState.GameState -> GameState.GameState
activateGarth answer garthId board = case Activatable.abilitiesFor garthId board of
  [ability] -> S.runPure answer board (Activate.activateAbility S.alice garthId ability >> Stack.resolveTop)
  _ -> board

-- Names `name` when a card name is asked for, answers CR 108.1's lookup from
-- `reference` alone, and takes or declines the offered cast.
naming :: [Printing.Printing] -> CardName.CardName -> OptionalDecision.OptionalDecision -> Prompt.Prompt r -> r
naming reference name decision p = case p of
  Prompt.ChooseCardName {} -> name
  Prompt.LookUpCard wanted -> fmap Printing.card (Foldable.find ((== wanted) . S.printingName) reference)
  Prompt.OfferedCast {} -> decision
  _ -> S.identityAnswer p

-- CR 707.2c / 611.3a: Metamorphic Alteration's "Enchanted creature is a copy
-- of the chosen creature", a static ability's copy effect. Its copiable values
-- are fixed as it first applies, and it applies to whatever the Aura enchants.
-- The board: alice's tapped Goblin Piker (2/1) with a +1/+1 counter and Unholy
-- Strength (+2/+1), her War Mammoth (3/3) and Grizzly Bears (2/2), and two
-- Islands, four of them left for a Mirrorweave. The Aura is cast on the Piker
-- choosing the Mammoth, the second of three candidates, so the fallback first
-- candidate cannot stand in for it.
metamorphicAlterationSpec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
metamorphicAlterationSpec s registry = Spec.describe s "Parun.Engine.Copy" $ do
  let enchantedBoard = do
        island <- S.printingOf s registry "Island"
        piker <- S.printingOf s registry "Goblin Piker"
        mammoth <- S.printingOf s registry "War Mammoth"
        bears <- S.printingOf s registry "Grizzly Bears"
        unholy <- S.printingOf s registry "Unholy Strength"
        alteration <- S.printingOf s registry "Metamorphic Alteration"
        let (pikerId, g1) = S.addPermanent piker S.alice (S.landsInPlay island 6)
            (mammothId, g2) = S.addPermanent mammoth S.alice g1
            (bearsId, g3) = S.addPermanent bears S.alice g2
            (unholyId, g4) = S.addPermanent unholy S.alice g3
            g5 = S.addCounter CounterKind.PlusOnePlusOne 1 pikerId (S.attach unholyId pikerId g4)
            board = g5 {GameState.objects = Map.adjust (\o -> o {Object.tapped = TapState.Tapped}) pikerId (GameState.objects g5)}
            (withSpell, spellId) = S.handOne alteration board
            answer :: Prompt.Prompt r -> r
            answer p = case p of
              Prompt.ChooseTargets _ _ _ sets -> fmap (Set.filter ((==) (Just pikerId) . Recipient.objectOf) . snd) sets
              Prompt.ChoosePermanent _ _ _ candidates _ _ -> if Foldable.elem mammothId candidates then mammothId else NonEmpty.head candidates
              _ -> S.identityAnswer p
            cast = snd (Engine.runGamePure answer withSpell (S.cast S.alice spellId))
            resolved = resolveAndSettle answer cast
            auraId = Foldable.find (\oid -> fmap Object.attachedTo (Game.lookupObject oid resolved) == Just (Just (Recipient.ToCreature pikerId)) && oid /= unholyId) (Set.toList (GameState.battlefield resolved))
        pure (pikerId, mammothId, bearsId, auraId, resolved)
      named name = Set.singleton (CardName.MkCardName (Text.pack name))

  Spec.it s "CR 707.2 Metamorphic Alteration makes the enchanted creature a copy, keeping its counters, Auras and status" $ do
    (pikerId, mammothId, _, auraId, resolved) <- enchantedBoard
    Spec.assertEqWith s "the Piker is named War Mammoth" (Projection.namesOf pikerId resolved) (named "War Mammoth")
    Spec.assertEqWith s "with the Mammoth's 3/3 under its counter and Unholy Strength" (S.powerToughnessOf pikerId resolved) (Just (6, 5))
    Spec.assertEqWith s "still tapped" (fmap Object.tapped (Game.lookupObject pikerId resolved)) (Just TapState.Tapped)
    Spec.assertEqWith s "the chosen Mammoth is itself" (S.powerToughnessOf mammothId resolved) (Just (3, 3))
    Spec.assertBool s (Maybe.isJust auraId) "the Aura enchants the Piker"
    -- CR 707.2c: fixed as the effect first applied, so the Mammoth leaving
    -- changes nothing.
    let mammothGone = S.runPure S.identityAnswer resolved (Event.destroy Settle.none Regenerability.Regenerable [mammothId])
    Spec.assertEqWith s "the Mammoth destroyed, the Piker is still a War Mammoth" (Projection.namesOf pikerId mammothGone) (named "War Mammoth")
    Spec.assertEqWith s "and still 6/5" (S.powerToughnessOf pikerId mammothGone) (Just (6, 5))
    -- CR 611.3b: the Aura gone, the Piker is itself again.
    let auraGone = S.runPure S.identityAnswer mammothGone (Event.destroy Settle.none Regenerability.Regenerable (Maybe.maybeToList auraId))
    Spec.assertEqWith s "the Aura destroyed, the Piker is a Goblin Piker again" (Projection.namesOf pikerId auraGone) (named "Goblin Piker")
    Spec.assertEqWith s "2/1 under its counter and Unholy Strength" (S.powerToughnessOf pikerId auraGone) (Just (5, 3))

  -- CR 611.3a: the effect applies to whatever the Aura enchants, so moving it
  -- moves the copy.
  Spec.it s "CR 611.3a Metamorphic Alteration moved to another creature takes the copy with it" $ do
    (pikerId, _, bearsId, auraId, resolved) <- enchantedBoard
    let moved = S.runPure S.identityAnswer resolved (Foldable.for_ auraId (\aura -> Event.attach aura (Recipient.ToCreature bearsId)))
    Spec.assertEqWith s "the Bears are a War Mammoth" (Projection.namesOf bearsId moved) (named "War Mammoth")
    Spec.assertEqWith s "and 3/3" (S.powerToughnessOf bearsId moved) (Just (3, 3))
    Spec.assertEqWith s "the Piker is a Goblin Piker again" (Projection.namesOf pikerId moved) (named "Goblin Piker")
    Spec.assertEqWith s "2/1 under its counter and Unholy Strength" (S.powerToughnessOf pikerId moved) (Just (5, 3))
