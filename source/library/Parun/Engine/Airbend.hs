{-# LANGUAGE Safe #-}

-- | CR 701.65, "airbend": the whole of the keyword action. Rule 701 being a
-- keyword-action rule, the procedure lives in the engine rather than in card
-- data, as Parun.Engine.Earthbend's does; nothing here learns which effect
-- called it.
--
-- The exile is written as an Effect and the same executor runs it. The standing
-- permission cannot be: Effect.GrantPlayFromExile names a player with a
-- PlayerRef and states no amount, where rule 701.65a names the card's OWNER,
-- whom no slot holds, and fixes the {2} itself. 'permission' mints it.
--
-- CR 701.65b's "whenever a player airbends" is GameEvent.PlayerActed, which the
-- Effect.Airbend arm writes once the exile has run.
module Parun.Engine.Airbend where

import qualified Data.Map.Strict as Map
import qualified Parun.Engine.Binding as Binding
import qualified Parun.Types.Card as Card
import qualified Parun.Types.Effect as Effect
import qualified Parun.Types.EntryRiders as EntryRiders
import qualified Parun.Types.ExilePlayPermission as ExilePlayPermission
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.GrantedAbility as GrantedAbility
import qualified Parun.Types.LibraryPlacement as LibraryPlacement
import qualified Parun.Types.ManaCost as ManaCost
import qualified Parun.Types.ManaSymbol as ManaSymbol
import qualified Parun.Types.MoveToZone as MoveToZone
import qualified Parun.Types.Object as Object
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.ObjectRef as ObjectRef
import qualified Parun.Types.PermissionCost as PermissionCost
import qualified Parun.Types.PermissionVerb as PermissionVerb
import qualified Parun.Types.Piling as Piling
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.Source as Source
import qualified Parun.Types.Zone as Zone

-- | CR 701.65a's exile, run as the same instruction printed on a card would
-- be, in ONE batch (CR 608.2f), with every rider at its default.
--
-- The arrivals are bound under Binding.airbentObjects, so the permission covers
-- what was actually minted: a member a replacement effect diverted or CR 608.2b
-- dropped is not among them.
exile :: ObjectRef.ObjectRef -> Effect.Effect Card.Card (GrantedAbility.GrantedAbility Card.Card)
exile ref =
  Effect.MoveToZone
    MoveToZone.MkMoveToZone
      { MoveToZone.ref = ref,
        MoveToZone.zone = Zone.Exile,
        MoveToZone.riders =
          EntryRiders.defaultValue,
        MoveToZone.slot = Just Binding.airbentObjects,
        MoveToZone.origin = Nothing,
        MoveToZone.placement = LibraryPlacement.defaultValue,
        MoveToZone.duration = Nothing,
        MoveToZone.piling = Piling.Unpiled
      }

-- | CR 701.65a's permission. `player` is the card's OWNER and not CR 109.5's
-- "you".
--
-- Expiry.Never: "for as long as it remains exiled" needs no duration, since
-- leaving exile mints an incarnation that carries no permission (CR 400.7).
--
-- Origin.Granted, not Adventure: rule 716.3d's closing clause excludes its OWN
-- permission from casting an Adventure half, and this is not it. No CR 118.14
-- rider: rule 701.65a says nothing about what mana may be spent.
permission :: ObjectId.ObjectId -> PlayerId.PlayerId -> ExilePlayPermission.ExilePlayPermission
permission source owner =
  (ExilePlayPermission.defaultValue owner source)
    { ExilePlayPermission.alternativeCost = Just (PermissionCost.InsteadOfManaCost (ManaCost.MkManaCost [ManaSymbol.Generic 2])),
      -- CR 701.65a: "may cast it".
      ExilePlayPermission.verb = PermissionVerb.Cast
    }

-- | CR 701.65a's "for each CARD exiled this way": stamp 'permission' onto one
-- object the exile minted.
--
-- GATED on the object being a card (Source.OfCard), a token (CR 111.7), a copy
-- of a spell (CR 707.10) or a copy of a card being none, and on its being in
-- exile, which a replacement effect may have redirected it from.
grant :: ObjectId.ObjectId -> ObjectId.ObjectId -> GameState.GameState -> GameState.GameState
grant source oid gs =
  let stamp obj =
        if Object.zone obj == Zone.Exile && isCard (Object.source obj)
          then obj {Object.playPermissions = Object.playPermissions obj <> [permission source (Object.owner obj)]}
          else obj
      isCard s = case s of
        Source.OfCard _ -> True
        _ -> False
   in gs {GameState.objects = Map.adjust stamp oid (GameState.objects gs)}
