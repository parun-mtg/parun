{-# LANGUAGE Safe #-}

-- CR 607.2d / 109.5: the Filter.Context a source's OWN ability is matched in,
-- with every answer the board gives about that source filled in one place --
-- its host (CR 303.4b), its owner (CR 108.3), what it put onto the battlefield
-- (CR 400.7), what its effects moved counters on (CR 607.1), what it exiled
-- (CR 607.2a) and every choice it made as it entered (CR 614.1c) or while
-- resolving (CR 608.2d) -- so no position can fill one and forget another.
--
-- Not the source's power, toughness, mana value, colours or names: those are
-- projected characteristics, and this module sits below Parun.Engine.Projection,
-- whose layer fold (CR 613) builds its own contexts here.
-- Parun.Engine.Projection.sourceContext, framedBy and framedWith add them, and
-- every caller outside the fold goes through those instead.
module Parun.Engine.SourceContext where

import qualified Control.Monad as Monad
import qualified Data.Foldable as Foldable
import qualified Data.List.NonEmpty as NonEmpty
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Parun.Engine.Battle as Battle
import qualified Parun.Engine.Binding as Binding
import qualified Parun.Engine.Count as Count
import qualified Parun.Engine.Defender as Defender
import qualified Parun.Engine.Filter as Filter
import qualified Parun.Engine.Game as Game
import qualified Parun.Engine.Plane as Plane
import qualified Parun.Engine.Players as Players
import qualified Parun.Engine.Turn as Turn
import qualified Parun.Types.Acquisition as Acquisition
import qualified Parun.Types.Chosen as Chosen
import qualified Parun.Types.Combat as Combat
import qualified Parun.Types.CounterLink as CounterLink
import qualified Parun.Types.EntryLink as EntryLink
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.LastKnown as LastKnown
import qualified Parun.Types.Object as Object
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.PlayerRole as PlayerRole
import qualified Parun.Types.Scratch as Scratch
import qualified Parun.Types.SourceChoices as SourceChoices
import qualified Parun.Types.SourcePlayer as SourcePlayer
import qualified Parun.Types.TurnRegisters as TurnRegisters

-- | Filter.contextFor framed by `source`, with every source-derived field
-- filled (framedBy), objects read through `viewOf`.
sourceContext :: Count.ViewOf -> GameState.GameState -> Maybe PlayerId.PlayerId -> ObjectId.ObjectId -> Filter.Context
sourceContext viewOf gs perspective source =
  framedBy viewOf source gs (Filter.contextIn gs perspective (Just source))

-- | sourceContext for one of `source`'s STATIC abilities (CR 604.1): an "as
-- long as" clause (CR 611.3a) or a characteristic-defining P/T (CR 604.3). A
-- static ability has no resolution to bind a slot, so its slot objects are the
-- ones the engine stamped on the object itself: Wood Elemental's
-- Binding.sacrificedAsEntered, Hellkite Hatchling's Binding.devoured -- and
-- CR 113.7's source slot (Count.withSourceSlot), so Entropic Specter's CDA reads
-- the player it chose; data/scenarios/entropic-specter-is-as-big-as-the-hand-of-the-opponent-it-chose.json
-- proves it. Parun.AbilitySlotLintSpec's "every slot a static ability reads is
-- one its frame seeds" holds a condition to them.
staticContext :: Count.ViewOf -> GameState.GameState -> Maybe PlayerId.PlayerId -> ObjectId.ObjectId -> Filter.Context
staticContext viewOf gs perspective source =
  Count.withSourceSlot (sourceContext viewOf gs perspective source) {Filter.slotObjects = foldMap (Binding.slotObjects . Object.bindings) (Game.lookupObject source gs)}

-- | `context` with every source-derived field of `source` filled, its choices
-- read live through CR 608.2h's last known information (choicesOf), for the
-- abilities it has now (Game.acquisitionOf). Leaves
-- `Filter.source` alone, so a caller whose IsSource names nothing keeps that.
framedBy :: Count.ViewOf -> ObjectId.ObjectId -> GameState.GameState -> Filter.Context -> Filter.Context
framedBy viewOf source gs = framedWith viewOf (choicesOf (Game.acquisitionOf source gs) source gs) source gs

-- | framedBy with the choices supplied: what a stored effect baked as it began
-- (CR 608.2h), in place of the source's current ones. Every other field is
-- still read off the board, the entrants under the choices' acquisition. All
-- are thunks: a filter that names none of their atoms forces none of them.
-- `viewOf` is the caller's: the layer fold's bounded view inside CR 613,
-- Projection's full one outside it.
framedWith :: Count.ViewOf -> SourceChoices.SourceChoices -> ObjectId.ObjectId -> GameState.GameState -> Filter.Context -> Filter.Context
framedWith viewOf choices source gs context =
  (withChoices choices context)
    { -- CR 901.12c: a planar source's "you" is the planar team.
      Filter.youIsTeam = Plane.readsYouAsTeam source gs,
      -- CR 608.2h / 113.7a: a source that has left still names the host it
      -- had as it left.
      Filter.sourceAttachedTo = Game.hostWithLastKnown source gs,
      -- CR 607.2f: a word's choosers under the choices' acquisition (CR 607.5).
      Filter.sourcePlayers =
        let acquisition = SourceChoices.acquisition choices
            positions = foldMap (Set.fromList . Map.elems) (Game.choiceWithLastKnown Chosen.NumberBy acquisition source gs)
            named = [SourcePlayer.Enchanted, SourcePlayer.HostController, SourcePlayer.Chosen, SourcePlayer.Defending, SourcePlayer.Attacking, SourcePlayer.AttackedThisTurn, SourcePlayer.Owner] <> fmap SourcePlayer.LastChoseWord (Set.toList positions)
         in Map.filter (not . Set.null) (Map.fromList (fmap (\which -> (which, sourcePlayersWithLastKnown (const viewOf) acquisition which source gs)) named)),
      -- CR 108.3 fixes an owner when the game starts, so a live read; a source
      -- the state no longer holds answers Nothing.
      Filter.sourceOwner = fmap Object.owner (Game.lookupObject source gs),
      -- CR 607.5: only those the abilities doing the reading put there, and
      -- for a delayed ability only those the resolution that created it put
      -- there (CR 603.7, 608.2c: "this way").
      Filter.sourceEntrants = Map.keysSet (Map.filter (Foldable.any (readsEntrant choices source)) (GameState.enteredWith gs)),
      -- CR 607.5: the same acquisition's counter links.
      Filter.sourceCountered = Map.filter (not . Set.null) (fmap (Set.map CounterLink.moved . Set.filter (\link -> CounterLink.source link == source && CounterLink.acquisition link == SourceChoices.acquisition choices)) (GameState.counteredWith gs)),
      -- CR 607.2a / 607.1d: the cards in exile now (CR 400.7) linked to the
      -- source.
      Filter.sourceExiled = Map.mapMaybe (Game.linkSeenBy source gs) (Map.restrictKeys (GameState.exiledWith gs) (GameState.exile gs)),
      -- CR 406.1: every card in exile, for a group anchor over that pool,
      -- whose nest reads sourceExiled above.
      Filter.exiledViews = Seq.fromList (Maybe.mapMaybe viewOf (Foldable.toList (GameState.exile gs))),
      -- CR 401.2: the top card of every library, for a group anchor over that
      -- pool (Skybreen); a top CR 401.5 holds back is none, per the
      -- docs/decisions/whether-a-librarys-held-back-top-card-is-its-top-card.md.
      Filter.libraryTopViews = Seq.fromList (Maybe.mapMaybe (\pid -> Game.shownTop pid gs >>= viewOf) (Map.keys (GameState.players gs))),
      -- CR 601.2i / 801.11: every spell cast this turn in range, for a group anchor over that
      -- pool (Mana Maze); framedBySlots reads it too.
      Filter.castViews = Count.castViewsThisTurn viewOf context gs,
      -- CR 405.1: every stack's objects (Game.allStacks), for TargetedBy.
      Filter.stackViews = Seq.fromList (Maybe.mapMaybe viewOf (Game.allStacks gs)),
      -- CR 109.2: the permanents the reader sees (seenPermanents), for a
      -- group anchor over that pool, whose nest reads sourceAttachedTo above
      -- (Konda's Banner's "equipped creature"); framedBySlots' reading, which
      -- overrides this one where it frames a resolution.
      Filter.battlefieldViews = Seq.fromList (Maybe.mapMaybe viewOf (seenPermanents (Filter.controller Monad.<=< viewOf) context gs)),
      -- CR 607.2d: the objects the source last chose under the choices'
      -- acquisition, read off the board as sourceExiled is.
      Filter.sourceChosenObjects = Maybe.fromMaybe Set.empty (Game.choiceWithLastKnown Chosen.Objects (SourceChoices.acquisition choices) source gs),
      -- CR 508.5, for a source that is attacking or was removed from combat,
      -- and CR 506.4e's protector for a planeswalker that became only a
      -- battle, whose card types `viewOf` answers. data/scenarios/
      -- planeswalker-combat's "swathcutter-giant" scenario proves it for an
      -- ability's own resolution, and its "gaeas-liege" one inside the layer
      -- fold.
      Filter.defendingPlayers = Maybe.maybeToList (Defender.defendingPlayerOf (const viewOf) source gs),
      -- CR 110.2: each player's view, its board atoms baked for that player,
      -- for Filter.HeldByMatching (Sheltering Prayers' "as long as that player
      -- controls three or fewer lands").
      Filter.holderMatches = \matchContext pid f -> Count.playerMatches viewOf matchContext gs f pid
    }

-- | CR 109.2 / 801.11: the permanents a reader sees -- every one but a batch
-- still entering (CR 614.12, Scratch.enteringBeside), within the ability's
-- reach (Count.reachOf). `ctrl` answers each permanent's controller: the layer
-- fold's running one inside it. Filter.Context.battlefieldViews, so every
-- AnchorPool.Permanents reader; data/scenarios' cr-801-11 Barrin's Unmaking,
-- Heroic Defiance and Cornered Market cases prove it.
seenPermanents :: (ObjectId.ObjectId -> Maybe PlayerId.PlayerId) -> Filter.Context -> GameState.GameState -> [ObjectId.ObjectId]
seenPermanents ctrl context gs =
  let reach = Count.reachOf context gs
   in filter
        (\oid -> Foldable.all (\you -> Game.objectInRangeBy Game.inRangeOf ctrl (\o -> Battle.protectorOf o gs) you oid gs) reach)
        (Set.toList (Set.difference (GameState.battlefield gs) (Scratch.enteringBeside (GameState.scratch gs))))

-- | The choices `source`'s abilities acquired as `acquisition` have made so
-- far (CR 607.5), carrying that acquisition, through CR 608.2h's last known
-- information; what a stored effect bakes as it begins.
choicesOf :: Acquisition.Acquisition -> ObjectId.ObjectId -> GameState.GameState -> SourceChoices.SourceChoices
choicesOf acquisition source gs =
  SourceChoices.MkSourceChoices
    { SourceChoices.names = Maybe.fromMaybe Map.empty (Game.choiceWithLastKnown Chosen.Names acquisition source gs),
      SourceChoices.colors = Maybe.fromMaybe Set.empty (Game.choiceWithLastKnown Chosen.Colors acquisition source gs),
      SourceChoices.subtype = Game.choiceWithLastKnown Chosen.Subtype acquisition source gs,
      SourceChoices.cardType = Game.choiceWithLastKnown Chosen.CardType acquisition source gs,
      SourceChoices.number = NonEmpty.last <$> Game.choiceWithLastKnown Chosen.Number acquisition source gs,
      SourceChoices.acquisition = acquisition,
      SourceChoices.resolution = Nothing
    }

-- | `context` with these choices as the source's: CR 105.2's colours, CR
-- 205.3's subtype, CR 201.4's names and CR 607.2d's number, and the
-- acquisition they belong to (CR 607.5).
withChoices :: SourceChoices.SourceChoices -> Filter.Context -> Filter.Context
withChoices choices context =
  context
    { Filter.sourceChosenColors = SourceChoices.colors choices,
      Filter.sourceChosenSubtype = SourceChoices.subtype choices,
      Filter.sourceChosenCardType = SourceChoices.cardType choices,
      Filter.sourceChosenNumber = SourceChoices.number choices,
      Filter.sourceChosenNames = SourceChoices.names choices,
      Filter.sourceAcquisition = Just (SourceChoices.acquisition choices)
    }

-- | CR 607.5 / 603.7: whether a reader framed by `choices` of `source` reads
-- this entry link: the same source and acquisition, and the resolution that
-- made it where the reader names one.
readsEntrant :: SourceChoices.SourceChoices -> ObjectId.ObjectId -> EntryLink.EntryLink -> Bool
readsEntrant choices source link =
  EntryLink.source link == source
    && EntryLink.acquisition link == SourceChoices.acquisition choices
    && Foldable.all (== EntryLink.resolution link) (SourceChoices.resolution choices)

-- | CR 303.4b / 508.1b / 508.5 / 607.2d / 607.2f: the players this object names as
-- `which`, live off the board -- the ONE reading every SourcePlayer carrier
-- goes through. Empty where it enchants, attacks or chose nobody. `viewOf`
-- answers CR 506.4e's battle question for Defending.
sourcePlayersOf :: (GameState.GameState -> Count.ViewOf) -> SourcePlayer.SourcePlayer -> ObjectId.ObjectId -> GameState.GameState -> Set.Set PlayerId.PlayerId
sourcePlayersOf viewOf which oid gs = case which of
  SourcePlayer.Enchanted -> foldMap Set.singleton (Game.enchantedPlayerOf oid gs)
  SourcePlayer.HostController -> foldMap Set.singleton (Filter.controller =<< viewOf gs =<< Game.hostOf oid gs)
  SourcePlayer.Chosen -> foldMap Game.chosenPlayersAmong (Game.currentChoice Chosen.Players oid gs)
  SourcePlayer.LastChoseWord n -> Game.lastChoseWord n (Game.currentChoice Chosen.NumberBy oid gs)
  SourcePlayer.Defending -> foldMap Set.singleton (Defender.defendingPlayerOf viewOf oid gs)
  SourcePlayer.Attacking -> attackingPlayersOf viewOf oid gs
  SourcePlayer.AttackedThisTurn -> Players.attackedThisTurnBy oid gs
  SourcePlayer.Owner -> foldMap (Set.singleton . Object.owner) (Game.lookupObject oid gs)

-- | CR 805.10c: the attacking players an ability of this creature may mean:
-- the controllers of the attackers it is blocking, of those it was blocking as
-- it left (CR 608.2h), of any it has blocked this combat, or, blocking none,
-- every attacking player. The ability's controller chooses among several. The
-- second read is a fence: no scenario moves a block and then kills the blocker,
-- where the third would answer too widely. The
-- scenarios cr-805-10c-souls-of-the-faultless-drains-the-controller-of-the-attacker-it-blocks,
-- cr-608-2h-souls-of-the-faultless-killed-by-its-attacker-still-drains-that-attacker-s-controller,
-- cr-805-10c-souls-of-the-faultless-drains-the-controller-of-an-attacker-removed-from-combat
-- and cr-805-10c-an-attacking-souls-of-the-faultless-has-its-controller-choose-the-attacking-player
-- prove it.
attackingPlayersOf :: (GameState.GameState -> Count.ViewOf) -> ObjectId.ObjectId -> GameState.GameState -> Set.Set PlayerId.PlayerId
attackingPlayersOf viewOf oid gs =
  let combat = TurnRegisters.combat (GameState.turn gs)
      blocked =
        [ Foldable.fold (Game.blockingOf oid gs),
          Foldable.fold (LastKnown.blocking =<< Game.lastKnownOf oid gs),
          Map.keysSet (Map.filter (Set.member oid) (Combat.blockedBy combat))
        ]
      controllers = Set.fromList . Maybe.mapMaybe (viewOf gs Monad.>=> Filter.controller) . Set.toList
   in Maybe.fromMaybe (Set.fromList (Turn.roleHolders PlayerRole.Active gs)) (Foldable.find (not . Set.null) (fmap controllers blocked))

-- sourcePlayersOf through CR 608.2h / 603.10a: an Aura that has left still names
-- the player it enchanted as it left, and a source still names the words its
-- choosers last chose under `acquisition` (CR 607.5). A chosen player is read
-- live, so a scheme abandoned and set in motion again, a new object (CR 400.9),
-- has chosen nobody until it chooses. A defending player is CR 508.5's either
-- way: the combat record outlives the attacker, and the turn's log every attack.
sourcePlayersWithLastKnown :: (GameState.GameState -> Count.ViewOf) -> Acquisition.Acquisition -> SourcePlayer.SourcePlayer -> ObjectId.ObjectId -> GameState.GameState -> Set.Set PlayerId.PlayerId
sourcePlayersWithLastKnown viewOf acquisition which oid gs = case which of
  SourcePlayer.Enchanted -> foldMap Set.singleton (Game.enchantedPlayerWithLastKnown oid gs)
  SourcePlayer.HostController -> foldMap Set.singleton (Filter.controller =<< viewOf gs =<< Game.hostWithLastKnown oid gs)
  SourcePlayer.Chosen -> foldMap Game.chosenPlayersAmong (Game.currentChoice Chosen.Players oid gs)
  SourcePlayer.LastChoseWord n -> Game.lastChoseWord n (Game.choiceWithLastKnown Chosen.NumberBy acquisition oid gs)
  SourcePlayer.Defending -> foldMap Set.singleton (Defender.defendingPlayerOf viewOf oid gs)
  SourcePlayer.Attacking -> attackingPlayersOf viewOf oid gs
  SourcePlayer.AttackedThisTurn -> Players.attackedThisTurnBy oid gs
  SourcePlayer.Owner -> foldMap Set.singleton (Game.liveOrLastKnown Object.owner LastKnown.owner oid gs)
