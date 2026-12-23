{-# LANGUAGE Safe #-}

module Parun.Codec.ExilePlayPermissionSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.ExilePlayPermission as ExilePlayPermission
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.ExilePlayPermission as ExilePlayPermission
import qualified Parun.Types.Expiry as Expiry
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.ManaCost as ManaCost
import qualified Parun.Types.ManaSpending as ManaSpending
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.PermissionCost as PermissionCost
import qualified Parun.Types.PermissionVerb as PermissionVerb
import qualified Parun.Types.PlayPermissionOrigin as PlayPermissionOrigin
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.TapState as TapState

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.ExilePlayPermission" $ do
  -- CR 716.3d: the Adventure permission, whose duration CR 400.7 ends, stored as
  -- Never, and no CR 118.14 rider. `origin` is what CR 716.3d's closing clause
  -- reads, so the two arms are written out separately below rather than left to
  -- one case.
  Spec.it s "CR 716.3d's Adventure permission" $
    CommonSpec.assertCodec
      s
      ExilePlayPermission.codec
      ExilePlayPermission.MkExilePlayPermission
        { ExilePlayPermission.player = PlayerId.MkPlayerId 1,
          ExilePlayPermission.source = ObjectId.MkObjectId 2,
          ExilePlayPermission.expiry = Expiry.Never,
          ExilePlayPermission.spending = ManaSpending.AsProduced,
          ExilePlayPermission.alternativeCost = Nothing,
          ExilePlayPermission.condition = Nothing,
          ExilePlayPermission.origin = PlayPermissionOrigin.Adventure,
          ExilePlayPermission.verb = PermissionVerb.Play,
          ExilePlayPermission.increase = 0,
          ExilePlayPermission.increaseUnless = Nothing,
          ExilePlayPermission.landEnters = TapState.Untapped,
          ExilePlayPermission.spellEnters = TapState.Untapped,
          ExilePlayPermission.budget = Nothing,
          ExilePlayPermission.keywords = [],
          ExilePlayPermission.resolution = Nothing,
          ExilePlayPermission.matching = Filter.And []
        }
      " {\"player\":1,\"source\":2,\"expiry\":{\"type\":\"Never\"},\"spending\":\"AsProduced\",\"alternativeCost\":null,\"condition\":null,\"origin\":\"Adventure\",\"verb\":\"Play\",\"increase\":0,\"increaseUnless\":null,\"landEnters\":\"Untapped\",\"spellEnters\":\"Untapped\",\"budget\":null,\"keywords\":[],\"resolution\":null,\"matching\":{\"type\":\"And\",\"value\":[]}} "
  -- CR 601.3 with CR 118.14's rider, the shape Dire Fleet Daredevil writes: a
  -- granted permission lasting until end of turn, mana of any type spendable on
  -- it.
  Spec.it s "a granted permission with CR 118.14's rider" $
    CommonSpec.assertCodec
      s
      ExilePlayPermission.codec
      ExilePlayPermission.MkExilePlayPermission
        { ExilePlayPermission.player = PlayerId.MkPlayerId 3,
          ExilePlayPermission.source = ObjectId.MkObjectId 4,
          ExilePlayPermission.expiry = Expiry.AtCleanup,
          ExilePlayPermission.spending = ManaSpending.AnyType,
          ExilePlayPermission.alternativeCost = Nothing,
          ExilePlayPermission.condition = Nothing,
          ExilePlayPermission.origin = PlayPermissionOrigin.Granted,
          ExilePlayPermission.verb = PermissionVerb.Play,
          ExilePlayPermission.increase = 0,
          ExilePlayPermission.increaseUnless = Nothing,
          ExilePlayPermission.landEnters = TapState.Untapped,
          ExilePlayPermission.spellEnters = TapState.Untapped,
          ExilePlayPermission.budget = Nothing,
          ExilePlayPermission.keywords = [],
          ExilePlayPermission.resolution = Nothing,
          ExilePlayPermission.matching = Filter.And []
        }
      " {\"player\":3,\"source\":4,\"expiry\":{\"type\":\"AtCleanup\"},\"spending\":\"AnyType\",\"alternativeCost\":null,\"condition\":null,\"origin\":\"Granted\",\"verb\":\"Play\",\"increase\":0,\"increaseUnless\":null,\"landEnters\":\"Untapped\",\"spellEnters\":\"Untapped\",\"budget\":null,\"keywords\":[],\"resolution\":null,\"matching\":{\"type\":\"And\",\"value\":[]}} "
  -- CR 118.9's waiver, the shape Extract Power writes: a granted permission
  -- lasting as long as the card remains exiled, with the mana cost waived -- an
  -- alternative cost of nothing. The two riders are independent, so this one
  -- carries CR 118.14's default.
  Spec.it s "a granted permission with CR 118.9's waiver" $
    CommonSpec.assertCodec
      s
      ExilePlayPermission.codec
      ExilePlayPermission.MkExilePlayPermission
        { ExilePlayPermission.player = PlayerId.MkPlayerId 5,
          ExilePlayPermission.source = ObjectId.MkObjectId 6,
          ExilePlayPermission.expiry = Expiry.Never,
          ExilePlayPermission.spending = ManaSpending.AsProduced,
          ExilePlayPermission.alternativeCost = Just (PermissionCost.InsteadOfManaCost (ManaCost.MkManaCost [])),
          ExilePlayPermission.condition = Nothing,
          ExilePlayPermission.origin = PlayPermissionOrigin.Granted,
          ExilePlayPermission.verb = PermissionVerb.Play,
          ExilePlayPermission.increase = 0,
          ExilePlayPermission.increaseUnless = Nothing,
          ExilePlayPermission.landEnters = TapState.Untapped,
          ExilePlayPermission.spellEnters = TapState.Untapped,
          ExilePlayPermission.budget = Nothing,
          ExilePlayPermission.keywords = [],
          ExilePlayPermission.resolution = Nothing,
          ExilePlayPermission.matching = Filter.And []
        }
      " {\"player\":5,\"source\":6,\"expiry\":{\"type\":\"Never\"},\"spending\":\"AsProduced\",\"alternativeCost\":{\"type\":\"InsteadOfManaCost\",\"value\":[]},\"condition\":null,\"origin\":\"Granted\",\"verb\":\"Play\",\"increase\":0,\"increaseUnless\":null,\"landEnters\":\"Untapped\",\"spellEnters\":\"Untapped\",\"budget\":null,\"keywords\":[],\"resolution\":null,\"matching\":{\"type\":\"And\",\"value\":[]}} "
  -- Lightstall Inquisitor's: CR 601.2f's increase and CR 614.1d's tapped entry.
  Spec.it s "a granted permission with Lightstall Inquisitor's riders" $
    CommonSpec.assertCodec
      s
      ExilePlayPermission.codec
      ExilePlayPermission.MkExilePlayPermission
        { ExilePlayPermission.player = PlayerId.MkPlayerId 7,
          ExilePlayPermission.source = ObjectId.MkObjectId 8,
          ExilePlayPermission.expiry = Expiry.Never,
          ExilePlayPermission.spending = ManaSpending.AsProduced,
          ExilePlayPermission.alternativeCost = Nothing,
          ExilePlayPermission.condition = Nothing,
          ExilePlayPermission.origin = PlayPermissionOrigin.Granted,
          ExilePlayPermission.verb = PermissionVerb.Play,
          ExilePlayPermission.increase = 1,
          ExilePlayPermission.increaseUnless = Nothing,
          ExilePlayPermission.landEnters = TapState.Tapped,
          ExilePlayPermission.spellEnters = TapState.Untapped,
          ExilePlayPermission.budget = Nothing,
          ExilePlayPermission.keywords = [],
          ExilePlayPermission.resolution = Just (ObjectId.MkObjectId 9),
          ExilePlayPermission.matching = Filter.And []
        }
      " {\"player\":7,\"source\":8,\"expiry\":{\"type\":\"Never\"},\"spending\":\"AsProduced\",\"alternativeCost\":null,\"condition\":null,\"origin\":\"Granted\",\"verb\":\"Play\",\"increase\":1,\"increaseUnless\":null,\"landEnters\":\"Tapped\",\"spellEnters\":\"Untapped\",\"budget\":null,\"keywords\":[],\"resolution\":9,\"matching\":{\"type\":\"And\",\"value\":[]}} "
  Spec.it s "has a schema" $
    CommonSpec.assertHasSchema s ExilePlayPermission.codec
