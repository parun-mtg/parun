{-# LANGUAGE Safe #-}

module Parun.Codec.ExilePlayPermission where

import qualified Parun.Codec.Condition as Condition
import qualified Parun.Codec.Expiry as Expiry
import qualified Parun.Codec.Filter as Filter
import qualified Parun.Codec.Keyword as Keyword
import qualified Parun.Codec.ManaSpending as ManaSpending
import qualified Parun.Codec.ObjectId as ObjectId
import qualified Parun.Codec.PermissionCost as PermissionCost
import qualified Parun.Codec.PermissionVerb as PermissionVerb
import qualified Parun.Codec.PlayBudget as PlayBudget
import qualified Parun.Codec.PlayPermissionOrigin as PlayPermissionOrigin
import qualified Parun.Codec.PlayerId as PlayerId
import qualified Parun.Codec.TapState as TapState
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.ExilePlayPermission as ExilePlayPermission

-- | Every axis 'Fields.required', because none of them has a default the rules
-- give: `spending` is CR 118.14's rider, `alternativeCost` is CR 118.9's,
-- `increase` is CR 601.2f's, `landEnters` and `spellEnters` CR 614.1d's,
-- `budget` CR 601.3's count of plays left, `keywords` and `resolution` CR
-- 400.7h's, `matching` CR 601.3e's, and `origin` is CR 716.3d's own question -- a permission written
-- without any of them would decode as a different permission rather than as an
-- incomplete one. The type's haddock argues each field. Unlike
-- Parun.Codec.GrantPlayFromExile's opcode, which elides its riders at their
-- defaults, this is a whole game state's record of a permission already
-- granted.
codec :: Codec.Codec ExilePlayPermission.ExilePlayPermission
codec =
  Fields.object $
    ExilePlayPermission.MkExilePlayPermission
      <$> Fields.required "player" PlayerId.codec ExilePlayPermission.player
      <*> Fields.required "source" ObjectId.codec ExilePlayPermission.source
      <*> Fields.required "expiry" Expiry.codec ExilePlayPermission.expiry
      <*> Fields.required "spending" ManaSpending.codec ExilePlayPermission.spending
      <*> Fields.required "alternativeCost" (Common.maybe PermissionCost.codec) ExilePlayPermission.alternativeCost
      <*> Fields.required "condition" (Common.maybe Condition.codec) ExilePlayPermission.condition
      <*> Fields.required "origin" PlayPermissionOrigin.codec ExilePlayPermission.origin
      <*> Fields.required "verb" PermissionVerb.codec ExilePlayPermission.verb
      <*> Fields.required "increase" Common.natural ExilePlayPermission.increase
      <*> Fields.required "increaseUnless" (Common.maybe (Filter.codec Keyword.codec)) ExilePlayPermission.increaseUnless
      <*> Fields.required "landEnters" TapState.codec ExilePlayPermission.landEnters
      <*> Fields.required "spellEnters" TapState.codec ExilePlayPermission.spellEnters
      <*> Fields.required "budget" (Common.maybe PlayBudget.codec) ExilePlayPermission.budget
      <*> Fields.required "keywords" (Common.list Keyword.codec) ExilePlayPermission.keywords
      <*> Fields.required "resolution" (Common.maybe ObjectId.codec) ExilePlayPermission.resolution
      <*> Fields.required "matching" (Filter.codec Keyword.codec) ExilePlayPermission.matching
