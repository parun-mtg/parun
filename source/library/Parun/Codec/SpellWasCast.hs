{-# LANGUAGE Safe #-}

module Parun.Codec.SpellWasCast where

import qualified Data.Map.Strict as Map
import qualified Data.Set as Set
import qualified Parun.Codec.Color as Color
import qualified Parun.Codec.Condition as Condition
import qualified Parun.Codec.ExileLink as ExileLink
import qualified Parun.Codec.Keyword as Keyword
import qualified Parun.Codec.KeywordInstance as KeywordInstance
import qualified Parun.Codec.Mana as Mana
import qualified Parun.Codec.ObjectId as ObjectId
import qualified Parun.Codec.ObjectSnapshot as ObjectSnapshot
import qualified Parun.Codec.PlayerId as PlayerId
import qualified Parun.Codec.ProjectedCharacteristics as ProjectedCharacteristics
import qualified Parun.Codec.Zone as Zone
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.Mana as Mana
import qualified Parun.Types.SpellWasCast as SpellWasCast

-- | Runtime-only: GameEvent serialises transcripts, never card data.
codec :: Codec.Codec SpellWasCast.SpellWasCast
codec =
  Fields.object $
    SpellWasCast.MkSpellWasCast
      <$> Fields.required "player" PlayerId.codec SpellWasCast.player
      <*> Fields.required "spell" ObjectId.codec SpellWasCast.spell
      <*> Fields.required "characteristics" ProjectedCharacteristics.codec SpellWasCast.characteristics
      <*> Fields.defaulted "announcedColors" Set.empty (Common.set Color.codec) SpellWasCast.announcedColors
      <*> Fields.defaulted "zone" Nothing (Common.maybe Zone.codec) SpellWasCast.zone
      <*> Fields.defaulted "pileOf" Nothing (Common.maybe PlayerId.codec) SpellWasCast.pileOf
      <*> Fields.defaulted "castUsing" Nothing (Common.maybe Keyword.codec) SpellWasCast.castUsing
      <*> Fields.defaulted "paidCosts" Map.empty (Common.keyedList (Common.keyValue Keyword.codec (Common.keyedList (Common.keyValue KeywordInstance.codec Common.natural)))) SpellWasCast.paidCosts
      <*> Fields.defaulted "lapsedGrants" Set.empty (Common.set Condition.codec) SpellWasCast.lapsedGrants
      <*> Fields.defaulted "exiledWith" Nothing (Common.maybe ExileLink.codec) SpellWasCast.exiledWith
      <*> Fields.defaulted "targets" [] (Common.list ObjectSnapshot.codec) SpellWasCast.targets
      <*> Fields.defaulted "permission" Nothing (Common.maybe ObjectId.codec) SpellWasCast.permission
      <*> Fields.defaulted "manaSpent" (Mana.MkMana []) Mana.codec SpellWasCast.manaSpent
      <*> Fields.defaulted "faceDown" False Common.boolean SpellWasCast.faceDown
      <*> Fields.defaulted "sacrificed" Set.empty (Common.set ObjectId.codec) SpellWasCast.sacrificed
      <*> Fields.defaulted "additionalCost" False Common.boolean SpellWasCast.additionalCost
