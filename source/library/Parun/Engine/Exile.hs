{-# LANGUAGE Safe #-}

-- | Who may LOOK at a card in exile (CR 406.3), and which exiled cards a player
-- may therefore be offered (CR 406.4). Both questions are per-player, so no
-- flag on the object alone answers either.
--
-- This is the closed half: Object.foretold is rulebook, and Object.exileLookers
-- is read without asking which effect wrote it. Nothing here asks which CARD is
-- in exile.
module Parun.Engine.Exile where

import qualified Control.Monad as Monad
import qualified Data.Foldable as Foldable
import qualified Data.List as List
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Set as Set
import qualified Numeric.Natural as Natural
import qualified Parun.Engine.Game as Game
import qualified Parun.Engine.PlayerEffect as PlayerEffect
import qualified Parun.Engine.Projection.View as View
import qualified Parun.Engine.Shown as Shown
import qualified Parun.Types.ExileLink as ExileLink
import qualified Parun.Types.ExileLooker as ExileLooker
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.Links as Links
import qualified Parun.Types.Object as Object
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.Pile as Pile
import qualified Parun.Types.PlayerId as PlayerId

-- | CR 406.3: may this player look at this exiled card?
--
-- The rule's default is YES for every player, so the whole question is
-- Object.exiledFaceDown, the rider that overrides it.
--
-- CR 702.143a and CR 702.143d let a foretold card's OWNER look at it, so the
-- Object.foretold stamp Parun.Engine.Foretell writes IS the permission.
--
-- The foretold arm stays DERIVED rather than stored: the permission runs until
-- the card leaves exile, and CR 400.7's fresh incarnation clears the stamp at
-- that same moment. CR 406.3's OTHER ending, the card joining a shuffled pile,
-- has nothing to end: a card that shuffles such a pile (Parallel Thoughts,
-- Ghastly Conscription) does so in the resolution that exiles it, and none
-- grants a look at it first.
--
-- Object.exileLookers is rule 406.3's OTHER grant, the one an instruction
-- makes. ExileLooker.ThePlayer is stored because the rule keeps it alive past
-- that instruction, leaving nothing to derive it from. It names a player who
-- need not be the OWNER (Extract Power). The exile scenario "CR 406.3 the
-- player the exiling instruction let look names both cards, and the owner who
-- was shown nothing gets their pile" proves the two seats come apart.
--
-- ExileLooker.TheExiler is CR 702.75a's, and it is the one grant that is NOT
-- stored as a seat: hideaway's granted ability names "the player who controls
-- the permanent that exiled this card", so control is read afresh here. Which
-- permanent that is comes off CR 607.2's link (Links.exiledWith), written by
-- the same instruction's exile. The exile scenario "CR 702.75a the look follows
-- control of the land that exiled the card, and CR 406.3's does not" is what
-- proves the read is live. Live and STICKY are not in tension: `accrueLookers`
-- below turns each seat that read into an ExileLooker.ThePlayer of its own, which
-- is CR 406.3's continuing permission rather than a second reading of rule
-- 702.75a.
--
-- A player effect that shows the card (ShownCards.ExiledWithSource, Grimoire
-- Thief's "you may look at cards exiled with this creature") is the last grant,
-- true only while its source has the ability (CR 604.2).
-- data/scenarios/grimoire-thief-killed-in-response-exiles-cards-nobody-may-look-at.json
-- and
-- data/scenarios/grimoire-thief-without-abilities-shows-its-new-controller-nothing.json
-- prove it.
mayLookAt :: PlayerId.PlayerId -> ObjectId.ObjectId -> GameState.GameState -> Bool
mayLookAt pid oid gs = mayLookAtGiven (PlayerEffect.printedRows gs) pid oid gs

-- `mayLookAt` over printedRows already taken of this same `gs`.
mayLookAtGiven :: [PlayerEffect.PrintedRow] -> PlayerId.PlayerId -> ObjectId.ObjectId -> GameState.GameState -> Bool
mayLookAtGiven printed pid oid gs = Maybe.fromMaybe False $ do
  obj <- Game.lookupObject oid gs
  pure
    ( not (Object.exiledFaceDown obj)
        || (Maybe.isJust (Object.foretold obj) && Object.owner obj == pid)
        || Foldable.any (looksAt pid oid gs) (Object.exileLookers obj)
        || Shown.shownTo printed (Just pid) oid gs
    )

-- One grant of CR 406.3's look permission, asked about one player.
looksAt :: PlayerId.PlayerId -> ObjectId.ObjectId -> GameState.GameState -> ExileLooker.ExileLooker -> Bool
looksAt pid oid gs looker = case looker of
  ExileLooker.ThePlayer p -> p == pid
  ExileLooker.TheExiler -> exilerController oid gs == Just pid

-- CR 702.75a's "the player who controls the permanent that exiled this card",
-- read off CR 607.2's link. Both `looksAt` above and `accrueLookers` below ask
-- through this, so the live read and the sample it feeds cannot disagree.
-- `exiledWith` answers only a permanent on the battlefield (CR 110.1).
exilerController :: ObjectId.ObjectId -> GameState.GameState -> Maybe PlayerId.PlayerId
exilerController oid gs = exiledWith oid gs >>= (\x -> View.controllerOf x gs)

-- | CR 607.2a: the permanent a card is exiled with, while that permanent is
-- still on the battlefield as the object that exiled it (CR 400.7); a spell's
-- link and a departed source's answer Nothing. Parun.PlayerViewSpec's "CR
-- 607.2a / 400.7 a card exiled with a permanent that has left links to
-- nothing" proves the battlefield test.
exiledWith :: ObjectId.ObjectId -> GameState.GameState -> Maybe ObjectId.ObjectId
exiledWith oid gs = do
  exiler <- fmap ExileLink.source (Map.lookup oid (Links.exiledWith (GameState.links gs)))
  Monad.guard (Set.member exiler (GameState.battlefield gs))
  pure exiler

-- | CR 406.3's second sentence, as a SAMPLE: a player once allowed to look at a
-- card exiled face down may go on looking until it leaves exile. Two grants are
-- read live and so can stop applying: ExileLooker.TheExiler, whoever controls
-- the exiling permanent, and a player effect showing the card
-- (Parun.Engine.Shown). This stamps each player either names as an
-- ExileLooker.ThePlayer of their own, and never removes a looker.
--
-- SAMPLED rather than hooked, because control is DERIVED (CR 613.1b) and no
-- resolution announces its change; CR 117.5's settle is the coarsest moment a
-- player could act on the permission. Not gated on the card being face down: a
-- stamp on a face-up exiled card is inert (`mayLookAt`).
--
-- The exile scenario "CR 406.3 the look bob had while he controlled the land
-- survives losing it, and a land that exiled nothing gives him none" proves it.
accrueLookers :: GameState.GameState -> GameState.GameState
accrueLookers gs =
  let printed = PlayerEffect.printedRows gs
      -- No link, no pile a grant could show (CR 607.2a), so the rows go untaken.
      shown oid obj =
        if Object.exiledFaceDown obj && Map.member oid (Links.exiledWith (GameState.links gs))
          then filter (\pid -> Set.notMember (ExileLooker.ThePlayer pid) (Object.exileLookers obj) && Shown.shownTo printed (Just pid) oid gs) (Game.stillPlaying gs)
          else []
      following oid obj =
        if Set.member ExileLooker.TheExiler (Object.exileLookers obj)
          then Maybe.maybeToList (exilerController oid gs)
          else []
      stamp oid obj = obj {Object.exileLookers = Set.union (Set.fromList (fmap ExileLooker.ThePlayer (following oid obj <> shown oid obj))) (Object.exileLookers obj)}
   in gs {GameState.objects = Foldable.foldr (\oid -> Map.adjust (stamp oid) oid) (GameState.objects gs) (Set.toList (GameState.exile gs))}

-- | CR 406.4's first half: may this player choose this exiled card
-- SPECIFICALLY? A face-up card is choosable by anybody, and a face-down one
-- only by a player allowed to look at it. A perspective of Nothing is no
-- player, so no face-down card is choosable.
--
-- A card this answers False for is not thereby unreachable: CR 406.4's second
-- half offers the chooser the PILE it sits in instead
-- (Parun.Engine.Target.piledOffer and onePiled, Parun.Engine.Cost.exiledOffer).
mayChoose :: Maybe PlayerId.PlayerId -> ObjectId.ObjectId -> GameState.GameState -> Bool
mayChoose perspective oid gs = case perspective of
  Just pid -> mayLookAt pid oid gs
  Nothing -> not (maybe False Object.exiledFaceDown (Game.lookupObject oid gs))

-- | CR 406.4: which pile this card is in, or Nothing for one that is in none --
-- every card in exile face up, and every object outside exile.
--
-- A FORETOLD card is its own pile (CR 702.143e), named by Object.timestamp,
-- which is unique, so the rule's random draw over it names the one card in it.
-- Every OTHER face-down exiled card is sorted by the stamp
-- Parun.Engine.Resolve.Common.recordExilePile gave the instruction that exiled
-- it, which is the rule's when and how together.
--
-- The FORETOLD arm wins where both would answer: a card an effect exiled face
-- down carries a pile stamp already, and CR 702.143d can then make it foretold
-- where it sits.
--
-- A card in exile face down with NO stamp falls back to a pile of its own.
-- Unreachable while every effect that exiles face down runs inside
-- recordExilePile's window, and not the safe direction: a pile of one is a card
-- the chooser has effectively named, so keep that window total.
pileOf :: ObjectId.ObjectId -> GameState.GameState -> Maybe Pile.Pile
pileOf oid gs = do
  obj <- Game.lookupObject oid gs
  Monad.guard (Set.member oid (GameState.exile gs) && Object.exiledFaceDown obj)
  pure $ case Object.foretold obj of
    Just _ -> Pile.OfForetold (Object.timestamp obj)
    Nothing -> Pile.OfFaceDown (Map.findWithDefault (Object.timestamp obj) oid (Links.exilePiles (GameState.links gs)))

-- CR 406.4: every pile in exile now by its number, oldest first from 1, for a
-- seat to tell them apart by: the piles are public though their cards are not.
-- The numbers close up as a pile empties.
pileNumbers :: GameState.GameState -> Map.Map Pile.Pile Natural.Natural
pileNumbers gs =
  let stamp pile = case pile of
        Pile.OfForetold at -> at
        Pile.OfFaceDown at -> at
      piles = Set.fromList (Maybe.mapMaybe (\oid -> pileOf oid gs) (Set.toList (GameState.exile gs)))
   in Map.fromList (zip (List.sortOn (\pile -> (stamp pile, pile)) (Set.toList piles)) [1 ..])
