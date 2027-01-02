{-# LANGUAGE GADTs #-}
{-# LANGUAGE RankNTypes #-}
{-# LANGUAGE Safe #-}
{-# OPTIONS_GHC -O0 #-}

-- Parun.Engine.Resolve over countering spells and abilities (CR 701.5), the
-- CR 608.2b fizzle, and the text-changing effects that decide what a spell
-- can still be countered by. The machinery is Parun.ResolveSpec.
module Parun.CounterspellSpec where

import qualified Data.Foldable as Foldable
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Engine.Activate as Activate
import qualified Parun.Engine.Binding as Binding
import qualified Parun.Engine.Damage as Damage
import qualified Parun.Engine.Engine as Engine
import qualified Parun.Engine.Event.Core as Event
import qualified Parun.Engine.Event.Damage as Event
import qualified Parun.Engine.Game as Game
import qualified Parun.Engine.Mint as Mint
import qualified Parun.Engine.Projection as Projection
import qualified Parun.Engine.Projection.View as Projection
import qualified Parun.Engine.Replay as Replay
import qualified Parun.Engine.Resolve as Resolve
import qualified Parun.Engine.Setup as Setup
import qualified Parun.Engine.Stack as Stack
import qualified Parun.Engine.Target as Target
import qualified Parun.PreventionSpec as PreventionSpec
import qualified Parun.Registry as Registry
import qualified Parun.Spec as Spec
import qualified Parun.Support as S
import qualified Parun.Types.CardName as CardName
import qualified Parun.Types.Color as Color
import qualified Parun.Types.CounterKind as CounterKind
import qualified Parun.Types.DamageEvent as DamageEvent
import qualified Parun.Types.DamageKind as DamageKind
import qualified Parun.Types.Destroy as Destroy
import qualified Parun.Types.Draw as Draw
import qualified Parun.Types.Effect as Effect
import qualified Parun.Types.Filter as Filter.Type
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.KickerDecision as KickerDecision
import qualified Parun.Types.ListedSubtype as ListedSubtype
import qualified Parun.Types.Mode as Mode
import qualified Parun.Types.ModeIndex as ModeIndex
import qualified Parun.Types.ModeInstance as ModeInstance
import qualified Parun.Types.Object as Object
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.ObjectRef as ObjectRef
import qualified Parun.Types.Phase as Phase
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.Pool as Pool
import qualified Parun.Types.Printing as Printing
import qualified Parun.Types.ProjectedCharacteristics as PC
import qualified Parun.Types.Prompt as Prompt
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.Recipient as Recipient
import qualified Parun.Types.Regenerability as Regenerability
import qualified Parun.Types.Response as Response
import qualified Parun.Types.Settle as Settle
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.StackObjectKind as StackObjectKind
import qualified Parun.Types.StoredEffects as StoredEffects
import qualified Parun.Types.Subtype as Subtype
import qualified Parun.Types.TapState as TapState
import qualified Parun.Types.TargetSlot as TargetSlot
import qualified Parun.Types.TextWord as TextWord
import qualified Parun.Types.TurnRegisters as TurnRegisters
import qualified Parun.Types.Zone as Zone

-- The pay-or-not answers in a transcript, in order.
payResponses :: [Response.Response] -> [Response.Response]
payResponses = filter isPayResponse

isPayResponse :: Response.Response -> Bool
isPayResponse response = case response of
  Response.ChoseToPay _ -> True
  _ -> False

-- CR 118.12's MANDATORY limb: "If you do" checks whether the player STARTED TO
-- PAY a mandatory cost, so Prompt.ChooseToPay is not raised at all. Standstill,
-- {1}{U} Enchantment: "When a player casts a spell, sacrifice this enchantment.
-- If you do, each of that player's opponents draws three cards."
--
-- THREE SEATS: at two, "each of that player's opponents" and "you" name the
-- same person, so the board cannot tell PlayerRef.RelativeToBound from a wrong
-- PlayerRef.Relative You. bob casts; alice and carol draw. The team case is the
-- scenario cr-102-3-standstill-skips-the-casters-teammate.
--
-- THE INTERPRETER DECLINES EVERYTHING (S.identityAnswer): an optional gate
-- would be declined, Standstill would survive and nobody would draw. Boil is
-- bob's spell because it targets nothing and nobody here controls an Island.
standstillSpec :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> n ()
standstillSpec s registry =
  Spec.describe
    s
    "Standstill"
    ( Spec.it s "CR 118.12 Standstill's controller is never offered the sacrifice" $ do
        mountain <- S.printingOf s registry "Mountain"
        standstill <- S.printingOf s registry "Standstill"
        boil <- S.printingOf s registry "Boil"
        piker <- S.printingOf s registry "Goblin Piker"
        let addLands pid n g = Foldable.foldl' (\g2 _ -> snd (S.addPermanent mountain pid g2)) g [1 .. (n :: Int)]
            stock pid n g = Foldable.foldl' (\g2 _ -> snd (S.addLibraryCard piker pid g2)) g [1 .. (n :: Int)]
            (standstillId, withEnchantment) = S.addPermanent standstill S.alice S.threePlayerGame
            -- Four cards each for the two drawers, so CR 104.3c decks nobody.
            stocked = stock S.carol 4 (stock S.alice 4 (addLands S.bob 4 withEnchantment))
            board =
              stocked
                { GameState.turn =
                    (GameState.turn stocked)
                      { TurnRegisters.phase = Phase.PrecombatMain,
                        TurnRegisters.activePlayer = S.bob,
                        TurnRegisters.priority = Just S.bob
                      }
                }
            (boilId, gs) = S.addHandCard boil S.bob board
            exchange = S.cast S.bob boilId >> Engine.priorityLoop
            ((_, after), transcript) = Replay.record S.identityAnswer gs exchange
        Spec.assertBool s (Set.member standstillId (GameState.battlefield gs)) "setup: Standstill is on alice's battlefield"
        Spec.assertEqWith s "setup: nobody is holding cards" (fmap (\x -> S.handSize x gs) [S.alice, S.bob, S.carol]) [0, 1, 0]
        -- THE assertion. A board check cannot tell "paid without asking" from "asked
        -- and answered yes"; this transcript can, and under an interpreter that
        -- declines every offer it also rules out an accidental payment.
        Spec.assertEqWith s "no payment was ever offered" (payResponses transcript) []
        Spec.assertBool s (not (Set.member standstillId (GameState.battlefield after))) "and Standstill was sacrificed anyway"
        Spec.assertEqWith s "CR 701.21a: into its owner's graveyard" (Foldable.length (Game.zoneMembers Zone.Graveyard S.alice after)) 1
        -- Both of bob's opponents, and not bob: the third seat is what separates
        -- "that player's opponents" from "you".
        Spec.assertEqWith s "so each of bob's opponents drew three, and bob drew none" (fmap (\x -> S.handSize x after) [S.alice, S.bob, S.carol]) [3, 0, 3]
    )

-- The board both Magical Hack timing cases start from. alice has a Mountain --
-- added FIRST, so it holds the lowest object id and identityAnswer's
-- ChooseTargets (Set.lookupMin over the recipients) aims the Hack at it -- plus
-- an Island for the Hack's {U}; bob has three Islands for Cancel's {1}{U}{U} and
-- a Cancel in hand. Returns the Mountain, alice's Magical Hack and bob's Cancel
-- alongside the state.
hackBoard :: Printing.Printing -> Printing.Printing -> Printing.Printing -> Printing.Printing -> (ObjectId.ObjectId, ObjectId.ObjectId, ObjectId.ObjectId, GameState.GameState)
hackBoard mountain island magicalHack cancel =
  let (mountainId, g1) = S.addPermanent mountain S.alice (Setup.emptyGame S.bothPlayers)
      (_aliceIsland, g2) = S.addPermanent island S.alice g1
      (g3, hackId) = S.handOne magicalHack g2
      g4 = Foldable.foldl' (\g _ -> snd (S.addPermanent island S.bob g)) g3 [1 :: Int .. 3]
      (cancelId, g5) = S.addHandCard cancel S.bob g4
   in (mountainId, hackId, cancelId, g5)

-- Hacks Mountain -> Island, and takes the identity fallback elsewhere (the liar
-- pattern). Deliberately unlike identityAnswer's Forest -> Island, which leaves
-- a Mountain alone, so a test can tell an honoured answer from the fallback.
hackToIsland :: Prompt.Prompt r -> r
hackToIsland p = case p of
  Prompt.ChooseWordSwap {} -> (TextWord.SubtypeWord (Subtype.Listed ListedSubtype.Mountain), TextWord.SubtypeWord (Subtype.Listed ListedSubtype.Island))
  _ -> S.identityAnswer p

-- The basic-land-type answers in a transcript, in order.
basicLandTypeResponses :: [Response.Response] -> [Response.Response]
basicLandTypeResponses = filter isBasicLandTypesResponse

isBasicLandTypesResponse :: Response.Response -> Bool
isBasicLandTypesResponse response = case response of
  Response.ChoseWordSwap _ -> True
  _ -> False

-- CR 608.2d: Magical Hack's "replacing all instances of one basic land type
-- with another" is a choice its EFFECT offers, not one CR 601.2b-d makes as the
-- spell is cast, so it is announced while the effect is applied. The two cases
-- below are what makes cast-time and resolution-time binding distinguishable.
magicalHackTimingSpec :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> n ()
magicalHackTimingSpec s registry = Spec.describe s "MagicalHackTiming" $ do
  Spec.it s "CR 608.2d an uncountered Magical Hack is asked at resolution, and the swap applies" $ do
    mountain <- S.printingOf s registry "Mountain"
    island <- S.printingOf s registry "Island"
    magicalHack <- S.printingOf s registry "Magical Hack"
    cancel <- S.printingOf s registry "Cancel"
    let (mountainId, hackId, _cancelId, gs) = hackBoard mountain island magicalHack cancel
        ((_, cast), castTranscript) = Replay.record hackToIsland gs (S.cast S.alice hackId)
        ((_, resolved), resolveTranscript) = Replay.record hackToIsland cast Stack.resolveTop
    Spec.assertEqWith s "the cast asked nothing about land types" (basicLandTypeResponses castTranscript) []
    Spec.assertEqWith
      s
      "the resolution asked exactly once"
      (basicLandTypeResponses resolveTranscript)
      [Response.ChoseWordSwap (TextWord.SubtypeWord (Subtype.Listed ListedSubtype.Mountain), TextWord.SubtypeWord (Subtype.Listed ListedSubtype.Island))]
    -- CR 612 / 305.6: the answer is honoured, so the choice did not go missing
    -- when it moved. Mountain -> Island, not identityAnswer's Forest ->
    -- Island, is what tells the two apart.
    Spec.assertEqWith s "the hacked Mountain projects Island" (Projection.subtypesOf mountainId resolved) (Set.singleton (Subtype.Listed ListedSubtype.Island))
    -- Determinism: the prompt moved, so the recorded stream has to still
    -- feed a replay of the same run back to the same state.
    let ((_, replayed), desync) = Replay.replay resolveTranscript cast Stack.resolveTop
    Spec.assertEqWith s "the resolution replays deterministically" replayed resolved
    Spec.assertEqWith s "and the transcript answered every prompt" desync Nothing

-- Aims every target slot at `oid`, whichever recipient shape the offered set
-- holds, and answers a basic-land-type changer with `from -> to`. The offered
-- set is FILTERED rather than rebuilt, so CR 608.2b's re-read at resolution sees
-- the recipient the engine itself offered.
hackAt :: ObjectId.ObjectId -> Subtype.Subtype -> Subtype.Subtype -> Prompt.Prompt r -> r
hackAt oid from to p = case p of
  Prompt.ChooseTargets _ _ _ sets -> fmap (\(_, candidates) -> Set.filter (\r -> r == Recipient.ToObject oid || r == Recipient.ToCreature oid) candidates) sets
  Prompt.ChooseWordSwap {} -> (TextWord.SubtypeWord from, TextWord.SubtypeWord to)
  _ -> S.identityAnswer p

-- CR 611.2b's duration read through CR 612.1. alice casts Synthetic Conditional
-- Theft at bob's Goblin Piker, over `islands` Islands and `swamps` Swamps.
-- Returns the Piker's id and the final state.
--
-- alice's own Blade Instructor is there so the Theft's target is a real choice.
theftChain :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> Int -> Int -> m (ObjectId.ObjectId, GameState.GameState)
theftChain s registry islands swamps = do
  island <- S.printingOf s registry "Island"
  swamp <- S.printingOf s registry "Swamp"
  piker <- S.printingOf s registry "Goblin Piker"
  bladeInstructor <- S.printingOf s registry "Blade Instructor"
  theft <- S.printingOf s registry "Synthetic Conditional Theft"
  let lands = S.landsFor swamp S.alice swamps (S.landsFor island S.alice islands (Setup.emptyGame S.bothPlayers))
      (pikerId, g1) = S.addPermanent piker S.bob lands
      (_instructorId, g2) = S.addPermanent bladeInstructor S.alice g1
      (theftId, g3) = S.addHandCard theft S.alice g2
      onStack = S.runPure (hackAt pikerId (Subtype.Listed ListedSubtype.Swamp) (Subtype.Listed ListedSubtype.Island)) g3 (S.cast S.alice theftId)
      after = S.runPure S.identityAnswer onStack Stack.resolveTop
  pure (pikerId, after)

-- "Synthetic Conditional Theft" {1}{U} Sorcery: "Gain control of target
-- creature for as long as you control a Swamp." SYNTHETIC because in every
-- printed "for as long as" the duration names its own source or a counter,
-- never a word CR 612.2 can swap (Scryfall o:"for as long as", 2026-08-18).
--
-- CR 612.1 reaches a stored effect's DURATION, printed text like any other. The
-- case below pins that the Theft works at all; the scenarios under
-- data/scenarios/counterspell/ pin that its duration gates on the printed word
-- (CR 611.2b) and that a Hack rewrites it.
magicalHackDurationSpec :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> n ()
magicalHackDurationSpec s registry = Spec.describe s "MagicalHackDuration" $ do
  Spec.it s "CR 611.2b a satisfied duration starts, and the theft takes hold" $ do
    (pikerId, after) <- theftChain s registry 1 1
    Spec.assertEqWith s "alice controls the Piker" (Projection.controllerOf pikerId after) (Just S.alice)
    Spec.assertEqWith s "the stack emptied" (Foldable.length (TurnRegisters.stack (GameState.turn after))) 0

-- Aims every target slot at `oid` as an object (the SpellsAndPermanents pool's
-- recipient shape), and swaps `from` for `to` when the text-changer asks. Every
-- other prompt takes the identity fallback.
evolveAt :: ObjectId.ObjectId -> Subtype.Subtype -> Subtype.Subtype -> Prompt.Prompt r -> r
evolveAt oid from to p = case p of
  Prompt.ChooseTargets _ _ _ sets -> fmap (const (Set.singleton (Recipient.ToObject oid))) sets
  Prompt.ChooseWordSwap {} -> (TextWord.SubtypeWord from, TextWord.SubtypeWord to)
  _ -> S.identityAnswer p

-- Cast Turn to Frog at alice's Bog Wraith; cast Artificial Evolution at the Turn
-- to Frog SPELL and resolve it, swapping the named creature type words; then
-- resolve the Turn to Frog. Returns the Wraith's id and the final
-- state.
turnToFrogChain :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> Subtype.Subtype -> Subtype.Subtype -> m (ObjectId.ObjectId, GameState.GameState)
turnToFrogChain s registry from to = do
  island <- S.printingOf s registry "Island"
  bogWraith <- S.printingOf s registry "Bog Wraith"
  turnToFrog <- S.printingOf s registry "Turn to Frog"
  artificialEvolution <- S.printingOf s registry "Artificial Evolution"
  let (wraithId, g1) = S.addPermanent bogWraith S.alice (S.landsInPlay island 3)
      (turnToFrogId, g2) = S.addHandCard turnToFrog S.alice g1
      (evolutionId, g3) = S.addHandCard artificialEvolution S.alice g2
      onStack = S.runPure (aimAtCreature wraithId) g3 (S.cast S.alice turnToFrogId)
      spellId = case TurnRegisters.stack (GameState.turn onStack) of
        top : _ -> top
        [] -> ObjectId.MkObjectId 999
      evolved =
        S.runPure (evolveAt spellId from to) onStack $ do
          S.cast S.alice evolutionId
          Stack.resolveTop
  pure (wraithId, S.runPure S.identityAnswer evolved Stack.resolveTop)

-- CR 612.2 with both cards' rulings: an answer the swap prompt does not offer
-- is filtered, not trusted. Each case pairs the refused answer with a legal one
-- on the same board, so the refusal is the only difference.
textSwapLegalitySpec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
textSwapLegalitySpec s registry = Spec.describe s "TextSwapLegality" $ do
  -- "The new creature type can't be Wall."
  Spec.it s "CR 612 an Evolution answered with Wall makes nothing a Wall" $ do
    (refusedId, refused) <- turnToFrogChain s registry (Subtype.Listed ListedSubtype.Frog) (Subtype.Listed ListedSubtype.Wall)
    (honouredId, honoured) <- turnToFrogChain s registry (Subtype.Listed ListedSubtype.Frog) (Subtype.Listed ListedSubtype.Elf)
    Spec.assertEqWith s "the Wall answer leaves a Frog" (Projection.subtypesOf refusedId refused) (Set.singleton (Subtype.Listed ListedSubtype.Frog))
    Spec.assertEqWith s "the Elf answer makes an Elf" (Projection.subtypesOf honouredId honoured) (Set.singleton (Subtype.Listed ListedSubtype.Elf))
  -- Both cards' ruling: "It can't change a word to the same word."
  Spec.it s "CR 612 a swap of a word for itself is never stored" $ do
    mountain <- S.printingOf s registry "Mountain"
    island <- S.printingOf s registry "Island"
    magicalHack <- S.printingOf s registry "Magical Hack"
    cancel <- S.printingOf s registry "Cancel"
    let (mountainId, hackId, _cancelId, gs) = hackBoard mountain island magicalHack cancel
        swaps = Projection.textChangesAffecting mountainId (S.runPure (hackAt mountainId (Subtype.Listed ListedSubtype.Mountain) (Subtype.Listed ListedSubtype.Mountain)) gs (S.cast S.alice hackId >> Stack.resolveTop))
    Spec.assertEqWith s "no stored swap names one word twice" (filter (uncurry (==)) swaps) []
    Spec.assertEqWith s "the Hack still stored one swap" (Foldable.length swaps) 1

-- Into the Flood Maw cast by alice with its gift promised to bob and aimed at
-- bob's Sol Ring; optionally an Artificial Evolution at the spell swapping the
-- named creature types; then the Maw resolves. Returns the tokens and the final
-- state.
floodMawChain :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> Maybe (Subtype.Subtype, Subtype.Subtype) -> m ([ObjectId.ObjectId], GameState.GameState)
floodMawChain s registry swap = do
  island <- S.printingOf s registry "Island"
  maw <- S.printingOf s registry "Into the Flood Maw"
  solRing <- S.printingOf s registry "Sol Ring"
  artificialEvolution <- S.printingOf s registry "Artificial Evolution"
  let (ringId, g1) = S.addPermanent solRing S.bob (S.landsInPlay island 2)
      (mawId, g2) = S.addHandCard maw S.alice g1
      (evolutionId, g3) = S.addHandCard artificialEvolution S.alice g2
      promising :: Prompt.Prompt r -> r
      promising p = case p of
        Prompt.ChooseKicker {} -> KickerDecision.Pays 1
        Prompt.ChooseTargets _ _ _ sets -> Map.map (Set.filter (\x -> Foldable.elem x [Recipient.ToCreature ringId, Recipient.ToObject ringId]) . snd) sets
        _ -> S.identityAnswer p
      onStack = S.runPure promising g3 (S.cast S.alice mawId)
      spellId = case TurnRegisters.stack (GameState.turn onStack) of
        top : _ -> top
        [] -> ObjectId.MkObjectId 999
      evolved = case swap of
        Nothing -> onStack
        Just (from, to) ->
          S.runPure (evolveAt spellId from to) onStack $ do
            S.cast S.alice evolutionId
            Stack.resolveTop
      after = S.runPure S.identityAnswer evolved Stack.resolveTop
  pure (S.tokensOf after, after)

-- Cast the synthetic token-minting sorcery `cardName` and resolve it. Returns the
-- tokens and the final state.
--
-- Three Forests and three Islands pay for either the {1}{G} Rite or the {1}{U}
-- Summons.
syntheticTokenChain :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> String -> m ([ObjectId.ObjectId], GameState.GameState)
syntheticTokenChain s registry cardName = do
  forest <- S.printingOf s registry "Forest"
  island <- S.printingOf s registry "Island"
  minter <- S.printingOf s registry cardName
  let g1 = S.landsFor island S.alice 3 (S.landsInPlay forest 3)
      (minterId, g2) = S.addHandCard minter S.alice g1
      onStack = S.runPure S.identityAnswer g2 (S.cast S.alice minterId)
      after = S.runPure S.identityAnswer onStack Stack.resolveTop
  pure (S.tokensOf after, after)

-- Alice controls Agent Phil Coulson ("{T}: Put a +1/+1 counter on each other Hero
-- you control"), a Spider-Punk (Spider Human Hero) and a Goblin Piker, and
-- activates his ability. Returns the Spider-Punk, the Piker and the final state.
--
-- Spider-Punk's riot never fires, S.addPermanent making no entry, so both +1/+1
-- counts start at zero.
coulsonChain :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> m (ObjectId.ObjectId, ObjectId.ObjectId, GameState.GameState)
coulsonChain s registry = do
  coulson <- S.printingOf s registry "Agent Phil Coulson"
  spiderPunk <- S.printingOf s registry "Spider-Punk"
  goblinPiker <- S.printingOf s registry "Goblin Piker"
  let (coulsonId, g1) = S.addPermanent coulson S.alice (Setup.emptyGame S.bothPlayers)
      (punkId, g2) = S.addPermanent spiderPunk S.alice g1
      (pikerId, g3) = S.addPermanent goblinPiker S.alice g2
      used = case Projection.abilitiesOf coulsonId g3 of
        ability : _ -> S.runPure S.identityAnswer g3 (do Activate.activateAbility S.alice coulsonId ability; Stack.resolveTop)
        [] -> g3
  pure (punkId, pikerId, used)

-- alice controls two Goblin Pikers and four Glistener Elves; she casts Goblin
-- War Strike at bob and it resolves. Returns the final state. The two counts are
-- unequal, and neither equals the number of creatures on the board.
goblinWarStrikeChain :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> m GameState.GameState
goblinWarStrikeChain s registry = do
  mountain <- S.printingOf s registry "Mountain"
  goblinPiker <- S.printingOf s registry "Goblin Piker"
  glistenerElf <- S.printingOf s registry "Glistener Elf"
  goblinWarStrike <- S.printingOf s registry "Goblin War Strike"
  let board =
        Foldable.foldl'
          (\gs printing -> snd (S.addPermanent printing S.alice gs))
          (S.landsInPlay mountain 1)
          [goblinPiker, goblinPiker, glistenerElf, glistenerElf, glistenerElf, glistenerElf]
      (strikeId, g1) = S.addHandCard goblinWarStrike S.alice board
      onStack = S.runPure aimAtBob g1 (S.cast S.alice strikeId)
  pure (S.runPure S.identityAnswer onStack Stack.resolveTop)

-- CR 612.1 into the SHIELD a resolving spell installs, CR 614.3's floating
-- carrier: Moonmist ("Transform all Humans. Prevent all combat damage that
-- would be dealt this turn by creatures other than Werewolves and Wolves.").
-- alice casts it, optionally has an Artificial Evolution resolved at the
-- MOONMIST ON THE STACK first, and then it resolves; a hand-built combat batch
-- from bob's three creatures is settled against the shield. Returns the Wolf,
-- the Werewolf, the Piker, the shielded state and the state after the damage.
--
-- The three sources are Russet Wolves (Wolf), Tovolar, Dire Overlord (Human
-- Werewolf) and Goblin Piker (Goblin Warrior). Swapping Werewolf for Goblin
-- moves the Piker out of prevention and the Werewolf into it, so neither an
-- all-prevented nor an all-dealt board can pass either case. Whether Moonmist
-- transforms Tovolar does not matter: both his faces are Werewolves.
--
-- Five lands so the {1} of the Moonmist cannot strand the {U} of the Evolution.
moonmistShieldChain :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> Maybe (Subtype.Subtype, Subtype.Subtype) -> m (ObjectId.ObjectId, ObjectId.ObjectId, ObjectId.ObjectId, GameState.GameState, GameState.GameState)
moonmistShieldChain s registry swap = do
  forest <- S.printingOf s registry "Forest"
  island <- S.printingOf s registry "Island"
  wolfPrinting <- S.printingOf s registry "Russet Wolves"
  werewolfPrinting <- S.printingOf s registry "Tovolar, Dire Overlord"
  pikerPrinting <- S.printingOf s registry "Goblin Piker"
  moonmist <- S.printingOf s registry "Moonmist"
  artificialEvolution <- S.printingOf s registry "Artificial Evolution"
  let base = S.landsFor island S.alice 2 (S.landsInPlay forest 3)
      (wolf, g1) = S.addPermanent wolfPrinting S.bob base
      (werewolf, g2) = S.addPermanent werewolfPrinting S.bob g1
      (piker, g3) = S.addPermanent pikerPrinting S.bob g2
      (moonmistId, g4) = S.addHandCard moonmist S.alice g3
      (evolutionId, g5) = S.addHandCard artificialEvolution S.alice g4
      onStack = S.runPure S.identityAnswer g5 (S.cast S.alice moonmistId)
      spellId = case TurnRegisters.stack (GameState.turn onStack) of
        top : _ -> top
        [] -> ObjectId.MkObjectId 999
      evolved = case swap of
        Nothing -> onStack
        Just (from, to) ->
          S.runPure (evolveAt spellId from to) onStack $ do
            S.cast S.alice evolutionId
            Stack.resolveTop
      shielded = S.runPure S.identityAnswer evolved Stack.resolveTop
      hit src n = DamageEvent.MkDamageEvent src (Recipient.ToPlayer S.alice) n 0 False False False 0 Nothing Nothing mempty False mempty mempty mempty mempty Nothing mempty mempty mempty Nothing Nothing DamageKind.Combat False False False False False False False
      after = S.runPure S.identityAnswer shielded (Damage.applyDamage Settle.none [hit wolf 3, hit werewolf 3, hit piker 2])
  pure (wolf, werewolf, piker, shielded, after)

-- Narrows every target slot to bob, by FILTERING what the engine offered rather
-- than building a recipient of its own -- a hand-built ToPlayer would be dropped
-- by CR 608.2b's re-read at resolution with no error. The Players pool offers
-- both seats, so this is a real choice.
aimAtBob :: Prompt.Prompt r -> r
aimAtBob p = case p of
  Prompt.ChooseTargets _ _ _ sets -> fmap (Set.filter (== Recipient.ToPlayer S.bob) . snd) sets
  _ -> S.identityAnswer p

-- Aims every target slot at `oid` as a creature (Turn to Frog's Pool.Creatures
-- recipient shape); the board holds more than one creature, so the choice has to
-- be answered rather than forced by construction.
aimAtCreature :: ObjectId.ObjectId -> Prompt.Prompt r -> r
aimAtCreature oid p = case p of
  Prompt.ChooseTargets _ _ _ sets -> fmap (const (Set.singleton (Recipient.ToCreature oid))) sets
  _ -> S.identityAnswer p

-- CR 612.2's OTHER half, end to end through the real engine: "a creature type
-- word used as a creature type". Artificial Evolution {U}: "Change the text of
-- target spell or permanent by replacing all instances of one creature type
-- with another. The new creature type can't be Wall." Turn to Frog ("target
-- creature ... becomes a blue Frog with base power and toughness 1/1") is the
-- spell it rewrites on the stack.
artificialEvolutionSpec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
artificialEvolutionSpec s registry = Spec.describe s "ArtificialEvolution" $ do
  -- CR 612.2's limit: a text-changing effect changes only words "used in the
  -- correct way". Synthetic Ursine Rite ("Create a 2/2 green Bear creature
  -- token named Bearer of the Wilds") puts "Bear" inside "Bearer", where it is
  -- not a creature type. Synthetic because no printed card names a token so,
  -- plurals of the subtype aside (Scryfall is:token t:creature, 2026-08-14).
  --
  -- The control first, so the pair cannot pass on a chain that minted nothing.
  Spec.it s "CR 111.4 an unevolved Ursine Rite mints a Bear named Bearer of the Wilds" $ do
    (tokens, after) <- syntheticTokenChain s registry "Synthetic Ursine Rite"
    Spec.assertEqWith s "one token" (Foldable.length tokens) 1
    Foldable.traverse_ (\oid -> Spec.assertEqWith s "named Bearer of the Wilds" (Projection.namesOf oid after) (Set.singleton (CardName.MkCardName (Text.pack "Bearer of the Wilds")))) tokens
    Foldable.traverse_ (\oid -> Spec.assertEqWith s "Creature -- Bear" (Projection.subtypesOf oid after) (Set.singleton (Subtype.Listed ListedSubtype.Bear))) tokens

  -- CR 205.3m's one two-word creature type, which is why the boundary test cannot
  -- be a whitespace tokenizer: Synthetic Temporal Summons ({1}{U} Sorcery, "Create
  -- a 2/2 blue Time Lord creature token") mints CR 111.4's "Time Lord Token", and
  -- the swap has to match both words as one. Synthetic because no printing creates
  -- a Time Lord token at all (Scryfall is:token t:"time lord", 2026-09-06, no hit).
  Spec.it s "CR 111.4 an unevolved Temporal Summons mints a Time Lord Token" $ do
    (tokens, after) <- syntheticTokenChain s registry "Synthetic Temporal Summons"
    Spec.assertEqWith s "one token" (Foldable.length tokens) 1
    Foldable.traverse_ (\oid -> Spec.assertEqWith s "named Time Lord Token" (Projection.namesOf oid after) (Set.singleton (CardName.MkCardName (Text.pack "Time Lord Token")))) tokens
    Foldable.traverse_ (\oid -> Spec.assertEqWith s "Creature -- Time Lord" (Projection.subtypesOf oid after) (Set.singleton (Subtype.Listed ListedSubtype.TimeLord))) tokens

  -- CR 612.2a through a keyword's own word: Into the Flood Maw prints the
  -- gift's creature type ("Gift a tapped Fish"), so an Evolution at the spell
  -- after the promise turns bob's Fish into an Elf. The promise and the payment
  -- were filed under the printed gift (Keyword.paymentKey), so the evolved
  -- spell still finds them.
  --
  -- The control first, so the pair cannot pass on a chain that minted nothing.
  Spec.it s "CR 702.174f an unevolved promised Into the Flood Maw gives bob a tapped Fish Token" $ do
    (tokens, after) <- floodMawChain s registry Nothing
    Spec.assertEqWith s "one token, bob's" (fmap (\x -> Projection.controllerOf x after) tokens) [Just S.bob]
    Foldable.traverse_ (\oid -> Spec.assertEqWith s "Creature -- Fish" (Projection.subtypesOf oid after) (Set.singleton (Subtype.Listed ListedSubtype.Fish))) tokens
    Foldable.traverse_ (\oid -> Spec.assertEqWith s "named Fish Token" (Projection.namesOf oid after) (Set.singleton (CardName.MkCardName (Text.pack "Fish Token")))) tokens
  Spec.it s "CR 612.2a an Evolution swapping Fish for Elf on a promised Into the Flood Maw gives bob a tapped 1/1 blue Elf Token" $ do
    (tokens, after) <- floodMawChain s registry (Just (Subtype.Listed ListedSubtype.Fish, Subtype.Listed ListedSubtype.Elf))
    Spec.assertEqWith s "one token, bob's" (fmap (\x -> Projection.controllerOf x after) tokens) [Just S.bob]
    Foldable.traverse_ (\oid -> Spec.assertEqWith s "Creature -- Elf" (Projection.subtypesOf oid after) (Set.singleton (Subtype.Listed ListedSubtype.Elf))) tokens
    Foldable.traverse_ (\oid -> Spec.assertEqWith s "named Elf Token" (Projection.namesOf oid after) (Set.singleton (CardName.MkCardName (Text.pack "Elf Token")))) tokens
    Foldable.traverse_ (\oid -> Spec.assertEqWith s "tapped" (fmap Object.tapped (Game.lookupObject oid after)) (Just TapState.Tapped)) tokens
    Foldable.traverse_ (\oid -> Spec.assertEqWith s "blue" (Projection.colorsOf oid after) (Set.singleton Color.Blue)) tokens
    Foldable.traverse_ (\oid -> Spec.assertEqWith s "1/1" (Projection.powerOf oid after, Projection.toughnessOf oid after) (Just 1, Just 1)) tokens

  -- The control for
  -- data/scenarios/counterspell/cr-612-2-an-evolved-coulson-counters-the-goblin-and-not-the.json,
  -- and what rules out "the ability never resolved": with no Evolution the printed word stands, so the Spider-Punk --
  -- and only it -- takes the counter.
  Spec.it s "CR 612 an unevolved Coulson counters the Hero and not the Goblin" $ do
    (punkId, pikerId, after) <- coulsonChain s registry
    Spec.assertEqWith s "the Spider-Punk got the counter" (S.counterOf CounterKind.PlusOnePlusOne punkId after) 1
    Spec.assertEqWith s "the Goblin Piker got none" (S.counterOf CounterKind.PlusOnePlusOne pikerId after) 0

  -- CR 612.1 reaches a word held inside a NUMBER the effect computes. Goblin
  -- War Strike deals damage "equal to the number of Goblins you control", so
  -- the changeable word sits inside its damage clause's own Count.
  --
  -- The chain aims the Strike at a player; Parun.PlaneswalkerSpec proves the
  -- planeswalker half.
  --
  -- The control for
  -- data/scenarios/counterspell/cr-612-1-an-evolved-goblin-war-strike-counts-elves-instead.json,
  -- so the pair cannot pass on a chain that never resolved the Strike.
  Spec.it s "CR 120.1 an unevolved Goblin War Strike counts Goblins" $ do
    after <- goblinWarStrikeChain s registry
    Spec.assertEqWith s "bob took 2, one per Goblin alice controls" (S.lifeOf S.bob after) (Just 18)
    Spec.assertEqWith s "the stack emptied" (Foldable.length (TurnRegisters.stack (GameState.turn after))) 0

  -- CR 612.1 reaching a FLOATING replacement effect (CR 614.3): a Moonmist
  -- leaves a shield behind that is asked again at every later damage event (CR
  -- 609.7b), so the swap has to land before the shield is built.
  --
  -- The control first, so the pair cannot pass on a chain whose Moonmist never
  -- resolved.
  Spec.it s "CR 615.1 an unevolved Moonmist spares the Werewolf and the Wolf" $ do
    (wolf, werewolf, _, shielded, after) <- moonmistShieldChain s registry Nothing
    Spec.assertEqWith s "the Wolf's and the Werewolf's 3s landed and the Piker's 2 did not" (fmap DamageEvent.source (S.damageEventsOf after)) [wolf, werewolf]
    Spec.assertEqWith s "so alice is on 14" (S.lifeOf S.alice after) (Just 14)
    Spec.assertEqWith s "supporting: the Moonmist left one floating shield" (Foldable.length (StoredEffects.replacements (GameState.stored shielded))) 1
    Spec.assertEqWith s "supporting: alice started on 20" (S.lifeOf S.alice shielded) (Just 20)

  -- And the point: with Werewolf replaced by Goblin, the shield the SAME spell
  -- installs stops the Werewolf's damage and lets the Goblin's through. The
  -- Piker and the Werewolf trade places and the untouched Wolf keeps its
  -- exemption, so a shield built from the printed text produces the control's
  -- board -- both a different event list and a different life total.
  Spec.it s "CR 612.1 an evolved Moonmist's shield spares Goblins instead, so the Werewolf's damage is the prevented one" $ do
    (wolf, _, piker, shielded, after) <- moonmistShieldChain s registry (Just (Subtype.Listed ListedSubtype.Werewolf, Subtype.Listed ListedSubtype.Goblin))
    Spec.assertEqWith s "the Wolf's 3 and the Piker's 2 landed and the Werewolf's 3 did not" (fmap DamageEvent.source (S.damageEventsOf after)) [wolf, piker]
    Spec.assertEqWith s "so alice is on 15" (S.lifeOf S.alice after) (Just 15)
    Spec.assertEqWith s "supporting: the Moonmist left one floating shield" (Foldable.length (StoredEffects.replacements (GameState.stored shielded))) 1
    Spec.assertEqWith s "supporting: alice started on 20" (S.lifeOf S.alice shielded) (Just 20)

-- CR 612.1 reaching a word inside a COUNTER KIND. CR 122.1b's keyword counter
-- carries a keyword, and "hexproof from [quality]" (CR 702.11d) is the one
-- variant rule 122.1b's enumeration admits that also holds a word CR 612.2 can
-- swap: landwalk and protection are not on that enumeration and are not variants
-- of anything on it, so the islandwalk counter #1840's body drafted could not
-- exist.
counterKindWard :: Subtype.Subtype -> CounterKind.CounterKind Keyword.Keyword
counterKindWard subtype = CounterKind.Keyword (Keyword.Hexproof (Just (Filter.Type.HasSubtype subtype)))

-- May bob's Tarfire target `oid`? 'Nothing' when the card declares no target
-- slot at all, so a False below is never a spell that could target nothing.
--
-- Tarfire (Kindred Instant -- Goblin, "Tarfire deals 2 damage to any target")
-- because CR 702.11d stops "[quality] spells your opponents control": telling
-- hexproof from Goblins from hexproof from Zombies needs a spell that is one
-- and not the other. bob casts it, so "your opponents control" is satisfied
-- against alice's creature rather than being the reason for a negative.
tarfireReaches :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> ObjectId.ObjectId -> GameState.GameState -> m (Maybe Bool)
tarfireReaches s registry oid gs = do
  tarfire <- S.printingOf s registry "Tarfire"
  pure $ case S.spellTargetSlot tarfire of
    Nothing -> Nothing
    Just theSlot ->
      let (spellId, onStack) = S.spellOnStack tarfire S.bob gs
       in Just (Set.member (Recipient.ToCreature oid) (Target.legalRecipients StackObjectKind.Spell (Just S.bob) spellId theSlot onStack))

-- Filters every offered target set down to `oid`, whatever recipient tag the
-- pool offered it under -- never a hand-built recipient, which CR 608.2b's
-- re-read at resolution would drop with no error.
aimAtObject :: ObjectId.ObjectId -> Prompt.Prompt r -> r
aimAtObject oid p = case p of
  Prompt.ChooseTargets _ _ _ sets -> fmap (Set.filter ((==) (Just oid) . Recipient.objectOf) . snd) sets
  _ -> S.identityAnswer p

-- Synthetic Warded Homecoming {2}{W} Sorcery: "Return target creature card from
-- your graveyard to the battlefield. It enters with a hexproof from Zombies
-- counter on it." SYNTHETIC because no printing puts a counter naming a
-- swappable word on an entering permanent (Scryfall, 2026-09-08).
--
-- Synthetic Twinward Homecoming adds a second rider, TWO hexproof from
-- Skeletons counters. THE COUNTS ARE UNEQUAL, so a merged tally of three is
-- neither printed count, whichever row survived. A text change to a rider
-- (Projection's rewriteEntryRiders) is
-- data/scenarios/counterspell/cr-612-1-hacked-*;
-- Parun.EntryReplacementSpec's Synthetic Warding Beacon is the same case over
-- rewriteWithCounters.
homecomingChain :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> String -> m (Maybe ObjectId.ObjectId, GameState.GameState)
homecomingChain s registry cardName = do
  plains <- S.printingOf s registry "Plains"
  piker <- S.printingOf s registry "Goblin Piker"
  homecoming <- S.printingOf s registry cardName
  let g1 = S.landsInPlay plains 3
      (pikerCardId, g2) = S.addGraveyardCard piker S.alice g1
      (homecomingId, g3) = S.addHandCard homecoming S.alice g2
      onStack = S.runPure (aimAtObject pikerCardId) g3 (S.cast S.alice homecomingId)
      after = S.runPure S.identityAnswer onStack Stack.resolveTop
  pure (PreventionSpec.newestNamed (S.printingName piker) after, after)

-- Synthetic Warding Sigil {W} Instant, whole text: "Put a hexproof from Zombies
-- counter on target creature." Effect.PutCounters' kind. Synthetic for Warded
-- Homecoming's reason and by the same queries.
wardingSigilChain :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> m (ObjectId.ObjectId, GameState.GameState)
wardingSigilChain s registry = do
  plains <- S.printingOf s registry "Plains"
  piker <- S.printingOf s registry "Goblin Piker"
  sigil <- S.printingOf s registry "Synthetic Warding Sigil"
  let g1 = S.landsInPlay plains 1
      (pikerId, g2) = S.addPermanent piker S.alice g1
      (sigilId, g3) = S.addHandCard sigil S.alice g2
      onStack = S.runPure (aimAtCreature pikerId) g3 (S.cast S.alice sigilId)
  pure (pikerId, S.runPure S.identityAnswer onStack Stack.resolveTop)

-- Synthetic Erode the Warding {U} Instant: "Remove a hexproof from Zombies
-- counter from target creature." Effect.RemoveCounters' kind. Synthetic for
-- Warded Homecoming's reason.
--
-- The Piker already bears a hexproof from GOBLINS counter, a kind the spell does
-- not name.
erodeTheWardingChain :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> m (ObjectId.ObjectId, GameState.GameState)
erodeTheWardingChain s registry = do
  island <- S.printingOf s registry "Island"
  piker <- S.printingOf s registry "Goblin Piker"
  erode <- S.printingOf s registry "Synthetic Erode the Warding"
  let (pikerId, g1) = S.addPermanent piker S.alice (S.landsInPlay island 1)
      g2 = S.addCounter (counterKindWard (Subtype.Listed ListedSubtype.Goblin)) 1 pikerId g1
      (erodeId, g3) = S.addHandCard erode S.alice g2
      onStack = S.runPure (aimAtCreature pikerId) g3 (S.cast S.alice erodeId)
  pure (pikerId, S.runPure S.identityAnswer onStack Stack.resolveTop)

-- The three opcodes that name a COUNTER KIND, with their printed words standing;
-- data/scenarios/counterspell/cr-612-1-hacked-* change those words (CR 612.1).
-- Every case reads the kind at GAMEPLAY level first -- whether bob's Goblin
-- Tarfire may target the creature (CR 702.11d) -- and only then off the counter
-- map, so a proxy cannot absorb a mutation ahead of the behaviour.
counterKindTextChangeSpec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
counterKindTextChangeSpec s registry = Spec.describe s "CounterKindTextChange" $ do
  -- The control: unhacked, the rider keeps its printed Zombies, which is no
  -- protection at all from a Goblin spell.
  Spec.it s "CR 122.6 unhacked, the returned creature enters with the printed hexproof from Zombies counter" $ do
    (entered, after) <- homecomingChain s registry "Synthetic Warded Homecoming"
    case entered of
      Nothing -> Spec.assertFailure s "the Goblin Piker did not return to the battlefield"
      Just pikerId -> do
        reaches <- tarfireReaches s registry pikerId after
        Spec.assertEqWith s "CR 702.11d bob's Goblin Tarfire may target it" reaches (Just True)
        Spec.assertEqWith s "one hexproof from Zombies counter" (S.counterOf (counterKindWard (Subtype.Listed ListedSubtype.Zombie)) pikerId after) 1
        Spec.assertEqWith s "and no hexproof from Goblins counter" (S.counterOf (counterKindWard (Subtype.Listed ListedSubtype.Goblin)) pikerId after) 0
  -- The control: unhacked, the two qualities stay two kinds at their printed
  -- counts, so a merge is the swap's doing and not the card's.
  Spec.it s "CR 122.6 unhacked, the two riders stay two kinds at one and two" $ do
    (entered, after) <- homecomingChain s registry "Synthetic Twinward Homecoming"
    case entered of
      Nothing -> Spec.assertFailure s "the Goblin Piker did not return to the battlefield"
      Just pikerId -> do
        Spec.assertEqWith s "one hexproof from Zombies counter" (S.counterOf (counterKindWard (Subtype.Listed ListedSubtype.Zombie)) pikerId after) 1
        Spec.assertEqWith s "two hexproof from Skeletons counters" (S.counterOf (counterKindWard (Subtype.Listed ListedSubtype.Skeleton)) pikerId after) 2
  Spec.it s "CR 122.1b unhacked, PutCounters puts the printed hexproof from Zombies counter on" $ do
    (pikerId, after) <- wardingSigilChain s registry
    reaches <- tarfireReaches s registry pikerId after
    Spec.assertEqWith s "CR 702.11d bob's Goblin Tarfire may target it" reaches (Just True)
    Spec.assertEqWith s "one hexproof from Zombies counter" (S.counterOf (counterKindWard (Subtype.Listed ListedSubtype.Zombie)) pikerId after) 1
    Spec.assertEqWith s "and no hexproof from Goblins counter" (S.counterOf (counterKindWard (Subtype.Listed ListedSubtype.Goblin)) pikerId after) 0
  Spec.it s "CR 122.1b unhacked, RemoveCounters names a kind the creature does not have and takes nothing" $ do
    (pikerId, after) <- erodeTheWardingChain s registry
    reaches <- tarfireReaches s registry pikerId after
    Spec.assertEqWith s "CR 702.11d bob's Goblin Tarfire still may NOT target it" reaches (Just False)
    Spec.assertEqWith s "the hexproof from Goblins counter is still there" (S.counterOf (counterKindWard (Subtype.Listed ListedSubtype.Goblin)) pikerId after) 1

-- THE PROVING TEST for CR 202.3a's 0 on an ability on the stack (an object, CR
-- 109.1). Synthetic Weigh the Trigger ({1}{U} Instant, "Counter target
-- activated or triggered ability with mana value 2 or less") is Stifle with a
-- bound. Synthetic because no printing bounds the mana value of an ability on
-- the stack (Scryfall o:/abilit.*mana value/, 2026-09-06).
--
-- Aether Flash costs {2}{R}{R}: an implementation reading the SOURCE
-- permanent's mana value answers 4 and refuses the target, and one reading no
-- mana value at all refuses it too. The Piker survives because rule 701.6a
-- stops Aether Flash's 2 damage.
weighTheTriggerSpec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
weighTheTriggerSpec s registry = Spec.describe s "Synthetic Weigh the Trigger" $ do
  Spec.it s "CR 202.3a a triggered ability has mana value 0, so 'mana value 2 or less' counters it" $ do
    mountain <- S.printingOf s registry "Mountain"
    island <- S.printingOf s registry "Island"
    aetherFlash <- S.printingOf s registry "Aether Flash"
    piker <- S.printingOf s registry "Goblin Piker"
    weigh <- S.printingOf s registry "Synthetic Weigh the Trigger"
    let (flashId, withFlash) = S.addPermanent aetherFlash S.alice (Setup.emptyGame S.bothPlayers)
        withMountains = Foldable.foldl' (\g _ -> snd (S.addPermanent mountain S.alice g)) withFlash [1 .. (2 :: Int)]
        withIslands = Foldable.foldl' (\g _ -> snd (S.addPermanent island S.bob g)) withMountains [1 .. (2 :: Int)]
        (weighId, withWeigh) = S.addHandCard weigh S.bob withIslands
        (pikerId, gs) = S.addHandCard piker S.alice withWeigh
        cast = S.runPure S.identityAnswer gs (S.cast S.alice pikerId)
        -- The Piker resolves and enters; CR 603.3 then puts Aether Flash's
        -- trigger on the stack the next time a player would receive priority.
        entered = S.runPure S.identityAnswer cast Stack.resolveTop
        placed = S.runPure S.identityAnswer entered Engine.settleForPriority
        weighed = S.runPure S.identityAnswer placed (S.cast S.bob weighId)
        countered = S.runPure S.identityAnswer weighed Stack.resolveTop
        after = S.runPure S.identityAnswer countered Engine.settleForPriority
    Spec.assertEqWith s "the trigger is the only thing on the stack before the Weigh" (Foldable.length (TurnRegisters.stack (GameState.turn placed))) 1
    Spec.assertEqWith s "the Piker survived: the trigger never resolved (CR 701.6a)" (S.countOnBattlefieldByName (CardName.MkCardName $ Text.pack "Goblin Piker") S.alice after) 1
    Spec.assertEqWith s "no damage was ever dealt" (fmap DamageEvent.amount (Maybe.mapMaybe Event.damageOf (S.eventsOf after))) []
    -- The number itself, pinned against the two wrong answers: Nothing, and the
    -- source permanent's 4.
    case filter (\x -> Game.isAbility x placed) (TurnRegisters.stack (GameState.turn placed)) of
      [abilityId] -> do
        Spec.assertEqWith s "CR 202.3a: the ability on the stack has mana value 0" (PC.manaValue (Projection.project abilityId placed)) (Just 0)
        Spec.assertEqWith s "and not its source's, which Aether Flash's {2}{R}{R} makes 4" (PC.manaValue (Projection.project flashId placed)) (Just 4)
      _ -> Spec.assertFailure s "expected exactly one ability on the stack"
    -- Supporting: the Weigh really was cast and really did counter, CR 608.2n's
    -- cease for the ability and CR 701.6a's graveyard for the spell that did it.
    Spec.assertEqWith s "the Weigh went on the stack over the trigger" (Foldable.length (TurnRegisters.stack (GameState.turn weighed))) 2
    Spec.assertEqWith s "and the stack is empty afterwards" (TurnRegisters.stack (GameState.turn after)) []
    Spec.assertEqWith s "alice's graveyard is empty: the trigger ceased rather than moving" (Foldable.length (Game.zoneMembers Zone.Graveyard S.alice after)) 0
    Spec.assertEqWith s "bob's holds the spent Weigh alone" (Foldable.length (Game.zoneMembers Zone.Graveyard S.bob after)) 1
    Spec.assertBool s (Set.member flashId (GameState.battlefield after)) "and Aether Flash itself is untouched"
  -- The negative, and what it does NOT prove: the same Aether Flash sitting on
  -- the stack as a SPELL is no target for the Weigh, but CR 113.9 is what
  -- refuses it -- Pool.Abilities and Pool.Spells are disjoint (Parun.TargetSpec)
  -- -- rather than the mana value, which at 4 would fail the bound as well. It
  -- is a fence against the pool widening, not evidence about the filter.
  Spec.it s "CR 113.9 a spell of mana value 4 on the stack is no target for it" $ do
    mountain <- S.printingOf s registry "Mountain"
    island <- S.printingOf s registry "Island"
    aetherFlash <- S.printingOf s registry "Aether Flash"
    weigh <- S.printingOf s registry "Synthetic Weigh the Trigger"
    let withMountains = Foldable.foldl' (\g _ -> snd (S.addPermanent mountain S.alice g)) (Setup.emptyGame S.bothPlayers) [1 .. (4 :: Int)]
        withIslands = Foldable.foldl' (\g _ -> snd (S.addPermanent island S.bob g)) withMountains [1 .. (2 :: Int)]
        (weighId, withWeigh) = S.addHandCard weigh S.bob withIslands
        (flashId, gs) = S.addHandCard aetherFlash S.alice withWeigh
        onStack = S.runPure S.identityAnswer gs (S.cast S.alice flashId)
        attempted = S.runPure S.identityAnswer onStack (S.cast S.bob weighId)
    Spec.assertEqWith s "the Aether Flash spell is on the stack" (fmap (\x -> Game.isAbility x onStack) (TurnRegisters.stack (GameState.turn onStack))) [False]
    -- The spell object, not the hand card `flashId` names: CR 601.2a moves the
    -- card to the stack, which is a new object.
    Spec.assertEqWith s "CR 202.3: its mana value is 4, over the bound in any case" (fmap (\oid -> PC.manaValue (Projection.project oid onStack)) (TurnRegisters.stack (GameState.turn onStack))) [Just 4]
    Spec.assertEqWith s "the Weigh could not be cast: the stack is unchanged" (TurnRegisters.stack (GameState.turn attempted)) (TurnRegisters.stack (GameState.turn onStack))
    Spec.assertEqWith s "and it is still in bob's hand" (S.handSize S.bob attempted) 1

fizzleSpec :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> n ()
fizzleSpec s registry = Spec.describe s "Fizzle" $ do
  -- CR 608.2b is about TARGETS, so a reserved slot (Binding.triggerSource) is
  -- vacuously legal, but that must not rescue a fizzle whose one real target IS
  -- illegal (Resolve.fizzles). The targetless Draw is the only way to observe
  -- the fizzle: Destroy no-ops on an illegal slot either way.
  Spec.it s "CR 608.2b the reserved trigger-source slot does not rescue a fizzle: the targetless Draw after the ability's only real target dies does not run" $ do
    piker <- S.printingOf s registry "Goblin Piker"
    forest <- S.printingOf s registry "Forest"
    let base0 = Setup.emptyGame S.bothPlayers
        (source, base1) = S.addPermanent piker S.alice base0
        (victim, base2) = S.addPermanent piker S.bob base1
        (_, base3) = S.addLibraryCard forest S.alice base2
        handBefore = S.handSize S.alice base3
        targetSlot = SlotName.MkSlotName (Text.pack "target")
        slots = Map.singleton targetSlot (TargetSlot.required Pool.Creatures Nothing)
        (abilId, base4) = S.spellOnStack piker S.alice base3
        -- Mirrors Engine.placeOne's own construction: a real chosen
        -- target under `targetSlot`, plus the reserved self slot every
        -- placed trigger carries (Binding.setTriggerSource).
        bindings =
          Binding.setTriggerSource
            source
            (Binding.fromChoices (Map.singleton targetSlot (Set.singleton (Recipient.ToCreature victim))) Nothing Seq.empty)
        withBindings = base4 {GameState.objects = Map.adjust (\o -> o {Object.bindings = bindings}) abilId (GameState.objects base4)}
        -- Kill the sole real target before resolution: CR 608.2b makes it
        -- illegal (it's no longer a legal CreatureTarget), while the
        -- reserved slot -- never targeted -- stays vacuously legal.
        gone = S.runPure S.identityAnswer withBindings (Event.changeZone Settle.none victim Zone.Graveyard)
        mode = Mode.MkMode (Seq.singleton (Mint.mandatory (Seq.fromList [Effect.Destroy (Destroy.MkDestroy (ObjectRef.InSlot targetSlot) Regenerability.Regenerable Nothing Nothing Nothing), Effect.Draw (Draw.MkDraw (PlayerRef.Relative PlayerRelation.You) (Quantity.Literal 1) Nothing Nothing Nothing Nothing False)]))) slots
        run = Resolve.resolveModes abilId source [(ModeInstance.MkModeInstance 0 (ModeIndex.MkModeIndex 0) 0 False, mode)]
        after = snd (Engine.runGamePure S.identityAnswer gone run)
    Spec.assertEqWith s "the targetless Draw did not run: the ability fizzled" (S.handSize S.alice after) handBefore

indestructibleSpec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
indestructibleSpec s registry = Spec.describe s "Indestructible" $ do
  Spec.it s "CR 704.5f indestructible does NOT save a creature with toughness <= 0" $ do
    darksteelMyr <- S.printingOf s registry "Darksteel Myr"
    let (myrId, gs) = S.addPermanent darksteelMyr S.bob (Setup.emptyGame S.bothPlayers)
        -- A real -1/-1 counter drops Myr (0/1) to 0/0 (CR 122.1a); 704.5f is a
        -- put-into-graveyard, not a destroy, so indestructible does not apply
        -- (Myr's own reminder text).
        zeroed = S.addCounter CounterKind.MinusOneMinusOne 1 myrId gs
        after = S.settleSba zeroed
    Spec.assertEqWith s "Myr left the battlefield" (S.creaturesInPlay S.bob after) 0
    Spec.assertEqWith s "Myr in the graveyard" (Foldable.length (Game.zoneMembers Zone.Graveyard S.bob after)) 1
  Spec.it s "CR 704.5f regeneration does NOT save a creature with toughness <= 0" $ do
    piker <- S.printingOf s registry "Goblin Piker"
    let (victim, gs) = S.addPermanent piker S.bob (Setup.emptyGame S.bothPlayers) -- 2/1
    -- A real -1/-1 counter drops the toughness to 0 (CR 122.1a); 704.5f is a
    -- put-into-graveyard, not a destruction, so a regeneration shield cannot
    -- save it.
        zeroed = S.addCounter CounterKind.MinusOneMinusOne 1 victim gs
        shielded = S.addRegenShield victim zeroed
        after = S.settleSba shielded
    Spec.assertEqWith s "died despite the shield (704.5f is not a destruction)" (S.creaturesInPlay S.bob after) 0

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
spec s registry = Spec.describe s "Parun.Engine.Resolve" $ do
  fizzleSpec s registry
  indestructibleSpec s registry
  standstillSpec s registry
  magicalHackTimingSpec s registry
  magicalHackDurationSpec s registry
  artificialEvolutionSpec s registry
  textSwapLegalitySpec s registry
  counterKindTextChangeSpec s registry
  weighTheTriggerSpec s registry
