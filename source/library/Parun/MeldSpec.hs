{-# LANGUAGE GADTs #-}
{-# LANGUAGE RankNTypes #-}
{-# LANGUAGE Safe #-}
{-# OPTIONS_GHC -O0 #-}

-- Covers CR 713.1's meld cards: Parun.Types.Layout's Meld arm and the
-- Parun.Engine.Card functions that read it. A meld card carries its front face
-- alone (CR 713.1b), so what this spec pins first is that the front face plays
-- exactly as a one-faced card's does -- the mana ability and the targeted grant
-- printed on Hanweir Battlements, reached through Parun.Engine.Cost.tapForMana
-- and Parun.Engine.Activate.activateAbility. Then the melding ability itself --
-- Parun.Types.Effect's Meld opcode, Parun.Engine.Event.Meld.meld and the CR 608.2d
-- choice its exile makes -- driven through the printed card.
--
-- Hanweir Battlements and Hanweir Garrison are the pair most cases use, and the
-- Battlements is the half CR 713.1a puts the melding ability on. Graf Rats and
-- Midnight Scavengers are the second pair, which CR 701.42b's pair membership
-- needs.
module Parun.MeldSpec where

import qualified Control.Monad as Monad
import qualified Data.Foldable as Foldable
import qualified Data.List as List
import Data.List.NonEmpty (NonEmpty ((:|)))
import qualified Data.List.NonEmpty as NonEmpty
import qualified Data.Map as Map
import qualified Data.Maybe as Maybe
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Numeric.Natural as Natural
import qualified Parun.Engine.Activate as Activate
import qualified Parun.Engine.Ante as Ante
import qualified Parun.Engine.Binding as Binding
import qualified Parun.Engine.Engine as Engine
import qualified Parun.Engine.Event.Binding as Event
import qualified Parun.Engine.Event.Destruction as Event
import qualified Parun.Engine.Game as Game
import qualified Parun.Engine.Projection as Projection
import qualified Parun.Engine.Resolve.Effect as Resolve
import qualified Parun.Engine.Setup as Setup
import qualified Parun.Engine.Stack as Stack
import qualified Parun.Registry as Registry
import qualified Parun.Spec as Spec
import qualified Parun.Support as S
import qualified Parun.Types.ActingPermanent as ActingPermanent
import qualified Parun.Types.Batching as Batching
import qualified Parun.Types.Card as Card
import qualified Parun.Types.CardIdentity as CardIdentity
import qualified Parun.Types.CardName as CardName
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.CommandZoneDecision as CommandZoneDecision
import qualified Parun.Types.ComponentCard as ComponentCard
import qualified Parun.Types.Daytime as Daytime
import qualified Parun.Types.Effect as Effect
import qualified Parun.Types.EntryRiders as EntryRiders
import qualified Parun.Types.Filter as Filter.Type
import qualified Parun.Types.GameEvent as GameEvent
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.GrantedAbility as GrantedAbility
import qualified Parun.Types.LeavesZoneTrigger as LeavesZoneTrigger
import qualified Parun.Types.LoggedEvent as LoggedEvent
import qualified Parun.Types.Meld as Meld
import qualified Parun.Types.MeldSource as MeldSource
import qualified Parun.Types.MergeComponent as MergeComponent
import qualified Parun.Types.Moved as Moved
import qualified Parun.Types.Object as Object
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.ObjectRef as ObjectRef
import qualified Parun.Types.OwnershipChange as OwnershipChange
import qualified Parun.Types.Phase as Phase
import qualified Parun.Types.Player as Player
import qualified Parun.Types.Printing as Printing
import qualified Parun.Types.PrintingId as PrintingId
import qualified Parun.Types.ProjectedCharacteristics as PC
import qualified Parun.Types.Prompt as Prompt
import qualified Parun.Types.Recipient as Recipient
import qualified Parun.Types.Regenerability as Regenerability
import qualified Parun.Types.Settle as Settle
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.Source as Source
import qualified Parun.Types.Subtype as Subtype
import qualified Parun.Types.TriggerCondition as TriggerCondition
import qualified Parun.Types.TurnRegisters as TurnRegisters
import qualified Parun.Types.Zone as Zone
import qualified Parun.Types.ZoneChange as ZoneChange

-- CR 605.3a's mana window opens before the rest of the cost is paid, and it
-- offers Hanweir Battlements itself -- a land whose own "{T}: Add {C}" is on the
-- same permanent whose {T} the ability being paid still needs. A payer who takes
-- it can no longer pay that {T} (CR 107.5) and loses the whole activation, which
-- Parun.CostSpec's "CR 107.5 tapping the source for mana loses its own {T}" pins.
-- So every board here answers with the first offer that is NOT that permanent,
-- named by identity rather than by index, and with nothing at all when it is the
-- only offer -- which fails the payment loudly rather than repairing it.
--
-- Wraps an inner answerer rather than replacing one, so each case keeps whatever
-- it decided about its other prompts.
sparing :: ObjectId.ObjectId -> (forall a. Prompt.Prompt a -> a) -> Prompt.Prompt r -> r
sparing oid inner p = case p of
  Prompt.ChooseManaSource _ _ _ candidates _ -> Foldable.find (/= oid) (NonEmpty.toList candidates)
  _ -> inner p

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
spec s registry = Spec.describe s "Meld" $ do
  -- CR 701.42a: "the resulting permanent is a single object represented by two
  -- cards", and Game.componentsOf is the one reader that can name them. Pure and
  -- over a hand-built Source rather than a board, because the classifier is the
  -- shared thing CR 202.3c, CR 713.8 and CR 701.27h each read: the components in
  -- the order the meld recorded them, and nothing at all for a source that one
  -- card represents.
  Spec.it s "CR 701.42a the cards representing a melded permanent, and none for anything else" $ do
    let garrison = PrintingId.MkPrintingId 9
        battlements = PrintingId.MkPrintingId 10
        township =
          Source.OfMeld
            MeldSource.MkMeldSource
              { MeldSource.result = PrintingId.MkPrintingId 8,
                MeldSource.components = ComponentCard.MkComponentCard garrison Nothing Nothing :| [ComponentCard.MkComponentCard battlements Nothing Nothing]
              }
    Spec.assertEqWith s "the two cards, in order" (Game.componentsOf township) (Seq.fromList [MergeComponent.OfCard (ComponentCard.MkComponentCard garrison Nothing Nothing), MergeComponent.OfCard (ComponentCard.MkComponentCard battlements Nothing Nothing)])
    -- CR 713.5c: the combined back face is NOT one of them, so a reader summing
    -- the components under CR 202.3c cannot pick up the result's own cost.
    Spec.assertBool s (Seq.null (Seq.filter ((== PrintingId.MkPrintingId 8) . Game.printingOfComponent) (Game.componentsOf township))) "the result is not a component"
    Spec.assertEqWith s "CR 108.2 an ordinary card represents only itself" (Game.componentsOf (Source.OfCard garrison)) Seq.empty
  -- CR 701.42a's verb: "put them ONTO the battlefield", which a permanent already
  -- there cannot be. The board differs from the positive case in ONE thing -- the
  -- Battlements is on the battlefield rather than in exile -- and the refusal is
  -- rule 701.42c's, so the Garrison is left in exile and the Battlements is left
  -- alone rather than deleted with no zone change (CR 603.6c).
  Spec.it s "CR 701.42a a card already on the battlefield cannot be put onto it, so nothing melds" $ do
    battlements <- S.printingOf s registry "Hanweir Battlements"
    garrison <- S.printingOf s registry "Hanweir Garrison"
    piker <- S.printingOf s registry "Goblin Piker"
    let base = Setup.emptyGame S.bothPlayers
        (bId, g1) = S.addPermanent battlements S.alice base
        (gId, g2) = S.addExiledCard garrison S.alice g1
        slot = SlotName.MkSlotName (Text.pack "melding")
        bound = Map.singleton slot (Set.fromList [Recipient.ToObject bId, Recipient.ToObject gId])
        effect = Effect.Meld (Meld.MkMeld (ObjectRef.InSlot slot) (Printing.card piker) EntryRiders.defaultValue)
        after = S.runPure S.identityAnswer g2 (Resolve.applyEffect S.noSource S.noSource S.alice bound Map.empty effect)
    Spec.assertEqWith s "the Garrison is still in exile" (Game.zoneMembers Zone.Exile S.alice after) [gId]
    Spec.assertEqWith s "the Battlements is still the only permanent" (Set.toList (GameState.battlefield after)) [bId]

  -- CR 701.42a / CR 713.6: the two cards leave exile as ONE event, which names
  -- both. Synthetic Exile Tally ("Whenever one or more cards leave exile, you gain
  -- 1 life for each of them.") is the reader, no printing firing on a card
  -- leaving exile; it carries no filter, so CR 603.10's reach cannot bite.
  --
  -- THE DISCRIMINATION is alice's life: 22 when the meld's entry names both
  -- departures, 21 when it names the first card alone. A per-card reading firing
  -- twice at 1 each also reaches 22, which the trigger count tells apart; that
  -- count being 1 and not 3 also shows the two battlefield-to-exile moves before
  -- the meld never fire an exile-departure condition.
  Spec.it s "CR 701.42a a one-or-more-cards-leave-exile trigger counts both melded cards" $ do
    battlements <- S.printingOf s registry "Hanweir Battlements"
    garrison <- S.printingOf s registry "Hanweir Garrison"
    mountain <- S.printingOf s registry "Mountain"
    tally <- S.printingOf s registry "Synthetic Exile Tally"
    let (_, g0) = S.addPermanent tally S.alice (Setup.emptyGame S.bothPlayers)
        (bId, g1) = S.addPermanent battlements S.alice g0
        (gId, g2) = S.addPermanent garrison S.alice g1
        board = readyFor mountain g2
    case Projection.abilitiesOf bId board of
      [_, _, melding] -> do
        let resolved = S.runPure (sparing bId S.identityAnswer) board (do Activate.activateAbility S.alice bId melding; Stack.resolveTop)
            placed = S.runPure S.identityAnswer resolved Engine.settleForPriority
            after = S.runPure S.identityAnswer placed Stack.resolveTop
            movesBetween from to =
              do
                GameEvent.Moved m <- fmap LoggedEvent.event (Foldable.toList (TurnRegisters.events (GameState.turn resolved)))
                Monad.guard (ZoneChange.from (Moved.change m) == from)
                Monad.guard (ZoneChange.to (Moved.change m) == to)
                pure m
            entries = movesBetween Zone.Exile Zone.Battlefield
            -- CR 400.7: the incarnations the printed "exile them" minted, which
            -- are what the meld then takes out of exile.
            exiled = List.sort (fmap (ZoneChange.object . Moved.change) (movesBetween Zone.Battlefield Zone.Exile))
            -- Hanweir Garrison's exiled incarnation, the one creature card.
            exiledGarrison = fmap (ZoneChange.object . Moved.change) (filter ((== gId) . ZoneChange.departed . Moved.change) (movesBetween Zone.Battlefield Zone.Exile))
        Spec.assertEqWith s "CR 701.42a alice gained 2 life, one for each card that left exile" (S.lifeOf S.alice after) (Just 22)
        -- The proxies, AFTER the assertion above so neither can absorb a
        -- mutation aimed at the departures.
        Spec.assertEqWith s "exactly one trigger reached the stack" (Foldable.length (TurnRegisters.stack (GameState.turn placed))) 1
        Spec.assertEqWith s "the one entry names both exiled cards as departed" (fmap (List.sort . Foldable.toList . Moved.departures) entries, Foldable.length exiled) ([exiled], 2)
        Spec.assertEqWith s "setup: alice started at 20" (S.lifeOf S.alice board) (Just 20)
        -- CR 603.2c's "that many" counts the cards the FILTER admits: the same
        -- entry read under a creature-card filter binds 1, Hanweir Garrison
        -- being the one creature and Hanweir Battlements a land, and "those
        -- cards" names the Garrison alone.
        let creatures = TriggerCondition.LeavesZone (LeavesZoneTrigger.self Zone.Exile) {LeavesZoneTrigger.card = ActingPermanent.Matching (Filter.Type.HasCardType CardType.Creature), LeavesZoneTrigger.batching = Batching.OneOrMore}
        Spec.assertEqWith
          s
          "a creature-card filter admits one of the two departures"
          (fmap (Event.eventBindings resolved Nothing Map.empty bId S.alice creatures . GameEvent.Moved) entries)
          [Map.fromList [(Binding.eventAmount, Binding.toAmount 1), (Binding.departedPermanent, Binding.toObjects (Seq.fromList exiledGarrison))]]
      abilities -> Spec.assertFailure s ("expected three activated abilities on Hanweir Battlements, got " <> show (Foldable.length abilities))
  -- CR 608.2f: "some spells and abilities include actions taken on multiple
  -- players and/or objects. In most cases, each such action is processed
  -- simultaneously." The printed "exile them" is one such action over two
  -- permanents, so the two departures share ONE Parun.Types.EventGroup -- which is
  -- what CR 603.2c's batch conditions and CR 603.10a's look-back read, and what
  -- two separate move instructions could not produce however they were ordered.
  --
  -- The board is the melding case above's, and the LOG is what the batch is read
  -- off: of the batch arms Parun.Types.TriggerCondition has over a DEPARTURE,
  -- A OneOrMore Leaves takes no exile, and no card in
  -- data/cards/ spells a batch LeavesZone out of the battlefield.
  Spec.it s "CR 608.2f the pair leaves the battlefield in one event" $ do
    battlements <- S.printingOf s registry "Hanweir Battlements"
    garrison <- S.printingOf s registry "Hanweir Garrison"
    mountain <- S.printingOf s registry "Mountain"
    let (bId, g1) = S.addPermanent battlements S.alice (Setup.emptyGame S.bothPlayers)
        (gId, g2) = S.addPermanent garrison S.alice g1
        board = readyFor mountain g2
    case Projection.abilitiesOf bId board of
      [_, _, melding] -> do
        let after = S.runPure (sparing bId S.identityAnswer) board (do Activate.activateAbility S.alice bId melding; Stack.resolveTop)
            -- Every departure from the battlefield to exile the log holds, each
            -- paired with the group it was stamped with.
            departures =
              Maybe.mapMaybe
                ( \logged -> case LoggedEvent.event logged of
                    GameEvent.Moved m
                      | ZoneChange.from (Moved.change m) == Zone.Battlefield,
                        ZoneChange.to (Moved.change m) == Zone.Exile ->
                          Just (LoggedEvent.group logged, ZoneChange.departed (Moved.change m))
                    _ -> Nothing
                )
                (Foldable.toList (TurnRegisters.events (GameState.turn after)))
        Spec.assertEqWith
          s
          "CR 608.2f both halves departed, and the two departures carry one EventGroup"
          (List.sort (fmap snd departures), Set.size (Set.fromList (fmap fst departures)))
          (List.sort [bId, gId], 1)
        -- The control the assertion above needs: this log DOES mint more than one
        -- group, so "one distinct group" is a claim about the exile rather than
        -- about a log that never advances the counter.
        Spec.assertBool
          s
          (Set.size (Set.fromList (fmap LoggedEvent.group (Foldable.toList (TurnRegisters.events (GameState.turn after))))) > 1)
          "the log carries more than one EventGroup"
        -- And the batch still melds: the slot the one move bound is what CR
        -- 701.42a's opcode reads (CR 400.7j).
        Spec.assertEqWith s "and the pair still melds into Hanweir, the Writhing Township" (S.countOnBattlefieldByName townshipName S.alice after) 1
      abilities -> Spec.assertFailure s ("expected three activated abilities on Hanweir Battlements, got " <> show (Foldable.length abilities))

  -- CR 713.1c asked of the OBJECT rather than of a card, which is the whole of
  -- the rule: the melded permanent's own card is the interned combined face (CR
  -- 713.5c), and nothing about that card says what pair it came from. So the
  -- board is the opcode-level meld with a DOUBLE-FACED card standing in for the
  -- combined face -- Parun.Engine.Card.turnedOver would turn a Thraben Gargoyle
  -- over on sight -- and the only thing refusing is the two cards representing
  -- the permanent.
  --
  -- The stand-in is the same liberty the opcode cases above take (the combined
  -- face is card DATA the opcode carries); no printed meld pair combines into a
  -- double-faced card, so this is the board that makes the rule readable rather
  -- than a board Magic can reach.
  Spec.it s "CR 713.1c a melded permanent refuses the turn its own card would allow" $ do
    battlements <- S.printingOf s registry "Hanweir Battlements"
    garrison <- S.printingOf s registry "Hanweir Garrison"
    gargoyle <- S.printingOf s registry "Thraben Gargoyle"
    let (_, _, after) = melded battlements garrison gargoyle
    case Set.toList (GameState.battlefield after) of
      [meldedId] -> do
        let turned = transforming [meldedId] after
            (loneId, alone) = S.addPermanent gargoyle S.alice (Setup.emptyGame S.bothPlayers)
        Spec.assertEqWith s "CR 713.1c the melded permanent did not turn over" (Projection.namesOf meldedId turned) (Set.singleton (CardName.MkCardName (Text.pack "Thraben Gargoyle")))
        Spec.assertEqWith s "CR 713.5c nor did its 2/2 become the back face's 4/2" (S.powerToughnessOf meldedId turned) (Just (2, 2))
        Spec.assertEqWith s "nor its type line" (PC.subtypes (Projection.project meldedId turned)) (Set.singleton Subtype.Gargoyle)
        -- The pair: the same card, one card representing it, same instruction.
        -- CR 701.27a turns that one over, so the refusal above is the meld's.
        Spec.assertEqWith s "CR 701.27a an ordinary Thraben Gargoyle turns over" (Projection.namesOf loneId (transforming [loneId] alone)) (Set.singleton (CardName.MkCardName (Text.pack "Stonewing Antagonizer")))
        -- CR 713.1c and CR 712.7 both name converting beside transforming, and CR
        -- 701.28g says a permanent that can't transform can't convert either. So
        -- the other opcode gets the same board and the same pair: the melded
        -- permanent refuses, and the lone Gargoyle -- one card, same card --
        -- turns over, which is what keeps the refusal from being a convert that
        -- does nothing anywhere.
        Spec.assertEqWith s "CR 701.28g/712.7 nor does an instruction to convert turn it over" (Projection.namesOf meldedId (converting [meldedId] after)) (Set.singleton (CardName.MkCardName (Text.pack "Thraben Gargoyle")))
        Spec.assertEqWith s "CR 701.28a while an ordinary Thraben Gargoyle converts" (Projection.namesOf loneId (converting [loneId] alone)) (Set.singleton (CardName.MkCardName (Text.pack "Stonewing Antagonizer")))
      other -> Spec.assertFailure s ("expected exactly one permanent, got " <> show (Foldable.length other))

  -- CR 701.27h's second exclusion where nothing else answers: a melded permanent
  -- that is BACK FACE UP. Daybound's first static ability (CR 702.145b: "if it
  -- is night and this permanent is represented by a double-faced card, it enters
  -- transformed") is the one entry rewrite that writes Object.face -- CR 616.1d
  -- ranks it, and it is not CR 701.27j, which governs only a resolving
  -- double-faced spell. CR 616.1
  -- runs over a melded permanent like any other entry -- so a combined face
  -- printing daybound enters with its back face up, `Game.isFrontFaceUp` answers
  -- False, and the cards representing it are the only thing left excluding it.
  -- That is the rule's own "even if it has components that are back face up",
  -- reached from the other side.
  --
  -- The combined face is Tovolar, Dire Overlord // Tovolar, the Midnight Scourge,
  -- the same stand-in liberty the CR 713.1c case takes: no printed meld pair
  -- combines into a daybound double-faced card, and the opcode carries the
  -- combined face as card data. The Thraben Gargoyle beside it is turned over by
  -- an ordinary instruction and IS a transformed permanent, so the Connoisseur's
  -- power separates a tally that counts the melded permanent (2) from the rule's
  -- answer (1).
  Spec.it s "CR 701.27h a melded permanent that entered with its back face up is still not one" $ do
    battlements <- S.printingOf s registry "Hanweir Battlements"
    garrison <- S.printingOf s registry "Hanweir Garrison"
    tovolar <- S.printingOf s registry "Tovolar, Dire Overlord"
    connoisseur <- S.printingOf s registry "Mutagen Connoisseur"
    gargoyle <- S.printingOf s registry "Thraben Gargoyle"
    let (connoisseurId, withConnoisseur) = S.addPermanent connoisseur S.alice (Setup.emptyGame S.bothPlayers)
        (gargoyleId, withGargoyle) = S.addPermanent gargoyle S.alice withConnoisseur
        night = withGargoyle {GameState.daytime = Just Daytime.Night}
        (_, _, after) = meldedOn night battlements garrison tovolar
    case filter (\oid -> oid /= connoisseurId && oid /= gargoyleId) (Set.toList (GameState.battlefield after)) of
      [meldedId] -> do
        let turned = transforming [gargoyleId] after
        Spec.assertEqWith s "CR 701.27h the Connoisseur counts the Gargoyle alone" (S.powerToughnessOf connoisseurId turned) (Just (1, 5))
        -- What makes that assertion mean anything: the melded permanent really is
        -- back face up, so the first exclusion has stopped answering for it.
        Spec.assertEqWith s "CR 702.145b and the melded permanent entered transformed" (fmap Object.face (Game.lookupObject meldedId turned)) (Just (Just (CardName.MkCardName (Text.pack "Tovolar, the Midnight Scourge"))))
        -- The control: an ordinary permanent back face up on the same board is
        -- counted, so the 1 is a tally rather than a floor.
        Spec.assertEqWith s "CR 701.27a the Gargoyle is the one it counts" (Projection.namesOf gargoyleId turned) (Set.singleton (CardName.MkCardName (Text.pack "Stonewing Antagonizer")))
      other -> Spec.assertFailure s ("expected exactly one melded permanent, got " <> show (Foldable.length other))
  -- CR 108.3: alice won the Garrison from bob, so he is its starting owner and she
  -- began the game with the Battlements. Each card the melded permanent becomes
  -- keeps its own identity, so the ownership report names the Garrison alone,
  -- both while melded and after; one identity for both would name both cards or
  -- neither.
  Spec.it s "CR 108.3/713.8 each card a melded permanent becomes keeps its own identity" $ do
    battlements <- S.printingOf s registry "Hanweir Battlements"
    garrison <- S.printingOf s registry "Hanweir Garrison"
    mountain <- S.printingOf s registry "Mountain"
    let won obj = obj {Object.identity = fmap (\i -> i {CardIdentity.startingOwner = S.bob}) (Object.identity obj)}
        (mMelded, board) = meldedThroughWith won (Setup.emptyGame S.bothPlayers) battlements garrison mountain
    case mMelded of
      Nothing -> Spec.assertFailure s "expected the melding ability to put one permanent onto the battlefield"
      Just meldedId -> do
        let dead = S.runPure S.identityAnswer board (Event.destroy Settle.none Regenerability.Regenerable [meldedId])
            reported = do
              c <- Foldable.toList (Ante.ownershipChanges dead)
              let oid = OwnershipChange.object c; change = (OwnershipChange.startingOwner c, OwnershipChange.owner c)
              pure (fmap S.nameOf (Game.cardOf oid dead), change)
        Spec.assertEqWith s "CR 108.3 only the Garrison changed owner, bob's to begin and alice's now" reported [(Just (CardName.MkCardName (Text.pack "Hanweir Garrison")), (S.bob, S.alice))]
        let whileMelded = fmap (\c -> (fmap (S.nameOf . Printing.card) (Game.printingOf (OwnershipChange.card c) board), OwnershipChange.object c)) (Foldable.toList (Ante.ownershipChanges board))
        Spec.assertEqWith s "CR 108.3/701.42a and so it is while melded, a card of the one permanent" whileMelded [(Just (CardName.MkCardName (Text.pack "Hanweir Garrison")), meldedId)]
        Spec.assertEqWith
          s
          "CR 713.8 two cards are put into alice's graveyard"
          (List.sort (graveyardNames dead))
          (List.sort [CardName.MkCardName (Text.pack "Hanweir Battlements"), CardName.MkCardName (Text.pack "Hanweir Garrison")])

-- CR 701.27a as ONE instruction over the named permanents (CR 608.2f), through
-- the opcode a card's "transform target permanent" reaches: the slot the effect
-- reads is the one such a card's target would have bound.
transforming :: [ObjectId.ObjectId] -> GameState.GameState -> GameState.GameState
transforming = turningOver Effect.Transform

-- CR 701.28a's word for the same instruction, which that rule routes through
-- rules 701.27a-g and 712.7 unchanged. A SEPARATE opcode reaching one
-- Parun.Engine.Resolve.Common.turnPermanentsOver, so a case run through both asserts
-- that the shared path is shared rather than that two implementations agree.
converting :: [ObjectId.ObjectId] -> GameState.GameState -> GameState.GameState
converting = turningOver Effect.Convert

-- What the two above share: the named permanents in one slot, the way a card's
-- target would have bound them.
turningOver :: (ObjectRef.ObjectRef -> Effect.Effect Card.Card (GrantedAbility.GrantedAbility Card.Card)) -> [ObjectId.ObjectId] -> GameState.GameState -> GameState.GameState
turningOver mkEffect oids gs =
  let slot = SlotName.MkSlotName (Text.pack "turning")
      bound = Map.singleton slot (Set.fromList (fmap Recipient.ToObject oids))
   in S.runPure S.identityAnswer gs (Resolve.applyEffect S.noSource S.noSource S.alice bound Map.empty (mkEffect (ObjectRef.InSlot slot)))

-- alice's Hanweir Battlements and Hanweir Garrison added to `base`, her five
-- Mountains beside them, and the printed melding ability activated and resolved:
-- the melded permanent, and the board it is on. The real activation rather than
-- the opcode, so every case reading it reads a board the game can reach.
meldedThrough :: GameState.GameState -> Printing.Printing -> Printing.Printing -> Printing.Printing -> (Maybe ObjectId.ObjectId, GameState.GameState)
meldedThrough = meldedThroughWith id

-- `meldedThrough` with the Garrison rewritten before it melds.
meldedThroughWith :: (Object.Object -> Object.Object) -> GameState.GameState -> Printing.Printing -> Printing.Printing -> Printing.Printing -> (Maybe ObjectId.ObjectId, GameState.GameState)
meldedThroughWith adjust base battlements garrison mountain =
  let (bId, g1) = S.addPermanent battlements S.alice base
      (gId, g2) = S.addPermanent garrison S.alice g1
      board = readyFor mountain g2 {GameState.objects = Map.adjust adjust gId (GameState.objects g2)}
   in case Projection.abilitiesOf bId board of
        [_, _, melding] ->
          let after = S.runPure (sparing bId S.identityAnswer) board (do Activate.activateAbility S.alice bId melding; Stack.resolveTop)
           in (Maybe.listToMaybe (namedTownship after (Game.zoneMembers Zone.Battlefield S.alice after)), after)
        _ -> (Nothing, board)

-- The name printed on Hanweir Battlements' combined back face, which is what the
-- permanent that pair melds into answers to (CR 713.5c). Spelled once here
-- rather than at each reader, since it is card data no printing in the pool
-- exposes under a name of its own. A meld into a stand-in combined face answers
-- to that card's name instead.
townshipName :: CardName.CardName
townshipName = CardName.MkCardName (Text.pack "Hanweir, the Writhing Township")

namedTownship :: GameState.GameState -> [ObjectId.ObjectId] -> [ObjectId.ObjectId]
namedTownship gs = filter (\oid -> fmap S.nameOf (Game.cardOf oid gs) == Just townshipName)

-- What alice owns in exile, by name. Each exiled object is a CR 400.7 incarnation
-- with an id of its own, so the ids the board started with cannot be compared
-- against; the names are what the rule's own example talks about.
exileNames :: GameState.GameState -> [CardName.CardName]
exileNames gs = Maybe.mapMaybe (\oid -> fmap S.nameOf (Game.cardOf oid gs)) (Game.zoneMembers Zone.Exile S.alice gs)

-- exileNames' graveyard twin, for CR 713.8's "two cards are put into the
-- appropriate zone": the names alice's graveyard holds, since each arrival is a
-- CR 400.7 incarnation with an id the board never saw.
graveyardNames :: GameState.GameState -> [CardName.CardName]
graveyardNames gs = Maybe.mapMaybe (\oid -> fmap S.nameOf (Game.cardOf oid gs)) (Game.zoneMembers Zone.Graveyard S.alice gs)

-- alice holding priority in her own main phase with five untapped Mountains --
-- the {3}{R}{R} the melding ability costs, and nothing else the ability could
-- name.
readyFor :: Printing.Printing -> GameState.GameState -> GameState.GameState
readyFor mountain gs =
  (S.landsFor mountain S.alice 5 gs)
    { GameState.turn =
        (GameState.turn (S.landsFor mountain S.alice 5 gs))
          { TurnRegisters.phase = Phase.PrecombatMain,
            TurnRegisters.activePlayer = S.alice,
            TurnRegisters.priority = Just S.alice
          }
    }

-- Both cards exiled and owned by alice, bound to the slot the exile would have
-- bound, then melded into `into` -- the shape Hanweir Battlements' "exile them,
-- then meld them into Hanweir, the Writhing Township" reaches this opcode in.
meldedOn :: GameState.GameState -> Printing.Printing -> Printing.Printing -> Printing.Printing -> (ObjectId.ObjectId, ObjectId.ObjectId, GameState.GameState)
meldedOn base one two into =
  let (firstId, g1) = S.addExiledCard one S.alice base
      (secondId, g2) = S.addExiledCard two S.alice g1
      slot = SlotName.MkSlotName (Text.pack "melding")
      bound = Map.singleton slot (Set.fromList [Recipient.ToObject firstId, Recipient.ToObject secondId])
      effect = Effect.Meld (Meld.MkMeld (ObjectRef.InSlot slot) (Printing.card into) EntryRiders.defaultValue)
   in (firstId, secondId, S.runPure S.identityAnswer g2 (Resolve.applyEffect S.noSource S.noSource S.alice bound Map.empty effect))

melded :: Printing.Printing -> Printing.Printing -> Printing.Printing -> (ObjectId.ObjectId, ObjectId.ObjectId, GameState.GameState)
melded = meldedOn (Setup.emptyGame S.bothPlayers)

-- CR 713.8a's arrangement pinned by INDEX, over a board whose Griptide aims at
-- the melded permanent by identity. The permutation is the one thing a caller
-- varies; every other prompt -- the target, the mana -- is answered the same way
-- for both, so the two runs differ in the arrangement alone.
arranging :: ObjectId.ObjectId -> [Natural.Natural] -> Prompt.Prompt r -> r
arranging victim order p = case p of
  Prompt.ChooseTargets _ _ _ offered -> S.preferring (\r -> Recipient.objectOf r == Just victim) offered
  Prompt.OrderComponentCards {} -> order
  _ -> S.identityAnswer p

-- CR 903.9b's offer accepted, over a board whose bounce spell aims at the melded
-- permanent by identity. CR 713.8a's arrangement is answered too, so a run that
-- WRONGLY asked for one -- which it would if both cards still went to the library
-- -- is answered rather than crashing, and the split is then read off the zones.
returningComponent :: ObjectId.ObjectId -> Prompt.Prompt r -> r
returningComponent victim p = case p of
  Prompt.ReturnCommander {} -> CommandZoneDecision.Returns
  _ -> arranging victim [0, 1] p

-- CR 903.3: alice's deck designates the card printed as `pid` among `oid`'s
-- components as her commander, by that card's identity.
designatingComponent :: ObjectId.ObjectId -> PrintingId.PrintingId -> GameState.GameState -> GameState.GameState
designatingComponent oid pid gs =
  let identities =
        Set.fromList
          ( do
              obj <- Maybe.maybeToList (Game.lookupObject oid gs)
              card <- Maybe.mapMaybe Game.cardOfComponent (Foldable.toList (Game.componentsOf (Object.source obj)))
              Monad.guard (ComponentCard.printing card == pid)
              Just identity <- [ComponentCard.identity card]
              pure identity
          )
   in gs {GameState.players = Map.adjust (\p -> p {Player.commander = identities}) S.alice (GameState.players gs)}

-- CR 713.8: the printings of the cards representing a melded permanent.
-- Game.componentsOf answers in components, which carry CR 731.2d's card-or-token
-- kind; a meld pair is two cards (CR 701.42b), so the kind says nothing here and
-- the printing is the whole of what these cases read.
componentPrintings :: Source.Source -> Seq.Seq PrintingId.PrintingId
componentPrintings = fmap Game.printingOfComponent . Game.componentsOf
