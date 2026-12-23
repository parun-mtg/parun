{-# LANGUAGE Safe #-}

-- | CR 702.131 ascend and CR 702.195 storied: two keywords whose whole content is
-- a rest-of-game mark on a PLAYER, and the checks that grant each.
--
-- Parun.Engine.Speed's sibling, and for its reason: rule 702 states these
-- abilities in the rulebook, so casing on Keyword.Ascend and Keyword.Storied here
-- is casing on the RULEBOOK, which Parun.Types.Keyword's own comment licenses.
-- Nothing here asks which EFFECT anything came from.
--
-- Where it DIVERGES from speed is that neither rule is a state-based action.
-- Both are static abilities -- "any time you control ... you have ..." -- so the
-- check runs after every action of a resolution (Resolve.Common.observeAction),
-- whose later instructions read the mark, and in Engine.performSettle for
-- everything else. CR 702.131d and CR 702.195c put the reapplication of
-- continuous effects after the gain and before the trigger check, so the board an
-- event's triggers are checked against (Event.Trigger.battlefieldCandidates) is
-- sampled with the marks it owes granted (`owing`).
-- data/scenarios/player-designation's cr-702-131b-*, cr-702-131d-* and
-- cr-702-195c-* scenarios prove them.
--
-- CR 702.131a is the third check here, and the one that is NOT continuous:
-- ascend on an instant or sorcery is a SPELL ability, performed once as the spell
-- resolves (`ascendOnSpellResolution`, called from Parun.Engine.Resolve).
module Parun.Engine.PlayerDesignation where

import qualified Control.Monad as Monad
import qualified Control.Monad.Trans.State.Strict as State
import qualified Data.Foldable as Foldable
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Set as Set
import qualified Parun.Engine.Game as Game
import qualified Parun.Engine.Keyword as Keyword.Engine
import qualified Parun.Engine.Plane as Plane
import qualified Parun.Engine.Projection as Projection
import qualified Parun.Engine.Projection.View as Projection
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.Game as Game.Type
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.Player as Player
import qualified Parun.Types.PlayerDesignation as PlayerDesignation
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.ProjectedCharacteristics as PC
import qualified Parun.Types.Scratch as Scratch
import qualified Parun.Types.Subtype as Subtype
import qualified Parun.Types.Supertype as Supertype

-- | CR 702.131b \/ 702.195a, checked after an action of a resolution and at a CR
-- 117.5 boundary: grant every mark a player is owed. Reports whether it granted any, which is what keeps
-- Engine.performSettle's loop going -- a mark gained here turns on the "as long
-- as you have" clauses that read it, and CR 702.131d\/702.195c want those applied
-- before triggers are checked. `pcs` is the current state's whole-board
-- projection.
settle :: Map.Map ObjectId.ObjectId PC.ProjectedCharacteristics -> Game.Type.Game Bool
settle pcs = do
  owed <- State.gets (owing pcs)
  Foldable.for_ owed State.put
  pure (Maybe.isJust owed)

-- | `gs` with every mark a player is owed granted, or Nothing when none is.
owing :: Map.Map ObjectId.ObjectId PC.ProjectedCharacteristics -> GameState.GameState -> Maybe GameState.GameState
owing pcs gs = case gaining pcs gs of
  [] -> Nothing
  gains -> Just (Foldable.foldl' (\acc (pid, mark) -> grant pid mark acc) gs gains)

-- | The CONDITION half of both rules, read off the pre-pass projection so every
-- gain in one settle judges the same board.
--
-- The PROJECTED keywords and types, never the printed ones, for the reason
-- Speed.startingEngines states: the layer system grants and removes both, and a
-- permanent whose rules text CR 305.7 stripped carries neither word any more.
--
-- Membership of the carrier, not a count: both rules ask whether "you control"
-- such a carrier, so a second copy grants nothing extra -- and neither rule can
-- grant a mark twice, the "you don't have" clause being a standing guard rather
-- than a one-shot.
--
-- The carriers are the permanents each player controls and the face-up plane
-- or phenomenon cards in the command zone, each carried by every player its
-- "you" names, who count their permanents together (CR 901.6, CR 901.12c:
-- Plane.planarYous). The Golden City of Orazca's rulings read its ascend as a
-- permanent's.
-- data/scenarios/planechase/the-golden-city-of-orazca-blesses-its-planar-controller-with-ten-permanents.json
-- and
-- data/scenarios/planechase/cr-901-12c-the-golden-city-of-orazca-blesses-the-planar-team-for-its-ten-permanents.json
-- prove it.
--
-- Nobody gains one while a permanent's as-enters effects run (CR 614.12): it is
-- on the battlefield here before the entry is over. A fence: what a card in
-- data/cards/ gives up as it enters goes in one instruction (Overlaid Terrain).
--
-- Ascending, and the two rules in a fixed order, so the pass's writes are
-- deterministic.
gaining :: Map.Map ObjectId.ObjectId PC.ProjectedCharacteristics -> GameState.GameState -> [(PlayerId.PlayerId, PlayerDesignation.PlayerDesignation)]
gaining pcs gs =
  let battlefield = Set.toList (GameState.battlefield gs)
      -- Hoisted, as Event.Trigger.stateTriggersOn's is: per permanent, the
      -- grant walk cost the square of the board (#9339).
      grants = Projection.controlGrants gs
      controlled = Maybe.mapMaybe (\oid -> fmap ((,) oid) (Projection.controllerOfGiven grants oid gs)) battlefield
      -- CR 901.12c: a face-up planar card's "you" is the planar team
      -- (Plane.planarYous): the team's permanents count, and each member gets
      -- the mark.
      planar =
        do
          oid <- Set.toAscList (GameState.command gs)
          Monad.guard (Plane.isPlanarCard oid gs)
          Just obj <- [Game.lookupObject oid gs]
          pure (Plane.planarYous oid (Plane.commandControllerOf oid obj gs) gs, Projection.keywordsOf oid gs)
      carriers =
        ( do
            (oid, c) <- controlled
            Just pc <- [Map.lookup oid pcs]
            pure ([c], PC.keywords pc)
        )
          <> planar
      counted matches pid =
        Foldable.length
          (fmap (\(_, _) -> ()) (filter (\(oid, c) -> (c == pid) && maybe False matches (Map.lookup oid pcs)) controlled))
      holds pid mark = maybe False (Set.member mark . Player.designations) (Map.lookup pid (GameState.players gs))
      owed :: Keyword.Keyword -> PlayerDesignation.PlayerDesignation -> Int -> (PC.ProjectedCharacteristics -> Bool) -> [(PlayerId.PlayerId, PlayerDesignation.PlayerDesignation)]
      owed kw mark threshold matches =
        fmap (\pid -> (pid, mark)) (filter (\pid -> not (holds pid mark) && Foldable.any (\(yous, kws) -> Foldable.elem pid yous && Map.member kw kws && Foldable.sum (fmap (counted matches) yous) >= threshold) carriers) (Map.keys (GameState.players gs)))
   in if Map.null (Scratch.enteringSubjects (GameState.scratch gs))
        then
          owed Keyword.Ascend PlayerDesignation.CitysBlessing citysBlessingThreshold (const True)
            <> owed Keyword.Storied PlayerDesignation.EnduringStory 3 storyMaterial
        else []

-- | CR 702.195a's filter: "permanents that are artifacts, Sagas, and\/or
-- legendary". A disjunction over three different characteristics -- a card type,
-- a subtype and a supertype -- which is why it is spelled out rather than folded
-- into one membership test.
storyMaterial :: PC.ProjectedCharacteristics -> Bool
storyMaterial pc =
  Set.member CardType.Artifact (PC.cardTypes pc)
    || Set.member Subtype.Saga (PC.subtypes pc)
    || Set.member Supertype.Legendary (PC.supertypes pc)

-- | The ACTION half of both rules: "you get\/have [the mark] for the rest of the
-- game". A set-insert and nothing else -- CR 702.131c and CR 702.195b give each
-- mark no rules meaning beyond being a marker, and no rule takes either back.
grant :: PlayerId.PlayerId -> PlayerDesignation.PlayerDesignation -> GameState.GameState -> GameState.GameState
grant pid mark gs =
  gs {GameState.players = Map.adjust (\p -> p {Player.designations = Set.insert mark (Player.designations p)}) pid (GameState.players gs)}

-- | CR 702.131a, ascend's OTHER half: the spell ability an instant or sorcery
-- with ascend performs as it resolves -- "if you control ten or more permanents
-- and you don't have the city's blessing, you get the city's blessing for the
-- rest of the game".
--
-- A one-shot rather than `settle`'s standing check, which is the whole of what
-- rule 702.131a differs from rule 702.131b by: reaching ten permanents later in
-- the turn grants nothing, the spell having already resolved. Nothing loops on
-- the result for that reason.
--
-- The keyword AND the card types are read off the projection rather than off the
-- printed face, `gaining`'s reading of CR 613.1f and CR 613.1d: a spell granted
-- ascend by an ability-adding effect ascends and one stripped by an
-- ability-removing effect does not, and layer 4 is what says which card types
-- the resolving object has.
-- `Keyword.Engine.isSpellCard` is the same classification rule 702.55a's two
-- halves are told apart by.
--
-- That type test is a REGRESSION FENCE rather than a proven behaviour: the only
-- object it excludes is a resolving PERMANENT spell with ascend, and every board
-- that has one hands `settle` the same mark an instant later, so no gameplay-level
-- assertion can tell the two apart. Rule 702.131a's own wording is what it rests
-- on.
ascendOnSpellResolution :: ObjectId.ObjectId -> PlayerId.PlayerId -> Game.Type.Game ()
ascendOnSpellResolution oid controller =
  let controls gs =
        Foldable.length
          (Monad.void (filter (\oid' -> Projection.controllerOf oid' gs == Just controller) (Set.toList (GameState.battlefield gs))))
   in do
        gs <- State.get
        let ascends =
              Map.member Keyword.Ascend (Projection.keywordsOf oid gs)
                && Keyword.Engine.isSpellCard (Projection.cardTypesOf oid gs)
            -- "You don't have the city's blessing" is a guard the set-insert would not
            -- need; it is here because rule 702.131a states it, and because a second
            -- grant must stay unobservable.
            unblessed = not (maybe False (Set.member PlayerDesignation.CitysBlessing . Player.designations) (Map.lookup controller (GameState.players gs)))
        Monad.when (ascends && unblessed && controls gs >= citysBlessingThreshold) $
          State.modify' (grant controller PlayerDesignation.CitysBlessing)

-- | CR 702.131a's and CR 702.131b's shared "ten or more permanents". One constant
-- so the spell half and the static half cannot drift apart.
citysBlessingThreshold :: Int
citysBlessingThreshold = 10
