{-# LANGUAGE GADTs #-}
{-# LANGUAGE RankNTypes #-}
{-# LANGUAGE Safe #-}
{-# OPTIONS_GHC -O0 #-}

-- Covers Parun.Engine.Commander (CR 903.3's designation, CR 903.6's starting
-- zone, CR 903.8's permission and tax, CR 903.9a's state-based action, CR
-- 903.9b's command-zone replacement), Parun.Engine.Commander.Designation (CR
-- 903.3's choice of commanders), the two-commander designations of CR
-- 702.124h, CR 702.124i, CR 702.124k and CR 702.124m, the Zone.Command arm of
-- Parun.Engine.Cast.permittedFrom, and the CR 903.8 increase
-- Parun.Engine.Cost.spellAdjustments folds into CR 601.2f. Also the commander
-- half of Parun.Engine.Setup's subgame pair (CR 730.2c, CR 730.5c) and of its
-- restart (CR 728.5a), here because this is the file that builds a designated
-- commander.
--
-- Shimatsu the Bloodcloaked is the commander of most groups because it KILLS
-- ITSELF: sacrificing nothing leaves a 0/0, which CR 704.5f buries, so the
-- whole CR 903 cycle runs on one card with no removal spell and one colour of
-- mana. It costs {3}{R}, so the tax reads directly in the mana spent: four,
-- six, eight.
--
-- Two of the pairing groups' cards read the designation back in play, not only
-- in the command zone: Raised by Giants (CR 702.124k) and Rose Noble (CR
-- 702.124m).
module Parun.CommanderSpec where

import qualified Control.Monad as Monad
import qualified Data.Foldable as Foldable
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified GHC.Stack as Stack
import qualified Numeric.Natural as Natural
import qualified Parun.Engine.Action as Action
import qualified Parun.Engine.Combat as Combat
import qualified Parun.Engine.Commander as Commander
import qualified Parun.Engine.Damage as Damage
import qualified Parun.Engine.Departure as Departure
import qualified Parun.Engine.Engine as Engine
import qualified Parun.Engine.Event.Core as Event
import qualified Parun.Engine.Event.Damage as Event
import qualified Parun.Engine.Game as Game
import qualified Parun.Engine.Setup as Setup
import qualified Parun.Registry as Registry
import qualified Parun.Spec as Spec
import qualified Parun.Support as S
import qualified Parun.Types.Action as A
import qualified Parun.Types.CombatStep as CombatStep
import qualified Parun.Types.CounterKind as CounterKind
import qualified Parun.Types.DamageKind as DamageKind
import qualified Parun.Types.Deck as Deck
import qualified Parun.Types.Departure as Departure.Type
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.Object as Object
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.Phase as Phase
import qualified Parun.Types.Player as Player
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.Printing as Printing
import qualified Parun.Types.Prompt as Prompt
import qualified Parun.Types.Recipient as Recipient
import qualified Parun.Types.Settle as Settle
import qualified Parun.Types.Source as Source
import qualified Parun.Types.Status as Status
import qualified Parun.Types.TurnRegisters as TurnRegisters
import qualified Parun.Types.Zone as Zone

-- Alice's board: `lands` Mountains, and Shimatsu designated as her commander and
-- so started in the command zone (CR 903.6). Built through Setup.createDeck, the
-- real path, rather than by placing the object directly -- the designation and the
-- zone are what this file is about.
commanderBoard :: Printing.Printing -> Printing.Printing -> Int -> GameState.GameState
commanderBoard mountain shimatsu lands =
  let deck = Deck.MkDeck {Deck.cards = Map.empty, Deck.commander = Map.singleton shimatsu 1, Deck.vanguard = Nothing, Deck.dungeons = Set.empty, Deck.sideboard = Map.empty, Deck.conspiracies = Map.empty, Deck.sideDecks = Map.empty, Deck.stickerSheets = Seq.empty, Deck.draftNotes = Map.empty, Deck.exiledBeforeGame = Map.empty, Deck.banked = Map.empty}
      -- A precombat main phase with alice holding priority and an empty stack,
      -- which is Support.handOne's shape. CR 302.1 -- a creature card is cast
      -- "during a main phase of their turn when the stack is empty" -- is a
      -- precondition of the whole file rather than anything rule 903 says: rule
      -- 903.8 changes the ZONE a commander may be cast from, never the timing.
      board =
        (S.landsInPlay mountain lands)
          { GameState.turn =
              (GameState.turn (S.landsInPlay mountain lands))
                { TurnRegisters.phase = Phase.PrecombatMain,
                  TurnRegisters.activePlayer = S.alice,
                  TurnRegisters.priority = Just S.alice
                }
          }
   in S.runPure S.identityAnswer board (Setup.createDeck S.alice deck)

-- What is in the command zone, in id order -- one object on most boards here,
-- two where a second player is designated one.
inCommandZone :: GameState.GameState -> [ObjectId.ObjectId]
inCommandZone = Set.toAscList . GameState.command

-- CR 903.8's tally, one entry per commander alice has cast from the command
-- zone, in printing-id order (CR 702.124d keys it per commander). Empty until
-- she casts one, since an absent key reads as zero.
commanderCastsOf :: GameState.GameState -> [Integer]
commanderCastsOf gs = foldMap (fmap toInteger . Map.elems . Player.commanderCasts) (Map.lookup S.alice (GameState.players gs))

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
spec s registry = Spec.describe s "Parun.Engine.Commander" $ do
  designationSpec s registry
  castSpec s registry
  taxPerCardSpec s registry
  commanderDamageSpec s registry
  subgameSpec s registry
  restartSpec s registry
  ninjutsuSpec s registry

designationSpec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
designationSpec s registry = Spec.describe s "Designation" $ do
  -- CR 903.6: "at the start of the game, each player puts their commander from
  -- their deck face up into the command zone", and CR 903.3's designation is
  -- recorded on the player because it "is an attribute of the card itself" that
  -- "the card retains even when it changes zones".
  Spec.it s "CR 903.3/903.6 the commander starts in the command zone, designated" $ do
    mountain <- S.printingOf s registry "Mountain"
    shimatsu <- S.printingOf s registry "Shimatsu the Bloodcloaked"
    let gs = commanderBoard mountain shimatsu 4
    Spec.assertEqWith s "one card in the command zone" (Foldable.length (inCommandZone gs)) 1
    Spec.assertEqWith s "alice is designated it" (fmap (commanderPrintingsOf gs) (Map.lookup S.alice (GameState.players gs))) (Just [shimatsu])
    Spec.assertEqWith s "and it is her commander" (fmap (\oid -> Commander.isCommander oid gs) (inCommandZone gs)) [True]
    Spec.assertEqWith s "having cast it no times yet" (commanderCastsOf gs) []
  -- The falsifier for a commander smuggled into the library: CR 903.6 puts it in
  -- the command zone and shuffles "the REMAINING cards of their deck" into the
  -- library, so the commander is in exactly one of the two.
  Spec.it s "CR 903.6 the commander is not also in the library" $ do
    mountain <- S.printingOf s registry "Mountain"
    shimatsu <- S.printingOf s registry "Shimatsu the Bloodcloaked"
    let gs = commanderBoard mountain shimatsu 4
    Spec.assertEqWith s "alice's library is empty" (Foldable.length (Game.zoneMembers Zone.Library S.alice gs)) 0
  -- CR 903.5 counts the deck "including its commander", so a deck whose only card
  -- IS the commander is one card, not zero.
  Spec.it s "CR 903.5 the commander counts toward the deck's size" $ do
    shimatsu <- S.printingOf s registry "Shimatsu the Bloodcloaked"
    let deck = Deck.MkDeck {Deck.cards = Map.empty, Deck.commander = Map.singleton shimatsu 1, Deck.vanguard = Nothing, Deck.dungeons = Set.empty, Deck.sideboard = Map.empty, Deck.conspiracies = Map.empty, Deck.sideDecks = Map.empty, Deck.stickerSheets = Seq.empty, Deck.draftNotes = Map.empty, Deck.exiledBeforeGame = Map.empty, Deck.banked = Map.empty}
    Spec.assertEqWith s "one card" (Setup.deckSize deck) 1
    Spec.assertEqWith s "and none without a commander" (Setup.deckSize (Deck.fromCards Map.empty)) 0
  -- The same two limbs on a PRINTED REPLACEMENT ROW, gathered by row, so that
  -- one stating the command zone is not dropped with its object's others; see
  -- #2904. data/scenarios/zone-replacement has the other zones; this one is
  -- here because a commander is what puts a card in the command zone.
  --
  -- Synthetic Archival Warden: "If a creature you own would be put into a
  -- graveyard from anywhere, put it on the bottom of your library instead. This
  -- ability functions only in the command zone." SYNTHETIC because no printing
  -- states this zone on a REPLACEMENT row but Nexus of Fate, an instant that
  -- can never be there; Scryfall's "o:'in the command zone' (t:creature or
  -- t:planeswalker)", 2026-09-01, returns only triggers and a cost reduction.
  --
  -- TWO boards, each carrying ONE row against The Walls of Ba Sing Se in the
  -- other seat, and alice's Goblin Piker dies on both. Anafenza, the Foremost
  -- is the control, her row stating no zone: an engine that dropped rule
  -- 113.6p's gate rather than splitting the zone would exile that Piker. Both
  -- rows on ONE board would not show it: CR 616.1 lets the Warden's apply
  -- first, and its redirect changes the destination the other waits for (CR
  -- 614.6).
  Spec.it s "CR 113.6b a commander's replacement row that states the command zone functions from there" $ do
    mountain <- S.printingOf s registry "Mountain"
    warden <- S.printingOf s registry "Synthetic Archival Warden"
    anafenza <- S.printingOf s registry "Anafenza, the Foremost"
    walls <- S.printingOf s registry "The Walls of Ba Sing Se"
    piker <- S.printingOf s registry "Goblin Piker"
    let deckFor c = Deck.MkDeck {Deck.cards = Map.empty, Deck.commander = Map.singleton c 1, Deck.vanguard = Nothing, Deck.dungeons = Set.empty, Deck.sideboard = Map.empty, Deck.conspiracies = Map.empty, Deck.sideDecks = Map.empty, Deck.stickerSheets = Seq.empty, Deck.draftNotes = Map.empty, Deck.exiledBeforeGame = Map.empty, Deck.banked = Map.empty}
        stating = S.runPure S.identityAnswer (commanderBoard mountain warden 0) (Setup.createDeck S.bob (deckFor walls))
        unstated = S.runPure S.identityAnswer (commanderBoard mountain walls 0) (Setup.createDeck S.bob (deckFor anafenza))
        binned base =
          let (pikerId, board) = S.addPermanent piker S.alice base
           in S.runPure S.identityAnswer board (Event.changeZone Settle.none pikerId Zone.Graveyard)
    Spec.assertEqWith s "CR 113.6b the Warden's row states this zone and functions from it, so alice's creature is in her library" (Foldable.length (Game.zoneMembers Zone.Library S.alice (binned stating))) 1
    Spec.assertEqWith s "and the graveyard the move aimed at is empty" (Foldable.length (Game.zoneMembers Zone.Graveyard S.alice (binned stating))) 0
    Spec.assertEqWith s "CR 113.6p is still the other limb: bob's Anafenza states no zone, so alice's creature reaches her graveyard" (Foldable.length (Game.zoneMembers Zone.Graveyard S.alice (binned unstated))) 1
    Spec.assertEqWith s "and nothing was exiled" (Foldable.length (Game.zoneMembers Zone.Exile S.alice (binned unstated))) 0
    Spec.assertEqWith s "setup: a commander in each command zone on both boards, and an empty library for the redirect to fill" (fmap (Foldable.length . inCommandZone) [stating, unstated], Foldable.length (Game.zoneMembers Zone.Library S.alice stating)) ([2, 2], 0)

castSpec :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> n ()
castSpec s registry = Spec.describe s "Cast" $ do
  -- The falsifier for a command zone that became castable for everything: an
  -- object in the command zone that is not a commander is not castable from there.
  Spec.it s "CR 903.8 a non-commander in the command zone is not castable" $ do
    mountain <- S.printingOf s registry "Mountain"
    shimatsu <- S.printingOf s registry "Shimatsu the Bloodcloaked"
    let gs = commanderBoard mountain shimatsu 4
        -- Strip the designation, leaving the same object in the same zone.
        undesignated = gs {GameState.players = Map.adjust (\p -> p {Player.commander = Set.empty}) S.alice (GameState.players gs)}
    case inCommandZone gs of
      [oid] -> Spec.assertEqWith s "not castable once it is nobody's commander" (S.castable S.alice oid undesignated) False
      _ -> Spec.assertBool s False "expected one commander"

-- CR 903.8: "each previous time the player casting it has cast IT". alice and
-- bob each command a Jedit Ojanen; she has cast hers once, and then comes to own
-- bob's (as Bronze Tablet would, CR 407.3). Casting his from the command zone
-- costs her nothing extra, and hers still costs {2}.
taxPerCardSpec :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> n ()
taxPerCardSpec s registry = Spec.describe s "Tax" $ do
  Spec.it s "CR 903.8 another deck's copy of the commander is not taxed by her own casts" $ do
    jedit <- S.printingOf s registry "Jedit Ojanen"
    let board = designating [(S.alice, jedit), (S.bob, jedit)] (Setup.emptyGame S.bothPlayers)
        ownedBy pid = Foldable.find (\oid -> fmap Object.owner (Game.lookupObject oid board) == Just pid) (inCommandZone board)
    case (ownedBy S.alice, ownedBy S.bob) of
      (Just hers, Just his) -> do
        let after = Game.setOwner his S.alice (Commander.recordCast S.alice hers board)
        Spec.assertEqWith s "CR 903.8 bob's Jedit, hers now, is untaxed" (Commander.taxedCasts S.alice his after) 0
        Spec.assertEqWith s "and her own is still taxed once" (Commander.taxedCasts S.alice hers after) 1
      _ -> Spec.assertFailure s "expected a Jedit in each command zone"

-- CR 702.49d's pool: Yuriko, the Tiger's Shadow, with Ninja of the Deep Hours,
-- whose ninjutsu is CR 702.49a's plain one, as the paired control.
--
-- Every board: alice attacks bob with two unblocked Goblin Pikers, and two
-- Islands and two Swamps pay either ninjutsu twice over. So once one has
-- resolved, a second unblocked attacker and the mana for a second activation
-- are still there, and only the zone the ninja is in can withhold it.
ninjutsuAttack :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> m GameState.GameState
ninjutsuAttack s registry = do
  piker <- S.printingOf s registry "Goblin Piker"
  island <- S.printingOf s registry "Island"
  swamp <- S.printingOf s registry "Swamp"
  let (g0, _, _) = S.combatBoardOf [piker, piker] []
      lands = [island, island, swamp, swamp]
  pure (Foldable.foldl' (\g land -> snd (S.addPermanent land S.alice g)) g0 lands)

-- The attack declared, bob declaring no blockers (he has no creatures), and
-- alice holding priority in the declare blockers step, where the Pikers are
-- unblocked creatures (CR 509.1h) for rule 702.49's cost to return.
declaredAttack :: GameState.GameState -> GameState.GameState
declaredAttack gs =
  let attacked = S.runPure S.aggressiveAnswer gs (Combat.declareAttackers S.manaPerformer S.alice)
   in Game.overTurn
        ( \registers ->
            registers
              { TurnRegisters.priority = Just S.alice
              }
        )
        ( S.runPure
            S.aggressiveAnswer
            attacked
              { GameState.turn =
                  (GameState.turn attacked)
                    { TurnRegisters.phase = Phase.Combat CombatStep.DeclareBlockers
                    }
              }
            (Combat.declareBlockers S.manaPerformer)
        )

-- ninjutsuAttack with `printing` in alice's hand, then moved to `zone` when that
-- is not the hand. The same road for both cards, so the pair below differs in the
-- card alone; CR 702.49d asks only where the card is, not whether it is a
-- commander.
ninjaIn :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> String -> Zone.Zone -> m (ObjectId.ObjectId, GameState.GameState)
ninjaIn s registry name zone = do
  printing <- S.printingOf s registry name
  board <- ninjutsuAttack s registry
  let (inHand, g0) = S.addHandCard printing S.alice board
      moved = if zone == Zone.Hand then g0 else S.runPure S.identityAnswer g0 (Event.changeZone Settle.none inHand zone)
      declared = declaredAttack moved
  case ( do
           oid <- Set.toList (Map.keysSet (GameState.objects declared))
           Monad.guard (fmap Object.zone (Game.lookupObject oid declared) == Just zone)
           Monad.guard (fmap S.nameOf (Game.cardOf oid declared) == Just (S.nameOf (Printing.card printing)))
           pure oid
       ) of
    [oid] -> pure (oid, declared)
    _ -> Spec.assertFailure s ("setup: expected one " <> name <> " in " <> show zone)

ninjutsuSpec :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> n ()
ninjutsuSpec s registry = Spec.describe s "Commander ninjutsu" $ do
  -- The pair: the same road into the command zone for both cards, so the
  -- variant is the one difference. Plain ninjutsu functions only from a hand (CR
  -- 702.49a); commander ninjutsu also from the command zone (CR 702.49d).
  Spec.it s "CR 702.49a plain ninjutsu is not offered from the command zone, where commander ninjutsu is" $ do
    (ninjaId, ninjaBoard) <- ninjaIn s registry "Ninja of the Deep Hours" Zone.Command
    (yurikoId, yurikoBoard) <- ninjaIn s registry "Yuriko, the Tiger's Shadow" Zone.Command
    Spec.assertBool s (Foldable.any (isActivationOf yurikoId) (Action.legalActions S.alice yurikoBoard)) "CR 702.49d Yuriko's commander ninjutsu is offered from the command zone"
    Spec.assertBool s (not (Foldable.any (isActivationOf ninjaId) (Action.legalActions S.alice ninjaBoard))) "CR 702.49a the Ninja's plain ninjutsu is not"

-- Is this action an activation of an ability of `oid`?
isActivationOf :: ObjectId.ObjectId -> A.Action -> Bool
isActivationOf oid a = case a of
  A.Activate o _ -> o == oid
  _ -> False

-- CR 903.10a's pool, which Shimatsu cannot serve: a 0/0 dies to CR 704.5f
-- before it can attack.
--
-- - Kalakscion, Hunger Tyrant, a vanilla 7/2. Three attacks deal exactly 21,
--   and 21 against CR 903.7's forty leaves the victim at 19, so CR 704.5a is
--   provably not what killed them.
-- - Jedit Ojanen, a vanilla 5/5. The second commander the "same commander" case
--   needs, at a power distinct from 7 so the two tallies can never be confused.
--
-- Every seat gets a commander designated, because CR 903.7's forty life is what
-- the victim needs.

-- CR 903.3: designate each seat's commander through Setup.createDeck, the real
-- path -- which is also where CR 903.7's forty life comes from.
designating :: [(PlayerId.PlayerId, Printing.Printing)] -> GameState.GameState -> GameState.GameState
designating seats gs0 =
  let one g (pid, printing) =
        S.runPure S.identityAnswer g $
          Setup.createDeck pid Deck.MkDeck {Deck.cards = Map.empty, Deck.commander = Map.singleton printing 1, Deck.vanguard = Nothing, Deck.dungeons = Set.empty, Deck.sideboard = Map.empty, Deck.conspiracies = Map.empty, Deck.sideDecks = Map.empty, Deck.stickerSheets = Seq.empty, Deck.draftNotes = Map.empty, Deck.exiledBeforeGame = Map.empty, Deck.banked = Map.empty}
   in Foldable.foldl' one gs0 seats

-- Move a player's commander out of the command zone onto the battlefield through
-- Event.changeZone. Deliberately not CAST: CR 903.8's cast is the Tax group's
-- business, and this group needs nothing but the commander in play.
intoPlay :: PlayerId.PlayerId -> GameState.GameState -> GameState.GameState
intoPlay pid gs =
  let mine = filter (\oid -> fmap Object.owner (Game.lookupObject oid gs) == Just pid) (inCommandZone gs)
   in Foldable.foldl' (\g oid -> S.runPure S.identityAnswer g (Event.changeZone Settle.none oid Zone.Battlefield)) gs mine

-- The commander `pid` owns on the battlefield, if any.
commanderInPlay :: PlayerId.PlayerId -> GameState.GameState -> Maybe ObjectId.ObjectId
commanderInPlay pid gs =
  let ours oid = Commander.isCommander oid gs && fmap Object.owner (Game.lookupObject oid gs) == Just pid
   in Foldable.find ours (Set.toList (GameState.battlefield gs))

-- CR 903.10a's tally: the combat damage `victim` has been dealt by each commander
-- `owner` brought, one entry per designated card in identity order. A LIST and not
-- a sum, which is CR 702.124d -- "consider damage from each of your two
-- commanders separately" -- so a partner pair's two entries stay apart here as
-- they do in Player.commanderDamage.
tallyFrom :: PlayerId.PlayerId -> PlayerId.PlayerId -> GameState.GameState -> [Natural.Natural]
tallyFrom owner victim gs =
  let tally = foldMap Player.commanderDamage (Map.lookup victim (GameState.players gs))
      designated = foldMap Player.commander (Map.lookup owner (GameState.players gs))
   in fmap (\identity -> Map.findWithDefault 0 identity tally) (Set.toAscList designated)

statusOf :: PlayerId.PlayerId -> GameState.GameState -> Maybe Status.Status
statusOf pid gs = fmap Player.status (Map.lookup pid (GameState.players gs))

commanderDamageSpec :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> n ()
commanderDamageSpec s registry = Spec.describe s "CommanderDamage" $ do
  -- CR 903.10a's "by the same commander": bob's and carol's decks each
  -- designate a Jedit Ojanen, two cards of one printing. Eleven combat damage
  -- from each is twenty-two from two commanders, so alice is still playing.
  Spec.it s "CR 903.10a two decks' copies of one commander are two commanders" $ do
    jedit <- S.printingOf s registry "Jedit Ojanen"
    let board = intoPlay S.carol (intoPlay S.bob (designating [(S.bob, jedit), (S.carol, jedit)] (Setup.emptyGame S.threePlayers)))
        seated = board {GameState.players = Map.adjust (\p -> p {Player.life = 40}) S.alice (GameState.players board)}
        hit n oid g = S.settleSba (S.runPure S.identityAnswer g (Damage.applyDamage Settle.none [Event.damageEvent g DamageKind.Combat Nothing oid (Recipient.ToPlayer S.alice) n]))
    case (commanderInPlay S.bob seated, commanderInPlay S.carol seated) of
      (Just bobs, Just carols) -> do
        let after = hit 11 carols (hit 11 bobs seated)
        Spec.assertEqWith s "CR 903.10a eleven from each leaves alice in the game" (statusOf S.alice after) (Just Status.Playing)
        Spec.assertEqWith s "the two tallies stand apart at eleven each" (tallyFrom S.bob S.alice after, tallyFrom S.carol S.alice after) ([11], [11])
        Spec.assertEqWith s "and she took all 22 life" (S.lifeOf S.alice after) (Just 18)
      _ -> Spec.assertFailure s "expected bob's and carol's commanders on the battlefield"

-- Alice's board with her LIBRARY stocked, which commanderBoard's is not: its
-- deck holds nothing but the commander, so every library count below would
-- compare 0 to 0 and pass vacuously. Five Mountains in the deck and two on the
-- battlefield make the library the other destination this group tells apart
-- from the command zone, and give the parent non-library survivors besides.
subgameParent :: Printing.Printing -> Printing.Printing -> GameState.GameState
subgameParent mountain shimatsu =
  let deck = Deck.MkDeck {Deck.cards = Map.singleton mountain 5, Deck.commander = Map.singleton shimatsu 1, Deck.vanguard = Nothing, Deck.dungeons = Set.empty, Deck.sideboard = Map.empty, Deck.conspiracies = Map.empty, Deck.sideDecks = Map.empty, Deck.stickerSheets = Seq.empty, Deck.draftNotes = Map.empty, Deck.exiledBeforeGame = Map.empty, Deck.banked = Map.empty}
   in S.runPure S.identityAnswer (S.landsInPlay mountain 2) (Setup.createDeck S.alice deck)

-- The subgame as playSubgame builds it: CR 730.2 / 730.2c's move in, then CR
-- 103's setup. Both halves, because startGameFromCards is what would funnel a
-- commander that entered the subgame's command zone straight into a library.
playedSubgame :: GameState.GameState -> GameState.GameState
playedSubgame parent =
  snd (Engine.runGamePure S.identityAnswer (Setup.subgameStateFrom S.alice parent) (Setup.startGameFromCards S.performer Set.empty))

-- Take the commander out of the subgame's command zone and put it in alice's
-- subgame graveyard, which is CR 730.5c's "(if it's there)" being false.
-- Written by hand, since CR 730.5 reads only the zone the card is in as the
-- subgame ends.
--
-- Under a fresh id (CR 400.7), which is the shape funnelBack has to survive:
-- the id the parent's command zone still names no longer exists in the subgame,
-- so keeping the parent's copy would leave a second object for one card.
outOfCommandZone :: GameState.GameState -> GameState.GameState
outOfCommandZone gs = case inCommandZone gs of
  [] -> gs
  oid : _ -> case Game.lookupObject oid gs of
    Nothing -> gs
    Just obj ->
      let (new, gs1) = Game.freshObjectId gs
          dead = (Object.newIncarnation obj) {Object.zone = Zone.Graveyard}
       in gs1
            { GameState.command = Set.delete oid (GameState.command gs1),
              GameState.graveyard = Map.insertWith (<>) S.alice (Seq.singleton new) (GameState.graveyard gs1),
              GameState.objects = Map.insert new dead (Map.delete oid (GameState.objects gs1))
            }

subgameSpec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
subgameSpec s registry = Spec.describe s "Subgame" $ do
  -- CR 730.2c: "as a subgame of a Commander game starts, each player moves their
  -- commander from the main-game command zone (if it's there) to the subgame
  -- command zone". CR 730.2's pool is the library cards, so the commander is the
  -- one card that enters a subgame from anywhere else.
  Spec.it s "CR 730.2c the commander enters the subgame's command zone" $ do
    mountain <- S.printingOf s registry "Mountain"
    shimatsu <- S.printingOf s registry "Shimatsu the Bloodcloaked"
    let parent = subgameParent mountain shimatsu
        moved = Setup.subgameStateFrom S.alice parent
        sub = playedSubgame parent
    -- Pins the fixture: an empty parent command zone or an empty library would
    -- make everything below pass for the wrong reason.
    Spec.assertEqWith s "the parent really has one commander in its command zone" (Foldable.length (inCommandZone parent)) 1
    Spec.assertEqWith s "and a five-card library to tell it apart from" (Foldable.length (Game.zoneMembers Zone.Library S.alice parent)) 5
    -- The move itself, before CR 103's setup runs: subgameStateFrom is the half
    -- of playSubgame that rule 730.2c names, and it has to leave the subgame
    -- state self-consistent -- the object in the pool AND in the zone set.
    Spec.assertEqWith s "the moved-in state already has it in the subgame command zone" (inCommandZone moved) (inCommandZone parent)
    Spec.assertEqWith s "and the object came with it" (fmap (\x -> Map.member x (GameState.objects moved)) (inCommandZone parent)) [True]
    Spec.assertEqWith s "the subgame's command zone holds one card too" (Foldable.length (inCommandZone sub)) 1
    Spec.assertEqWith s "the subgame knows it as alice's commander" (fmap (\oid -> Commander.isCommander oid sub) (inCommandZone sub)) [True]
    Spec.assertEqWith s "and it sits in the subgame's command zone, not a library" (fmap (\oid -> fmap Object.zone (Game.lookupObject oid sub)) (inCommandZone sub)) [Just Zone.Command]
    -- CR 730.1a: the parent is untouched while the subgame runs, so the move in
    -- is a copy at this point; funnelBack is what settles where the card ends up.
    Spec.assertEqWith s "the main-game command zone is unchanged by the subgame" (inCommandZone parent) (inCommandZone (subgameParent mountain shimatsu))
  -- CR 730.5c, 730.5: the commander goes back to the main-game command zone, not
  -- the library; the two counts together discriminate.
  Spec.it s "CR 730.5/730.5c a commander in the subgame command zone comes back to the main-game command zone" $ do
    mountain <- S.printingOf s registry "Mountain"
    shimatsu <- S.printingOf s registry "Shimatsu the Bloodcloaked"
    let parent = subgameParent mountain shimatsu
        sub = playedSubgame parent
        after = Setup.funnelBack sub parent
    Spec.assertEqWith s "it really ended the subgame in the subgame command zone" (Foldable.length (inCommandZone sub)) 1
    Spec.assertEqWith s "one card in the main-game command zone" (Foldable.length (inCommandZone after)) 1
    Spec.assertEqWith s "and it is still alice's commander" (fmap (\oid -> Commander.isCommander oid after) (inCommandZone after)) [True]
    Spec.assertEqWith
      s
      "alice's library is exactly the size it was, so the commander is not in it"
      (Foldable.length (Game.zoneMembers Zone.Library S.alice after))
      (Foldable.length (Game.zoneMembers Zone.Library S.alice parent))
    Spec.assertEqWith s "the parent's two battlefield lands survived (CR 730.5's untouched main game)" (Set.size (GameState.battlefield after)) 2
    Spec.assertEqWith s "and no object id collides: the card is in exactly one zone" (Map.size (GameState.objects after)) (2 + 5 + 1)
  -- Tug of War's rulings (2022-10-07) on both moves: nothing but cards enters the
  -- subgame unless said to, and "no counters" move back. The counts differ, so
  -- each move answers for its own.
  Spec.it s "CR 730.2c/730.5c Skullbriar takes no counters into a subgame and brings none back" $ do
    mountain <- S.printingOf s registry "Mountain"
    skullbriar <- S.printingOf s registry "Skullbriar, the Walking Grave"
    let countersOn gs = fmap (\oid -> S.counterOf CounterKind.PlusOnePlusOne oid gs) (inCommandZone gs)
        withCounters n gs = Foldable.foldr (S.addCounter CounterKind.PlusOnePlusOne n) gs (inCommandZone gs)
        parent = withCounters 2 (subgameParent mountain skullbriar)
        sub = playedSubgame parent
        grown = withCounters 3 sub
    Spec.assertEqWith s "two counters in the main game's command zone" (countersOn parent) [2]
    Spec.assertEqWith s "none in the subgame's" (countersOn sub) [0]
    Spec.assertEqWith s "three put on it there" (countersOn grown) [3]
    Spec.assertEqWith s "none back in the main game's" (countersOn (Setup.funnelBack grown parent)) [0]
  -- CR 730.5c's "(if it's there)" is a real condition, not a licence to spare
  -- every commander: one that ended the subgame anywhere else is an ordinary
  -- traditional card and CR 730.5's first sentence puts it in the main-game
  -- library. The board differs from the case above in the subgame ZONE alone.
  Spec.it s "CR 730.5 a commander that left the subgame command zone goes to the main-game library" $ do
    mountain <- S.printingOf s registry "Mountain"
    shimatsu <- S.printingOf s registry "Shimatsu the Bloodcloaked"
    let parent = subgameParent mountain shimatsu
        played = playedSubgame parent
        sub = outOfCommandZone played
        after = Setup.funnelBack sub parent
    -- The pair: `played` and `sub` differ in the commander's subgame zone and in
    -- nothing else, so the first assertion is what keeps the second from holding
    -- because there was never a commander there to move.
    Spec.assertEqWith s "it was in the subgame's command zone to begin with" (Foldable.length (inCommandZone played)) 1
    Spec.assertEqWith s "it really left the subgame's command zone" (Foldable.length (inCommandZone sub)) 0
    Spec.assertEqWith s "nothing is left in the main-game command zone" (Foldable.length (inCommandZone after)) 0
    Spec.assertEqWith
      s
      "alice's library is one card bigger: the commander came back to it instead"
      (Foldable.length (Game.zoneMembers Zone.Library S.alice after))
      (Foldable.length (Game.zoneMembers Zone.Library S.alice parent) + 1)
    Spec.assertEqWith s "she is still designated it (CR 903.3 survives the subgame)" (fmap (commanderPrintingsOf after) (Map.lookup S.alice (GameState.players after))) (Just [shimatsu])
    Spec.assertEqWith s "and no copy is left behind" (Map.size (GameState.objects after)) (2 + 5 + 1)
  -- CR 730.1b: nothing that happened in the subgame means anything in the main
  -- game, so a player who LOST the subgame is still playing the main one and
  -- their commander is still in its command zone. Three seats, because CR 800.1
  -- makes only a multiplayer subgame reach CR 800.4a's object removal -- which
  -- deletes bob's subgame commander outright, leaving funnelBack nothing to move
  -- back and the parent's own copy as the only source.
  Spec.it s "CR 730.5c a commander whose owner departed inside a multiplayer subgame is still in the main-game command zone" $ do
    shimatsu <- S.printingOf s registry "Shimatsu the Bloodcloaked"
    jedit <- S.printingOf s registry "Jedit Ojanen"
    let parent = designating [(S.alice, shimatsu), (S.bob, jedit)] (Setup.emptyGame S.threePlayers)
        sub0 = Setup.subgameStateFrom S.alice parent
        (_, seated) = Engine.runGamePure S.identityAnswer sub0 (Setup.startGameFromCards S.performer Set.empty)
        departed = S.departs Departure.Type.Lost S.bob seated
        after = Setup.funnelBack departed parent
    Spec.assertEqWith s "two commanders went in" (Foldable.length (inCommandZone parent)) 2
    Spec.assertEqWith s "the subgame really was multiplayer, so CR 800.4a's removal fired" (Departure.continuesAfterDeparture departed) True
    Spec.assertEqWith s "and bob has nothing left in the subgame" (Map.keys (Map.filter (\o -> Object.owner o == S.bob) (GameState.objects departed))) []
    Spec.assertEqWith s "both are back in the main-game command zone" (fmap (\oid -> fmap Object.owner (Game.lookupObject oid after)) (inCommandZone after)) [Just S.alice, Just S.bob]
    Spec.assertEqWith s "and neither was funnelled into a library" (Foldable.length (Game.zoneMembers Zone.Library S.alice after) + Foldable.length (Game.zoneMembers Zone.Library S.bob after)) 0
  -- docs/decisions/whether-a-promoted-commander-stays-one-in-a-new-game.md: the
  -- designation is the card's (CR 903.3), so CR 730.5c returns it to the
  -- main-game command zone as a commander its owner may cast.
  Spec.it s "CR 903.3/730.5c a card promoted to commander in a subgame is still one in the main game" $ do
    mountain <- S.printingOf s registry "Mountain"
    shimatsu <- S.printingOf s registry "Shimatsu the Bloodcloaked"
    let parent = subgameParent mountain shimatsu
        sub = playedSubgame parent
    case Foldable.toList (Game.zoneMembers Zone.Hand S.alice sub) of
      [] -> Spec.assertFailure s "alice should hold a card in the subgame"
      card : _ -> do
        let promoted = S.runPure S.identityAnswer (Commander.promote card sub) (Event.changeZone Settle.none card Zone.Command)
            after = Setup.funnelBack promoted parent
        Spec.assertEqWith s "both are commanders in the main game" (fmap (\oid -> Commander.isCommander oid after) (inCommandZone after)) [True, True]
        Spec.assertEqWith s "and hers" (Foldable.length (Commander.commandersOf S.alice after)) 2
  -- Year-End Review's "their new commander" (CR 108.3): the owner's, whoever
  -- started the game with the card (CR 407.3).
  Spec.it s "CR 903.3 / 108.3 a promoted card is a commander of the player who owns it now" $ do
    mountain <- S.printingOf s registry "Mountain"
    shimatsu <- S.printingOf s registry "Shimatsu the Bloodcloaked"
    let gs = subgameParent mountain shimatsu
    case Foldable.toList (Game.zoneMembers Zone.Library S.alice gs) of
      [] -> Spec.assertFailure s "alice should have a library"
      card : _ -> do
        let promoted = Commander.promote card (Game.setOwner card S.bob gs)
        Spec.assertEqWith s "bob's" (Commander.commandersOf S.bob promoted) [card]
        Spec.assertBool s (Commander.isCommander card promoted) "and a commander"
        Spec.assertEqWith s "not alice's" (Foldable.elem card (Commander.commandersOf S.alice promoted)) False

restartSpec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
restartSpec s registry = Spec.describe s "Restart" $ do
  -- CR 728.5a, a sentence each, on a pair of restarts that differ only in the
  -- exempt set. Setup.startGameFromCards drops the exempt objects before it
  -- picks each owner's commander out of the rebuilt pool; resetPlayers
  -- deliberately leaves Player.commander alone.
  Spec.it s "CR 728.5a an exempted commander does not begin the new game in the command zone but is still the deck's commander" $ do
    mountain <- S.printingOf s registry "Mountain"
    shimatsu <- S.printingOf s registry "Shimatsu the Bloodcloaked"
    let gs = commanderBoard mountain shimatsu 4
    case inCommandZone gs of
      [cmd] -> do
        -- Exile first, because CR 728.5's only producer (Karn Liberated)
        -- exiles before it restarts, and because startGameFromCards intersects
        -- the exempt set with GameState.exile -- an exemption naming a card in
        -- the command zone reaches nothing at all.
        let exiled = S.runPure S.identityAnswer gs (Event.changeZone Settle.none cmd Zone.Exile)
            -- CR 400.7 mints a fresh id on the way to exile, so the exempt set
            -- has to name the POST-move object, read back out of the zone.
            oid = case Set.toAscList (GameState.exile exiled) of
              o : _ -> o
              [] -> S.noSource
            after = S.runPure S.identityAnswer exiled (Setup.restartGame S.performer (Set.singleton oid) S.alice)
            kept = S.runPure S.identityAnswer exiled (Setup.restartGame S.performer Set.empty S.alice)
        -- Pins the fixture: without these every assertion below could hold
        -- because there was no commander in exile to exempt.
        Spec.assertEqWith s "the commander really reached exile, as one object" (Set.size (GameState.exile exiled)) 1
        Spec.assertEqWith s "and is still alice's commander there" (Commander.isCommander oid exiled) True
        -- CR 728.5a's first sentence: the discriminating assertion.
        Spec.assertEqWith s "the exempted commander is not in the new game's command zone" (inCommandZone after) []
        Spec.assertEqWith s "CR 728.5: it stayed in exile, where the exemption left it" (Set.member oid (GameState.exile after)) True
        -- CR 728.5a's second sentence, read both off the player and off the
        -- object, since Commander.isCommander is what every other rule asks.
        Spec.assertEqWith s "it remains that deck's commander" (fmap (commanderPrintingsOf after) (Map.lookup S.alice (GameState.players after))) (Just [shimatsu])
        Spec.assertEqWith s "so the exiled card is still recognised as her commander" (Commander.isCommander oid after) True
        -- The control leg, and the reason the first assertion is not passing on
        -- an engine that never refills the command zone: the SAME board and the
        -- SAME restart, exempting nothing, puts the very same object back (CR
        -- 903.6). startGameFromCards reuses the object as a key, so the id is
        -- comparable across the rebuild.
        Spec.assertEqWith s "control leg: unexempted, CR 903.6 puts it back in the command zone" (inCommandZone kept) [oid]
        Spec.assertEqWith s "and it left exile to get there" (Set.member oid (GameState.exile kept)) False
      _ -> Spec.assertFailure s "fixture should give alice one commander in the command zone"
  -- CR 103.2c comes before CR 103.3: a commander is out of the deck by the time
  -- its owner may put a card of it into their graveyard (Year-End Review
  -- promotes one). Unpromoted, the same Ogre is offered from the deck.
  Spec.it s "CR 103.2c/728.1 a promoted Buried Ogre begins the restarted game in the command zone, for no life" $ do
    mountain <- S.printingOf s registry "Mountain"
    ogre <- S.printingOf s registry "Buried Ogre"
    let taking :: Prompt.Prompt r -> r
        taking p = case p of
          Prompt.DeckAction _ _ actions -> Maybe.listToMaybe actions
          _ -> S.identityAnswer p
        (card, gs) = S.addLibraryCard ogre S.alice (Foldable.foldr (\pid g -> snd (S.addLibraryCard mountain pid g)) (Setup.emptyGame S.bothPlayers) (Foldable.concatMap (replicate 8) [S.alice, S.bob]))
        restarted from = S.runPure taking from (Setup.restartGame S.performer Set.empty S.alice)
        began after = (Foldable.length (inCommandZone after), Foldable.length (Game.zoneMembers Zone.Graveyard S.alice after), startsBelow after)
        startsBelow after = fmap (\p -> Player.startingLife p - Player.life p) (Map.lookup S.alice (GameState.players after))
    Spec.assertEqWith s "promoted, in the command zone at full life" (began (restarted (Commander.promote card gs))) (1, 0, Just 0)
    Spec.assertEqWith s "unpromoted, in the graveyard for 1 life" (began (restarted gs)) (0, 1, Just 1)
  -- docs/decisions/whether-a-promoted-commander-stays-one-in-a-new-game.md
  Spec.it s "CR 903.3/728.1 a promoted commander begins the restarted game in the command zone" $ do
    mountain <- S.printingOf s registry "Mountain"
    shimatsu <- S.printingOf s registry "Shimatsu the Bloodcloaked"
    let gs = subgameParent mountain shimatsu
    case Foldable.toList (Game.zoneMembers Zone.Library S.alice gs) of
      [] -> Spec.assertFailure s "alice should have a library"
      card : _ -> do
        let restarted from = S.runPure S.identityAnswer from (Setup.restartGame S.performer Set.empty S.alice)
        Spec.assertEqWith s "unpromoted, only the deck's own" (Foldable.length (inCommandZone (restarted gs))) 1
        Spec.assertEqWith s "promoted, both" (Foldable.length (inCommandZone (restarted (Commander.promote card gs)))) 2

-- Her commanders AS PRINTINGS: Player.commander names card identities, so each
-- is resolved through the object that card is now, and these assertions compare
-- against the printings the fixture was built with.
commanderPrintingsOf :: GameState.GameState -> Player.Player -> [Printing.Printing]
commanderPrintingsOf gs pl =
  Maybe.mapMaybe
    (\x -> Game.printingOf x gs)
    ( Set.toAscList
        ( Set.fromList
            ( do
                obj <- Map.elems (GameState.objects gs)
                Just identity <- [Object.identity obj]
                Monad.guard (Set.member identity (Player.commander pl))
                Source.OfCard printingId <- [Object.source obj]
                pure printingId
            )
        )
    )
