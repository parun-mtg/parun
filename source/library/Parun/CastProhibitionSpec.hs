{-# LANGUAGE GADTs #-}
{-# LANGUAGE RankNTypes #-}
{-# LANGUAGE Safe #-}
{-# LANGUAGE ScopedTypeVariables #-}
{-# OPTIONS_GHC -O0 #-}

-- Parun.Engine.PlayerEffect over effects that forbid casting (CR 601.3): Silence
-- and its conditional forms, Liliana, Null Chamber, Runed Halo, Conjurer's Ban.
-- Split out of Parun.PlayerEffectSpec, which keeps the machinery.
module Parun.CastProhibitionSpec where

import qualified Data.Either as Either
import qualified Data.List as List
import qualified Data.Map.Strict as Map
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Engine.Action as Action
import qualified Parun.Engine.Combat as Combat
import qualified Parun.Engine.Damage as Damage
import qualified Parun.Engine.Engine as Engine
import qualified Parun.Engine.PlayerEffect as PlayerEffect
import qualified Parun.Engine.Setup as Setup
import qualified Parun.Engine.Stack as Stack
import qualified Parun.Exceptions.InvalidCorpus as InvalidCorpus
import qualified Parun.Interpreter as Interpreter
import qualified Parun.PlayerEffectSpec as PlayerEffectSpec
import qualified Parun.Registry as Registry
import qualified Parun.Spec as Spec
import qualified Parun.Support as S
import qualified Parun.Types.Action as Action.Type
import qualified Parun.Types.Asked as Asked
import qualified Parun.Types.CardName as CardName
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.Color as Color
import qualified Parun.Types.Combat as Combat.Type
import qualified Parun.Types.CombatStep as CombatStep
import qualified Parun.Types.Facing as Facing
import qualified Parun.Types.Filter as Filter.Type
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.Phase as Phase
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.Printing as Printing
import qualified Parun.Types.PrintingTable as PrintingTable
import qualified Parun.Types.Prompt as Prompt
import qualified Parun.Types.Recipient as Recipient
import qualified Parun.Types.Settle as Settle
import qualified Parun.Types.StoredEffects as StoredEffects
import qualified Parun.Types.Supertype as Supertype
import qualified Parun.Types.TurnRegisters as TurnRegisters

-- CR 611.2b's board, and the SWAMP is the only thing about it that varies. alice
-- has an Island (which pays for the spell) and, on the holding board, a Swamp
-- (which the condition counts); bob and carol each have two Mountains and a
-- Goblin Piker, so both opponents can genuinely cast before the spell resolves.
--
-- Paying and gating are deliberately split across two lands: with one land doing
-- both, "the condition holds" and "she had mana" would be the same fact, and the
-- never-starts case below could not hold mana equal while removing the Swamp.
--
-- The Swamp's id is S.noSource on the board that has no Swamp: the one case built
-- that way never names it, and there is nothing on the battlefield for it to
-- collide with.
--
-- Loaded fresh inside each case that needs it -- equivalent because loading is
-- deterministic and cached (batch-recipe.md).
conditionalSilenceBoard :: Bool -> Printing.Printing -> Printing.Printing -> Printing.Printing -> Printing.Printing -> Printing.Printing -> (ObjectId.ObjectId, ObjectId.ObjectId, ObjectId.ObjectId, ObjectId.ObjectId, GameState.GameState)
conditionalSilenceBoard withSwamp island swamp hush mountain piker =
  let gs0 = Setup.emptyGame S.threePlayers
      (_, gs1) = S.addPermanent island S.alice gs0
      (swampId, gs2) =
        if withSwamp
          then S.addPermanent swamp S.alice gs1
          else (S.noSource, gs1)
      (hushId, gs3) = S.addHandCard hush S.alice gs2
      (_, gs4) = S.addPermanent mountain S.bob gs3
      (_, gs5) = S.addPermanent mountain S.bob gs4
      (bobsPiker, gs6) = S.addHandCard piker S.bob gs5
      (_, gs7) = S.addPermanent mountain S.carol gs6
      (_, gs8) = S.addPermanent mountain S.carol gs7
      (carolsPiker, gs9) = S.addHandCard piker S.carol gs8
   in ( hushId,
        swampId,
        bobsPiker,
        carolsPiker,
        gs9
          { GameState.turn =
              (GameState.turn gs9)
                { TurnRegisters.phase = Phase.PrecombatMain,
                  TurnRegisters.activePlayer = S.alice,
                  TurnRegisters.priority = Just S.alice
                }
          }
      )

-- Goblin Piker is a creature, so CR 302.1 offers it only to the ACTIVE player.
-- The board is alice's own main phase, so each opponent's cast is read off a copy
-- with activePlayer flipped to them and nothing else changed.
conditionalSilenceCasts :: PlayerId.PlayerId -> GameState.GameState -> [Action.Type.Action]
conditionalSilenceCasts who gs =
  filter
    PlayerEffectSpec.isCast
    ( Action.legalActions
        who
        ( gs
            { GameState.turn =
                (GameState.turn gs)
                  { TurnRegisters.activePlayer = who
                  }
            }
        )
    )

-- SYNTHETIC. "Synthetic Conditional Silence" {U} Instant: "For as long as you
-- control a Swamp, your opponents can't cast spells." CR 611.2b's duration on the
-- stored player-effect carrier (Parun.Types.ActivePlayerEffect), which no printed
-- card reaches: a "for as long as" effect that changes what a PLAYER may do is
-- printed as a static ability on a permanent, and that rides the other carrier
-- (Parun.Types.PlayerStaticAbility) -- Grand Abolisher, Rule of Law and Damping
-- Engine are all statics. Every printed spell or ability that stores a
-- player-axis effect states a TURN-relative duration instead (Silence, Blossoming
-- Calm, Hope of Ghirapur, Academic Probation). Nothing in CR 611.2b confines the
-- duration to one carrier, so the card is legitimate and only unprinted.
conditionalSilenceSpec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
conditionalSilenceSpec s registry =
  Spec.describe s "Synthetic Conditional Silence" $ do
    -- THE CONTROL TWIN: both opponents really could cast, so the refusals in
    -- data/scenarios/cast-prohibition's "CR 611.2b it is stored while the
    -- condition holds" are the prohibition and not an unaffordable Piker.
    Spec.it s "before it resolves, both opponents may cast" $ do
      island <- S.printingOf s registry "Island"
      swamp <- S.printingOf s registry "Swamp"
      hush <- S.printingOf s registry "Synthetic Conditional Silence"
      mountain <- S.printingOf s registry "Mountain"
      piker <- S.printingOf s registry "Goblin Piker"
      let (_, _, bobsPiker, carolsPiker, before) = conditionalSilenceBoard True island swamp hush mountain piker
      Spec.assertBool s (elem (Action.Type.Cast bobsPiker (S.printingName piker) Facing.FaceUp) (conditionalSilenceCasts S.bob before)) "bob is offered his Piker"
      Spec.assertBool s (elem (Action.Type.Cast carolsPiker (S.printingName piker) Facing.FaceUp) (conditionalSilenceCasts S.carol before)) "and carol hers"

    -- CR 611.2b's first sentence: a duration that never STARTS means the effect
    -- does nothing at all. The board differs from the holding one by the Swamp
    -- alone -- the Island that pays for the spell is on both -- so this is the
    -- Nothing arm of Expiry.arm and not an unaffordable cast.
    Spec.it s "CR 611.2b with no Swamp the duration never starts and nothing is stored" $ do
      island <- S.printingOf s registry "Island"
      swamp <- S.printingOf s registry "Swamp"
      hush <- S.printingOf s registry "Synthetic Conditional Silence"
      mountain <- S.printingOf s registry "Mountain"
      piker <- S.printingOf s registry "Goblin Piker"
      let (hushId, _, bobsPiker, _, before) = conditionalSilenceBoard False island swamp hush mountain piker
          -- Stack.resolveTop and NOT the priority loop the other cases use. A
          -- settle runs Expiry.sweepConditional, which deletes an effect whose
          -- condition is already false -- so a loop cannot tell "the duration
          -- never started" from "it started and was swept an instant later", and
          -- an arm that stored the effect unconditionally would leave this case
          -- green. The bare resolution can tell them apart.
          resolved = S.runPure S.identityAnswer (S.runPure S.identityAnswer before (S.cast S.alice hushId)) Stack.resolveTop
          settled = S.runPure S.identityAnswer resolved Engine.settleForPriority
      Spec.assertBool s (notElem hushId (TurnRegisters.stack (GameState.turn resolved))) "the spell really did resolve"
      Spec.assertEqWith s "nothing stored" (StoredEffects.playerEffects (GameState.stored resolved)) []
      Spec.assertBool s (elem (Action.Type.Cast bobsPiker (S.printingName piker) Facing.FaceUp) (conditionalSilenceCasts S.bob settled)) "so bob may cast"

-- Loaded fresh inside each case that needs it -- equivalent because loading
-- is deterministic and cached (batch-recipe.md).
matchesObjectBoard :: Printing.Printing -> Printing.Printing -> (ObjectId.ObjectId, ObjectId.ObjectId, GameState.GameState)
matchesObjectBoard lightningBolt piker =
  let base = Setup.emptyGame S.bothPlayers
      (bolt, withBolt) = S.spellOnStack lightningBolt S.alice base
      (pikerId, gs) = S.spellOnStack piker S.alice withBolt
   in (bolt, pikerId, gs)

-- The spell-match half of the cost-adjustment axis, now expressed as a Filter
-- over the PROJECTED view (CR 613.1d layer 4 for a card type, CR 613.1e layer 5
-- for a colour) rather than the retired SpellCriterion. A noncreature spell is
-- Filter.Not (Filter.HasCardType Creature); a coloured spell is Filter.HasColor.
matchesObjectSpec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
matchesObjectSpec s registry =
  Spec.describe s "matchesObject" $ do
    let noncreature = Filter.Type.Not (Filter.Type.HasCardType CardType.Creature)

    Spec.it s "CR 613.1d Thalia's noncreature criterion admits an instant" $ do
      lightningBolt <- S.printingOf s registry "Lightning Bolt"
      piker <- S.printingOf s registry "Goblin Piker"
      let (bolt, _, gs) = matchesObjectBoard lightningBolt piker
      Spec.assertBool s (PlayerEffect.matchesObjectFrom (PlayerEffect.liveSource Nothing) noncreature bolt gs) "Lightning Bolt is a noncreature spell"

    Spec.it s "CR 613.1d a creature spell fails the noncreature criterion" $ do
      lightningBolt <- S.printingOf s registry "Lightning Bolt"
      piker <- S.printingOf s registry "Goblin Piker"
      let (_, pikerId, gs) = matchesObjectBoard lightningBolt piker
      Spec.assertBool s (not (PlayerEffect.matchesObjectFrom (PlayerEffect.liveSource Nothing) noncreature pikerId gs)) "Goblin Piker is a creature spell"

    Spec.it s "CR 613.1e a colour criterion admits a matching-colour spell" $ do
      lightningBolt <- S.printingOf s registry "Lightning Bolt"
      piker <- S.printingOf s registry "Goblin Piker"
      let (bolt, _, gs) = matchesObjectBoard lightningBolt piker
      Spec.assertBool s (PlayerEffect.matchesObjectFrom (PlayerEffect.liveSource Nothing) (Filter.Type.HasColor Color.Red) bolt gs) "Lightning Bolt is red"

    Spec.it s "CR 613.1e a colour criterion rejects a non-matching colour" $ do
      lightningBolt <- S.printingOf s registry "Lightning Bolt"
      piker <- S.printingOf s registry "Goblin Piker"
      let (bolt, _, gs) = matchesObjectBoard lightningBolt piker
      Spec.assertBool s (not (PlayerEffect.matchesObjectFrom (PlayerEffect.liveSource Nothing) (Filter.Type.HasColor Color.Blue) bolt gs)) "Lightning Bolt is not blue"

-- Null Chamber {3}{W} World Enchantment: "As this enchantment enters, you and an
-- opponent each choose a card name other than a basic land card name. Spells
-- with the chosen names can't be cast and lands with the chosen names can't be
-- played."
--
-- alice has eight untapped Plains and four Mountains (mana is never the reason a
-- cast is unavailable, before or after the Chamber's own {3}{W} is paid) and the
-- Chamber in hand, in her own precombat main phase with an empty stack.
nullChamberBoard :: Printing.Printing -> Printing.Printing -> Printing.Printing -> (ObjectId.ObjectId, GameState.GameState)
nullChamberBoard plains mountain nullChamber =
  let addMountain board _ = snd (S.addPermanent mountain S.alice board)
      lands = List.foldl' addMountain (S.landsInPlay plains 8) [1 .. 4 :: Int]
      (gs, oid) = S.handOne nullChamber lands
   in (oid, gs)

-- CR 201.4 answered PER CHOOSER, which is the whole of what makes Null Chamber
-- worth testing: `pick` is asked WHO is choosing, so a case can put the
-- controller's name and the opponent's on different cards. `opponent` settles
-- the card's other open choice -- which opponent is asked at all -- and is never
-- reached at two seats. Everything else is the shared interpreter.
chamberAnswer :: PlayerId.PlayerId -> (PlayerId.PlayerId -> CardName.CardName) -> Prompt.Prompt r -> r
chamberAnswer opponent pick p = case p of
  Prompt.ChooseCardName _ chooser _ _ _ -> pick chooser
  Prompt.ChooseOpponent {} -> opponent
  _ -> S.identityAnswer p

-- CR 201.4a's restriction as Null Chamber prints it: "other than a basic land
-- card name", which is a supertype and a card type together (CR 205.4a: a basic
-- land card is the one carrying both).
nonBasicLandName :: Filter.Type.Filter Keyword.Keyword
nonBasicLandName = Filter.Type.Not (Filter.Type.And [Filter.Type.HasSupertype Supertype.Basic, Filter.Type.HasCardType CardType.Land])

-- The one object that reached the battlefield between two states -- the Chamber
-- itself, whose id the cast never handed back (CR 400.7 mints a new one).
enteredOne :: GameState.GameState -> GameState.GameState -> Maybe ObjectId.ObjectId
enteredOne before after = case Set.toList (Set.difference (GameState.battlefield after) (GameState.battlefield before)) of
  [oid] -> Just oid
  _ -> Nothing

-- Take every land play the board allows and stop. S.playLandAnswer plays a land
-- whenever one is offered and passes otherwise, so the loop halts exactly when
-- CR 305.2a's comparison refuses -- the whole gate, through the real priority
-- loop, rather than a direct call to Action.legalActions.
playEveryLand :: GameState.GameState -> GameState.GameState
playEveryLand gs = S.runPure S.playLandAnswer gs Engine.priorityLoop

-- CR 601.3b's board, shared by the two groups below it -- Vedalken Orrery's and
-- Sigarda's Aid's -- since what a permission is read off is the caller's `extra`.
--
-- One board, built twice. alice holds `hand` -- a creature card, so CR 302.1 and
-- CR 117.1a's second sentence give it the sorcery-speed window -- and a
-- Mountain, behind nine untapped Mountains so that mana is never the reason a
-- cast is unavailable. It is BOB's precombat main phase and the stack is empty,
-- so alice's own sorcery-speed window is shut. `extra` goes onto the battlefield
-- under alice, and is the only thing a pair of boards here ever differs by.
-- Returns the hand card, the ids of `extra` in the order given, and the board.
flashBoard :: Printing.Printing -> Printing.Printing -> [Printing.Printing] -> (ObjectId.ObjectId, [ObjectId.ObjectId], GameState.GameState)
flashBoard mountain hand extra =
  let (base, oid) = S.pikerInHand mountain hand 9 Phase.PrecombatMain
      withLand = snd (S.addHandCard mountain S.alice base)
      put (ids, g) printing = let (i, g1) = S.addPermanent printing S.alice g in (ids <> [i], g1)
      (extraIds, withExtra) = List.foldl' put ([], withLand) extra
   in ( oid,
        extraIds,
        withExtra
          { GameState.turn =
              (GameState.turn withExtra)
                { TurnRegisters.activePlayer = S.bob,
                  TurnRegisters.priority = Just S.alice
                }
          }
      )

-- The same board back on ALICE's turn, which is the control every refusal below
-- is measured against: it is what says the card in hand is affordable, offered
-- and unblocked by anything the permission under test is not responsible for.
flashOnOwnTurn :: Printing.Printing -> Printing.Printing -> [Printing.Printing] -> (ObjectId.ObjectId, GameState.GameState)
flashOnOwnTurn mountain hand extra =
  let (oid, _, board) = flashBoard mountain hand extra
   in ( oid,
        board
          { GameState.turn =
              (GameState.turn board)
                { TurnRegisters.activePlayer = S.alice
                }
          }
      )

-- CR 109.5's You scope from the other seat: it is ALICE's turn, BOB holds
-- priority with a Piker of his own, and both players have nine untapped
-- Mountains. `owner` is who controls the Orrery, and is the only thing that
-- varies.
orreryScopeBoard :: Printing.Printing -> Printing.Printing -> Printing.Printing -> PlayerId.PlayerId -> (ObjectId.ObjectId, GameState.GameState)
orreryScopeBoard mountain piker orrery owner =
  let base = S.landsInPlay mountain 9
      withBobsLands = List.foldl' (\g _ -> snd (S.addPermanent mountain S.bob g)) base [1 .. 9 :: Int]
      (bobsPiker, withBobsPiker) = S.addHandCard piker S.bob withBobsLands
      withOrrery = snd (S.addPermanent orrery owner withBobsPiker)
   in ( bobsPiker,
        withOrrery
          { GameState.turn =
              (GameState.turn withOrrery)
                { TurnRegisters.phase = Phase.PrecombatMain,
                  TurnRegisters.activePlayer = S.alice,
                  TurnRegisters.priority = Just S.bob
                }
          }
      )

-- CR 307.5's window, on the same axis and carried by something else entirely:
-- alice controls a Goblin Piker to equip, a Bonesplitter to equip it with
-- (data/cards/bonesplitter.json declares the equip ability SorcerySpeed) and
-- whatever `extra` names, with nine untapped Mountains for the {1}. `active` is
-- whose turn it is. Returns the Equipment.
equipBoard :: Printing.Printing -> Printing.Printing -> Printing.Printing -> [Printing.Printing] -> PlayerId.PlayerId -> (ObjectId.ObjectId, GameState.GameState)
equipBoard mountain piker bonesplitter extra active =
  let base = S.landsInPlay mountain 9
      withPiker = snd (S.addPermanent piker S.alice base)
      (equipment, withEquipment) = S.addPermanent bonesplitter S.alice withPiker
      withExtra = List.foldl' (\g printing -> snd (S.addPermanent printing S.alice g)) withEquipment extra
   in ( equipment,
        withExtra
          { GameState.turn =
              (GameState.turn withExtra)
                { TurnRegisters.phase = Phase.PrecombatMain,
                  TurnRegisters.activePlayer = active,
                  TurnRegisters.priority = Just S.alice
                }
          }
      )

isActivateOf :: ObjectId.ObjectId -> Action.Type.Action -> Bool
isActivateOf oid action = case action of
  Action.Type.Activate o _ -> o == oid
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
  Action.Type.RerollShownDie _ _ -> False
  Action.Type.Ignore _ _ -> False
  Action.Type.EndEffect {} -> False
  Action.Type.MakeLaterPayment {} -> False
  Action.Type.PayLifeForMana _ _ -> False
  Action.Type.ActivateManaAbility _ -> False
  Action.Type.Pass -> False

isPlay :: Action.Type.Action -> Bool
isPlay action = case action of
  Action.Type.Play {} -> True
  Action.Type.Cast {} -> False
  Action.Type.Activate _ _ -> False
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
  Action.Type.RerollShownDie _ _ -> False
  Action.Type.Ignore _ _ -> False
  Action.Type.EndEffect {} -> False
  Action.Type.MakeLaterPayment {} -> False
  Action.Type.PayLifeForMana _ _ -> False
  Action.Type.ActivateManaAbility _ -> False
  Action.Type.Pass -> False

-- Runed Halo {W}{W} Enchantment: "As this enchantment enters, choose a card
-- name. You have protection from the chosen card name." The pool's one card that
-- gives a PLAYER protection from a CHOSEN NAME -- and so the producer of both
-- halves this group proves: CR 702.16b's targeting bar and CR 702.16c's enchanting bar, each
-- read off Parun.Engine.PlayerEffect.protectedFrom.
--
-- Curse of Vitality is the Aura on the other side, and it has to be an
-- enchant-PLAYER one (CR 702.5d): rule 702.16c's player half is the clause under
-- test, and an Aura that enchants a creature never reaches it.
--
-- THREE SEATS, and that is what makes each case discriminating rather than
-- vacuous: alice holds the Halo, bob holds the Curse, and carol holds nothing --
-- so "bob may not enchant alice" is told apart from "bob may not enchant
-- anybody" on one board, and from "the Curse is illegal" on one pass.
--
-- Every case is boards differing in ONE thing -- the chosen NAME, or which seat
-- the case asks about. A board where the Halo names Goblin Piker is the same
-- board in every other respect, which is what keeps the mana, the phase and the
-- Curse's own legality out of the answer.
runedHaloBoard :: Printing.Printing -> Printing.Printing -> Printing.Printing -> (ObjectId.ObjectId, ObjectId.ObjectId, GameState.GameState)
runedHaloBoard plains halo curse =
  let lands = S.landsFor plains S.bob 3 (S.landsFor plains S.alice 2 S.threePlayerGame)
      (haloId, g1) = S.addHandCard halo S.alice lands
      (curseId, g2) = S.addHandCard curse S.bob g1
   in ( haloId,
        curseId,
        g2
          { GameState.turn =
              (GameState.turn g2)
                { TurnRegisters.phase = Phase.PrecombatMain,
                  TurnRegisters.activePlayer = S.alice,
                  TurnRegisters.priority = Just S.alice
                }
          }
      )

-- Cast the Halo and let it resolve, naming `name`.
--
-- CAST rather than S.addPermanent, castChamber's reason: the choice happens only
-- on the entry path (Event.runEntry), so a Halo placed straight onto the
-- battlefield has an empty chosenNames and protects from nothing.
castHalo :: (Stack.HasCallStack) => CardName.CardName -> GameState.GameState -> ObjectId.ObjectId -> GameState.GameState
castHalo name gs oid =
  let answer :: Prompt.Prompt r -> r
      answer p = case p of
        Prompt.ChooseCardName {} -> name
        _ -> S.identityAnswer p
      cast :: GameState.GameState
      cast = snd (Engine.runGamePure answer gs (S.cast S.alice oid))
   in snd (Engine.runGamePure answer cast Stack.resolveTop)

-- Names `name` whenever a card name is asked for, and otherwise S.identityAnswer.
namingAnswer :: (Monad m) => CardName.CardName -> Asked.Asked GameState.GameState r -> m r
namingAnswer name asked = case Asked.prompt asked of
  Prompt.ChooseCardName {} -> pure name
  p -> pure (S.identityAnswer p)

-- A Hill Giant of bob's, carrying `kit` when there is one, attacks alice alone
-- off a board the Halo has already entered; the pair (before, after) comes back
-- for the life it cost. Combat damage and not a burn spell, since CR 702.16b
-- already stops a spell with the chosen name from targeting alice.
spyKitCombat :: Printing.Printing -> Maybe Printing.Printing -> GameState.GameState -> (GameState.GameState, GameState.GameState)
spyKitCombat giant kit haloed =
  let (giantId, withGiant) = S.addPermanent giant S.bob haloed
      equipped = case kit of
        Nothing -> withGiant
        Just k ->
          let (kitId, g) = S.addPermanent k S.bob withGiant
           in S.attachTo kitId (Recipient.ToObject giantId) g
      before =
        equipped
          { GameState.turn =
              (GameState.turn equipped)
                { TurnRegisters.activePlayer = S.bob,
                  TurnRegisters.priority = Just S.bob,
                  TurnRegisters.phase = Phase.Combat CombatStep.DeclareAttackers,
                  TurnRegisters.combat = Combat.emptyCombat {Combat.Type.defenders = [S.alice]}
                }
          }
      fight = Combat.declareAttackers S.manaPerformer S.bob >> Combat.declareBlockers S.manaPerformer >> Damage.dealCombatDamage Settle.none
   in (before, S.settleSba (S.runPure (S.attackTo S.alice) before fight))

runedHaloSpec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
runedHaloSpec s registry =
  Spec.describe s "RunedHalo" $ do
    -- CR 108.1: the Halo's name looked up in a reference that cannot read its
    -- card files. The registry's failure goes to the host's handler, here
    -- Left, rather than reading as no card by that name; the control's
    -- registry answers no card instead, and the Halo resolves.
    Spec.it s "CR 108.1 a lookup the registry cannot answer goes to the host's handler" $ do
      plains <- S.printingOf s registry "Plains"
      halo <- S.printingOf s registry "Runed Halo"
      curse <- S.printingOf s registry "Curse of Vitality"
      let (haloId, _, board) = runedHaloBoard plains halo curse
          corpus = InvalidCorpus.MkInvalidCorpus "cards" ["cards/goblin-piker.json: unreadable"]
          answering found = Registry.MkRegistry {Registry.fetchCard = const (pure found), Registry.cards = pure (fmap (const []) found), Registry.characteristics = pure (fmap (const []) found), Registry.printings = PrintingTable.empty, Registry.firstPrinted = Map.empty, Registry.stickerSheets = Map.empty}
          naming reference = fmap snd (Engine.runGameAsked (Interpreter.lookingUpCards reference Left (namingAnswer (CardName.MkCardName (Text.pack "Goblin Piker")))) board (S.cast S.alice haloId >> Stack.resolveTop))
      case naming (answering (Left corpus)) of
        Left reached -> Spec.assertEqWith s "the registry's failure reaches the handler" reached corpus
        Right _ -> Spec.assertFailure s "the registry's failure read as no card"
      Spec.assertBool s (Either.isRight (naming (answering (Right Nothing)))) "a reference with no such card lets the Halo resolve"
      -- CR 201.4's judgement of a chosen name reads the same reference.
      let judging found = Interpreter.legalCardName (answering found) Left board S.alice (Filter.Type.And []) (CardName.MkCardName (Text.pack "Goblin Piker"))
      Spec.assertEqWith s "judging a name hands the failure to the handler too" (judging (Left corpus)) (Left corpus)
      Spec.assertEqWith s "and a reference with no such card refuses the name" (judging (Right Nothing)) (Right False)
    -- CR 612.7 / 709.4a/c: a split card with a creature half is a nonlegendary
    -- creature card with two names, so a Spy Kit host has its instant half's
    -- name too. The split card sits in bob's hand, since a synthetic is no card
    -- of the registry's reference. Two boards differing in one thing: the split
    -- card in the game, and not.
    Spec.it s "CR 612.7 / 709.4a a Spy Kit host has both names of a split card with a creature half" $ do
      plains <- S.printingOf s registry "Plains"
      halo <- S.printingOf s registry "Runed Halo"
      curse <- S.printingOf s registry "Curse of Vitality"
      kit <- S.printingOf s registry "Spy Kit"
      giant <- S.printingOf s registry "Hill Giant"
      split <- S.printingOf s registry "Synthetic Mirror Rite"
      let (haloId, _, board) = runedHaloBoard plains halo curse
          (_, withSplit) = S.addHandCard split S.bob board
          rite = CardName.MkCardName (Text.pack "Synthetic Mirror Rite")
          (beforeSplit, withSplitAfter) = spyKitCombat giant (Just kit) (castHalo rite withSplit haloId)
          (beforeAbsent, absent) = spyKitCombat giant (Just kit) (castHalo rite board haloId)
      Spec.assertEqWith s "the host is named Synthetic Mirror Rite, so alice takes none of its 4" (S.lifeOf S.alice withSplitAfter) (S.lifeOf S.alice beforeSplit)
      Spec.assertEqWith s "with no such split card in the game, alice takes 4" (S.lifeOf S.alice absent) (fmap (subtract 4) (S.lifeOf S.alice beforeAbsent))

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
spec s registry = Spec.describe s "Parun.Engine.PlayerEffect" $ do
  runedHaloSpec s registry
  conditionalSilenceSpec s registry
  matchesObjectSpec s registry
