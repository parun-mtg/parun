{-# LANGUAGE Safe #-}

module Parun.Codec.EnteredZone where

import Control.Monad ((<=<))
import qualified Data.Foldable as Foldable
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified Parun.Codec.EntryWindow as EntryWindow
import qualified Parun.Codec.PlayerRelation as PlayerRelation
import qualified Parun.Codec.Zone as Zone
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.EnteredZone as EnteredZone
import qualified Parun.Types.EntryWindow as EntryWindow.Type
import qualified Parun.Types.Zone as Zone.Type

-- | A bare object keyed by the record's field names, as
-- Parun.Codec.PutIntoZoneTrigger is. The origin zones are defaulted, "from
-- anywhere" naming none, the window is defaulted to this turn, the
-- controller it entered under to any, and the discard to none required.
--
-- Unprinted: an @under@ beside a zone other than the battlefield or a window
-- other than this turn, a @discarded@ beside a zone other than the graveyard
-- or a window other than this turn, and a hand beside a window other than this
-- turn. Each is refused, and Parun.Codec.EnteredZoneSpec's "rejects" cases
-- prove the refusals.
codec :: Codec.Codec EnteredZone.EnteredZone
codec =
  Fields.objectWith (handIsPrinted <=< discardIsPrinted <=< underIsPrinted) $
    EnteredZone.MkEnteredZone
      <$> Fields.required "to" Zone.codec EnteredZone.to
      <*> Fields.defaulted "from" Set.empty (Common.set Zone.codec) EnteredZone.from
      <*> Fields.defaulted "window" EntryWindow.Type.ThisTurn EntryWindow.codec EnteredZone.window
      <*> Fields.defaulted "under" Nothing (Common.maybe PlayerRelation.codec) EnteredZone.under
      <*> Fields.defaulted "discarded" False Common.boolean EnteredZone.discarded

underIsPrinted :: EnteredZone.EnteredZone -> Either Text.Text EnteredZone.EnteredZone
underIsPrinted entered
  | Foldable.null (EnteredZone.under entered) || (EnteredZone.to entered == Zone.Type.Battlefield && EnteredZone.window entered == EntryWindow.Type.ThisTurn) = Right entered
  | otherwise = Left (Text.pack "EnteredZone: under beside a zone other than Battlefield or a window other than ThisTurn is unprinted and not supported")

discardIsPrinted :: EnteredZone.EnteredZone -> Either Text.Text EnteredZone.EnteredZone
discardIsPrinted entered
  | not (EnteredZone.discarded entered) || (EnteredZone.to entered == Zone.Type.Graveyard && EnteredZone.window entered == EntryWindow.Type.ThisTurn) = Right entered
  | otherwise = Left (Text.pack "EnteredZone: discarded beside a zone other than Graveyard or a window other than ThisTurn is unprinted and not supported")

-- Parun.Engine.Interchangeable.alike rests on this: it leaves a hand's
-- SinceOwnLastTurn arrival uncompared.
handIsPrinted :: EnteredZone.EnteredZone -> Either Text.Text EnteredZone.EnteredZone
handIsPrinted entered
  | EnteredZone.to entered /= Zone.Type.Hand || EnteredZone.window entered == EntryWindow.Type.ThisTurn = Right entered
  | otherwise = Left (Text.pack "EnteredZone: a hand beside a window other than ThisTurn is unprinted and not supported")
