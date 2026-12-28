{-# LANGUAGE GADTs #-}
{-# LANGUAGE Safe #-}
{-# LANGUAGE ScopedTypeVariables #-}
{-# OPTIONS_GHC -O0 #-}

-- Covers Parun.Engine.Visibility. Its other arms are proven by the scenarios
-- under data/scenarios/visibility; this holds the one no priority point reaches,
-- and the stored-grant term pinned on its own.
module Parun.VisibilitySpec where

import Control.Applicative ((<|>))
import qualified Control.Monad as Monad
import qualified Control.Monad.Trans.State.Strict as State
import qualified Data.Foldable as Foldable
import Data.List.NonEmpty (NonEmpty ((:|)))
import qualified Data.List.NonEmpty as NonEmpty
import qualified Data.Map as Map
import qualified Data.Maybe as Maybe
import Data.Sequence (ViewR ((:>)))
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Engine.Activate as Activate
import qualified Parun.Engine.Engine as Engine
import qualified Parun.Engine.Event.Reveal as Event
import qualified Parun.Engine.Game as Game
import qualified Parun.Engine.Resolve.Common as Resolve
import qualified Parun.Engine.Setup as Setup
import qualified Parun.Engine.Stack as Stack
import qualified Parun.Engine.Visibility as Visibility
import qualified Parun.Registry as Registry
import qualified Parun.Spec as Spec
import qualified Parun.Support as S
import qualified Parun.Types.Acquisition as Acquisition
import qualified Parun.Types.Action as Action.Type
import qualified Parun.Types.AffectedPlayers as AffectedPlayers
import qualified Parun.Types.Asked as Asked
import qualified Parun.Types.Audience as Audience
import qualified Parun.Types.Ballot as Ballot
import qualified Parun.Types.BallotChoice as BallotChoice
import qualified Parun.Types.CounterKind as CounterKind
import qualified Parun.Types.ExileLink as ExileLink
import qualified Parun.Types.Expiry as Expiry
import qualified Parun.Types.Face as Face
import qualified Parun.Types.FaceDownReason as FaceDownReason
import qualified Parun.Types.Facing as Facing
import qualified Parun.Types.GameEvent as GameEvent
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.Label as Label
import qualified Parun.Types.LoggedEvent as LoggedEvent
import qualified Parun.Types.Object as Object
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.OptionalDecision as OptionalDecision
import qualified Parun.Types.Phase as Phase
import qualified Parun.Types.Placement as Placement
import qualified Parun.Types.PlayerEffect as PlayerEffect
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.PlayerScope as PlayerScope
import qualified Parun.Types.Prompt as Prompt
import qualified Parun.Types.Recipient as Recipient
import qualified Parun.Types.Scratch as Scratch
import qualified Parun.Types.Seat as Seat
import qualified Parun.Types.ShownCards as ShownCards
import qualified Parun.Types.Shows as Shows
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.Staged as Staged
import qualified Parun.Types.TurnRegisters as TurnRegisters
import qualified Parun.Types.Viewpoint as Viewpoint
import qualified Parun.Types.Visibility as Visibility.Type
import qualified Parun.Types.VoteFinished as VoteFinished
import qualified Parun.Types.Zone as Zone

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
spec s registry = Spec.describe s "Parun.Engine.Visibility" $ do
  miracleBeforePlacementSpec s registry
  shuffledRevealSpec s registry
  specialActionTopSpec s registry
  apertureMidInstructionSpec s registry
  -- A card CR 121.8 keeps face down in hand exists only mid-cast, which no
  -- scenario check reaches, so the mark is written onto the state directly.
  Spec.it s "CR 121.8 / 708.5 a card kept face down in hand is hidden from its owner" $ do
    built <- S.buildBoardOrFail s registry (S.board (S.hand S.alice [S.aliased "wrath" (S.cardSetup "Thunderous Wrath")] :| [S.playerSetup S.bob]) S.alice S.precombatMain)
    wrath <- maybe (Spec.assertFailure s "no wrath") pure (Map.lookup (Label.MkLabel (Text.pack "wrath")) (Staged.objects built))
    let gs = Staged.state built
        kept = gs {GameState.scratch = (GameState.scratch gs) {Scratch.keptFaceDown = Just (Map.singleton wrath 0)}}
    Spec.assertEqWith s "the control: unmarked, its owner sees it" (Visibility.sees (Viewpoint.Seat S.alice) wrath gs) Visibility.Type.Visible
    Spec.assertEqWith s "marked by CR 121.8, its owner does not" (Visibility.sees (Viewpoint.Seat S.alice) wrath kept) Visibility.Type.Obscured
    Spec.assertEqWith s "unmarked, its owner is some seat" (fmap (\viewpoint -> Visibility.sees viewpoint wrath gs) noSeat) [Visibility.Type.Obscured, Visibility.Type.Visible, Visibility.Type.Visible]
    Spec.assertEqWith s "marked, no seat sees it" (fmap (\viewpoint -> Visibility.sees viewpoint wrath kept) noSeat) [Visibility.Type.Obscured, Visibility.Type.Obscured, Visibility.Type.Visible]
  -- The grant is seeded directly, pinning the term apart from any card that
  -- stores one.
  Spec.it s "CR 401.5 / 400.2 a revealed hand is seen by every player" $ do
    (gs, card, _, _) <- shownBoard s registry
    let shown = showing ShownCards.Hand Audience.Everyone gs
    Spec.assertEqWith s "the control: without the grant, bob does not see it" (Visibility.sees (Viewpoint.Seat S.bob) card gs) Visibility.Type.Obscured
    Spec.assertEqWith s "with the hand revealed, bob sees it" (Visibility.sees (Viewpoint.Seat S.bob) card shown) Visibility.Type.Visible
    Spec.assertEqWith s "with the hand revealed, it is public" (fmap (\viewpoint -> Visibility.sees viewpoint card shown) noSeat) [Visibility.Type.Visible, Visibility.Type.Visible, Visibility.Type.Visible]
  Spec.it s "CR 121.8 a card kept face down stays hidden in a revealed hand" $ do
    (gs, card, _, _) <- shownBoard s registry
    let shown = showing ShownCards.Hand Audience.Everyone gs
        kept = shown {GameState.scratch = (GameState.scratch shown) {Scratch.keptFaceDown = Just (Map.singleton card 0)}}
    Spec.assertEqWith s "bob does not see the kept card" (Visibility.sees (Viewpoint.Seat S.bob) card kept) Visibility.Type.Obscured
    Spec.assertEqWith s "alice does not see the kept card" (Visibility.sees (Viewpoint.Seat S.alice) card kept) Visibility.Type.Obscured
  Spec.it s "CR 401.5 / 400.2 a look at the top card is the owner's alone" $ do
    (gs, _, top, second) <- shownBoard s registry
    let looked = showing ShownCards.TopOfLibrary Audience.ThatPlayer gs
    Spec.assertEqWith s "the control: without the grant, alice does not see her top card" (Visibility.sees (Viewpoint.Seat S.alice) top gs) Visibility.Type.Obscured
    Spec.assertEqWith s "alice sees her top card" (Visibility.sees (Viewpoint.Seat S.alice) top looked) Visibility.Type.Visible
    Spec.assertEqWith s "bob does not see alice's top card" (Visibility.sees (Viewpoint.Seat S.bob) top looked) Visibility.Type.Obscured
    Spec.assertEqWith s "alice does not see her second card" (Visibility.sees (Viewpoint.Seat S.alice) second looked) Visibility.Type.Obscured
    Spec.assertEqWith s "a look is not public" (fmap (\viewpoint -> Visibility.sees viewpoint top looked) noSeat) [Visibility.Type.Obscured, Visibility.Type.Visible, Visibility.Type.Visible]
    Spec.assertEqWith s "nor the second card any seat's" (fmap (\viewpoint -> Visibility.sees viewpoint second looked) noSeat) [Visibility.Type.Obscured, Visibility.Type.Obscured, Visibility.Type.Visible]
  -- CR 117.5's settle, which every scenario check follows, records the look
  -- (Exile.accrueLookers); before it, only the standing rule shows the card.
  Spec.it s "CR 406.3 / 607.2a cards exiled with Grimoire Thief are seen by its controller before anything settles" $ do
    built <- S.buildBoardOrFail s registry (S.board (S.playerSetup S.alice :| [S.playerSetup S.bob]) S.alice S.precombatMain)
    thief <- S.printingOf s registry "Grimoire Thief"
    piker <- S.printingOf s registry "Goblin Piker"
    let (thiefId, g1) = S.addPermanent thief S.alice (Staged.state built)
        (otherId, g2) = S.addPermanent thief S.bob g1
        exiledWith source g =
          let (oid, added) = S.addExiledCard piker S.bob g
              link = ExileLink.MkExileLink {ExileLink.source = source, ExileLink.ability = Nothing, ExileLink.acquisition = Acquisition.Own, ExileLink.chosen = False, ExileLink.controller = Nothing, ExileLink.tokens = Set.empty, ExileLink.copies = Set.empty}
           in (oid, added {GameState.objects = Map.adjust (\o -> o {Object.exiledFaceDown = True}) oid (GameState.objects added), GameState.exiledWith = Map.insert oid link (GameState.exiledWith added)})
        (hers, g3) = exiledWith thiefId g2
        (his, gs) = exiledWith otherId g3
        seers oid = filter (\pid -> Visibility.sees (Viewpoint.Seat pid) oid gs == Visibility.Type.Visible) [S.alice, S.bob]
    Spec.assertEqWith s "alice's Thief shows its card to her, not to the card's owner" (seers hers) [S.alice]
    Spec.assertEqWith s "and bob's shows its card to him" (seers his) [S.bob]
  -- A library's top changes mid-announcement only when the card being cast leaves
  -- it, and a prompt carries no state to read, so the mark is written directly.
  -- Parun.CastSpec's "CR 401.5" group proves Event.announcing writes it.
  Spec.it s "CR 401.5 a top card new since the announcement began is held back" $ do
    (gs, _, top, second) <- shownBoard s registry
    let revealed = showing ShownCards.TopOfLibrary Audience.Everyone gs
        begunAt card = revealed {GameState.scratch = (GameState.scratch revealed) {Scratch.announcedTops = Just (Map.singleton S.alice card)}}
    Spec.assertEqWith s "the control: the top card as the announcement began stays shown" (Visibility.sees (Viewpoint.Seat S.bob) top (begunAt top)) Visibility.Type.Visible
    Spec.assertEqWith s "a top card that is new is hidden" (Visibility.sees (Viewpoint.Seat S.bob) top (begunAt second)) Visibility.Type.Obscured
    Spec.assertEqWith s "from its owner too" (Visibility.sees (Viewpoint.Seat S.alice) top (begunAt second)) Visibility.Type.Obscured
    Spec.assertEqWith s "and so is one over a library then empty" (Visibility.sees (Viewpoint.Seat S.bob) top revealed {GameState.scratch = (GameState.scratch revealed) {Scratch.announcedTops = Just Map.empty}}) Visibility.Type.Obscured
  -- CR 724.4: a scenario reaches this only through a control effect
  -- (Mindslaver, Construct a Cosmic Cube) and bob's next turn, so the control row is written onto the state directly and the case
  -- pins the look's audience alone.
  Spec.it s "a look while controlled is witnessed by the controller too" $ do
    let bob = (S.playerSetup S.bob) {Seat.library = Seq.fromList [S.aliased "top" (S.cardSetup "Grizzly Bears")]}
    built <- S.buildBoardOrFail s registry (S.board (S.playerSetup S.alice :| [bob, S.playerSetup S.carol]) S.alice S.precombatMain)
    top <- maybe (Spec.assertFailure s "no top") pure (Map.lookup (Label.MkLabel (Text.pack "top")) (Staged.objects built))
    let plain = Staged.state built
        controlled = plain {GameState.control = S.turnControl S.alice S.bob}
        lastLogged gs = case Seq.viewr (TurnRegisters.events (GameState.turn (S.runPure S.identityAnswer gs (Event.look S.bob top)))) of
          _ :> logged -> pure logged
          Seq.EmptyR -> Spec.assertFailure s "no event logged"
    uncontrolledLook <- lastLogged plain
    controlledLook <- lastLogged controlled
    Spec.assertEqWith s "the control: uncontrolled, alice does not witness bob's look" (Visibility.witnessed (Viewpoint.Seat S.alice) uncontrolledLook) Visibility.Type.Obscured
    Spec.assertEqWith s "controlling bob, alice witnesses his look" (Visibility.witnessed (Viewpoint.Seat S.alice) controlledLook) Visibility.Type.Visible
    Spec.assertEqWith s "bob witnesses his own look" (Visibility.witnessed (Viewpoint.Seat S.bob) controlledLook) Visibility.Type.Visible
    Spec.assertEqWith s "carol does not witness it" (Visibility.witnessed (Viewpoint.Seat S.carol) controlledLook) Visibility.Type.Obscured
    Spec.assertEqWith s "a look is not public, but some seat's" (fmap (\viewpoint -> Visibility.witnessed viewpoint controlledLook) noSeat) [Visibility.Type.Obscured, Visibility.Type.Visible, Visibility.Type.Visible]
  -- CR 724.4: alice controls bob, who controls carol. Both rows are written onto
  -- the state directly, since the printed chain (Mindslaver on Opposition
  -- Agent's controller) lasts only while a search resolves.
  Spec.it s "CR 724.4: whoever controls a player's controller sees what that player sees" $ do
    let carol = (S.playerSetup S.carol) {Seat.hand = Seq.fromList [S.aliased "held" (S.cardSetup "Grizzly Bears")]}
    built <- S.buildBoardOrFail s registry (S.board (S.playerSetup S.alice :| [S.playerSetup S.bob, carol]) S.alice S.precombatMain)
    held <- maybe (Spec.assertFailure s "no card held") pure (Map.lookup (Label.MkLabel (Text.pack "held")) (Staged.objects built))
    let overCarol = (Staged.state built) {GameState.control = S.turnControl S.bob S.carol}
        chained = overCarol {GameState.control = GameState.control overCarol <> S.turnControl S.alice S.bob}
    Spec.assertEqWith s "controlling bob, alice sees carol's hand" (Visibility.sees (Viewpoint.Seat S.alice) held chained) Visibility.Type.Visible
    Spec.assertEqWith s "bob sees it still" (Visibility.sees (Viewpoint.Seat S.bob) held chained) Visibility.Type.Visible
    Spec.assertEqWith s "the control: with bob uncontrolled, alice does not" (Visibility.sees (Viewpoint.Seat S.alice) held overCarol) Visibility.Type.Obscured
  -- CR 701.38a / 724.4: the control row is written onto the state directly, as
  -- above, and the ballot logged through the Vote arm's own logger.
  Spec.it s "a secret ballot is witnessed by its voter and the voter's controller" $ do
    built <- S.buildBoardOrFail s registry (S.board (S.playerSetup S.alice :| [S.playerSetup S.bob, S.playerSetup S.carol]) S.alice S.precombatMain)
    let plain = Staged.state built
        controlled = plain {GameState.control = S.turnControl S.alice S.bob}
        ballot = Ballot.MkBallot S.bob (BallotChoice.ForWord (SlotName.MkSlotName (Text.pack "truth")))
        lastLogged gs = case Seq.viewr (TurnRegisters.events (GameState.turn (S.runPure S.identityAnswer gs (Resolve.logBallot True S.bob ballot)))) of
          _ :> logged -> pure logged
          Seq.EmptyR -> Spec.assertFailure s "no event logged"
    uncontrolledVote <- lastLogged plain
    controlledVote <- lastLogged controlled
    let revealed = controlledVote {LoggedEvent.event = GameEvent.VoteFinished (VoteFinished.MkVoteFinished (Set.singleton S.bob) (Seq.singleton ballot) True)}
    Spec.assertEqWith s "the control: uncontrolled, alice does not witness bob's ballot" (Visibility.witnessed (Viewpoint.Seat S.alice) uncontrolledVote) Visibility.Type.Obscured
    Spec.assertEqWith s "controlling bob, alice witnesses his ballot" (Visibility.witnessed (Viewpoint.Seat S.alice) controlledVote) Visibility.Type.Visible
    Spec.assertEqWith s "bob witnesses his own ballot" (Visibility.witnessed (Viewpoint.Seat S.bob) controlledVote) Visibility.Type.Visible
    Spec.assertEqWith s "carol does not witness it" (Visibility.witnessed (Viewpoint.Seat S.carol) controlledVote) Visibility.Type.Obscured
    Spec.assertEqWith s "a secret ballot is not public, but some seat's" (fmap (\viewpoint -> Visibility.witnessed viewpoint controlledVote) noSeat) [Visibility.Type.Obscured, Visibility.Type.Visible, Visibility.Type.Visible]
    Spec.assertEqWith s "carol witnesses the reveal" (Visibility.witnessed (Viewpoint.Seat S.carol) revealed) Visibility.Type.Visible
    Spec.assertEqWith s "alice witnesses the reveal" (Visibility.witnessed (Viewpoint.Seat S.alice) revealed) Visibility.Type.Visible
    Spec.assertEqWith s "the reveal is public" (fmap (\viewpoint -> Visibility.witnessed viewpoint revealed) noSeat) [Visibility.Type.Visible, Visibility.Type.Visible, Visibility.Type.Visible]
    Spec.assertEqWith s "bob witnesses the reveal" (Visibility.witnessed (Viewpoint.Seat S.bob) revealed) Visibility.Type.Visible
  -- CR 801.2 / 801.11: range of influence limits what a player can affect and
  -- what a spell reads, not what a player sees, so carol, two seats away at
  -- range 1, still sees alice's open ballot.
  Spec.it s "an open ballot is witnessed by every player, in range or not" $ do
    built <- S.buildBoardOrFail s registry (S.board (S.playerSetup S.alice :| [S.playerSetup S.bob, S.playerSetup S.carol, S.playerSetup S.dave]) S.alice S.precombatMain)
    let ballot = Ballot.MkBallot S.alice (BallotChoice.ForWord (SlotName.MkSlotName (Text.pack "truth")))
    logged <- case Seq.viewr (TurnRegisters.events (GameState.turn (S.runPure S.identityAnswer (S.withRange 1 (Staged.state built)) (Resolve.logBallot False S.alice ballot)))) of
      _ :> entry -> pure entry
      Seq.EmptyR -> Spec.assertFailure s "no event logged"
    Spec.assertEqWith s "carol, out of alice's range, witnesses her open ballot" (Visibility.witnessed (Viewpoint.Seat S.carol) logged) Visibility.Type.Visible
    Spec.assertEqWith s "an open ballot is public" (fmap (\viewpoint -> Visibility.witnessed viewpoint logged) noSeat) [Visibility.Type.Visible, Visibility.Type.Visible, Visibility.Type.Visible]

-- The viewpoints of no seat, from what is public to the whole game.
noSeat :: [Viewpoint.Viewpoint]
noSeat = [Viewpoint.Public, Viewpoint.EverySeat, Viewpoint.Everything]

-- CR 701.20a: a card whose reveal causes an ability to trigger is revealed from
-- the reveal, not from that ability's placement. Vision Skeins {1}{U} Instant,
-- "Each player draws two cards."; Thunderous Wrath {4}{R}{R} Instant, "deals 5
-- damage to any target. Miracle {R}"; Teferi, Hero of Dominaria's emblem,
-- "Whenever you draw a card, exile target permanent an opponent controls."
-- (Oracle checked against Scryfall 2026-10-16.) In alice's turn her Skeins has
-- bob draw the Wrath as his first card of the turn, and he reveals it; alice's
-- two emblem triggers are put on the stack ahead of his miracle trigger (CR
-- 603.3b), so their targets are chosen while his is still waiting. The pair
-- differs in bob's answer to the miracle offer alone.
miracleBeforePlacementSpec :: forall m n. (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
miracleBeforePlacementSpec s registry = do
  let board :: (Stack.HasCallStack) => Bool -> m (((), GameState.GameState), [Visibility.Type.Visibility])
      board revealing = do
        island <- S.printingOf s registry "Island"
        teferi <- S.printingOf s registry "Teferi, Hero of Dominaria"
        skeins <- S.printingOf s registry "Vision Skeins"
        wrath <- S.printingOf s registry "Thunderous Wrath"
        piker <- S.printingOf s registry "Goblin Piker"
        minusEight <- case Face.activatedAbilities (S.combinedFace teferi) of
          [_, _, ability] -> pure ability
          _ -> Spec.assertFailure s "Teferi has three loyalty abilities"
        let base = S.landsFor island S.alice 2 (Setup.emptyGame S.bothPlayers)
            (teferiId, withTeferi) = S.addPermanent teferi S.alice base
            (skeinsId, withSkeins) = S.addHandCard skeins S.alice (S.addCounter CounterKind.Loyalty 8 teferiId withTeferi)
            (_, withPiker) = S.addPermanent piker S.bob withSkeins
            (_, withPikers) = S.addPermanent piker S.bob withPiker
            stocked = Foldable.foldl' (\g owner -> snd (S.addLibraryCard piker owner g)) withPikers [S.alice, S.alice, S.alice, S.bob, S.bob, S.bob]
            -- Added last, so on top.
            (_, withWrath) = S.addLibraryCard wrath S.bob stocked
            ready =
              withWrath
                { GameState.turn =
                    (GameState.turn withWrath)
                      { TurnRegisters.phase = Phase.PrecombatMain,
                        TurnRegisters.activePlayer = S.alice,
                        TurnRegisters.priority = Just S.alice
                      }
                }
            isWrath g oid = fmap S.nameOf (Game.cardOf oid g) == Just (S.printingName wrath)
            -- At each of alice's target prompts, what she sees of bob's Wrath.
            answer :: Asked.Asked GameState.GameState r -> State.State [Visibility.Type.Visibility] r
            answer asked = case Asked.prompt asked of
              Prompt.OfferedMiracleReveal {} -> pure (if revealing then OptionalDecision.Exercises else OptionalDecision.Declines)
              p@(Prompt.ChooseTargets _ pid _ _) | pid == S.alice -> do
                let g = Asked.game asked
                State.modify (<> fmap (\oid -> Visibility.sees (Viewpoint.Seat S.alice) oid g) (filter (isWrath g) (Game.zoneMembers Zone.Hand S.bob g)))
                pure (S.identityAnswer p)
              p -> pure (S.identityAnswer p)
            program = do
              Activate.activateAbility S.alice teferiId minusEight
              Stack.resolveTop
              S.cast S.alice skeinsId
              Stack.resolveTop
              Engine.settleForPriority
        pure (State.runState (Engine.runGameAsked answer ready program) [])
  Spec.it s "CR 701.20a a miracle card is revealed while an earlier-placed trigger chooses its targets" $ do
    ((_, after), seen) <- board True
    Spec.assertEqWith s "CR 701.20a at both of alice's target prompts, she sees bob's revealed Wrath" seen [Visibility.Type.Visible, Visibility.Type.Visible]
    Spec.assertEqWith s "CR 603.3b both emblem triggers went under bob's miracle trigger" (Foldable.length (TurnRegisters.stack (GameState.turn after))) 3
  Spec.it s "CR 400.2 the same Wrath unrevealed is hidden from alice at those prompts" $ do
    ((_, after), seen) <- board False
    Spec.assertEqWith s "CR 400.2 at both of alice's target prompts, bob's Wrath is hidden from her" seen [Visibility.Type.Obscured, Visibility.Type.Obscured]
    Spec.assertEqWith s "off the same board: only the two emblem triggers were put on the stack" (Foldable.length (TurnRegisters.stack (GameState.turn after))) 2

-- CR 701.20d's shuffle, read inside the resolution that revealed the card --
-- the window CR 701.20a keeps open while the spell resolves. No printing reads
-- that window after its shuffle: a card that reveals a library card it leaves
-- there either shuffles last (Grim Reminder, Prophecy), moves the card first
-- (Gifts Ungiven), or leaves it out of the shuffle (CR 701.24b, Mystical
-- Tutor's "shuffle and put that card on top"). Scryfall o:/reveal(s)? (it|them|that card|those cards)[^\n]*shuffle[^\n]*\. [A-Z][^\n]+/,
-- 2026-10-16, no hit that leaves the card behind. So Synthetic Recounted
-- Reminder ({1}{B} Sorcery, "Search your library for a card and reveal it, then
-- shuffle. Target player discards a card.") prints a question after the
-- shuffle; nothing in the CR forbids such a card.
--
-- The pair is the moment, off one run: what bob, the discarding player, sees of
-- the revealed Hill Giant at the shuffle prompt, before anything is reordered,
-- and at his discard prompt, after. The shuffle answer keeps the Giant on top:
-- shuffled is reordered wherever the card lands. Three seats, so the target and
-- the bystander are different players.
shuffledRevealSpec :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> n ()
shuffledRevealSpec s registry =
  Spec.it s "CR 701.20d a revealed card shuffled into its library is no longer seen before the effect finishes" $ do
    swamp <- S.printingOf s registry "Swamp"
    plains <- S.printingOf s registry "Plains"
    giant <- S.printingOf s registry "Hill Giant"
    recount <- S.printingOf s registry "Synthetic Recounted Reminder"
    let g0 = S.landsFor swamp S.alice 2 S.threePlayerGame
        (spell, g1) = S.addHandCard recount S.alice g0
        (_, g2) = S.addLibraryCard plains S.alice g1
        (_, g3) = S.addLibraryCard plains S.alice g2
        -- Added last, so on top.
        (found, g4) = S.addLibraryCard giant S.alice g3
        (_, g5) = S.addHandCard plains S.bob g4
        (_, ready) = S.addHandCard plains S.bob g5
        giants g = filter (\oid -> fmap S.nameOf (Game.cardOf oid g) == Just (S.printingName giant)) (Game.zoneMembers Zone.Library S.alice g)
        note :: String -> GameState.GameState -> State.State [(String, [ObjectId.ObjectId], [Visibility.Type.Visibility])] ()
        note label g = State.modify' (<> [(label, giants g, fmap (\oid -> Visibility.sees (Viewpoint.Seat S.bob) oid g) (giants g))])
        answer :: Asked.Asked GameState.GameState r -> State.State [(String, [ObjectId.ObjectId], [Visibility.Type.Visibility])] r
        answer asked = case Asked.prompt asked of
          Prompt.Search _ _ offered _ -> pure (filter (== found) offered)
          p@(Prompt.Shuffle _) -> note "shuffle" (Asked.game asked) >> pure (S.identityAnswer p)
          Prompt.ChooseTargets _ _ _ sets -> pure (S.preferring ((==) (Just S.bob) . Recipient.playerOf) sets)
          p@(Prompt.ChooseDiscard _ pid _ _ _) | pid == S.bob -> note "discard" (Asked.game asked) >> pure (S.identityAnswer p)
          p -> pure (S.castAnswer p)
        ((_, after), seen) = State.runState (Engine.runGameAsked answer ready (S.cast S.alice spell >> Stack.resolveTop)) []
        at label = lookup label (fmap (\(l, ids, views) -> (l, (ids, views))) seen)
    -- THE gameplay reading, and first: after the shuffle, with the spell still
    -- resolving, bob no longer sees the Giant.
    Spec.assertEqWith s "CR 701.20d at bob's discard prompt he does not see the shuffled Giant" (fmap snd (at "discard")) (Just [Visibility.Type.Obscured])
    Spec.assertEqWith s "CR 701.20d the shuffled Giant is a new object" (fmap ((== [found]) . fst) (at "discard")) (Just False)
    -- The control, off the same run: before the shuffle, bob saw it.
    Spec.assertEqWith s "CR 701.20a at the shuffle prompt bob sees the revealed Giant" (at "shuffle") (Just ([found], [Visibility.Type.Visible]))
    Spec.assertEqWith s "bob discarded a card" (Foldable.length (Game.zoneMembers Zone.Graveyard S.bob after)) 1

-- CR 401.5's special-action half, off printed cards: alice plays with her top
-- card revealed (Future Sight) and turns Pine Walker face up (CR 116.2b). Paying
-- its {4}{G}, she sacrifices Darksteel Colossus to Ashnod's Altar (CR 605.3a),
-- and the Colossus's replacement shuffles it into her library; the shuffle
-- answer sends the old top card to the bottom, so the top changes mid-payment.
-- What bob sees of her live top card is noted at each of her mana-source
-- prompts, either side of the shuffle, and at her priority prompts after it.
-- Driven through Engine.priorityLoop, whose special-action arms open the window.
--
-- The Altar's activation is CR 401.5's other window, opened and closed inside
-- this one (Event.announcing): the prompts after it are the ones only the
-- special action's window holds.
specialActionTopSpec :: forall m n. (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> n ()
specialActionTopSpec s registry =
  Spec.it s "CR 401.5 a top card new since a special action began is held back until it is finished" $ do
    let faceDown placement = placement {Placement.faceDown = Just FaceDownReason.Morphed}
        alice =
          (S.battlefield S.alice ([S.permanent "Future Sight", S.aliased "altar" (S.permanent "Ashnod's Altar"), S.aliased "colossus" (S.permanent "Darksteel Colossus"), S.aliased "walker" (faceDown (S.permanent "Pine Walker"))] <> replicate 3 (S.permanent "Forest")))
            { Seat.library = Seq.fromList (S.aliased "top" (S.cardSetup "Island") : replicate 3 (S.cardSetup "Plains"))
            }
    built <- S.buildBoardOrFail s registry (S.board (alice :| [S.playerSetup S.bob]) S.alice S.precombatMain)
    let labelled :: (Stack.HasCallStack) => String -> m ObjectId.ObjectId
        labelled name = maybe (Spec.assertFailure s ("no " <> name)) pure (Map.lookup (Label.MkLabel (Text.pack name)) (Staged.objects built))
    altar <- labelled "altar"
    colossus <- labelled "colossus"
    walker <- labelled "walker"
    top <- labelled "top"
    let note :: String -> GameState.GameState -> State.State (Bool, [(String, Visibility.Type.Visibility)]) ()
        note label g = State.modify' (\(shuffled, notes) -> (shuffled, notes <> foldMap (\oid -> [(label, Visibility.sees (Viewpoint.Seat S.bob) oid g)]) (Game.topOf Zone.Library S.alice g)))
        answer :: (Stack.HasCallStack) => Asked.Asked GameState.GameState r -> State.State (Bool, [(String, Visibility.Type.Visibility)]) r
        answer asked = do
          shuffled <- State.gets fst
          let g = Asked.game asked
              stage = if shuffled then "after" else "before"
          case Asked.prompt asked of
            Prompt.ChooseAction _ pid actions | pid == S.alice -> do
              Monad.when shuffled (note "priority" g)
              pure (Maybe.fromMaybe Action.Type.Pass (Foldable.find (\action -> case action of Action.Type.TurnFaceUp oid _ -> oid == walker; _ -> False) actions))
            Prompt.ChooseManaSource _ pid _ sources _ | pid == S.alice -> do
              note ("payment " <> stage) g
              pure (Just (if not shuffled && Foldable.elem altar sources then altar else NonEmpty.head (NonEmpty.fromList (filter (/= altar) (NonEmpty.toList sources)))))
            Prompt.ChooseExtraManaSource {} -> pure Nothing
            Prompt.ChooseSacrifices {} -> pure (Set.singleton colossus)
            Prompt.Shuffle cards -> do
              State.modify' (\(_, notes) -> (True, notes))
              pure (filter (/= top) cards <> filter (== top) cards)
            p -> pure (S.identityAnswer p)
        ((_, after), (_, seen)) = State.runState (Engine.runGameAsked answer (Staged.state built) Engine.priorityLoop) (False, [])
        at label = fmap snd (filter (\(l, _) -> l == label) seen)
    -- THE gameplay reading, and first: with the payment still under way, bob
    -- does not see the card the shuffle put on top.
    Spec.assertBool s (not (Foldable.null (at "payment after"))) "alice was asked for mana after the shuffle"
    Spec.assertBool s (Foldable.all (== Visibility.Type.Obscured) (at "payment after")) "CR 401.5 at each payment prompt after the shuffle, bob does not see her new top card"
    Spec.assertEqWith s "CR 401.5 once the Walker is face up, he does" (take 1 (at "priority")) [Visibility.Type.Visible]
    -- The controls, off the same run.
    Spec.assertBool s (not (Foldable.null (at "payment before")) && Foldable.all (== Visibility.Type.Visible) (at "payment before")) "before the shuffle, he sees the top card as the action began"
    Spec.assertEqWith s "CR 702.37e the Walker was turned face up" (fmap Object.facing (Game.lookupObject walker after)) (Just Facing.FaceUp)
    Spec.assertBool s (Game.topOf Zone.Library S.alice after /= Just top) "the shuffle changed her top card"

-- Temporal Aperture's ruling ("if ... that card otherwise leaves the top of
-- your library, the effect ends", CR 611.2b): the Aperture reveals Grizzly
-- Bears on top, and Quick Study draws it with Golgari Thug in alice's
-- graveyard, so each draw first asks whether to dredge (CR 702.52a). What bob
-- sees of her top card is noted at each dredge prompt; at the second, still
-- inside the one instruction, the Bears are in hand and Craw Wurm is on top.
-- Driven through Engine.priorityLoop.
apertureMidInstructionSpec :: forall m n. (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> n ()
apertureMidInstructionSpec s registry =
  Spec.it s "CR 611.2b Temporal Aperture's reveal ends as its card leaves the top, inside one instruction" $ do
    let alice =
          (S.battlefield S.alice (S.aliased "aperture" (S.permanent "Temporal Aperture") : replicate 8 (S.permanent "Island")))
            { Seat.hand = Seq.fromList [S.aliased "study" (S.cardSetup "Quick Study")],
              Seat.graveyard = Seq.fromList [S.cardSetup "Golgari Thug"],
              Seat.library = Seq.fromList (S.aliased "bears" (S.cardSetup "Grizzly Bears") : S.aliased "wurm" (S.cardSetup "Craw Wurm") : replicate 4 (S.cardSetup "Island"))
            }
    built <- S.buildBoardOrFail s registry (S.board (alice :| [S.playerSetup S.bob]) S.alice S.precombatMain)
    let labelled :: (Stack.HasCallStack) => String -> m ObjectId.ObjectId
        labelled name = maybe (Spec.assertFailure s ("no " <> name)) pure (Map.lookup (Label.MkLabel (Text.pack name)) (Staged.objects built))
    aperture <- labelled "aperture"
    study <- labelled "study"
    bears <- labelled "bears"
    wurm <- labelled "wurm"
    let answer :: Asked.Asked GameState.GameState r -> State.State [(Maybe ObjectId.ObjectId, Visibility.Type.Visibility)] r
        answer asked =
          let g = Asked.game asked
              idle = Foldable.null (TurnRegisters.stack (GameState.turn g))
           in case Asked.prompt asked of
                Prompt.ChooseAction _ pid actions
                  | pid == S.alice ->
                      let activation action = case action of Action.Type.Activate oid _ -> oid == aperture; _ -> False
                       in pure (Maybe.fromMaybe Action.Type.Pass (Foldable.find activation actions <|> (if idle then Foldable.find (S.isCastOf study) actions else Nothing)))
                Prompt.ChooseManaSource _ _ _ sources _ -> pure (Just (NonEmpty.head sources))
                Prompt.ChooseExtraManaSource {} -> pure Nothing
                Prompt.Shuffle cards -> pure (filter (== bears) cards <> filter (/= bears) cards)
                Prompt.ChooseDredge {} -> do
                  let top = Game.topOf Zone.Library S.alice g
                  State.modify' (<> [(top, maybe Visibility.Type.Obscured (\oid -> Visibility.sees (Viewpoint.Seat S.bob) oid g) top)])
                  pure OptionalDecision.Declines
                p -> pure (S.identityAnswer p)
        ((_, after), seen) = State.runState (Engine.runGameAsked answer (Staged.state built) Engine.priorityLoop) []
    -- THE gameplay reading, and first: at the second dredge prompt bob does not
    -- see the Wurm, which the Bears' draw left on top.
    Spec.assertEqWith s "CR 611.2b at the second dredge prompt bob does not see the new top card" (drop 1 seen) [(Just wurm, Visibility.Type.Obscured)]
    -- The control, off the same run: at the first, he sees the revealed Bears.
    Spec.assertEqWith s "CR 401.5 at the first dredge prompt bob sees the revealed card" (take 1 seen) [(Just bears, Visibility.Type.Visible)]
    Spec.assertEqWith s "Quick Study drew the Bears" (fmap Object.zone (Game.lookupObject bears after)) Nothing

-- Alice holds one card and has two in her library; bob has nothing.
shownBoard :: forall m n. (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> m (GameState.GameState, ObjectId.ObjectId, ObjectId.ObjectId, ObjectId.ObjectId)
shownBoard s registry = do
  let alice = (S.playerSetup S.alice) {Seat.hand = Seq.fromList [S.aliased "held" (S.cardSetup "Thunderous Wrath")], Seat.library = Seq.fromList [S.aliased "top" (S.cardSetup "Grizzly Bears"), S.aliased "second" (S.cardSetup "Grizzly Bears")]}
  built <- S.buildBoardOrFail s registry (S.board (alice :| [S.playerSetup S.bob]) S.alice S.precombatMain)
  let labelled :: (Stack.HasCallStack) => String -> m ObjectId.ObjectId
      labelled name = maybe (Spec.assertFailure s ("no " <> name)) pure (Map.lookup (Label.MkLabel (Text.pack name)) (Staged.objects built))
  held <- labelled "held"
  top <- labelled "top"
  second <- labelled "second"
  pure (Staged.state built, held, top, second)

-- Alice's own grant, stored for the rest of the game.
showing :: ShownCards.ShownCards -> Audience.Audience -> GameState.GameState -> GameState.GameState
showing cards to =
  S.addPlayerEffect Expiry.Never (AffectedPlayers.Scoped (PlayerScope.Related PlayerRelation.You)) (PlayerEffect.Shows (Shows.MkShows cards to Nothing)) S.alice
