{-# LANGUAGE GADTs #-}
{-# LANGUAGE Safe #-}

module Parun.Benchmark where

import qualified Control.Monad.Trans.Class as Trans
import qualified Control.Monad.Trans.State.Strict as State
import qualified Data.Either as Either
import qualified Data.Foldable as Foldable
import qualified Data.Functor.Identity as Identity
import qualified Data.List as List
import Data.List.NonEmpty (NonEmpty ((:|)))
import qualified Data.List.NonEmpty as NonEmpty
import qualified Data.Map.Strict as Map
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified Data.Word as Word
import qualified GHC.Stack as Stack
import qualified Numeric.Natural as Natural.Type
import qualified Parun.Benchmark.Config as Config
import qualified Parun.Benchmark.Harness as Harness
import qualified Parun.DeckList as DeckList
import qualified Parun.Decks as Decks
import qualified Parun.Engine.Action as Action
import qualified Parun.Engine.Cast as Cast
import qualified Parun.Engine.Cost as Cost
import qualified Parun.Engine.Engine as Engine
import qualified Parun.Engine.Event.Core as Core
import qualified Parun.Engine.Game as Game
import qualified Parun.Engine.Mana as Mana
import qualified Parun.Engine.Projection as Projection
import qualified Parun.Engine.Script as Script
import qualified Parun.Engine.Setup as Setup
import qualified Parun.Extra.Exception as Exception.Extra
import qualified Parun.Extra.Natural as Natural
import qualified Parun.Play.Command as Command
import qualified Parun.Play.Game as Play.Game
import qualified Parun.Play.Generator as Play.Generator
import qualified Parun.Play.Search as Search
import qualified Parun.Registry as Registry
import qualified Parun.Types.Action as Action.Type
import qualified Parun.Types.Answerer as Answerer
import qualified Parun.Types.Asked as Asked
import qualified Parun.Types.Color as Color
import qualified Parun.Types.Deck as Deck
import qualified Parun.Types.DrawKind as DrawKind
import qualified Parun.Types.GameSettings as GameSettings
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.Generator as Generator
import qualified Parun.Types.Key as Key
import qualified Parun.Types.LibraryPosition as LibraryPosition
import qualified Parun.Types.Limits as Limits
import qualified Parun.Types.ManaCost as ManaCost
import qualified Parun.Types.ManaSymbol as ManaSymbol
import qualified Parun.Types.ManaType as ManaType
import qualified Parun.Types.Object as Object
import qualified Parun.Types.Phase as Phase
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.Playout as Playout
import qualified Parun.Types.Printing as Printing
import qualified Parun.Types.Program as Program
import qualified Parun.Types.Prompt as Prompt
import qualified Parun.Types.Recipient as Recipient
import qualified Parun.Types.Result as Result
import qualified Parun.Types.SearchBudget as SearchBudget
import qualified Parun.Types.SearchMethod as SearchMethod
import qualified Parun.Types.Settle as Settle
import qualified Parun.Types.Sickness as Sickness
import qualified Parun.Types.TurnRegisters as TurnRegisters
import qualified Parun.Types.Weights as Weights
import qualified Parun.Types.Zone as Zone

-- Two players, seeded from the benchmark's argument.
playersFrom :: Natural.Type.Natural -> NonEmpty.NonEmpty PlayerId.PlayerId
playersFrom n = PlayerId.MkPlayerId n :| [PlayerId.MkPlayerId (n + 1)]

-- Takes the first player's id so the whole game genuinely depends on the
-- benchmark's argument; otherwise GHC floats the result out and times a cached
-- value rather than the game. NOINLINE keeps it from being folded back in.
goldfish :: Deck.Deck -> Natural.Type.Natural -> Result.Result
goldfish deck n =
  let players = playersFrom n
   in fst (Engine.runMatchPure Script.passing GameSettings.plain (Setup.mirror deck players))
{-# NOINLINE goldfish #-}

-- Parameterized for the same reason as 'goldfish'.
casting :: Deck.Deck -> Natural.Type.Natural -> Result.Result
casting deck n =
  let players = playersFrom n
   in fst (Engine.runMatchPure Script.casting GameSettings.plain (Setup.mirror deck players))
{-# NOINLINE casting #-}

fighting :: Deck.Deck -> Natural.Type.Natural -> Result.Result
fighting deck n =
  let players = playersFrom n
   in fst (Engine.runMatchPure Script.fighting GameSettings.plain (Setup.mirror deck players))
{-# NOINLINE fighting #-}

-- #435: the first player's precombat main phase with five Mountains, three
-- Glorious Anthems, `n` of `spell` on the battlefield and `n` more in hand. The
-- anthems make every projection gather something, which is what an enumeration
-- building one per card in hand pays for. Both zones are filled by the
-- hand-written move Parun.Engine.Setup.createInCommandZone makes.
anthemBoard :: Printing.Printing -> Printing.Printing -> Printing.Printing -> Natural.Type.Natural -> GameState.GameState
anthemBoard land anthem spell n =
  let players = playersFrom 0
      alice = NonEmpty.head players
      place zone printing gs0 =
        let (printingId, gs1) = Game.intern printing gs0
            (oid, gs2) = Engine.runGamePure Script.declining gs1 (Setup.createCard alice printingId)
            moved = Game.insertIntoZone zone LibraryPosition.defaultValue alice oid (Game.removeFromZones oid gs2)
         in moved {GameState.objects = Map.adjust (\o -> o {Object.zone = zone}) oid (GameState.objects moved)}
      times :: Natural.Type.Natural -> (GameState.GameState -> GameState.GameState) -> GameState.GameState -> GameState.GameState
      times k f = Foldable.foldr (.) id (List.genericReplicate k f)
      built = times n (place Zone.Hand spell) (times n (place Zone.Battlefield spell) (times 3 (place Zone.Battlefield anthem) (times 5 (place Zone.Battlefield land) (Setup.emptyGame players))))
   in built
        { GameState.turn =
            (GameState.turn built)
              { TurnRegisters.phase = Phase.PrecombatMain,
                TurnRegisters.priority = Just alice
              }
        }

-- How many casts the first player may propose on `anthemBoard`: through
-- Cast.castableSpells when `shared`, and otherwise card by card through the
-- plain Cast.castable, which builds its own board per question -- the paired
-- control.
castableCount :: Bool -> Printing.Printing -> Printing.Printing -> Printing.Printing -> Natural.Type.Natural -> Int
castableCount shared land anthem spell n =
  let gs = anthemBoard land anthem spell n
      pid = TurnRegisters.activePlayer (GameState.turn gs)
   in if shared
        then Foldable.length (Cast.castableSpells pid gs)
        else Foldable.length (filter (\(oid, name, facing) -> Cast.castable pid oid name facing gs) (Cast.castProposals (const True) pid gs))
{-# NOINLINE castableCount #-}

-- The redDeck recipe (name -> count), loaded from the registry -- the proof
-- that files -> parse -> a real game works end-to-end.
-- The benchmark is at IO and has no spec record to fold a failure into, so an
-- unloadable card is an exception. Parun.Support.printingOf is the spec-side
-- adapter for the same Parun.Cards deck lists.
fetchOrThrow :: (Stack.HasCallStack) => Registry.Registry IO -> String -> IO Printing.Printing
fetchOrThrow registry name = do
  result <- Registry.named registry name
  case result of
    Left corpus -> Exception.Extra.throw corpus
    Right Nothing -> Exception.Extra.throw (userError ("no such card: " <> name))
    Right (Just card) -> pure (Printing.ofCard card)

loadRedDeck :: (Stack.HasCallStack) => Registry.Registry IO -> IO Deck.Deck
loadRedDeck registry = do
  mountain <- fetchOrThrow registry "Mountain"
  piker <- fetchOrThrow registry "Goblin Piker"
  maiden <- fetchOrThrow registry "Bird Maiden"
  bolt <- fetchOrThrow registry "Lightning Bolt"
  pure (Deck.fromCards (Map.fromList [(mountain, 36), (piker, 12), (maiden, 8), (bolt, 4)]))

-- A deck that reliably attaches several Auras to a populated battlefield, so
-- Sba.fallsOff (per-Aura board re-derivation) and Projection.controllerOf
-- (walking the battlefield for control-granting statics, the hot path
-- Projection.controls calls at every SBA sweep) both get exercised here -- no
-- prior benchmark deck contained an Aura at all.
--
-- Setup.createDeck builds each player's library from 'Data.Map.Strict.toList',
-- so it is grouped by Printing's derived Ord -- primarily 'name' (Text, so
-- ordinary lexicographic order) -- NOT interleaved, and Prompt.Shuffle is the
-- identity in every answer function above, so the library is never actually
-- shuffled. "Control Magic" < "Darksteel Myr" < "Island" alphabetically, so the
-- library is exactly [Control Magic x3][Darksteel Myr x4][Island x53] with no
-- randomness at all. The opening hand is the library's first 7 cards -- all 3
-- Control Magic and all 4 Darksteel Myr, i.e. the entire non-land half of the
-- deck -- and every card kept in a hand at the maximum size stays there until
-- something makes room, per discardNewest above (it answers CR 514.1's discard
-- with the newest cards first, keeping this same original 7). Nothing else ever
-- gets a turn at being kept: every OTHER card this deck draws arrives during a
-- mana-less stretch with nothing to spend it on, so it is discarded again by
-- the next cleanup step -- which is why this deck carries not one spare copy of
-- either spell. Darksteel Myr (colourless, {3}) is castable off the Islands
-- alone, so once enough of the 53 Islands have entered play as one-a-turn land
-- drops (CR 305.2), all 4 Myr resolve as legal Cast targets for Control Magic
-- ({2}{U}{U}, also Island-payable) to enchant, in turn making all 6 Control
-- Magic across the mirror match legal casts. Observed (via 'cabal repl',
-- reading 'TurnRegisters.turnNumber' after 'Engine.runMatchPure'): this deck
-- decks out on turn 108. Darksteel Myr is 0/1 Indestructible, so once all 8
-- are on the battlefield, "fighting 2p aura" runs a full 4v4 attack/block/
-- damage cycle on essentially every one of those 108 turns -- nothing ever
-- dies, so combat never tapers off the way it does against the red mirror's
-- 1/2 Bird Maidens, which gang-block and kill the lead attacker.
loadControlDeck :: (Stack.HasCallStack) => Registry.Registry IO -> IO Deck.Deck
loadControlDeck registry = do
  island <- fetchOrThrow registry "Island"
  myr <- fetchOrThrow registry "Darksteel Myr"
  control <- fetchOrThrow registry "Control Magic"
  pure (Deck.fromCards (Map.fromList [(island, 53), (myr, 4), (control, 3)]))

-- loadControlDeck's PAIRED CONTROL: the same 60 cards and the same 4 Darksteel
-- Myr, with the 3 Control Magic replaced by 3 more Islands -- so the only
-- difference between the two scenarios is the Aura (#200).
--
-- Without a control, "fighting 2p aura" is a baseline rather than a diagnostic:
-- its number folds together what an Aura costs the engine (per-Aura
-- re-derivation in Sba.fallsOff, and the control-grant walk
-- Projection.controlGrants adds to every controllerOf) with what its WORKLOAD
-- costs (a 4v4 board that never dies, over 108 turns). Only the difference
-- between the two attributes anything.
--
-- Deck size and creature count are held fixed on purpose, because both drive
-- the workload. 60 cards means the same number of turns: both decks are observed
-- (via 'cabal repl parun', reading 'TurnRegisters.turnNumber' after
-- 'Engine.runMatchPure Script.fighting') to deck out on turn 108, and to leave a
-- battlefield of comparable size -- 115 permanents here against 120 there. And 4
-- Darksteel Myr a side is the same attack/block/damage cycle, since a 0/1
-- indestructible never dies and so never stops attacking.
--
-- What the missing Aura does change is WHO controls those 8 Myr. Measured the
-- same way: 4 and 4 at the end here, 5 and 3 there, because each Control Magic
-- that resolves steals one. That drift is the Aura's own doing and is part of
-- what the pair measures, not a flaw in the control.
loadNoAuraDeck :: (Stack.HasCallStack) => Registry.Registry IO -> IO Deck.Deck
loadNoAuraDeck registry = do
  island <- fetchOrThrow registry "Island"
  myr <- fetchOrThrow registry "Darksteel Myr"
  pure (Deck.fromCards (Map.fromList [(island, 56), (myr, 4)]))

-- The only deck here that reaches CR 613.8's dependency ordering at all. Every
-- other scenario above runs Projection.projectDeciding's tight fold instead:
-- that loop is entered only at a layer in `movableLayers`, which needs a
-- candidate whose affected set reads what its own layer writes
-- (`staticallyMovable`) or one whose magnitude does, and no printing in the
-- decks above carries a static ability except Control Magic, whose one ability
-- is Affected.Attached.
--
-- Ashaya, Soul of the Wild ({3}{G}{G}) and Kormus Bell ({4}) are a CR 613.8a
-- clause (b) pair at layer 4 one way round, and the scenario exercises both
-- outcomes rather than one.
--
-- Bell -> Ashaya is the dependency. Ashaya's affected set -- nontoken creatures
-- you control -- reads card types, and Kormus Bell's layer-4 modification writes
-- one (CardType InAddition Creature onto every Swamp), so a Swamp the Bell animates
-- joins Ashaya's set.
--
-- Ashaya -> Bell is NOT a dependency, and reaching that answer is the other half
-- of what the scenario exercises. Kormus Bell's set reads a subtype and Ashaya
-- writes one (LandSubtype InAddition Forest), so the aspect screen clears here too and
-- the confirmation runs -- but Ashaya ADDS Forest rather than setting a subtype,
-- and CR 305.7 keeps a land's existing land types when it gains one in addition,
-- so applying Ashaya moves no object into or out of `HasSubtype Swamp` and the
-- confirmation answers no. Both directions take `changesHere` rather than
-- `changesAt`, neither affected filter reading a peer projection.
--
-- Neither card SETS a land subtype, so CR 305.7 never strips Ashaya's
-- characteristic-defining ability -- which is what rules Blood Moon out as the
-- partner even though it makes the same cross-object edge: with a set land
-- subtype in the pairing, every Ashaya cast over a whole match was observed in a
-- graveyard at the end of it, so the edge would exist for a turn rather than for
-- the game.
--
-- Deck order is the same forced sequence loadControlDeck describes: "Ashaya,
-- Soul of the Wild" < "Darksteel Myr" < "Forest" < "Kormus Bell" < "Swamp", so
-- the opening hand is the Ashaya, both Myr and four of the five Forests and the
-- Bell is the second card drawn, so each is castable as soon as its own land
-- count is down rather than arriving among the last draws. Both are on the
-- battlefield when the game ends.
--
-- Thirteen cards, not sixty, and that is the whole reason: `resolve` re-projects
-- every other battlefield object at every movable layer, so the cost climbs far
-- faster than the deck does. Wall clock for one process running this match and
-- its control back to back, measured at several deck sizes on the engine as it
-- stood while #2636's dependency scan ran board-wide at every pair: about 3s at
-- 12 cards, 6s at 13, 14s at 14, 24s at 15, 74s at 18, and no result inside
-- twelve minutes at 30. #2641's arm split took the 13-card point back from 5.696s
-- to 2.355s of tasty-bench mean, against 2.312s for the same tree with the scan
-- as it stood before #2636; the rest of the ladder is unmeasured since, and the
-- deck stays at 13.
--
-- Observed by running the match and reading the final GameState: both decks deck
-- out on turn 14, and the battlefields differ only by the four permanents the
-- statics themselves are -- 21 here against 17 there, both boards carrying the
-- same 10 Forests, 3 Swamps and 4 Darksteel Myr.
loadDependentDeck :: (Stack.HasCallStack) => Registry.Registry IO -> IO Deck.Deck
loadDependentDeck registry = do
  ashaya <- fetchOrThrow registry "Ashaya, Soul of the Wild"
  myr <- fetchOrThrow registry "Darksteel Myr"
  forest <- fetchOrThrow registry "Forest"
  bell <- fetchOrThrow registry "Kormus Bell"
  swamp <- fetchOrThrow registry "Swamp"
  pure (Deck.fromCards (Map.fromList [(ashaya, 1), (myr, 2), (forest, 5), (bell, 1), (swamp, 4)]))

-- loadDependentDeck's PAIRED CONTROL: the same 13 cards and the same 2 Darksteel
-- Myr, with Ashaya and the Bell replaced by two more Swamps, so the only
-- difference between the two scenarios is the movable layer.
--
-- Without it "casting 2p dependent" is a baseline rather than a diagnostic, for
-- the reason loadNoAuraDeck gives: its number folds what the dependency scan
-- costs together with what the board costs. Deck size holds the game length
-- fixed (both deck out on turn 14) and the land count holds the workload fixed
-- (10 Forests and 3 Swamps across the two seats either way).
loadIndependentDeck :: (Stack.HasCallStack) => Registry.Registry IO -> IO Deck.Deck
loadIndependentDeck registry = do
  myr <- fetchOrThrow registry "Darksteel Myr"
  forest <- fetchOrThrow registry "Forest"
  swamp <- fetchOrThrow registry "Swamp"
  pure (Deck.fromCards (Map.fromList [(myr, 2), (forest, 5), (swamp, 6)]))

-- #15371: every permanent's projection, over a board of `n` of `printing` and 20
-- of `other`.
projectedCount :: Printing.Printing -> Printing.Printing -> Natural.Type.Natural -> Int
projectedCount printing other n =
  Map.size (Projection.projectAll (onBattlefield (playersFrom 0) (List.genericReplicate n printing <> List.genericReplicate (20 :: Natural.Type.Natural) other)))
{-# NOINLINE projectedCount #-}

-- Puts each printing onto the battlefield under the first player, untapped and
-- settled (CR 302.6), in their precombat main phase with nothing else going on:
-- the board a mana-payability question is asked about, with no game played to
-- reach it.
onBattlefield :: NonEmpty.NonEmpty PlayerId.PlayerId -> [Printing.Printing] -> GameState.GameState
onBattlefield players printings = inZones players [] printings []

-- onBattlefield, plus `held` in the first player's hand and `buried` in their
-- graveyard.
inZones :: NonEmpty.NonEmpty PlayerId.PlayerId -> [Printing.Printing] -> [Printing.Printing] -> [Printing.Printing] -> GameState.GameState
inZones players held printings buried =
  let place = placeFor (NonEmpty.head players)
      board = Foldable.foldl' (place Zone.Hand) (Foldable.foldl' (place Zone.Graveyard) (Foldable.foldl' (place Zone.Battlefield) (Setup.emptyGame players) printings) buried) held
   in board
        { GameState.turn =
            (GameState.turn board)
              { TurnRegisters.phase = Phase.PrecombatMain,
                TurnRegisters.remaining = Seq.empty
              }
        }

-- One card put into a zone under its owner, settled (CR 302.6).
placeFor :: PlayerId.PlayerId -> Zone.Zone -> GameState.GameState -> Printing.Printing -> GameState.GameState
placeFor pid zone gs printing =
  let (printingId, interned) = Game.intern printing gs
      (oid, created) = Engine.runGamePure Script.passing interned (Setup.createCard pid printingId)
      settled =
        created
          { GameState.objects = Map.adjust (\object -> object {Object.zone = zone, Object.sickness = Sickness.Settled pid}) oid (GameState.objects created),
            GameState.library = Map.adjust (Seq.filter (/= oid)) pid (GameState.library created)
          }
   in Game.insertIntoZone zone LibraryPosition.Bottom pid oid settled

-- #9339: Intruder Alarm and Presence of Gond on Grizzly Bears, the first
-- player activating the granted ability until the battlefield holds `n`
-- permanents, then passing: every loop's cost grows with the board it built.
intruderLoop :: Printing.Printing -> Printing.Printing -> Printing.Printing -> Natural.Type.Natural -> Int
intruderLoop alarm gond bears n =
  let players = playersFrom 0
      alice = NonEmpty.head players
      board = onBattlefield players [alarm, bears, gond]
      -- The Aura on the Bears, both placed after the Alarm.
      attached = case Set.toAscList (GameState.battlefield board) of
        [_, bearsId, gondId] -> board {GameState.objects = Map.adjust (\o -> o {Object.attachedTo = Just (Recipient.ToCreature bearsId)}) gondId (GameState.objects board)}
        _ -> board
      ready = attached {GameState.turn = (GameState.turn attached) {TurnRegisters.priority = Just alice}}
      answer :: Asked.Asked GameState.GameState r -> r
      answer asked = case Asked.prompt asked of
        Prompt.ChooseAction _ _ actions
          | Natural.length (GameState.battlefield (Asked.game asked)) < n,
            activation : _ <-
              ( do
                  a@Action.Type.Activate {} <- actions
                  pure a
              ) ->
              activation
          | otherwise -> Action.Type.Pass
        p -> Script.scripted p
   in Set.size (GameState.battlefield (snd (Engine.runGameAskedPure answer ready Engine.priorityLoop)))
{-# NOINLINE intruderLoop #-}

-- #15219: one instruction to draw `n` cards, the first player controlling
-- `watcher`, a `land` and thirty Grizzly Bears. With Dandan every draw is a CR
-- 603.8 check of the board, armed throughout where the land is no Island; with
-- another Bears in its place, the paired control, none is.
watchedDraws :: Printing.Printing -> Printing.Printing -> Printing.Printing -> Natural.Type.Natural -> Int
watchedDraws watcher land bears n =
  let players = playersFrom 0
      alice = NonEmpty.head players
      shelve gs = let (printingId, interned) = Game.intern land gs in snd (Engine.runGamePure Script.passing interned (Setup.createCard alice printingId))
      board = Foldable.foldr (const shelve) (onBattlefield players (watcher : land : List.genericReplicate (30 :: Natural.Type.Natural) bears)) [1 .. n]
      drawn = snd (Engine.runGamePure Script.passing board (Core.drawInstruction Settle.none DrawKind.Other Set.empty alice n))
   in Foldable.length (Map.findWithDefault Seq.empty alice (GameState.library drawn))
{-# NOINLINE watchedDraws #-}

-- Mana.canPay's answer for one cost on one board. Parameterized for the reason
-- 'goldfish' gives: the board depends on the argument, so nothing floats out.
payable :: [Printing.Printing] -> ManaCost.ManaCost -> Natural.Type.Natural -> Bool
payable printings cost n = Mana.canPay Cost.manaActivations (PlayerId.MkPlayerId n) cost (onBattlefield (playersFrom n) printings)
{-# NOINLINE payable #-}

-- How many actions the first player may take over `n` copies of a creature
-- with a tap ability: with Apprentice Sorcerer's "any target", every ability's
-- slot is asked of the same pool of `n` creatures and two players (#1448).
legalActionCount :: Printing.Printing -> Natural.Type.Natural -> Int
legalActionCount tapper n =
  let players = playersFrom 0
      gs = onBattlefield players (List.genericReplicate n tapper)
   in Foldable.length
        ( Action.legalActions
            (NonEmpty.head players)
            gs
              { GameState.turn =
                  (GameState.turn gs)
                    { TurnRegisters.priority = Just (NonEmpty.head players)
                    }
              }
        )
{-# NOINLINE legalActionCount #-}

-- legalActionCount over `n` of each of `printings` on the battlefield and `n` of
-- each of `buried` in the first player's graveyard: one board per shape #6432
-- names.
legalActionCountOf :: [Printing.Printing] -> [Printing.Printing] -> Natural.Type.Natural -> Int
legalActionCountOf printings buried n =
  let times :: [Printing.Printing] -> [Printing.Printing]
      times = Foldable.concatMap (List.genericReplicate n)
   in legalActionsIn [] (times printings) (times buried)
{-# NOINLINE legalActionCountOf #-}

-- legalActionCount over `held` in the first player's hand, `printings` on
-- their battlefield and `buried` in their graveyard.
legalActionsIn :: [Printing.Printing] -> [Printing.Printing] -> [Printing.Printing] -> Int
legalActionsIn held printings buried = legalActionsOn (inZones (playersFrom 0) held printings buried)

-- How many actions the first player may take on a board, holding priority.
legalActionsOn :: GameState.GameState -> Int
legalActionsOn gs =
  let players = playersFrom 0
   in Foldable.length
        ( Action.legalActions
            (NonEmpty.head players)
            gs
              { GameState.turn =
                  (GameState.turn gs)
                    { TurnRegisters.priority = Just (NonEmpty.head players)
                    }
              }
        )

-- #15213: Bone Splinters in the first player's hand beside a Swamp and one
-- creature to sacrifice, the second player controlling `taxer` and `n` more of
-- the creature: every target is asked what the cost reads of it.
taxedTargetsCount :: Printing.Printing -> Printing.Printing -> Printing.Printing -> Printing.Printing -> Natural.Type.Natural -> Int
taxedTargetsCount splinters swamp creature taxer n =
  let players = playersFrom 0
      mine = inZones players [splinters] [swamp, creature] []
   in legalActionsOn (Foldable.foldl' (placeFor (NonEmpty.last players) Zone.Battlefield) mine (taxer : List.genericReplicate n creature))
{-# NOINLINE taxedTargetsCount #-}

-- #8644: Behold the Sinister Six! in hand under the first player's own Hinata,
-- Dawn-Crowned, which reads its targets, over the first `n` of `named`, no
-- two sharing a name, in their graveyard and no land, so no aiming pays.
differentNamesCount :: Printing.Printing -> Printing.Printing -> [Printing.Printing] -> Natural.Type.Natural -> Int
differentNamesCount behold hinata named n = legalActionsIn [behold] [hinata] (List.genericTake n named)
{-# NOINLINE differentNamesCount #-}

-- Forty vanilla creature cards, no two sharing a name.
loadDistinctCreatures :: (Stack.HasCallStack) => Registry.Registry IO -> IO [Printing.Printing]
loadDistinctCreatures registry =
  traverse
    (fetchOrThrow registry)
    [ "Aegis Turtle",
      "Ageless Guardian",
      "Alaborn Trooper",
      "Alpha Tyrranax",
      "Alpine Grizzly",
      "Amphin Cutthroat",
      "Ancient Brontodon",
      "Ancient Carp",
      "Ancient Crab",
      "Armored Cancrix",
      "Armored Warhorse",
      "Armored Whirl Turtle",
      "Armored Wolf-Rider",
      "Axebane Beast",
      "Axebane Stag",
      "Axegrinder Giant",
      "Balduvian Barbarians",
      "Balduvian Bears",
      "Bane Alley Blackguard",
      "Barbarian Horde",
      "Barbary Apes",
      "Barbtooth Wurm",
      "Barony Vampire",
      "Bastion Enforcer",
      "Bear Cub",
      "Blade of the Sixth Pride",
      "Blanchwood Treefolk",
      "Blind Phantasm",
      "Bogstomper",
      "Bonebreaker Giant",
      "Border Guard",
      "Borderland Minotaur",
      "Broodhunter Wurm",
      "Cabal Evangel",
      "Canal Monitor",
      "Canopy Gorger",
      "Canyon Minotaur",
      "Capital Guard",
      "Catacomb Crocodile",
      "Catacomb Slug"
    ]

-- Every shape #595 names that keeps a source plural, on one board: Treasonous
-- Ogre pays life, Springleaf Drum's tap claim contends with every Llanowar Elves,
-- and Transmogrant Altar and Chromatic Star eat mana, whose orderings a board
-- also walks: thousands of boards in all. An unpayable cost walked every one
-- until the relaxation in Mana.payableResolutionsGiven, which refuses the three
-- here first: "short" is one mana past the board's thirteen, "far short" far
-- past it, and "off colour" a third blue. "payable" is the control, stopping at
-- the first board that pays.
loadPluralBoard :: (Stack.HasCallStack) => Registry.Registry IO -> IO [Printing.Printing]
loadPluralBoard registry = do
  ogre <- fetchOrThrow registry "Treasonous Ogre"
  drum <- fetchOrThrow registry "Springleaf Drum"
  elves <- fetchOrThrow registry "Llanowar Elves"
  altar <- fetchOrThrow registry "Transmogrant Altar"
  star <- fetchOrThrow registry "Chromatic Star"
  pure ([ogre, ogre, drum, altar, star] <> replicate 4 elves)

-- What a claim-blind relaxation could not refuse: it counted the Drum's mana on
-- top of all eight Elves', where the Drum's tap takes one of them, so a {9}
-- walked every board until the relaxation counted the objects claims contend for.
loadDrumBoard :: (Stack.HasCallStack) => Registry.Registry IO -> IO [Printing.Printing]
loadDrumBoard registry = do
  drum <- fetchOrThrow registry "Springleaf Drum"
  elves <- fetchOrThrow registry "Llanowar Elves"
  pure (drum : replicate 8 elves)

generic :: Natural.Type.Natural -> ManaCost.ManaCost
generic n = ManaCost.MkManaCost [ManaSymbol.Generic n]

colored :: Color.Color -> Int -> ManaCost.ManaCost
colored color n = ManaCost.MkManaCost (replicate n (ManaSymbol.OfType (ManaType.Colored color)))

-- #9341: playouts of the search bot's (Search.rollout) under each policy,
-- from seat 1's first priority decision with a choice from turn 3 on in a
-- Kamahl's Temper mirror the random bot plays, at parun match's default budget;
-- the argument the playouts' count, each seeded by its index. Its time over
-- the count is the inverse of rollouts per second.
playouts :: Registry.Registry Identity.Identity -> GameState.GameState -> Playout.Playout -> Word.Word32 -> Integer
playouts registry gs policy count = Foldable.sum (fmap (playout registry gs policy) (takeWhile (<= count) [1 ..]))
{-# NOINLINE playouts #-}

-- One of 'playouts', seeded by `seed`.
playout :: Registry.Registry Identity.Identity -> GameState.GameState -> Playout.Playout -> Word.Word32 -> Integer
playout registry gs policy seed =
  let budget = SearchBudget.MkSearchBudget {SearchBudget.samples = 1, SearchBudget.turns = 0, SearchBudget.prompts = 300, SearchBudget.candidates = 0, SearchBudget.playout = policy, SearchBudget.mistakes = 0, SearchBudget.margin = 0, SearchBudget.finals = 0, SearchBudget.swings = 0, SearchBudget.method = SearchMethod.Flat}
   in Either.fromRight 0 (Identity.runIdentity (Play.Game.playing (seeded seed) (Search.rollout registry budget Weights.neutral (pure ()) Engine.resumePriority (PlayerId.MkPlayerId 0) [] gs)))

-- A generator keyed by `n` alone.
seeded :: Word.Word32 -> Generator.Generator
seeded n = Play.Generator.fromKey (Key.UnsafeKey (Seq.fromList (n : replicate 7 0)))

-- The game at that decision.
decisionIn :: (Stack.HasCallStack) => Registry.Registry Identity.Identity -> Deck.Deck -> IO GameState.GameState
decisionIn registry deck =
  let lifted = Registry.hoist Trans.lift registry
      capture = Answerer.MkAnswerer $ \asked -> case Asked.prompt asked of
        Prompt.ChooseAction decider pid menu
          | pid == PlayerId.MkPlayerId 0 && TurnRegisters.turnNumber (GameState.turn (Asked.game asked)) >= 3 && Search.searchable asked decider pid (Search.options menu) -> do
              Play.Game.underneath (State.put (Just (Asked.game asked)))
              Play.Game.stop (Text.pack "found")
        _ -> Answerer.unwrap (Play.Game.bot lifted) asked
      taken = snd (Identity.runIdentity (State.runStateT (Play.Game.run Program.foldProgramM lifted GameSettings.plain Limits.standard [] (Map.fromList [(Command.idOf 1, capture), (Command.idOf 2, capture)]) (seeded 3) Map.empty Nothing (Command.seated 1 (deck :| [deck]))) Nothing))
   in maybe (Exception.Extra.throw (userError "no decision from turn 3 on")) pure taken

main :: (Stack.HasCallStack) => IO ()
main = do
  config <- Harness.configured
  let dataRoot = Config.dataRoot config
      root = Registry.rootIn dataRoot
      decks = Decks.rootIn dataRoot
  registry <- Registry.fileRegistry root
  reference <- Registry.loadRoot root >>= Registry.defaultRegistry dataRoot
  temper <- Command.load reference (decks <> "/sets/10e/kamahls-temper.txt") >>= either (Exception.Extra.throw . userError . show) (pure . DeckList.deck)
  decided <- decisionIn reference temper
  deck <- loadRedDeck registry
  controlDeck <- loadControlDeck registry
  noAuraDeck <- loadNoAuraDeck registry
  dependentDeck <- loadDependentDeck registry
  independentDeck <- loadIndependentDeck registry
  mountain <- fetchOrThrow registry "Mountain"
  anthem <- fetchOrThrow registry "Glorious Anthem"
  piker <- fetchOrThrow registry "Goblin Piker"
  plural <- loadPluralBoard registry
  drum <- loadDrumBoard registry
  sorcerer <- fetchOrThrow registry "Apprentice Sorcerer"
  looter <- fetchOrThrow registry "Merfolk Looter"
  elves <- fetchOrThrow registry "Llanowar Elves"
  ants <- fetchOrThrow registry "Carrion Ants"
  vampire <- fetchOrThrow registry "Bloodthrone Vampire"
  hearse <- fetchOrThrow registry "Unlicensed Hearse"
  shade <- fetchOrThrow registry "Frozen Shade"
  angel <- fetchOrThrow registry "Serra Angel"
  behold <- fetchOrThrow registry "Behold the Sinister Six!"
  hinata <- fetchOrThrow registry "Hinata, Dawn-Crowned"
  named <- loadDistinctCreatures registry
  splinters <- fetchOrThrow registry "Bone Splinters"
  regent <- fetchOrThrow registry "Icefall Regent"
  swamp <- fetchOrThrow registry "Swamp"
  forest <- fetchOrThrow registry "Forest"
  signet <- fetchOrThrow registry "Rakdos Signet"
  guildmage <- fetchOrThrow registry "Simic Guildmage"
  alarm <- fetchOrThrow registry "Intruder Alarm"
  gond <- fetchOrThrow registry "Presence of Gond"
  bears <- fetchOrThrow registry "Grizzly Bears"
  dandan <- fetchOrThrow registry "Dandân"
  island <- fetchOrThrow registry "Island"
  ironworks <- fetchOrThrow registry "Krark-Clan Ironworks"
  stone <- fetchOrThrow registry "Mind Stone"
  sphere <- fetchOrThrow registry "Damping Sphere"
  ashnod <- fetchOrThrow registry "Ashnod's Altar"
  magus <- fetchOrThrow registry "Magus of the Moon"
  crossroads <- fetchOrThrow registry "Concordant Crossroads"
  steward <- fetchOrThrow registry "Steward of the Harvest"
  tropical <- fetchOrThrow registry "Tropical Island"
  Harness.defaultMain
    config
    [ Harness.whnf "playouts random 8" (playouts reference decided Playout.Random) 8,
      Harness.whnf "playouts greedy 8" (playouts reference decided Playout.Greedy) 8,
      Harness.whnf "playouts polar 8" (playouts reference decided Playout.Polar) 8,
      Harness.whnf "playouts classified 8" (playouts reference decided Playout.Classified) 8,
      -- #9339: a loop's cost by the size of the board it builds.
      Harness.whnf "intruder loop 25" (intruderLoop alarm gond bears) 25,
      Harness.whnf "intruder loop 50" (intruderLoop alarm gond bears) 50,
      Harness.whnf "intruder loop 100" (intruderLoop alarm gond bears) 100,
      -- #15219: a draw's cost beside a state trigger, and without one.
      Harness.whnf "draw 40 state trigger" (watchedDraws dandan island bears) 40,
      -- One already armed, which each draw's check weighs too.
      Harness.whnf "draw 40 armed state trigger" (watchedDraws dandan mountain bears) 40,
      Harness.whnf "draw 40 no state trigger" (watchedDraws bears island bears) 40,
      Harness.whnf "goldfish 2p" (goldfish deck) 0,
      Harness.whnf "casting 2p" (casting deck) 0,
      Harness.whnf "fighting 2p" (fighting deck) 0,
      Harness.whnf "fighting 2p aura" (fighting controlDeck) 0,
      -- The line above's paired control: same board, no Aura (loadNoAuraDeck).
      Harness.whnf "fighting 2p no aura" (fighting noAuraDeck) 0,
      Harness.whnf "casting 2p dependent" (casting dependentDeck) 0,
      -- The line above's paired control: same 13 cards, no movable layer
      -- (loadIndependentDeck).
      Harness.whnf "casting 2p independent" (casting independentDeck) 0,
      -- #435: every cast of 40 cards in hand over 40 creatures and 3 anthems.
      Harness.whnf "castable 40" (castableCount True mountain anthem piker) 40,
      -- The line above's paired control: the same question card by card.
      Harness.whnf "castable 40 unshared" (castableCount False mountain anthem piker) 40,
      -- #15062: three statics lending the abilities of cards in exile.
      Harness.whnf "castable 10 lend" (castableCount True mountain steward angel) 10,
      -- The line above's paired control: a plain keyword grant.
      Harness.whnf "castable 10 grant" (castableCount True mountain crossroads angel) 10,
      -- #15371: n anthems over 20 creatures.
      Harness.whnf "project 40 anthems" (projectedCount anthem bears) 40,
      Harness.whnf "project 80 anthems" (projectedCount anthem bears) 80,
      -- The two lines above' paired control: creatures for the anthems.
      Harness.whnf "project 40 no anthems" (projectedCount piker bears) 40,
      Harness.whnf "project 80 no anthems" (projectedCount piker bears) 80,
      Harness.whnf "payable plural payable" (payable plural (generic 4)) 0,
      Harness.whnf "payable plural short" (payable plural (generic 14)) 0,
      Harness.whnf "payable plural far short" (payable plural (generic 40)) 0,
      Harness.whnf "payable plural off colour" (payable plural (colored Color.Blue 3)) 0,
      Harness.whnf "payable drum short" (payable drum (generic 9)) 0,
      -- #1448: every activation of 40 and of 80 targeted abilities.
      Harness.whnf "legal actions 40" (legalActionCount sorcerer) 40,
      Harness.whnf "legal actions 80" (legalActionCount sorcerer) 80,
      -- The two lines above' paired control: the same boards, the ability
      -- targeting nothing (Merfolk Looter).
      Harness.whnf "legal actions 40 untargeted" (legalActionCount looter) 40,
      Harness.whnf "legal actions 80 untargeted" (legalActionCount looter) 80,
      -- #6432's four shapes, each at 40 and 80. Mana sources: every Elf's mana
      -- ability, asked by both mana-source sweeps.
      Harness.whnf "legal actions 40 mana sources" (legalActionCountOf [elves] []) 40,
      Harness.whnf "legal actions 80 mana sources" (legalActionCountOf [elves] []) 80,
      -- A cost with mana: Carrion Ants' {1}, beside a Mountain apiece.
      Harness.whnf "legal actions 40 mana cost" (legalActionCountOf [ants, mountain] []) 40,
      Harness.whnf "legal actions 80 mana cost" (legalActionCountOf [ants, mountain] []) 80,
      -- A cost sacrificing another permanent: Bloodthrone Vampire's.
      Harness.whnf "legal actions 40 sacrifice" (legalActionCountOf [vampire] []) 40,
      Harness.whnf "legal actions 80 sacrifice" (legalActionCountOf [vampire] []) 80,
      -- A cost tapping other permanents: Unlicensed Hearse's crew 2, which no
      -- 0-power Hearse can pay, beside its "from a single graveyard" slots
      -- over as many graveyard cards.
      Harness.whnf "legal actions 40 crew" (legalActionCountOf [hearse] [mountain]) 40,
      Harness.whnf "legal actions 80 crew" (legalActionCountOf [hearse] [mountain]) 80,
      -- #6552's shapes. An unpayable mana cost: Frozen Shade's {B} beside a
      -- Mountain apiece, which Mana.ceilingAdmits refuses.
      Harness.whnf "legal actions 40 unpayable" (legalActionCountOf [shade, mountain] []) 40,
      Harness.whnf "legal actions 80 unpayable" (legalActionCountOf [shade, mountain] []) 80,
      -- A graveyard of cards printing keywords that permit no cast there:
      -- Serra Angel's, beside a Mountain apiece.
      Harness.whnf "legal actions 40 buried keywords" (legalActionCountOf [mountain] [angel]) 40,
      Harness.whnf "legal actions 80 buried keywords" (legalActionCountOf [mountain] [angel]) 80,
      -- #6605: a graveyard of cards printing a static that functions only on
      -- the battlefield: Glorious Anthem's, beside a Mountain apiece.
      Harness.whnf "legal actions 40 buried statics" (legalActionCountOf [mountain] [anthem]) 40,
      Harness.whnf "legal actions 80 buried statics" (legalActionCountOf [mountain] [anthem]) 80,
      -- #8644: a different-names slot over 20 and 40 cards, each its own name.
      Harness.whnf "legal actions 20 different names" (differentNamesCount behold hinata named) 20,
      Harness.whnf "legal actions 40 different names" (differentNamesCount behold hinata named) 40,
      -- #15213: a cost that reads its targets, over 40 and 80 of them.
      Harness.whnf "legal actions 40 taxed targets" (taxedTargetsCount splinters swamp piker regent) 40,
      Harness.whnf "legal actions 80 taxed targets" (taxedTargetsCount splinters swamp piker regent) 80,
      -- The two lines above' paired control: a Goblin Piker for the Regent, so
      -- nothing reads the targets.
      Harness.whnf "legal actions 40 untaxed targets" (taxedTargetsCount splinters swamp piker piker) 40,
      Harness.whnf "legal actions 80 untaxed targets" (taxedTargetsCount splinters swamp piker piker) 80,
      -- #9184's shapes. A cost only a filter pays: Frozen Shade's {B} beside a
      -- Mountain and a Rakdos Signet apiece, which plainPayable leaves to the
      -- walk. Interchangeable Signets are one class of boards and one ordering
      -- (#9226).
      Harness.whnf "legal actions 4 signet" (legalActionCountOf [shade, mountain, signet] []) 4,
      Harness.whnf "legal actions 8 signet" (legalActionCountOf [shade, mountain, signet] []) 8,
      Harness.whnf "legal actions 40 signet" (legalActionCountOf [shade, mountain, signet] []) 40,
      -- The three lines above' paired control: a Swamp for the Mountain, so the
      -- plain sources pay.
      Harness.whnf "legal actions 4 signet plain" (legalActionCountOf [shade, swamp, signet] []) 4,
      Harness.whnf "legal actions 8 signet plain" (legalActionCountOf [shade, swamp, signet] []) 8,
      Harness.whnf "legal actions 40 signet plain" (legalActionCountOf [shade, swamp, signet] []) 40,
      -- #15224: an unpayable {B} beside a sacrifice for mana, which
      -- Cost.madeFirst walks where what it could take holds a source back: no
      -- such permanent, one, and one whose loss changes what every land makes.
      Harness.whnf "legal actions 4 outlet" (legalActionCountOf [shade, mountain, ironworks, stone] []) 4,
      Harness.whnf "legal actions 4 outlet sphere" (legalActionCountOf [shade, mountain, ironworks, sphere] []) 4,
      Harness.whnf "legal actions 4 outlet magus" (legalActionCountOf [shade, tropical, ashnod, magus] []) 4,
      -- A jointly judged mode: Simic Guildmage's "another target creature with
      -- the same controller", beside two Forests apiece.
      Harness.whnf "legal actions 40 joint modes" (legalActionCountOf [guildmage, forest, forest] []) 40,
      Harness.whnf "legal actions 80 joint modes" (legalActionCountOf [guildmage, forest, forest] []) 80
    ]
