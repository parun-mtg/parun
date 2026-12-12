{-# LANGUAGE GADTs #-}
{-# LANGUAGE RankNTypes #-}
{-# LANGUAGE Safe #-}
{-# OPTIONS_GHC -O0 #-}

-- Parun.Engine.Resolve over effects that act on many objects at once, from
-- Exhume to Golgothian Sylex: reanimation, library reveals, sweepers and the
-- tokens they leave. Split out of Parun.MassEffectSpec, which keeps the
-- machinery.
module Parun.BoardEffectSpec where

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
import qualified Parun.Engine.Action as Action
import qualified Parun.Engine.Binding as Binding
import qualified Parun.Engine.Card as Card
import qualified Parun.Engine.Engine as Engine
import qualified Parun.Engine.Event.Record as Event
import qualified Parun.Engine.Game as Game
import qualified Parun.Engine.Projection as Projection
import qualified Parun.Engine.Projection.View as Projection
import qualified Parun.Engine.Replay as Replay
import qualified Parun.Engine.Resolve.Slots as Resolve
import qualified Parun.Engine.Setup as Setup
import qualified Parun.Engine.Stack as Stack
import qualified Parun.Engine.Target as Target
import qualified Parun.Engine.Visibility as Visibility
import qualified Parun.MassEffectSpec as MassEffectSpec
import qualified Parun.Registry as Registry
import qualified Parun.Spec as Spec
import qualified Parun.Support as S
import qualified Parun.Types.Affected as Affected
import qualified Parun.Types.AfterTurn as AfterTurn
import qualified Parun.Types.AnyNumberOf as AnyNumberOf
import qualified Parun.Types.Asked as Asked
import qualified Parun.Types.BeginningStep as BeginningStep
import qualified Parun.Types.Card as Card.Type
import qualified Parun.Types.CardName as CardName
import qualified Parun.Types.CombatStep as CombatStep
import qualified Parun.Types.ContinuousEffect as ContinuousEffect
import qualified Parun.Types.CounterKind as CounterKind
import qualified Parun.Types.DamagePart as DamagePart
import qualified Parun.Types.DealDamage as DealDamage
import qualified Parun.Types.Decider as Decider
import qualified Parun.Types.Effect as Effect
import qualified Parun.Types.EndingStep as EndingStep
import qualified Parun.Types.ExilePlayPermission as ExilePlayPermission
import qualified Parun.Types.Expiry as Expiry.Type
import qualified Parun.Types.Face as Face
import qualified Parun.Types.GameEvent as GameEvent
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.LibraryPosition as LibraryPosition
import qualified Parun.Types.MoveCounters as MoveCounters
import qualified Parun.Types.MovedKinds as MovedKinds
import qualified Parun.Types.Object as Object
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.ObjectRef as ObjectRef
import qualified Parun.Types.OptionalDecision as OptionalDecision
import qualified Parun.Types.Phase as Phase
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.Printing as Printing
import qualified Parun.Types.Prompt as Prompt
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.Recipient as Recipient
import qualified Parun.Types.Response as Response
import qualified Parun.Types.Reveal as Reveal
import qualified Parun.Types.Sickness as Sickness
import qualified Parun.Types.SlotArity as SlotArity
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.StackObjectKind as StackObjectKind
import qualified Parun.Types.StaticRead as StaticRead
import qualified Parun.Types.StepBegan as StepBegan
import qualified Parun.Types.StoredEffects as StoredEffects
import qualified Parun.Types.TapState as TapState
import qualified Parun.Types.TopOfLibrary as TopOfLibrary
import qualified Parun.Types.TurnRegisters as TurnRegisters
import qualified Parun.Types.Visibility as Visibility.Type
import qualified Parun.Types.XDecision as XDecision
import qualified Parun.Types.Zone as Zone

-- Ill-Gotten Gains {2}{B}{B} Sorcery -- "Exile Ill-Gotten Gains. Each player
-- discards their hand, then returns up to three cards from their graveyard to
-- their hand." (checked against api.scryfall.com).
--
-- Each player chooses in APNAP order (CR 101.4) out of their own graveyard,
-- which by then holds the hand they discarded (CR 608.2c), and knows what the
-- earlier players took (CR 101.4b). Three seats, so the third is told two
-- earlier picks.
illGottenGainsSpec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
illGottenGainsSpec s registry =
  let named = Just . CardName.MkCardName . Text.pack
      run :: (forall r. Prompt.Prompt r -> r) -> ObjectId.ObjectId -> GameState.GameState -> GameState.GameState
      run answer spell gs = snd (fst (Replay.record answer gs (S.cast S.alice spell >> Stack.resolveTop)))
   in Spec.describe s "IllGottenGains" $ do
        -- alice holds the spell and a Goblin Piker over Bird Maiden, Ogre Sentry
        -- and Murder; bob holds Benalish Cavalry over Bog Wraith and Benalish
        -- Hero; carol holds nothing over Day of Judgment.
        let stock = do
              gains <- S.printingOf s registry "Ill-Gotten Gains"
              swamp <- S.printingOf s registry "Swamp"
              piker <- S.printingOf s registry "Goblin Piker"
              maiden <- S.printingOf s registry "Bird Maiden"
              sentry <- S.printingOf s registry "Ogre Sentry"
              murder <- S.printingOf s registry "Murder"
              cavalry <- S.printingOf s registry "Benalish Cavalry"
              wraith <- S.printingOf s registry "Bog Wraith"
              hero <- S.printingOf s registry "Benalish Hero"
              judgment <- S.printingOf s registry "Day of Judgment"
              let mana = S.landsFor swamp S.alice 4 S.threePlayerGame
                  (maidenId, g1) = S.addGraveyardCard maiden S.alice mana
                  (sentryId, g2) = S.addGraveyardCard sentry S.alice g1
                  (murderId, g3) = S.addGraveyardCard murder S.alice g2
                  (_, g4) = S.addGraveyardCard wraith S.bob g3
                  (_, g5) = S.addGraveyardCard hero S.bob g4
                  (_, g6) = S.addGraveyardCard judgment S.carol g5
                  (_, g7) = S.addHandCard cavalry S.bob g6
                  -- After the spell: S.handOne replaces alice's hand.
                  (g8, spell) = S.handOne gains g7
                  (_, withSpell) = S.addHandCard piker S.alice g8
              pure
                ( spell,
                  withSpell
                    { GameState.turn =
                        (GameState.turn withSpell)
                          { TurnRegisters.priority = Just S.alice
                          }
                    },
                  (maidenId, sentryId, murderId)
                )
        Spec.it s "CR 608.2c each player discards, then returns up to three cards of their own graveyard, the discarded ones included" $ do
          (spell, gs, (maidenId, _, murderId)) <- stock
          let answer :: Prompt.Prompt r -> r
              answer p = case p of
                Prompt.ChooseAnyNumber _ pid _ AnyNumberOf.CardsInGraveyards offered _ _
                  | pid == S.alice -> Set.fromList [maidenId, murderId]
                  | pid == S.bob -> Set.fromList offered
                  | otherwise -> Set.empty
                _ -> S.identityAnswer p
              after = run answer spell gs
          Spec.assertEqWith
            s
            "each hand holds what its player chose, bob's discarded Cavalry among it"
            (fmap (\pid -> List.sort (MassEffectSpec.namesIn Zone.Hand pid after)) [S.alice, S.bob, S.carol])
            [ List.sort [named "Bird Maiden", named "Murder"],
              List.sort [named "Benalish Cavalry", named "Bog Wraith", named "Benalish Hero"],
              []
            ]
          Spec.assertEqWith
            s
            "the rest stays in each graveyard, and the spell is exiled"
            (fmap (\pid -> List.sort (MassEffectSpec.namesIn Zone.Graveyard pid after)) [S.alice, S.bob, S.carol], MassEffectSpec.namesIn Zone.Exile S.alice after)
            ([List.sort [named "Ogre Sentry", named "Goblin Piker"], [], [named "Day of Judgment"]], [named "Ill-Gotten Gains"])
        -- CR 101.4b: a pair of casts differing only in alice's pick. bob takes
        -- everything when told alice took her Bird Maiden alone, and nothing
        -- otherwise; carol takes her card when told alice's pick and then bob's
        -- three, one entry per chooser.
        Spec.it s "CR 101.4b a later player knows the cards the earlier players took" $ do
          (spell, gs, (maidenId, sentryId, _)) <- stock
          let answer :: ObjectId.ObjectId -> Prompt.Prompt r -> r
              answer hers p = case p of
                Prompt.ChooseAnyNumber _ pid _ AnyNumberOf.CardsInGraveyards offered _ earlier
                  | pid == S.alice -> Set.singleton hers
                  | pid == S.bob ->
                      if Foldable.toList earlier == [(S.alice, Set.singleton maidenId)] then Set.fromList offered else Set.empty
                  | otherwise -> case Foldable.toList earlier of
                      [(first, mine), (who, theirs)] | first == S.alice && mine == Set.singleton maidenId && who == S.bob && Set.size theirs == 3 -> Set.fromList offered
                      _ -> Set.empty
                _ -> S.identityAnswer p
              hands after = fmap (\pid -> List.sort (MassEffectSpec.namesIn Zone.Hand pid after)) [S.bob, S.carol]
          Spec.assertEqWith
            s
            "CR 101.4b told alice took her Bird Maiden, bob took all three and carol her card"
            (hands (run (answer maidenId) spell gs))
            [List.sort [named "Benalish Cavalry", named "Bog Wraith", named "Benalish Hero"], [named "Day of Judgment"]]
          Spec.assertEqWith
            s
            "CR 101.4b told alice took her Ogre Sentry, bob and carol took nothing"
            (hands (run (answer sentryId) spell gs))
            [[], []]

-- CR 401.2's ordered pile named by POSITION rather than by characteristics:
-- ObjectRef.TopOfLibrary, the arm no Filter could stand in for.
--
-- Count on Luck {R}{R}{R} Enchantment -- "At the beginning of your upkeep, exile
-- the top card of your library. You may play that card this turn." (name, cost,
-- type line and Oracle text checked against api.scryfall.com). Its whole text is
-- the one trigger, so nothing else on the card can be what these assertions read.
--
-- The board is built so that three readings of "the top card of your library"
-- are told apart, since a board that cannot distinguish them proves nothing:
--
--   * TOP versus any other card. alice's library holds three distinct cards, so
--     an arm reading the bottom or an arbitrary member names a different one.
--   * YOUR library versus each player's. bob's library is stocked too, with a
--     printing that appears nowhere in alice's, and it must be untouched -- which
--     also covers the "target opponent's" reading.
--   * A LIBRARY read at all versus a battlefield sweep. The enchantment itself
--     and nothing else is on the battlefield, and it stays there.
--
-- The permission the second sentence grants is asserted only as far as CR 400.7's
-- binding goes: the exiled card carries one, which is what proves the MoveToZone's
-- slot bound the incarnation this arm minted rather than some other object.
countOnLuckSpec :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> n ()
countOnLuckSpec s registry =
  let -- alice controls Count on Luck and her library holds `stock`, DEEPEST
      -- FIRST -- S.addLibraryCard puts each card on top, so the last name given
      -- is the top card. bob's library holds one Ogre Sentry, a printing alice
      -- never has. Her upkeep then begins, the trigger goes on the stack and
      -- resolves.
      board stock = do
        countOnLuck <- S.printingOf s registry "Count on Luck"
        sentry <- S.printingOf s registry "Ogre Sentry"
        stocked <- mapM (S.printingOf s registry) stock
        let (luckId, g1) = S.addPermanent countOnLuck S.alice (Setup.emptyGame S.bothPlayers)
            g2 = List.foldl' (\g p -> snd (S.addLibraryCard p S.alice g)) g1 stocked
            g3 = snd (S.addLibraryCard sentry S.bob g2)
            upkeep = Phase.Beginning BeginningStep.Upkeep
            begun =
              Event.recordEvent
                (GameEvent.StepBegan (StepBegan.MkStepBegan upkeep S.alice))
                ( g3
                    { GameState.turn =
                        (GameState.turn g3)
                          { TurnRegisters.phase = upkeep,
                            TurnRegisters.activePlayer = S.alice
                          }
                    }
                )
            onStack = S.runPure S.identityAnswer begun Engine.settleForPriority
        pure (luckId, S.runPure S.identityAnswer onStack Engine.priorityLoop)
      -- What the top-level namesIn answers with. It reports a zone in its own
      -- order, which for a library is top first -- Parun.Engine.Game.zoneMembers
      -- hands the Seq back as stored.
      named = Just . CardName.MkCardName . Text.pack
      permissionsIn pid gs = fmap (Maybe.listToMaybe . Object.playPermissions) (Maybe.mapMaybe (\oid -> Game.lookupObject oid gs) (Game.zoneMembers Zone.Exile pid gs))
   in Spec.describe s "CountOnLuck" $ do
        Spec.it s "CR 401.2 the top card of your library, and only it, is exiled" $ do
          (luckId, after) <- board ["Goblin Piker", "Bird Maiden", "Benalish Hero"]
          Spec.assertEqWith
            s
            "the Benalish Hero on top is in exile and the two under it are still in the library, in order"
            (MassEffectSpec.namesIn Zone.Exile S.alice after, MassEffectSpec.namesIn Zone.Library S.alice after)
            ([named "Benalish Hero"], [named "Bird Maiden", named "Goblin Piker"])
          Spec.assertEqWith
            s
            "bob's library is untouched, so this is not each player's library and not an opponent's"
            (MassEffectSpec.namesIn Zone.Library S.bob after, MassEffectSpec.namesIn Zone.Exile S.bob after)
            ([named "Ogre Sentry"], [])
          Spec.assertBool s (S.onBattlefield luckId after) "the enchantment is still on the battlefield, so nothing swept it"
          Spec.assertEqWith
            s
            "the one exiled card carries the play permission, so the move bound the incarnation IT minted"
            (fmap Maybe.isJust (permissionsIn S.alice after))
            [True]

-- CR 611.2a: a duration that names a WINDOW rather than a deadline, on the PLAY
-- PERMISSION carrier -- Galvanic Relay {2}{R} Sorcery, "Exile the top card of
-- your library. During your next turn, you may play that card. / Storm" (name,
-- cost, type line and Oracle text checked against api.scryfall.com 2026-09-22).
-- Storm is printed and works; with no spell cast before it the trigger makes no
-- copy, so nothing on the card but those two sentences reaches these assertions.
--
-- The permission lands on Object.playPermissions under Expiry.DuringTurnOf and
-- Parun.Engine.Cast.permitsPlayUnderPermission is the gate that keeps it inert until
-- that turn -- the second carrier to ask Parun.Engine.Expiry.begun.
--
-- THE PAIR is Commune with Lava {X}{R}{R} Instant, announced at X = 1: the same
-- one card off the same library under a permission for the same player, differing
-- only in that its duration states an END and no beginning (Duration.UntilEndOfYourNextTurn).
-- A leg that is green because the exiled card was unaffordable, uncastable by
-- timing or never exiled at all would take the pair down with it.
--
-- EIGHT Mountains, so the exiled Goblin Piker's {2}{R} is payable on every turn
-- asked about, the turn the Relay itself was cast included (cast-gate vacuity).
galvanicRelaySpec :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> n ()
galvanicRelaySpec s registry =
  let -- The active player's precombat main phase with priority, which is where a
      -- sorcery-speed play is offered at all (CR 307.1).
      mainPhase gs =
        gs
          { GameState.turn =
              (GameState.turn gs)
                { TurnRegisters.phase = Phase.PrecombatMain,
                  TurnRegisters.priority = Just (TurnRegisters.activePlayer (GameState.turn gs))
                }
          }
      offeredTo pid oid gs = any (S.isCastOf oid) (Action.legalActions pid (mainPhase gs))
      permissionFor oid gs = Game.lookupObject oid gs >>= Maybe.listToMaybe . Object.playPermissions
   in Spec.describe s "GalvanicRelay" $ do
        -- THE PROVING TEST: the window has not begun on the turn the Relay
        -- resolved, and the pair's end-only duration is live on that same turn.
        Spec.it s "CR 611.2a the permission is inert on the turn it was stored, where an end-only duration is not" $ do
          (exiled, relayed) <- relayBoard s registry "Galvanic Relay"
          (openExiled, communed) <- relayBoard s registry "Commune with Lava"
          Spec.assertBool s (not (offeredTo S.alice exiled relayed)) "CR 611.2a: alice's next turn has not begun, so the exiled card is not offered"
          Spec.assertBool s (offeredTo S.alice openExiled communed) "the pair: under a duration that states only an end, the same card is offered at once"
          -- Ordered BEHIND the offers so a permission that was never stored
          -- reddens the pair rather than being absorbed here.
          Spec.assertEqWith s "the Relay stored a window naming alice's turn after turn 1" (fmap ExilePlayPermission.expiry (permissionFor exiled relayed)) (Just (Expiry.Type.DuringTurnOf (AfterTurn.MkAfterTurn S.alice 1)))
          Spec.assertEqWith s "and the pair a deadline off the same pair of samples" (fmap ExilePlayPermission.expiry (permissionFor openExiled communed)) (Just (Expiry.Type.AtEndOfTurnOf (AfterTurn.MkAfterTurn S.alice 1)))

-- alice's precombat main phase on turn 1, eight Mountains out and one Goblin
-- Piker as the whole of her library, with `name` in hand and cast. Returns the
-- id the exile MINTED (CR 400.7) rather than the library card's, and the board
-- with the stack resolved down to empty -- which is what settles Galvanic
-- Relay's storm trigger along with the spell.
relayBoard :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> String -> m (ObjectId.ObjectId, GameState.GameState)
relayBoard s registry name = do
  mountain <- S.printingOf s registry "Mountain"
  spell <- S.printingOf s registry name
  piker <- S.printingOf s registry "Goblin Piker"
  let g1 = snd (S.addLibraryCard piker S.alice (S.landsFor mountain S.alice 8 (Setup.emptyGame S.bothPlayers)))
      (spellId, g2) = S.addHandCard spell S.alice g1
      board =
        g2
          { GameState.turn =
              (GameState.turn g2)
                { TurnRegisters.activePlayer = S.alice,
                  TurnRegisters.phase = Phase.PrecombatMain,
                  TurnRegisters.priority = Just S.alice
                }
          }
      -- Commune with Lava's X, which Galvanic Relay never asks: its depth is a
      -- literal one.
      announcing :: Prompt.Prompt r -> r
      announcing p = case p of
        Prompt.ChooseX {} -> XDecision.Announces 1
        _ -> S.identityAnswer p
      step gs game = S.runPure announcing gs (game >> Engine.settleForPriority)
      resolveAll gs = if null (TurnRegisters.stack (GameState.turn gs)) then gs else resolveAll (step gs Stack.resolveTop)
      after = resolveAll (step board (S.cast S.alice spellId))
  Spec.assertEqWith s "one card is in exile" (length (Game.zoneMembers Zone.Exile S.alice after)) 1
  case Game.zoneMembers Zone.Exile S.alice after of
    [exiled] -> pure (exiled, after)
    _ -> pure (ObjectId.MkObjectId 0, after)

-- A COMPUTED depth on ObjectRef.TopOfLibrary: CR 601.2b's announced X, read as
-- how deep into a library a move reaches. Act on Impulse's literal three
-- (data/scenarios/board-effect) cannot tell "the depth is a number" from "the
-- depth is a number the card computed"; Commune with Lava's X is the first
-- printing that can.
--
-- Commune with Lava {X}{R}{R} Instant -- "Exile the top X cards of your library.
-- Until the end of your next turn, you may play those cards." (name, cost, type
-- line and Oracle text checked against api.scryfall.com). Its whole printed text
-- is those two sentences.
--
-- The board tells the readings apart:
--
--   * The ANNOUNCED X versus any fixed number. Two legs on the same library and
--     the same six Mountains announce X = 1 and X = 3 and must exile one card and
--     three; a depth read as a literal, or as zero because nothing saw the X,
--     gives both legs the same answer.
--   * SIX Mountains on both legs, so the X = 3 leg is not proving something about
--     affordability (cast-gate vacuity): X = 1 leaves four Mountains unspent.
--   * YOUR library versus each player's. bob's library holds a printing alice
--     never has, and it must be untouched.
--   * CR 609.3: X = 3 against a two-card library exiles two rather than failing.
communeWithLavaSpec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
communeWithLavaSpec s registry =
  let -- alice holds Commune with Lava over six Mountains, her library stocked with
      -- `stock` DEEPEST FIRST -- S.addLibraryCard puts each card on top, so the
      -- last name given is the top card. bob's library holds one Ogre Sentry, a
      -- printing alice never has. `x` is what she announces.
      board x stock = do
        mountain <- S.printingOf s registry "Mountain"
        commune <- S.printingOf s registry "Commune with Lava"
        sentry <- S.printingOf s registry "Ogre Sentry"
        stocked <- mapM (S.printingOf s registry) stock
        let g1 = List.foldl' (\g p -> snd (S.addLibraryCard p S.alice g)) (S.landsInPlay mountain 6) stocked
            g2 = snd (S.addLibraryCard sentry S.bob g1)
            (withSpell, spell) = S.handOne commune g2
            announced = x :: Natural.Natural
            announcing :: Prompt.Prompt r -> r
            announcing p = case p of
              Prompt.ChooseX {} -> XDecision.Announces announced
              _ -> S.identityAnswer p
            afterCast = S.runPure announcing withSpell (S.cast S.alice spell)
        pure (S.runPure announcing afterCast Engine.priorityLoop)
      named = Just . CardName.MkCardName . Text.pack
      -- SORTED, because exile is a holding area with no order of its own (CR
      -- 406.1).
      exiledNames pid = List.sort . MassEffectSpec.namesIn Zone.Exile pid
      permissionsIn pid gs = fmap (not . null . Object.playPermissions) (Maybe.mapMaybe (\oid -> Game.lookupObject oid gs) (Game.zoneMembers Zone.Exile pid gs))
      fiveCards = ["Goblin Piker", "Bird Maiden", "Benalish Hero", "Hill Giant", "Sabretooth Tiger"]
   in Spec.describe s "CommuneWithLava" $ do
        -- The pair, and the whole proof: one board, two announced values, two
        -- depths.
        Spec.it s "CR 601.2b the announced X is how deep the exile reaches" $ do
          one <- board 1 fiveCards
          three <- board 3 fiveCards
          Spec.assertEqWith
            s
            "X=1 takes the top card alone and leaves the four under it, in order"
            (exiledNames S.alice one, MassEffectSpec.namesIn Zone.Library S.alice one)
            ( [named "Sabretooth Tiger"],
              [named "Hill Giant", named "Benalish Hero", named "Bird Maiden", named "Goblin Piker"]
            )
          Spec.assertEqWith
            s
            "X=3 takes the top three and leaves the two under them, in order"
            (exiledNames S.alice three, MassEffectSpec.namesIn Zone.Library S.alice three)
            ( List.sort [named "Sabretooth Tiger", named "Hill Giant", named "Benalish Hero"],
              [named "Bird Maiden", named "Goblin Piker"]
            )
          Spec.assertEqWith
            s
            "bob's library is untouched on both legs, so this is not each player's library"
            (MassEffectSpec.namesIn Zone.Library S.bob one, MassEffectSpec.namesIn Zone.Library S.bob three)
            ([named "Ogre Sentry"], [named "Ogre Sentry"])
          Spec.assertEqWith
            s
            "every exiled card carries the play permission on both legs, so the move bound the whole group"
            (permissionsIn S.alice one, permissionsIn S.alice three)
            ([True], [True, True, True])
        -- The STATIC-ANALYSIS half, planted rather than read off a card, because no
        -- printing puts a TARGET slot in a library's depth and the gameplay cases
        -- above pass whatever these two answer. Both are the seam a nested Quantity
        -- slips through: objectRefSlots and hasRead reach it only via
        -- objectRefQuantities, and Effect.Reveal is the cheapest of the
        -- ObjectRef-taking opcodes to plant it under. A damage clause's ref is the
        -- same seam and answers the same way, which the last assertion pins:
        -- CR 120.1a admits no card in a library as a damage recipient, so nothing
        -- printed can reach it and only a planted effect can.
        Spec.it s "CR 603.3b a depth nested in an ObjectRef is a slot read and an X read" $ do
          let slot = SlotName.MkSlotName (Text.pack "victim")
              -- A slotless reveal: the planted Quantity is in the ref's depth,
              -- and the bind slot is a separate position this case says nothing
              -- about.
              depthOf q = Effect.Reveal (Reveal.MkReveal (ObjectRef.TopOfLibrary (TopOfLibrary.MkTopOfLibrary (PlayerRef.Relative PlayerRelation.You) q Nothing LibraryPosition.Top)) Nothing Nothing)
          -- SlotArity.Amount and not One: the depth reads the slot's amount
          -- rather than an object, so the entry is a read with no arity claim on
          -- it (Parun.Engine.Resolve.Slots.quantitySlots).
          Spec.assertEqWith
            s
            "a depth naming a slot is reported, so the CR 603.3b dataflow lint sees it"
            (Resolve.slotsOf (depthOf (Quantity.InSlot slot)))
            (Map.singleton slot SlotArity.Amount)
          Spec.assertEqWith
            s
            "and a literal depth names none, so the report is the depth's and not the arm's"
            (Resolve.slotsOf (depthOf (Quantity.Literal 3)))
            Map.empty
          Spec.assertEqWith
            s
            "CR 107.3: a depth reading X makes the effect an X reader"
            (Resolve.hasRead StaticRead.ReadsX [depthOf (Quantity.InSlot Binding.variableX)], Resolve.hasRead StaticRead.ReadsX [depthOf (Quantity.Literal 3)])
            (True, False)
          -- The third reader of the same seam, and the one CR 603.3b's elision
          -- rests on: a PlayerRef nested in the depth is a TARGET slot that
          -- QuantitySlot.slots leaves to this module, so the effect must stop claiming
          -- its reads are fully stated. A LifeTotal over a slot rather than a bare
          -- Quantity.InSlot, since that arm is slotless-exhaustive on its own.
          Spec.assertEqWith
            s
            "CR 603.3b: a depth hiding a target slot is not exhaustively reported"
            ( Resolve.slotsAreExhaustive (depthOf (Quantity.LifeTotal (PlayerRef.InSlot slot))),
              Resolve.slotsAreExhaustive (depthOf (Quantity.Literal 3))
            )
            (False, True)
          -- The same three answers off Effect.DealDamage, whose clause carries a
          -- ref of its own: its amount is a Literal throughout, so every answer
          -- here is the REF's depth and not the clause's amount.
          let damageDepthOf q =
                Effect.DealDamage
                  ( DealDamage.MkDealDamage
                      (Seq.singleton (DamagePart.MkDamagePart (ObjectRef.TopOfLibrary (TopOfLibrary.MkTopOfLibrary (PlayerRef.Relative PlayerRelation.You) q Nothing LibraryPosition.Top)) (Quantity.Literal 1)))
                      Nothing
                      Nothing
                      Nothing
                      Nothing
                      Nothing
                      Nothing
                      False
                  )
          Spec.assertEqWith
            s
            "a damage clause's own ref reports its depth's slot, X read and exhaustiveness alike"
            ( Resolve.slotsOf (damageDepthOf (Quantity.InSlot slot)),
              Resolve.hasRead StaticRead.ReadsX [damageDepthOf (Quantity.InSlot Binding.variableX)],
              Resolve.slotsAreExhaustive (damageDepthOf (Quantity.LifeTotal (PlayerRef.InSlot slot)))
            )
            (Map.singleton slot SlotArity.Amount, True, False)
          -- And the same three off CR 122.5's GIVER, which is the seam's newest
          -- reader: `from` was a bare SlotName until it was widened to a whole
          -- ObjectRef, and two of the three arms above kept compiling while
          -- reading only the moved kinds' count -- so a depth nested in the giver
          -- was invisible to both (#2729). The moved kinds are EveryOfKind, which
          -- writes no count of its own, so every answer here is the ref's depth.
          -- The destination reports SlotArity.Many beside it, both sides being
          -- ObjectRefs since the second one was widened to a group too.
          let giverDepthOf q =
                Effect.MoveCounters
                  ( MoveCounters.MkMoveCounters
                      (ObjectRef.TopOfLibrary (TopOfLibrary.MkTopOfLibrary (PlayerRef.Relative PlayerRelation.You) q Nothing LibraryPosition.Top))
                      (MovedKinds.EveryOfKind CounterKind.PlusOnePlusOne)
                      Nothing
                      (ObjectRef.InSlot (SlotName.MkSlotName (Text.pack "recipient")))
                  )
          Spec.assertEqWith
            s
            "a counter move's giver reports its depth's slot, X read and exhaustiveness alike"
            ( Resolve.slotsOf (giverDepthOf (Quantity.InSlot slot)),
              Resolve.hasRead StaticRead.ReadsX [giverDepthOf (Quantity.InSlot Binding.variableX)],
              Resolve.slotsAreExhaustive (giverDepthOf (Quantity.LifeTotal (PlayerRef.InSlot slot)))
            )
            (Map.fromList [(slot, SlotArity.Amount), (SlotName.MkSlotName (Text.pack "recipient"), SlotArity.Many)], True, False)
          Spec.assertEqWith
            s
            "and a literal depth reads no X and states its slots whole, so the answers are the depth's"
            ( Resolve.hasRead StaticRead.ReadsX [giverDepthOf (Quantity.Literal 3)],
              Resolve.slotsAreExhaustive (giverDepthOf (Quantity.Literal 3))
            )
            (False, True)

-- Every stored continuous effect's affected set. CR 611.2c is a claim about
-- exactly this field, so the tests below read it directly as well as through the
-- projection: a filter stored here and re-evaluated would pass a naive
-- power-is-4 assertion.
affectedSets :: GameState.GameState -> [Affected.Affected]
affectedSets = fmap ContinuousEffect.affected . (StoredEffects.continuousEffects . GameState.stored)

-- ObjectRef.ChosenPermanents under Effect.MoveToZone: the CR 608.2d subset a
-- MOVE names, where Tovolar's is the subset a CR 701.27a turn names.
--
-- Glorious Protector {2}{W}{W} Creature -- Angel Cleric 3/4 (flash, flying,
-- foretell {2}{W}) is the producer: "when this creature enters, you may exile any
-- number of non-Angel creatures you control until this creature leaves the
-- battlefield".
--
-- TWO things are new here. The gather is one. The other is CR 610.3's duration:
-- the printed "until" makes this one one-shot effect with an end, so the exile is
-- declined outright once the Protector has gone (CR 610.3b) and the return is a
-- one-shot effect rather than an ability anybody can respond to. NOT the printed
-- pair Savior of Ollenbock has (Parun.KeywordTriggerSpec) -- that card really does
-- print a second triggered ability, and its Oracle text says so.
--
-- The board makes every conjunct of the ref's Filter load-bearing, and each is a
-- different way a wrong gather would over-reach: three non-Angel creatures alice
-- controls are the candidates, of which the chooser names ONE, so "the chosen
-- ones" and "all of them" differ; alice's Angel of Finality is a creature she
-- controls that the printed "non-Angel" excludes; bob's Hill Giant is a non-Angel
-- creature that "you control" excludes; and the Protector itself is an Angel, so
-- the card never sweeps itself up without needing a printed "other".
gloriousProtectorSpec :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> n ()
gloriousProtectorSpec s registry =
  let exiledNames gs = List.sort (MassEffectSpec.namesIn Zone.Exile S.alice gs <> MassEffectSpec.namesIn Zone.Exile S.bob gs)
      -- alice: four Plains, three non-Angel creatures, an Angel, and the Protector
      -- in hand. bob: one non-Angel creature. Nothing is tapped and nothing has
      -- entered this way, so the only trigger any leg places is the Protector's.
      board protector plains piker maiden sentry angel giant =
        let g0 = List.foldl' (\g _ -> snd (S.addPermanent plains S.alice g)) (Setup.emptyGame S.bothPlayers) [1 :: Int .. 4]
            (_, g1) = S.addPermanent piker S.alice g0
            (_, g2) = S.addPermanent maiden S.alice g1
            (_, g3) = S.addPermanent sentry S.alice g2
            (_, g4) = S.addPermanent angel S.alice g3
            (_, g5) = S.addPermanent giant S.bob g4
         in S.handOne protector g5
      -- Accepts the printed "may" -- without which no leg below reaches the
      -- gather at all, CR 603.5's default being to decline.
      accepting :: Prompt.Prompt r -> r
      accepting p = case p of
        Prompt.ChooseOptional {} -> OptionalDecision.Exercises
        _ -> S.identityAnswer p
      -- Accepts the may and names EXACTLY these permanents, offered or not: the
      -- fixture has to say what the chooser said, since a fallback that happened
      -- to agree would prove nothing.
      namingExactly :: Set.Set ObjectId.ObjectId -> Prompt.Prompt r -> r
      namingExactly wanted p = case p of
        Prompt.ChooseAnyNumber _ _ _ AnyNumberOf.Permanents _ _ _ -> wanted
        _ -> accepting p
      -- Was the subset actually put to a player? Read off the recorded responses
      -- rather than off the board, so "nobody was asked" and "asked and answered
      -- with nothing" stay distinguishable.
      wasAsked responses =
        let isChoice r = case r of
              Response.ChoseAnyNumberOfPermanents _ -> True
              _ -> False
         in any isChoice responses
      recording :: (forall r. Prompt.Prompt r -> r) -> (GameState.GameState, ObjectId.ObjectId) -> (GameState.GameState, [Response.Response])
      recording answer (withSpell, spell) =
        let ((_, afterCast), castResponses) = Replay.record answer withSpell (S.cast S.alice spell)
            ((_, after), loopResponses) = Replay.record answer afterCast Engine.priorityLoop
         in (after, castResponses <> loopResponses)
      printings = do
        protector <- S.printingOf s registry "Glorious Protector"
        plains <- S.printingOf s registry "Plains"
        piker <- S.printingOf s registry "Goblin Piker"
        maiden <- S.printingOf s registry "Bird Maiden"
        sentry <- S.printingOf s registry "Ogre Sentry"
        angel <- S.printingOf s registry "Angel of Finality"
        giant <- S.printingOf s registry "Hill Giant"
        pure (board protector plains piker maiden sentry angel giant)
   in Spec.describe s "GloriousProtector" $ do
        -- The empty answer CR 608.2d admits, which is a different thing from the
        -- may being declined below: the player WAS asked and named nobody.
        Spec.it s "CR 608.2d naming nobody is a legal answer, and the player was still asked" $ do
          staged <- printings
          let (after, responses) = recording (namingExactly Set.empty) staged
          Spec.assertBool s (wasAsked responses) "the subset was put to the controller"
          Spec.assertEqWith s "and nothing left the battlefield" (exiledNames after) []

-- The Oblivion Ring family's opponent-facing half, which Glorious Protector above
-- structurally cannot reach: its gather is "creatures YOU control", so every card
-- it exiles is one alice both owns and controls, and CR 610.3c -- "an object
-- returned to the battlefield this way returns under its owner's control" -- says
-- nothing observable on that board.
--
-- Banisher Priest {1}{W}{W} Creature -- Human Cleric 2/2 is the producer: "when
-- this creature enters, exile target creature an opponent controls until this
-- creature leaves the battlefield". It is the corpus's first TARGETED move
-- carrying a CR 610.3 duration, and the first whose victim belongs to another
-- seat.
--
-- Three seats, because "an opponent" and "the other player" are one player on
-- two: bob's Hill Giant is the target, and carol's Goblin Piker is a creature an
-- opponent controls that was not named, so "the target" and "every opponent's
-- creature" differ. Two candidates also make the announcement a real choice
-- rather than a short-circuit.
--
-- CR 610.3c is a REGRESSION FENCE here and not a proof: the return runs through
-- the zone-change door that names no controller, so CR 110.2a's default makes it
-- the owner by construction and no mutation of Parun.Engine.MoveDuration can spell
-- the other reading -- the watch remembers the source and the zone, and the
-- exiling ability's controller is not recorded. What the leg does separate is
-- "returns to whoever exiled it", which is what the OUTBOUND move does (Resolve's
-- MoveToZone arm hands the funnel `Just controller`): an engine reusing that on
-- the way back puts the Giant on alice's battlefield.
banisherPriestSpec :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> n ()
banisherPriestSpec s registry =
  let named = CardName.MkCardName . Text.pack
      -- The names a seat CONTROLS (CR 110.2a), which Game.zoneMembers -- indexed
      -- by OWNER (CR 108.3) -- cannot answer.
      controlledNames pid gs =
        List.sort
          ( fmap
              (\oid -> fmap S.nameOf (Game.cardOf oid gs))
              (filter (\oid -> Projection.controllerOf oid gs == Just pid) (Set.toList (GameState.battlefield gs)))
          )
      exiledNames gs = List.sort (concatMap (\pid -> MassEffectSpec.namesIn Zone.Exile pid gs) [S.alice, S.bob, S.carol])
      permanentNamed name gs =
        List.find
          (\oid -> fmap S.nameOf (Game.cardOf oid gs) == Just (named name))
          (Set.toList (GameState.battlefield gs))
      -- alice: three Plains and the Priest in hand. bob: a Hill Giant. carol: a
      -- Goblin Piker. Nothing else triggers.
      board priest plains giant piker =
        let g0 = S.landsFor plains S.alice 3 S.threePlayerGame
            (_, g1) = S.addPermanent giant S.bob g0
            (_, g2) = S.addPermanent piker S.carol g1
         in S.handOne priest g2
      -- Name bob's Giant out of the OFFERED set rather than building a recipient:
      -- CR 608.2b re-reads the announcement at resolution, and a hand-built
      -- Recipient.ToObject of the same permanent is a different recipient from the
      -- ToCreature a Creatures pool offers.
      targeting :: ObjectId.ObjectId -> Prompt.Prompt r -> r
      targeting oid p = case p of
        Prompt.ChooseTargets _ _ _ sets ->
          fmap (\(_, legal) -> Set.filter ((== Just oid) . Recipient.objectOf) legal) sets
        _ -> S.identityAnswer p
      cast :: (forall r. Prompt.Prompt r -> r) -> (GameState.GameState, ObjectId.ObjectId) -> GameState.GameState
      cast answer (withSpell, spell) =
        let afterCast = S.runPure answer withSpell (S.cast S.alice spell)
         in S.runPure answer afterCast Engine.priorityLoop
      printings = do
        priest <- S.printingOf s registry "Banisher Priest"
        plains <- S.printingOf s registry "Plains"
        giant <- S.printingOf s registry "Hill Giant"
        piker <- S.printingOf s registry "Goblin Piker"
        pure (board priest plains giant piker)
      -- Cast the Priest naming bob's Giant, and hand back the board with the
      -- Giant in exile and the Priest still alive.
      exiledBoard = do
        staged <- printings
        pure (fmap (\giant -> cast (targeting giant) staged) (permanentNamed "Hill Giant" (fst staged)))
   in Spec.describe s "BanisherPriest" $ do
        -- CR 603.3d: the trigger's announcement named ONE of the two creatures
        -- alice's opponents control, and the duration holds it there while the
        -- Priest lives.
        Spec.it s "CR 610.3 only the named creature is exiled, and it stays there while the Priest lives" $ do
          mExiled <- exiledBoard
          case mExiled of
            Nothing -> Spec.assertFailure s "fixture should give bob a Hill Giant"
            Just exiled -> do
              Spec.assertEqWith s "bob's Giant, and only it, is in exile" (exiledNames exiled) [Just (named "Hill Giant")]
              Spec.assertEqWith s "and carol's Piker, an opponent's creature that was not named, stays put" (controlledNames S.carol exiled) [Just (named "Goblin Piker")]

-- ObjectRef.EachCardInHiddenZone over a library under Effect.MoveToZone: CR 400.12's
-- whole-zone instruction over CR 400.1's other hidden per-player zone, where
-- Ignorant Bliss' EachCardInYourHand takes the first.
--
-- Leveler {5} Artifact Creature -- Juggernaut 10/10 is the producer: "when this
-- creature enters, exile all cards from your library". One ability, one clause,
-- no shuffle and no reveal, so the sweep is the whole of what it does.
--
-- NOT A SEARCH, which is the rules question the arm rests on. CR 701.23a's
-- search FINDS a card matching a description; Leveler states no description and
-- offers no choice, so CR 701.23b's "isn't required to find" has nothing to
-- reach and CR 701.23f's search triggers do not fire. Nor does anything shuffle:
-- CR 701.24 gives a merely-swept library no shuffle. The third leg below reads
-- the recorded responses for exactly those two, since a board cannot otherwise
-- tell "swept" from "searched and found everything".
--
-- The board makes each reading of the sweep distinguishable: alice's library
-- holds THREE distinct cards, so "all of them", "one of them" and "none of them"
-- are three different exiles; bob's library holds two more, so "your library"
-- and "each library" differ; and a Plains sits in alice's hand, so the other
-- hidden zone would show if the arm reached the wrong one. CR 704.5b is the
-- consequence Leveler is printed for, and the last pair below is the same draw
-- on two boards differing only in whether the Leveler was cast.
levelerSpec :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> n ()
levelerSpec s registry =
  let sortedNames zone pid gs = List.sort (MassEffectSpec.namesIn zone pid gs)
      -- alice: five Plains to pay {5}, a three-card library, a Plains in hand and
      -- the Leveler in hand. bob: a two-card library and nothing else, so the
      -- only trigger any leg places is the Leveler's.
      board leveler plains piker maiden sentry giant angel =
        let g0 = S.landsFor plains S.alice 5 (Setup.emptyGame S.bothPlayers)
            (_, g1) = S.addLibraryCard piker S.alice g0
            (_, g2) = S.addLibraryCard maiden S.alice g1
            (_, g3) = S.addLibraryCard sentry S.alice g2
            (_, g4) = S.addLibraryCard giant S.bob g3
            (_, g5) = S.addLibraryCard angel S.bob g4
            -- handOne REPLACES alice's hand, so the Plains that proves the sweep
            -- found the library rather than the other hidden zone goes in after.
            (g6, spell) = S.handOne leveler g5
            (_, g7) = S.addHandCard plains S.alice g6
         in (g7, spell)
      printings = do
        leveler <- S.printingOf s registry "Leveler"
        plains <- S.printingOf s registry "Plains"
        piker <- S.printingOf s registry "Goblin Piker"
        maiden <- S.printingOf s registry "Bird Maiden"
        sentry <- S.printingOf s registry "Ogre Sentry"
        giant <- S.printingOf s registry "Hill Giant"
        angel <- S.printingOf s registry "Angel of Finality"
        pure (board leveler plains piker maiden sentry giant angel)
   in Spec.describe s "Leveler" $ do
        -- CR 701.23 and CR 701.24, read off the recorded responses: the sweep asks
        -- nobody to find anything and shuffles nothing. A board cannot show this,
        -- because a search that found every card would leave the same exile.
        Spec.it s "CR 701.23a a sweep is not a search, and CR 701.24 shuffles nothing" $ do
          staged <- printings
          let (withSpell, spell) = staged
              ((_, afterCast), castResponses) = Replay.record S.identityAnswer withSpell (S.cast S.alice spell)
              ((_, after), loopResponses) = Replay.record S.identityAnswer afterCast Engine.priorityLoop
              responses = castResponses <> loopResponses
              searched r = case r of
                Response.Searched _ -> True
                Response.ChoseSearchZones _ -> True
                _ -> False
              shuffled r = case r of
                Response.Shuffled _ -> True
                _ -> False
          -- The two negatives are over a REAL response log, not an empty one:
          -- the cast and the loop both recorded, so "no search" is a statement
          -- about what this resolution asked rather than about a recorder that
          -- never ran.
          Spec.assertBool s (not (null responses)) "the run recorded responses"
          Spec.assertBool s (not (any searched responses)) "no search was put to a player"
          Spec.assertBool s (not (any shuffled responses)) "and no library was shuffled"
          -- Anti-vacuity: the sweep really did run under the same answerer, so
          -- the two negatives above are about a resolved Leveler.
          Spec.assertEqWith s "and the sweep still happened" (sortedNames Zone.Library S.alice after) []

-- Aim Caldera Breaker's reflexive at anything BUT bob's two creatures, falling
-- back to the Angel when -- as the card's own words require -- there is nothing
-- else. FILTERED rather than replaced, so a pool that wrongly offered alice's own
-- Breaker or one of bob's Mountains would take the damage and leave the Angel at
-- zero: "an opponent controls" and "creature or planeswalker" are read rather
-- than assumed.
calderaBreakerAnswer :: ObjectId.ObjectId -> ObjectId.ObjectId -> Prompt.Prompt r -> r
calderaBreakerAnswer angel giant p = case p of
  Prompt.ChooseTargets _ _ _ sets ->
    fmap
      ( \(_, legal) ->
          let others = Set.filter (\r -> Recipient.objectOf r /= Just angel && Recipient.objectOf r /= Just giant) legal
           in if Set.null others then Set.filter ((== Just angel) . Recipient.objectOf) legal else others
      )
      sets
  _ -> S.identityAnswer p

-- ObjectRef.EachCardInHiddenZone over a library with a STATED filter, the sweep levelerSpec
-- above takes bare: CR 109.2a's "card" beside the name of a zone, where the bare
-- form is CR 400.12's instruction to the zone itself.
--
-- Caldera Breaker {3}{R}{R}{R} Artifact Creature -- Golem 6/6 (Alchemy: Ixalan,
-- Oracle text fetched from Scryfall 2026-09-02) is the producer: "When Caldera
-- Breaker enters, exile all Mountain cards from your library. When you do,
-- Caldera Breaker deals that much damage to target creature or planeswalker an
-- opponent controls."
--
-- NOT A SEARCH, which is the rules question this arm rests on and which a stated
-- characteristic does not change. CR 701.23a's search LOOKS AT a zone and FINDS
-- cards matching a description; this text says neither word, so CR 701.23b's
-- "isn't required to find" governs nobody here -- that rule is about a player who
-- is searching -- CR 701.23f's search triggers do not fire, and CR 701.24
-- shuffles nothing.
--
-- The board tells the readings apart. alice's library INTERLEAVES three Mountains
-- with three distinct nonland cards, so "the matches", "the whole zone" and "a
-- prefix" are three different exiles and the survivors' ORDER is readable -- which
-- is what a shuffle would destroy. A Mountain sits in her hand and two more in
-- bob's library, so a sweep that reached the other hidden zone or another seat
-- would show. bob controls two creatures, so the reflexive's target slot has more
-- candidates than its count and cannot short-circuit.
--
-- "That much" is CR 400.7j: exile is a public zone (CR 400.2), so a later part of
-- the same effect can find the cards it put there, and the count is read off the
-- slot the move bound rather than off the library that no longer holds them.
calderaBreakerSpec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
calderaBreakerSpec s registry =
  let named = CardName.MkCardName . Text.pack
      sortedNames zone pid gs = List.sort (MassEffectSpec.namesIn zone pid gs)
      -- alice: six Mountains to pay {3}{R}{R}{R}, a six-card library alternating
      -- Mountain and not, a Mountain in hand and the Breaker in hand. bob: two
      -- creatures and two Mountains in his own library.
      board breaker mountain piker maiden sentry angel giant =
        let g0 = S.landsFor mountain S.alice 6 (Setup.emptyGame S.bothPlayers)
            -- addLibraryCard puts each card on TOP, so the library reads
            -- Mountain, Piker, Mountain, Maiden, Mountain, Sentry from the top.
            (_, g1) = S.addLibraryCard sentry S.alice g0
            (_, g2) = S.addLibraryCard mountain S.alice g1
            (_, g3) = S.addLibraryCard maiden S.alice g2
            (_, g4) = S.addLibraryCard mountain S.alice g3
            (_, g5) = S.addLibraryCard piker S.alice g4
            (_, g6) = S.addLibraryCard mountain S.alice g5
            (_, g7) = S.addLibraryCard mountain S.bob g6
            (_, g8) = S.addLibraryCard mountain S.bob g7
            (angelId, g9) = S.addPermanent angel S.bob g8
            (giantId, g10) = S.addPermanent giant S.bob g9
            -- handOne REPLACES alice's hand, so the Mountain that proves the
            -- sweep found the library rather than the other hidden zone goes in
            -- after it.
            (g11, spell) = S.handOne breaker g10
            (_, g12) = S.addHandCard mountain S.alice g11
         in (g12, spell, angelId, giantId)
      cast (withSpell, spell, angel, giant) =
        let afterCast = S.runPure (calderaBreakerAnswer angel giant) withSpell (S.cast S.alice spell)
         in S.runPure (calderaBreakerAnswer angel giant) afterCast Engine.priorityLoop
      printings = do
        breaker <- S.printingOf s registry "Caldera Breaker"
        mountain <- S.printingOf s registry "Mountain"
        piker <- S.printingOf s registry "Goblin Piker"
        maiden <- S.printingOf s registry "Bird Maiden"
        sentry <- S.printingOf s registry "Ogre Sentry"
        angel <- S.printingOf s registry "Angel of Finality"
        giant <- S.printingOf s registry "Hill Giant"
        pure (board breaker mountain piker maiden sentry angel giant)
   in Spec.describe s "Caldera Breaker" $ do
        -- The headline, gameplay-level first: the three Mountains leave and the
        -- three nonland cards stay, IN THE ORDER THEY WERE IN.
        Spec.it s "CR 109.2a only the matching cards leave the library, in place" $ do
          staged <- printings
          let after = cast staged
          Spec.assertEqWith
            s
            "the three cards left in alice's library are the nonland ones, top to bottom"
            (MassEffectSpec.namesIn Zone.Library S.alice after)
            (fmap (Just . named) ["Goblin Piker", "Bird Maiden", "Ogre Sentry"])
          Spec.assertEqWith
            s
            "and exactly the three Mountains that were in it are in exile"
            (sortedNames Zone.Exile S.alice after)
            (replicate 3 (Just (named "Mountain")))
          Spec.assertEqWith s "the Mountain in her hand is untouched, so the sweep found the library and not the other hidden zone" (sortedNames Zone.Hand S.alice after) [Just (named "Mountain")]
        -- CR 603.12 and CR 400.7j: the reflexive fires once and reads "that much"
        -- off the group the move bound, not off the library it emptied of matches.
        Spec.it s "CR 603.12 / 400.7j the reflexive deals damage equal to the cards exiled" $ do
          staged <- printings
          let (_, _, angel, giant) = staged
              after = cast staged
          Spec.assertEqWith s "the targeted creature took three, one per exiled Mountain" (S.damageOf angel after) (Just 3)
          Spec.assertEqWith s "and the other candidate took none, so the damage went to one target" (S.damageOf giant after) (Just 0)
          Spec.assertEqWith s "which is the anti-vacuity: three Mountains really were exiled" (sortedNames Zone.Exile S.alice after) (replicate 3 (Just (named "Mountain")))
        -- CR 701.23 and CR 701.24, read off the recorded responses: a sweep that
        -- states a characteristic still asks nobody to find anything and shuffles
        -- nothing. A board cannot show this on its own, because a search that
        -- found every Mountain would leave the same exile.
        Spec.it s "CR 701.23a a filtered sweep is not a search, and CR 701.24 shuffles nothing" $ do
          staged <- printings
          let (withSpell, spell, angel, giant) = staged
              ((_, afterCast), castResponses) = Replay.record (calderaBreakerAnswer angel giant) withSpell (S.cast S.alice spell)
              ((_, after), loopResponses) = Replay.record (calderaBreakerAnswer angel giant) afterCast Engine.priorityLoop
              responses = castResponses <> loopResponses
              searched r = case r of
                Response.Searched _ -> True
                Response.ChoseSearchZones _ -> True
                _ -> False
              shuffled r = case r of
                Response.Shuffled _ -> True
                _ -> False
          Spec.assertBool s (not (null responses)) "the run recorded responses"
          Spec.assertBool s (not (any searched responses)) "no search was put to a player"
          Spec.assertBool s (not (any shuffled responses)) "and no library was shuffled"
          Spec.assertEqWith
            s
            "and the survivors kept the order a shuffle would have destroyed"
            (MassEffectSpec.namesIn Zone.Library S.alice after)
            (fmap (Just . named) ["Goblin Piker", "Bird Maiden", "Ogre Sentry"])

-- Aura Thief ({3}{U} 2/2 Creature -- Illusion, "Flying / When this creature
-- dies, you gain control of all enchantments") is the CONTROL-side twin of
-- Trumpet Blast, and the other half of what CR 611.2c names: that rule fixes the
-- affected set of a resolution effect that "modifies the characteristics OR
-- CHANGES THE CONTROLLER of any objects". The layer differs (CR 613.1b's layer 2
-- rather than 613.4c's 7c) and the opcode differs, but the freeze is the same
-- one, and these tests are the proof that GainControl performs it too.
--
-- The trigger is a dies trigger, so the whole card runs the way Doomed
-- Traveler's does in Parun.TriggerSpec: a Lightning Bolt kills the 2/2, CR
-- 704.5g's state-based action puts it in the graveyard, the CR 603.10a look-back
-- trigger reaches the stack in that same settle, and resolving it is what
-- steals the enchantments. Nothing here hand-builds a continuous effect.
--
-- The printed reminder "(You don't get to move Auras.)" is not a rule this
-- opcode has to implement: nothing in GainControl moves an attachment, and CR
-- 701.3 is the only thing that does.
auraThiefSpec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
auraThiefSpec s registry =
  let -- alice: one Mountain (the Bolt's {R}), an Aura Thief, and a Greed of her
      -- own; bob: a Bad Moon and a Hardened Scales. All four enchantments are
      -- inert on this board -- no black creature, no +1/+1 counter, no activation
      -- -- so the only thing any test here reads off them is who controls them.
      -- S.identityAnswer targets the least Recipient and Recipient.ToCreature
      -- sorts before Recipient.ToPlayer, so the Thief, the only creature on the
      -- board, is the Bolt's target without a bespoke interpreter.
      thiefBoard = do
        mountain <- S.printingOf s registry "Mountain"
        lightningBolt <- S.printingOf s registry "Lightning Bolt"
        auraThief <- S.printingOf s registry "Aura Thief"
        greed <- S.printingOf s registry "Greed"
        badMoon <- S.printingOf s registry "Bad Moon"
        hardenedScales <- S.printingOf s registry "Hardened Scales"
        let (thief, g1) = S.addPermanent auraThief S.alice (S.landsInPlay mountain 1)
            (hers, g2) = S.addPermanent greed S.alice g1
            (moon, g3) = S.addPermanent badMoon S.bob g2
            (scales, g4) = S.addPermanent hardenedScales S.bob g3
            (withBolt, spell) = S.handOne lightningBolt g4
        pure (withBolt, spell, thief, [hers], [moon, scales])
      -- Cast the Bolt, resolve it, settle (CR 704.5g destroys the damaged 2/2 and
      -- the same settle places its CR 603.10a look-back trigger), then resolve
      -- the trigger.
      boltIt (gs, spell) =
        let cast = S.runPure S.identityAnswer gs (S.cast S.alice spell)
            damaged = S.runPure S.identityAnswer cast Stack.resolveTop
            settled = S.runPure S.identityAnswer damaged Engine.settleForPriority
         in (settled, S.runPure S.identityAnswer settled Stack.resolveTop)
   in Spec.describe s "AuraThief" $ do
        -- The structural half of CR 611.2c, on the control side: what is stored
        -- is the swept id set, not the Filter that found it.
        Spec.it s "CR 611.2c the stored control effect holds the swept ids, not the filter that swept them" $ do
          (board, spell, _, hers, theirs) <- thiefBoard
          let (_, after) = boltIt (board, spell)
          Spec.assertEqWith
            s
            "one stored effect, over all three enchantments"
            (affectedSets after)
            [Affected.TheseObjects (Set.fromList (hers <> theirs))]
        -- CR 302.6: "A creature's activated ability with the tap symbol ... in
        -- its activation cost can't be activated unless the creature has been
        -- under its controller's control continuously since their most recent
        -- turn began." Gaining control interrupts that continuity, and gaining
        -- control of something you already control does not -- so the sweep has
        -- to ask per object rather than re-Sicking everything it names.
        Spec.it s "CR 302.6 the newly gained enchantments are re-Sicked and the one alice already controlled is not" $ do
          (board, spell, _, hers, theirs) <- thiefBoard
          let (_, after) = boltIt (board, spell)
              sicknessOf oid = fmap Object.sickness (Game.lookupObject oid after)
          Spec.assertEqWith s "bob's, taken from him, start their clock over" (fmap sicknessOf theirs) (fmap (const (Just Sickness.Sick)) theirs)
          Spec.assertEqWith s "alice's own was never interrupted" (fmap sicknessOf hers) (fmap (const (Just (Sickness.Settled S.alice))) hers)

-- Rampage of the Clans {3}{G} Instant: "Destroy all artifacts and enchantments.
-- For each permanent destroyed this way, its controller creates a 3/3 green
-- Centaur creature token." Oracle text checked against api.scryfall.com,
-- 2026-08-21.
--
-- Bane of Progress' sweep with the OTHER rider: the count half
-- (data/scenarios/board-effect) reads how many died, and this reads WHICH --
-- Destroy's `permanents` slot, walked by Effect.ForEach with each member's
-- controller supplying CR 111.2's creator through CR 608.2h last known
-- information.
--
-- THREE SEATS, and the destroyed permanents are split between two of them:
-- alice's artifact and bob's enchantment. A rider keyed to the CASTER rather
-- than to each permanent's controller would put both Centaurs under alice, so
-- the split is what makes the reading observable. carol holds the controls.
--
-- Cast off four Forests through the PRIORITY LOOP: the spell resolves inside
-- the loop and the tokens are on the board when it settles.
castRampage :: (Stack.HasCallStack) => Printing.Printing -> Printing.Printing -> GameState.GameState -> GameState.GameState
castRampage forest rampage board =
  let (withSpell, spell) = S.handOne rampage (S.landsFor forest S.alice 4 board)
   in S.runPure S.identityAnswer withSpell (S.cast S.alice spell >> Engine.priorityLoop)

-- The permanents on the battlefield named "Centaur Token" that this player
-- CONTROLS. Projection.controllerOf and not Support.countOnBattlefieldByName,
-- which indexes the battlefield by OWNER (CR 108.3) and so cannot see control at
-- all -- and CR 111.2 makes the creator both here, which is exactly why the
-- weaker question would pass under either reading.
centaursControlledBy :: PlayerId.PlayerId -> GameState.GameState -> [ObjectId.ObjectId]
centaursControlledBy pid gs =
  filter
    ( \oid ->
        fmap Face.name (Game.faceOf oid gs) == Just (CardName.MkCardName (Text.pack "Centaur Token"))
          && Projection.controllerOf oid gs == Just pid
    )
    (Set.toList (GameState.battlefield gs))

rampageOfTheClansSpec :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> n ()
rampageOfTheClansSpec s registry = Spec.describe s "RampageOfTheClans" $ do
  -- CR 608.2c with CR 101.3: the sweep destroys nothing, so the slot is unbound,
  -- the loop has no members and nobody creates anything.
  Spec.it s "an empty sweep leaves the loop no members, so no Centaur is created" $ do
    forest <- S.printingOf s registry "Forest"
    rampage <- S.printingOf s registry "Rampage of the Clans"
    piker <- S.printingOf s registry "Goblin Piker"
    let (bystander, board) = S.addPermanent piker S.bob (Setup.emptyGame S.threePlayers)
        resolved = castRampage forest rampage board
    Spec.assertEqWith s "no Centaur for the caster" (length (centaursControlledBy S.alice resolved)) 0
    Spec.assertEqWith s "none for bob either" (length (centaursControlledBy S.bob resolved)) 0
    Spec.assertBool s (S.onBattlefield bystander resolved) "the creature that is neither an artifact nor an enchantment stands"

-- Phyrexian Rebirth {4}{W}{W} Sorcery: "Destroy all creatures, then create an
-- X/X colorless Phyrexian Horror artifact creature token, where X is the number
-- of creatures destroyed this way." Oracle text checked against
-- api.scryfall.com, 2026-09-06.
--
-- Rampage of the Clans' sweep with Destroy's COUNT rider instead of its
-- permanents one, read where no card had read it before: inside the token's own
-- printed box. CR 111.3 makes the value the creating effect defines part of the
-- token's TEXT, which is why Resolve.bakeTokenCharacteristics stamps it as a
-- literal at the mint rather than leaving a board-reading box on a permanent.
phyrexianRebirthSpec :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> n ()
phyrexianRebirthSpec s registry = Spec.describe s "PhyrexianRebirth" $ do
  -- The STATIC-ANALYSIS half. The gameplay cases above pass whatever the walkers
  -- answer, because Parun.Engine.Resolve.Common.bakeTokenCharacteristics evaluates
  -- the box whether or not anything reported it -- so only this case says that
  -- CR 603.3b's dataflow lint can SEE the read, which is what stops a token box
  -- from naming a slot nothing binds.
  --
  -- Off the printed card and not a planted effect: the whole face's reads are
  -- asserted, so the entry can only have come from the token's box. The
  -- Destroy that binds it reports nothing here -- a bind is a definition, and
  -- boundSlots is what reports those -- which is why the two halves of the
  -- lint's subtraction are asserted together.
  Spec.it s "CR 111.3 the token's printed box reports its slot read, and the Destroy defines it" $ do
    rebirth <- S.cardOf s registry "Phyrexian Rebirth"
    let face = NonEmpty.head (Card.Type.faces rebirth)
        destroyed = SlotName.MkSlotName (Text.pack "destroyed")
    Spec.assertEqWith
      s
      "the face reads `destroyed` as an amount, and reads it only through the Horror's X/X"
      (foldMap Resolve.slotsOf (Card.allEffects face))
      (Map.singleton destroyed SlotArity.Amount)
    Spec.assertEqWith
      s
      "and the sweep defines it, so the read dangles nowhere"
      (foldMap Resolve.boundSlots (Card.allEffects face))
      (Set.singleton destroyed)
    -- The other two walkers over the same position -- slotsAreExhaustive and
    -- hasRead -- take the widening as REGRESSION FENCES rather than proven
    -- behaviour, so nothing here asserts them: a token box naming a slot is
    -- exhaustive either way, and no card in data/cards/ writes one that reads CR
    -- 601.2b's X, so mutating the box out of both leaves the suite green
    -- (2026-09-06). They are kept because CR 111.3 makes the box the creating
    -- effect's number for all three readers alike.
    Spec.assertBool
      s
      (all Resolve.slotsAreExhaustive (Card.allEffects face))
      "CR 603.3b nothing this face reads is a slot the walkers cannot report"

-- Plummet ({1}{G} Instant, "Destroy target creature with flying"), the pool's
-- first card whose Filter names a KEYWORD (Filter.HasKeyword, CR 702.9).
--
-- The negative half of every pair here is the one that carries the claim: a
-- Filter that admitted everything would pass the positive assertions unchanged.
plummetSpec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
plummetSpec s registry = Spec.describe s "Plummet" $ do
  -- CR 702.9b: "A creature with flying can't be blocked except by creatures with
  -- flying and/or reach" -- the ability Bird Maiden prints and Goblin Piker does
  -- not. Nothing else separates the two here, so only the keyword can be what
  -- decides the offer.
  Spec.it s "CR 702.9 HasKeyword Flying admits the flier and rejects the ground creature" $ do
    plummet <- S.printingOf s registry "Plummet"
    birdMaiden <- S.printingOf s registry "Bird Maiden"
    piker <- S.printingOf s registry "Goblin Piker"
    case S.spellTargetSlot plummet of
      Nothing -> Spec.assertFailure s "Plummet's printing carries no 'target' slot"
      Just theSlot -> do
        let (flierId, gs1) = S.addPermanent birdMaiden S.bob (Setup.emptyGame S.bothPlayers)
            (groundId, gs) = S.addPermanent piker S.bob gs1
            legal = Target.legalRecipients StackObjectKind.Spell Nothing S.noSource theSlot gs
        Spec.assertBool s (Set.member (Recipient.ToCreature flierId) legal) "the flier is a legal target"
        Spec.assertBool s (not (Set.member (Recipient.ToCreature groundId) legal)) "the creature without flying is not"
  -- The other direction, and the one that proves the read is not of the printed
  -- card: Humility (CR 613.1f, "all creatures lose all abilities") takes the
  -- flying off a creature that PRINTS it, and the offer goes with it.
  Spec.it s "CR 613.1f Humility strips the printed flying, and the offer goes with it" $ do
    plummet <- S.printingOf s registry "Plummet"
    birdMaiden <- S.printingOf s registry "Bird Maiden"
    humility <- S.printingOf s registry "Humility"
    case S.spellTargetSlot plummet of
      Nothing -> Spec.assertFailure s "Plummet's printing carries no 'target' slot"
      Just theSlot -> do
        let (flierId, before) = S.addPermanent birdMaiden S.bob (Setup.emptyGame S.bothPlayers)
            after = S.withHumility humility before
        Spec.assertBool s (Set.member (Recipient.ToCreature flierId) (Target.legalRecipients StackObjectKind.Spell Nothing S.noSource theSlot before)) "legal while it flies"
        Spec.assertBool s (not (Projection.hasKeyword Keyword.Flying flierId after)) "Humility took the flying"
        Spec.assertBool s (not (Set.member (Recipient.ToCreature flierId) (Target.legalRecipients StackObjectKind.Spell Nothing S.noSource theSlot after))) "so it is no longer a legal target"

-- Archfiend of Depravity {3}{B}{B} Creature -- Demon 5/4: "Flying / At the
-- beginning of each opponent's end step, that player chooses up to two creatures
-- they control, then sacrifices the rest." (Oracle text checked against
-- api.scryfall.com 2026-09-30.) CR 608.2d's plural choice made by a seat other
-- than the ability's controller: Effect.ChoosePermanents.
--
-- Three seats, so "that player" is not merely "an opponent": alice controls the
-- Archfiend, it is bob's end step, and carol's three creatures are neither
-- offered nor sacrificed. Bob has three, one more than the ceiling.
archfiendOfDepravitySpec :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> n ()
archfiendOfDepravitySpec s registry =
  let endStep = Phase.Ending EndingStep.EndStep
      -- Records every ChooseAnyNumber over permanents as (decider, candidates,
      -- ceiling) and answers with the first and third candidates.
      answering :: Prompt.Prompt r -> State.State [(PlayerId.PlayerId, [ObjectId.ObjectId], Maybe Natural.Natural)] r
      answering p = case p of
        Prompt.ChooseAnyNumber decider _ _ AnyNumberOf.Permanents candidates atMost _ -> do
          State.modify (<> [(Decider.unwrap decider, candidates, atMost)])
          pure
            ( Set.fromList
                (fmap snd (filter (\(i, _) -> i /= 1) (zip [0 :: Int ..] candidates)))
            )
        _ -> pure (S.identityAnswer p)
   in Spec.describe s "ArchfiendOfDepravity"
        . Spec.it s "CR 608.2d that player chooses the two they keep and sacrifices the rest"
        $ do
          archfiend <- S.printingOf s registry "Archfiend of Depravity"
          piker <- S.printingOf s registry "Goblin Piker"
          let (archfiendId, g0) = S.addPermanent archfiend S.alice (Setup.emptyGame S.threePlayers)
              addCreature (ids, g) pid = let (oid, g') = S.addPermanent piker pid g in (ids <> [oid], g')
              (bobs, g1) = List.foldl' addCreature ([], g0) [S.bob, S.bob, S.bob]
              (carols, g2) = List.foldl' addCreature ([], g1) [S.carol, S.carol, S.carol]
              gs =
                g2
                  { GameState.turn =
                      (GameState.turn g2)
                        { TurnRegisters.phase = endStep,
                          TurnRegisters.activePlayer = S.bob,
                          TurnRegisters.turnNumber = 2
                        }
                  }
              began = Event.recordEvent (GameEvent.StepBegan (StepBegan.MkStepBegan endStep S.bob)) gs
              settled = S.runPure S.identityAnswer began Engine.settleForPriority
              (after, asked) = State.runState (fmap snd (Engine.runGame answering settled Engine.priorityLoop)) []
          Spec.assertEqWith
            s
            "bob's first and third creatures, carol's three and the Archfiend are left; bob's second is sacrificed"
            (fmap (\x -> S.onBattlefield x after) (bobs <> carols <> [archfiendId]))
            [True, False, True, True, True, True, True]
          Spec.assertEqWith s "bob alone was asked, offered his three, at most two" asked [(S.bob, bobs, Just 2)]

-- Covetous Elegy {4}{W}{B} Sorcery: "Each player chooses up to two creatures
-- they control, then sacrifices the rest. Then you create a tapped Treasure token
-- for each creature your opponents control." (Oracle text checked against
-- api.scryfall.com 2026-09-30.) Effect.ChoosePermanents in an Effect.ForEach
-- over the players, the loop's union of the picks then spared by one Sacrifice.
--
-- Three seats, each answering with every candidate but the second: alice's lone
-- creature is kept, bob and carol each lose their second of three.
covetousElegySpec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
covetousElegySpec s registry =
  let -- Records each seat's candidates and what its prompt says the earlier
      -- seats picked, and answers with every candidate but the second.
      answering :: Prompt.Prompt r -> State.State [(PlayerId.PlayerId, [ObjectId.ObjectId], [(PlayerId.PlayerId, Set.Set ObjectId.ObjectId)])] r
      answering p = case p of
        Prompt.ChooseAnyNumber decider _ _ AnyNumberOf.Permanents candidates _ earlier -> do
          State.modify (<> [(Decider.unwrap decider, candidates, Foldable.toList earlier)])
          pure (Set.fromList (kept candidates))
        _ -> pure (S.identityAnswer p)
      kept ids = fmap snd (filter (\(i, _) -> i /= 1) (zip [0 :: Int ..] ids))
      tappedTokens gs = length (filter (\t -> fmap Object.tapped (Game.lookupObject t gs) == Just TapState.Tapped) (S.tokensOf gs))
      -- alice's lone Goblin Piker, three each for bob and carol, and the Elegy
      -- in alice's hand with six lands to cast it.
      run = do
        elegy <- S.printingOf s registry "Covetous Elegy"
        piker <- S.printingOf s registry "Goblin Piker"
        plains <- S.printingOf s registry "Plains"
        swamp <- S.printingOf s registry "Swamp"
        let addCreature (ids, g) pid = let (oid, g') = S.addPermanent piker pid g in (ids <> [oid], g')
            lands = S.landsFor swamp S.alice 3 (S.landsFor plains S.alice 3 S.threePlayerGame)
            (alices, g0) = addCreature ([], lands) S.alice
            (bobs, g1) = List.foldl' addCreature ([], g0) [S.bob, S.bob, S.bob]
            (carols, g2) = List.foldl' addCreature ([], g1) [S.carol, S.carol, S.carol]
            (withSpell, spell) = S.handOne elegy g2
            gs =
              withSpell
                { GameState.turn =
                    (GameState.turn withSpell)
                      { TurnRegisters.priority = Just S.alice
                      }
                }
            (after, asked) = State.runState (fmap snd (Engine.runGame answering gs (S.cast S.alice spell >> Stack.resolveTop))) []
        pure (alices, bobs, carols, after, asked)
   in Spec.describe s "CovetousElegy" $ do
        Spec.it s "CR 101.4 each player keeps the two they chose; alice gets a Treasure per opposing survivor" $ do
          (alices, bobs, carols, after, asked) <- run
          Spec.assertEqWith
            s
            "survivors, then who was asked over what, then alice's tapped Treasures"
            (fmap (\x -> S.onBattlefield x after) (alices <> bobs <> carols), fmap (\(who, offered, _) -> (who, offered)) asked, tappedTokens after)
            ([True, True, False, True, True, False, True], [(S.alice, alices), (S.bob, bobs), (S.carol, carols)], 4)
        Spec.it s "CR 101.4b each player is told the earlier players' picks" $ do
          (alices, bobs, _, _, asked) <- run
          let picked ids = Set.fromList (kept ids)
          Spec.assertEqWith
            s
            "alice is told nothing, bob alice's pick, carol alice's and bob's"
            (fmap (\(who, _, earlier) -> (who, earlier)) asked)
            [(S.alice, []), (S.bob, [(S.alice, picked alices)]), (S.carol, [(S.alice, picked alices), (S.bob, picked bobs)])]

-- Summon: Valefor {4}{U} Enchantment Creature -- Saga Drake 5/4, chapter I:
-- "Each opponent chooses a creature with the greatest mana value among creatures
-- they control. Return those creatures to their owners' hands." (Oracle text
-- checked against api.scryfall.com 2026-11-03.) Effect.ChoosePermanents asking
-- Prompt.ChoosePermanent in an Effect.ForEach over the opponents.
--
-- bob's Air Elemental is his lone greatest over a Grizzly Bears, so he is not
-- asked; carol's Air Elemental and Serra Angel tie at mana value 5, so she is,
-- and answers with the second offered.
summonValeforSpec :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> n ()
summonValeforSpec s registry =
  let told :: Prompt.Prompt r -> State.State [(PlayerId.PlayerId, [ObjectId.ObjectId], [(PlayerId.PlayerId, Set.Set ObjectId.ObjectId)])] r
      told p = case p of
        Prompt.ChoosePermanent decider _ _ offered earlier _ -> do
          State.modify (<> [(Decider.unwrap decider, NonEmpty.toList offered, Foldable.toList earlier)])
          pure (NonEmpty.last offered)
        _ -> pure (S.identityAnswer p)
   in Spec.describe s "SummonValefor"
        . Spec.it s "CR 101.4b the later opponent is told the earlier one's pick, asked or not"
        $ do
          valefor <- S.printingOf s registry "Summon: Valefor"
          air <- S.printingOf s registry "Air Elemental"
          angel <- S.printingOf s registry "Serra Angel"
          bears <- S.printingOf s registry "Grizzly Bears"
          island <- S.printingOf s registry "Island"
          let addCreature (ids, g) (p, pid) = let (oid, g') = S.addPermanent p pid g in (ids <> [oid], g')
              lands = S.landsFor island S.alice 5 S.threePlayerGame
              (bobs, g0) = List.foldl' addCreature ([], lands) [(air, S.bob), (bears, S.bob)]
              (carols, g1) = List.foldl' addCreature ([], g0) [(air, S.carol), (angel, S.carol)]
              (withSpell, spell) = S.handOne valefor g1
              gs =
                withSpell
                  { GameState.turn =
                      (GameState.turn withSpell)
                        { TurnRegisters.priority = Just S.alice
                        }
                  }
              (after, asked) = State.runState (fmap snd (Engine.runGame told gs (S.cast S.alice spell >> Engine.priorityLoop))) []
          Spec.assertEqWith
            s
            "carol alone is asked, over her two, and told bob's unasked Air Elemental"
            asked
            [(S.carol, carols, [(S.bob, Set.fromList (take 1 bobs))])]
          Spec.assertEqWith s "and bob's Air Elemental and carol's Angel went back to hand" (fmap (\x -> S.onBattlefield x after) (bobs <> carols)) [False, True, True, False]

-- Stand or Fall {3}{R} Enchantment: "At the beginning of combat on your turn,
-- for each defending player, separate all creatures that player controls into
-- two piles and that player chooses one. Only creatures in the chosen piles can
-- block this turn." (Oracle text checked against api.scryfall.com 2026-11-03.)
-- Effect.ChoosePermanents with a pile chooser in an Effect.ForEach over the
-- defending players, each take asked as Prompt.ChoosePile.
--
-- alice puts each defending player's first creature in one pile, and each takes
-- the other.
standOrFallSpec :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> n ()
standOrFallSpec s registry =
  let told :: Prompt.Prompt r -> State.State [(PlayerId.PlayerId, Set.Set ObjectId.ObjectId, [(PlayerId.PlayerId, Set.Set ObjectId.ObjectId)])] r
      told p = case p of
        Prompt.ChooseAnyNumber _ _ _ AnyNumberOf.IntoPile candidates _ _ -> pure (Set.fromList (take 1 candidates))
        Prompt.ChoosePile decider _ _ piles earlier -> do
          State.modify (<> [(Decider.unwrap decider, NonEmpty.last piles, Foldable.toList earlier)])
          pure (NonEmpty.last piles)
        _ -> pure (S.identityAnswer p)
      beginCombat = Phase.Combat CombatStep.BeginningOfCombat
   in Spec.describe s "StandOrFall"
        . Spec.it s "CR 101.4b the later defending player is told the earlier one's pile"
        $ do
          standOrFall <- S.printingOf s registry "Stand or Fall"
          giant <- S.printingOf s registry "Hill Giant"
          bears <- S.printingOf s registry "Grizzly Bears"
          ogre <- S.printingOf s registry "Gray Ogre"
          cadet <- S.printingOf s registry "Eager Cadet"
          let addCreature (ids, g) (p, pid) = let (oid, g') = S.addPermanent p pid g in (ids <> [oid], g')
              (_, g0) = S.addPermanent standOrFall S.alice S.threePlayerGame
              (bobs, g1) = List.foldl' addCreature ([], g0) [(giant, S.bob), (bears, S.bob)]
              (carols, g2) = List.foldl' addCreature ([], g1) [(ogre, S.carol), (cadet, S.carol)]
              gs =
                g2
                  { GameState.turn =
                      (GameState.turn g2)
                        { TurnRegisters.activePlayer = S.alice,
                          TurnRegisters.phase = beginCombat,
                          TurnRegisters.remaining = S.phasesAfter beginCombat
                        }
                  }
              asked = State.execState (Engine.runGame told gs Engine.runStep) []
              bobTook = Set.fromList (drop 1 bobs)
          Spec.assertEqWith
            s
            "bob takes his second creature told nothing, carol her second told bob's take"
            asked
            [(S.bob, bobTook, []), (S.carol, Set.fromList (drop 1 carols), [(S.bob, bobTook)])]

-- Whims of the Fates {5}{R} Sorcery: "Starting with you, each player separates
-- all permanents they control into three piles. Then each player chooses one of
-- their piles at random and sacrifices those permanents. (Piles can be empty.)"
-- (Oracle text checked against api.scryfall.com 2026-12-06.) A scenario's
-- entries are keyed per player, so only a recording answerer sees the order
-- across players: every separation comes before the first draw.
--
-- alice's six Mountains and bob's two creatures each go one to the first pile,
-- one to the second and the rest to the third, and each draw names the third.
-- carol controls nothing, so her piles are alike and her draw is not asked.
whimsOfTheFatesSpec :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> n ()
whimsOfTheFatesSpec s registry =
  let told :: Prompt.Prompt r -> State.State [Maybe PlayerId.PlayerId] r
      told p = case p of
        Prompt.ChooseAnyNumber decider _ _ AnyNumberOf.IntoPile candidates _ _ -> do
          State.modify (<> [Just (Decider.unwrap decider)])
          pure (Set.fromList (take 1 candidates))
        Prompt.RandomNumber _ greatest -> do
          State.modify (<> [Nothing])
          pure greatest
        _ -> pure (S.identityAnswer p)
   in Spec.describe s "WhimsOfTheFates"
        . Spec.it s "CR 700.3 every player separates before any pile is drawn"
        $ do
          whims <- S.printingOf s registry "Whims of the Fates"
          mountain <- S.printingOf s registry "Mountain"
          giant <- S.printingOf s registry "Hill Giant"
          bears <- S.printingOf s registry "Grizzly Bears"
          let lands = S.landsFor mountain S.alice 6 S.threePlayerGame
              (bobGiant, g0) = S.addPermanent giant S.bob lands
              (bobBears, g1) = S.addPermanent bears S.bob g0
              (withSpell, spell) = S.handOne whims g1
              gs = withSpell {GameState.turn = (GameState.turn withSpell) {TurnRegisters.priority = Just S.alice}}
              (after, asked) = State.runState (fmap snd (Engine.runGame told gs (S.cast S.alice spell >> Engine.priorityLoop))) []
              alicesLeft = filter (\oid -> Projection.controllerOf oid after == Just S.alice) (Set.toList (GameState.battlefield after))
          Spec.assertEqWith s "alice and bob each separate twice, then two draws" asked [Just S.alice, Just S.alice, Just S.bob, Just S.bob, Nothing, Nothing]
          Spec.assertEqWith s "alice sacrifices her third pile of four" (length alicesLeft) 2
          Spec.assertEqWith s "bob's third pile is empty" (fmap (\x -> S.onBattlefield x after) [bobGiant, bobBears]) [True, True]

-- Plague of Vermin {6}{B} Sorcery: "Starting with you, each player may pay any
-- amount of life. Repeat this process until no one pays life. ..." (Oracle text
-- checked against api.scryfall.com 2026-12-09.) A scenario's entries are keyed
-- per player, so only a recording answerer sees the order across players.
--
-- bob is the active player and alice casts it, so "starting with you" (alice,
-- bob, carol) differs from turn order from the active player (bob, carol,
-- alice). The first payer asked pays 1 and every other answer is 0, so a second
-- round is asked, and it starts with alice again.
plagueOfVerminSpec :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> n ()
plagueOfVerminSpec s registry =
  let told :: Prompt.Prompt r -> State.State [PlayerId.PlayerId] r
      told p = case p of
        Prompt.ChooseNumber decider _ _ _ _ _ -> do
          State.modify (<> [Decider.unwrap decider])
          State.gets (\asked -> if length asked == 1 then 1 else 0)
        _ -> pure (S.identityAnswer p)
   in Spec.describe s "PlagueOfVermin"
        . Spec.it s "CR 608.2c each round starts with the caster, not the active player"
        $ do
          plague <- S.printingOf s registry "Plague of Vermin"
          swamp <- S.printingOf s registry "Swamp"
          let lands = S.landsFor swamp S.alice 7 S.threePlayerGame
              (withSpell, spell) = S.handOne plague lands
              gs = withSpell {GameState.turn = (GameState.turn withSpell) {TurnRegisters.activePlayer = S.bob, TurnRegisters.priority = Just S.alice}}
              asked = State.execState (Engine.runGame told gs (S.cast S.alice spell >> Engine.priorityLoop)) []
          Spec.assertEqWith s "alice, bob, carol, then alice, bob, carol again" asked [S.alice, S.bob, S.carol, S.alice, S.bob, S.carol]

-- Spawnbroker {2}{U} 1/1 (Magic Origins; Oracle checked against Scryfall
-- 2026-10-08): "When this creature enters, you may exchange control of target
-- creature you control and target creature with power less than or equal to that
-- creature's power an opponent controls." CR 701.12b between two SLOTS, the
-- second's CR 208.1 bound read off the one creature the first names.
--
-- alice controls the Spawnbroker (power 1), a Goblin Piker (2) and a Bog Wraith
-- (3), so the `yours` slot's candidates are plural and the `theirs` slot can only
-- be offered bob's Wraith by measuring each of them alone: against all three at
-- once the bound reads no power (Binding.onlyOne), the offer is empty, and
-- placement removes the trigger as though no legal choice existed. bob's
-- Typhoid Rats keep the `theirs` choice a real one. The two runs differ in
-- exactly one thing, which creature fills `yours`.
spawnbrokerRun :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> Bool -> m (ObjectId.ObjectId, ObjectId.ObjectId, ObjectId.ObjectId, GameState.GameState, GameState.GameState)
spawnbrokerRun s registry measuredByWraith = do
  spawnbroker <- S.printingOf s registry "Spawnbroker"
  piker <- S.printingOf s registry "Goblin Piker"
  wraith <- S.printingOf s registry "Bog Wraith"
  rats <- S.printingOf s registry "Typhoid Rats"
  let (alicePiker, g1) = S.addPermanent piker S.alice S.threePlayerGame
      (aliceWraith, g2) = S.addPermanent wraith S.alice g1
      (bobWraith, g3) = S.addPermanent wraith S.bob g2
      (_, g4) = S.addPermanent rats S.bob g3
      (_, entered) = S.entersWithTrigger spawnbroker S.alice g4
      yours = if measuredByWraith then aliceWraith else alicePiker
      wanted = [yours, bobWraith]
      answer :: Prompt.Prompt r -> r
      answer p = case p of
        Prompt.ChooseTargets _ _ _ sets -> fmap (\(_, offered) -> Set.filter (maybe False (\x -> elem x wanted) . Recipient.objectOf) offered) sets
        Prompt.ChooseOptional {} -> OptionalDecision.Exercises
        _ -> S.identityAnswer p
      placed = S.runPure answer entered (Engine.placePendingTriggers [])
  pure (alicePiker, aliceWraith, bobWraith, placed, S.runPure answer placed Stack.resolveTop)

spawnbrokerSpec :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> n ()
spawnbrokerSpec s registry = Spec.describe s "Spawnbroker" $ do
  Spec.it s "CR 601.2c a bound read off one sibling target is offered against each candidate alone" $ do
    (alicePiker, aliceWraith, bobWraith, measuredPlaced, measured) <- spawnbrokerRun s registry True
    (_, _, _, refusedPlaced, refused) <- spawnbrokerRun s registry False
    Spec.assertEqWith s "alice controls bob's Wraith, whose power 3 her own Wraith's power admits" (Projection.controllerOf bobWraith measured) (Just S.alice)
    Spec.assertEqWith s "and bob controls alice's Wraith" (Projection.controllerOf aliceWraith measured) (Just S.bob)
    -- CR 601.2c's joint check, the other run: measured against the power 2
    -- Piker, bob's Wraith is not a legal target, so the announcement is refused
    -- at placement rather than put on the stack to fail at CR 608.2b. Legal
    -- choices exist, so this is not CR 603.3d: the decider repeats the refused
    -- answer and Engine.placeBorne's `attempt` gives up and ceases the trigger.
    Spec.assertEqWith s "measured against her Piker instead, the trigger never reaches the stack" (length (TurnRegisters.stack (GameState.turn refusedPlaced))) 0
    Spec.assertEqWith s "where measured against her Wraith it did" (length (TurnRegisters.stack (GameState.turn measuredPlaced))) 1
    Spec.assertEqWith s "and bob keeps his Wraith" (Projection.controllerOf bobWraith refused) (Just S.bob)
    Spec.assertEqWith s "and alice her Piker" (Projection.controllerOf alicePiker refused) (Just S.alice)

-- Hostile Negotiations {3}{B} (The Brothers' War; Oracle checked against
-- Scryfall 2026-11-19): "Exile the top three cards of your library in a
-- face-down pile, then exile the top three cards of your library in another
-- face-down pile. Look at the cards in each pile, then turn a pile of your
-- choice face up. An opponent chooses one of those piles. Put that pile into
-- your hand and the other into your graveyard. You lose 3 life."
--
-- alice turns the second pile (Hill Giants) face up; bob, asked which pile,
-- sees those three and not the face-down Grizzly Bears (CR 406.3), while
-- alice, who looked, sees all six. bob takes the face-down pile.
hostileNegotiationsSpec :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> n ()
hostileNegotiationsSpec s registry =
  Spec.describe s "HostileNegotiations"
    . Spec.it s "CR 406.3 / 700.3 the opponent picks between a face-up and a face-down exiled pile"
    $ do
      negotiations <- S.printingOf s registry "Hostile Negotiations"
      swamp <- S.printingOf s registry "Swamp"
      bears <- S.printingOf s registry "Grizzly Bears"
      giant <- S.printingOf s registry "Hill Giant"
      ogre <- S.printingOf s registry "Gray Ogre"
      let addCard g p = snd (S.addLibraryCard p S.alice g)
          lands = S.landsFor swamp S.alice 4 (Setup.emptyGame S.bothPlayers)
          -- Each card goes on top, so the Bears are the top three.
          stocked = List.foldl' addCard lands [ogre, giant, giant, giant, bears, bears, bears]
          (spell, g0) = S.addHandCard negotiations S.alice stocked
          board =
            g0
              { GameState.turn =
                  (GameState.turn g0)
                    { TurnRegisters.activePlayer = S.alice,
                      TurnRegisters.phase = Phase.PrecombatMain,
                      TurnRegisters.priority = Just S.alice
                    }
              }
          named = CardName.MkCardName . Text.pack
          nameIn gs oid = S.nameOf <$> Game.cardOf oid gs
          -- CR 400.7: exile mints new ids, so a pile is found by its cards' names.
          pileOf gs wanted piles = Maybe.fromMaybe (NonEmpty.head piles) (List.find (all ((== Just (named wanted)) . nameIn gs) . Set.toList) piles)
          answer :: Asked.Asked GameState.GameState r -> State.State [(PlayerId.PlayerId, [([Maybe CardName.CardName], Int, Int)])] r
          answer question = case Asked.prompt question of
            Prompt.ChoosePile decider _ _ piles _
              | Decider.unwrap decider == S.bob -> do
                  let gs = Asked.game question
                      seenBy pid pile = length (filter (\oid -> Visibility.sees pid oid gs == Visibility.Type.Visible) (Set.toList pile))
                      described pile = (fmap (nameIn gs) (Set.toList pile), seenBy S.bob pile, seenBy S.alice pile)
                  State.modify' (<> [(S.bob, fmap described (NonEmpty.toList piles))])
                  pure (pileOf gs "Grizzly Bears" piles)
              | otherwise -> pure (pileOf (Asked.game question) "Hill Giant" piles)
            prompt -> pure (S.identityAnswer prompt)
          ((_, final), asked) = State.runState (Engine.runGameAsked answer board (S.cast S.alice spell >> Engine.priorityLoop)) []
          names zone = List.sort (Maybe.mapMaybe (nameIn final) (Game.cardsIn zone S.alice final))
          three name = replicate 3 (Just (named name))
      Spec.assertEqWith
        s
        "bob is asked between the two piles, seeing the face-up Giants and not the Bears; alice sees all six"
        asked
        [(S.bob, [(three "Grizzly Bears", 0, 3), (three "Hill Giant", 3, 3)])]
      Spec.assertEqWith s "the face-down pile bob took goes to alice's hand" (names Zone.Hand) (replicate 3 (named "Grizzly Bears"))
      Spec.assertEqWith s "the other goes to her graveyard" (names Zone.Graveyard) (replicate 3 (named "Hill Giant") <> [named "Hostile Negotiations"])
      Spec.assertEqWith s "and she loses 3 life" (S.lifeOf S.alice final) (Just 17)

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
spec s registry = Spec.describe s "Parun.Engine.Resolve" $ do
  spawnbrokerSpec s registry
  plummetSpec s registry
  illGottenGainsSpec s registry
  gloriousProtectorSpec s registry
  archfiendOfDepravitySpec s registry
  covetousElegySpec s registry
  summonValeforSpec s registry
  standOrFallSpec s registry
  whimsOfTheFatesSpec s registry
  plagueOfVerminSpec s registry
  hostileNegotiationsSpec s registry
  banisherPriestSpec s registry
  levelerSpec s registry
  calderaBreakerSpec s registry
  auraThiefSpec s registry
  rampageOfTheClansSpec s registry
  phyrexianRebirthSpec s registry
  countOnLuckSpec s registry
  galvanicRelaySpec s registry
  communeWithLavaSpec s registry
