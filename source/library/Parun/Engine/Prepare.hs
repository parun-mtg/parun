{-# LANGUAGE Safe #-}

-- CR 723's two gates on gaining the prepared designation (CR 723.3a) and CR
-- 723.3c's mint. The rule's other halves read Object.preparedCopyOf, which
-- `mint` below is the only writer of: the casting permission in
-- Parun.Engine.Cast.permitsCastFromExile, the residency condition in
-- Parun.Engine.Sba, and the loss of the designation as the spell becomes cast
-- in Parun.Engine.Cast.
module Parun.Engine.Prepare where

import qualified Control.Monad as Monad
import qualified Control.Monad.Trans.State.Strict as State
import qualified Data.Map.Strict as Map
import qualified Data.Set as Set
import qualified Parun.Engine.Game as Game
import qualified Parun.Engine.Projection.View as Projection
import qualified Parun.Types.Card as Card.Type
import qualified Parun.Types.Designation as Designation
import qualified Parun.Types.Game as Game.Type
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.Layout as Layout
import qualified Parun.Types.LibraryPosition as LibraryPosition
import qualified Parun.Types.Object as Object
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.Printing as Printing
import qualified Parun.Types.Source as Source
import qualified Parun.Types.Zone as Zone

-- CR 723.2a: does this object have a prepare spell? A read of the object's
-- copiable values through Parun.Engine.Game.prepareSpellOf, never of the
-- printing behind Object.source (CR 723.2b), so a Clone that entered as a copy
-- of a preparation card has one and a preparation card that became a copy of
-- something else has none.
--
-- Every zone (CR 723.2a). A token, an ability and an emblem have no card and no
-- snapshot, and so no prepare spell.
hasPrepareSpell :: ObjectId.ObjectId -> GameState.GameState -> Bool
hasPrepareSpell oid gs = case Game.prepareSpellOf oid gs of
  Nothing -> False
  Just _ -> True

-- CR 723.3a's first gate: a permanent can't gain this designation unless it has
-- a prepare spell. The second, that it may not gain one it already has, is the
-- transition guard Parun.Engine.Resolve.Arms.Objects's Designate arm applies to
-- every designation. No other designation's rule states such a precondition.
mayGain :: Designation.Designation -> ObjectId.ObjectId -> GameState.GameState -> Bool
mayGain designation oid gs = case designation of
  Designation.Renowned -> True
  Designation.Monstrous -> True
  Designation.Suspected -> True
  Designation.Solved -> True
  Designation.Saddled -> True
  Designation.Prepared -> hasPrepareSpell oid gs
  Designation.Harnessed -> True
  -- CR 702.128b: only the token's creation by a resolving embalm ability makes
  -- it embalmed, so no instruction can mark a permanent afterwards.
  Designation.Embalmed -> False
  Designation.AlphaSector -> True
  Designation.BetaSector -> True
  Designation.GammaSector -> True
  Designation.Sprocket1 -> True
  Designation.Sprocket2 -> True
  Designation.Sprocket3 -> True

-- CR 723.3c, run immediately after the designation is written. A no-op for
-- every other designation, and for a permanent with no prepare spell.
mintOnDesignated :: Designation.Designation -> ObjectId.ObjectId -> Game.Type.Game ()
mintOnDesignated designation oid =
  Monad.when (designation == Designation.Prepared) (State.modify' (mint oid))

-- CR 723.3c's second trigger: "or phases in prepared". Phasing is no zone
-- change (CR 702.26d), so a permanent that phased out carrying the designation
-- comes back with it.
--
-- Nothing has to end the old copy first: `copyStands` below reads battlefield
-- membership, so CR 704.5e's sweep removed it when the permanent phased out.
--
-- Called from Parun.Engine.Phasing once every returning permanent is back in
-- the battlefield set, since the copy is minted for a permanent that has phased
-- in. Nothing in the pool observes that order.
--
-- A no-op for a permanent that phases in unprepared.
mintOnPhasedIn :: ObjectId.ObjectId -> GameState.GameState -> GameState.GameState
mintOnPhasedIn oid gs =
  let prepared = maybe False (Set.member Designation.Prepared . Object.designations) (Game.lookupObject oid gs)
   in if prepared then mint oid gs else gs

-- CR 723.3c's copy itself, shared by the rule's two triggers above.
--
-- The copy's card is the prepare face alone under Layout.Normal, a one-faced
-- card whose characteristics are its normal ones. The printing is interned like
-- a token's, and Source.OfCardCopy is what keeps it from being a card.
--
-- The face comes from the permanent's copiable values (CR 723.2b), taken whole,
-- so CR 707.9's riders ("except it's a 1/1") do not reach this copy, as CR
-- 723.3c requires.
--
-- Its owner is the permanent's controller, whom the rule names as the creator;
-- no rule states this copy's owner. Who may cast it is asked live off the
-- permanent instead (Parun.Engine.Cast), because CR 613.1b can move control
-- while the copy sits there.
--
-- No zone-change event is recorded: the copy is created in exile rather than
-- moved there. CR 111.5's token-creation rollback has no counterpart here.
--
-- Answers with the state unchanged for a permanent with no prepare spell.
mint :: ObjectId.ObjectId -> GameState.GameState -> GameState.GameState
mint oid gs =
  case (Game.prepareSpellOf oid gs, Projection.controllerOf oid gs) of
    (Just face, Just controller) ->
      let copyCard = Card.Type.MkCard {Card.Type.synthetic = False, Card.Type.layout = Layout.Normal, Card.Type.faces = pure face}
          (printingId, gs1) = Game.intern (Printing.ofCard copyCard) gs
          (copyId, gs2) = Game.freshObjectId gs1
          (ts, gs3) = Game.freshTimestamp gs2
          copy =
            (Object.new controller (Source.OfCardCopy printingId) Zone.Exile ts)
              { -- CR 406.3's "exiled face down" is written by the effect that
                -- exiles; rule 723.3c states no such rider, so the copy is
                -- ordinary face-up exile that everybody may look at.
                Object.exiledFaceDown = False,
                -- One face, so there is no half to single out (CR 709.3b).
                Object.face = Nothing,
                -- CR 723.3c's permission names the prepared permanent's
                -- controller LIVE, so it is asked of `preparedCopyOf` below
                -- rather than frozen into an ExilePlayPermission here.
                Object.playPermissions = [],
                Object.preparedCopyOf = Just oid
              }
       in Game.insertIntoZone
            Zone.Exile
            LibraryPosition.Top
            controller
            copyId
            gs3 {GameState.objects = Map.insert copyId copy (GameState.objects gs3)}
    _ -> gs

-- CR 723.3c's residency condition, its exception to CR 704.5e, read by
-- Parun.Engine.Sba on every state-based check.
--
-- Both conjuncts are needed: the permanent can lose the designation while
-- staying on the battlefield (CR 723.3b, 601.2i), and it can leave the
-- battlefield still prepared, in which case the id names an object in another
-- zone.
--
-- Battlefield membership and not Object.zone: a phased-out permanent's zone
-- still reads Zone.Battlefield (CR 702.26b, 702.26d).
-- data/scenarios/preparation's "CR 702.26b Reality Ripple phases the Aviator
-- out and the copy ceases to exist" proves it, and its "CR 723.3c the Aviator
-- phases in prepared and mints a fresh Jump copy" the pair.
--
-- False for an object that is not a prepare copy at all, so the caller may ask
-- it of anything.
copyStands :: Object.Object -> GameState.GameState -> Bool
copyStands copy gs = case Object.preparedCopyOf copy of
  Nothing -> False
  Just permanentId -> case Game.lookupObject permanentId gs of
    Nothing -> False
    Just permanent ->
      Set.member permanentId (GameState.battlefield gs)
        && Set.member Designation.Prepared (Object.designations permanent)

-- CR 601.2i by way of CR 723.3c's last sentence: "that permanent loses the
-- prepared designation at the time the spell becomes cast". Called by
-- Parun.Engine.Cast with the id the cast copy carried in `preparedCopyOf`
-- before CR 601.2a's move, the only place that id is still readable (CR 400.7).
unprepare :: ObjectId.ObjectId -> Game.Type.Game ()
unprepare oid =
  State.modify'
    ( \gs ->
        gs
          { GameState.objects =
              Map.adjust
                (\o -> o {Object.designations = Set.delete Designation.Prepared (Object.designations o)})
                oid
                (GameState.objects gs)
          }
    )
