{-# LANGUAGE Safe #-}

module Parun.Codec.ExileLinkSpec where

import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.ExileLink as ExileLink
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.AbilityName as AbilityName
import qualified Parun.Types.Acquisition as Acquisition
import qualified Parun.Types.ExileLink as ExileLink
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.Timestamp as Timestamp

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.ExileLink" $ do
  Spec.it s "MkExileLink, an unnamed ability" $
    CommonSpec.assertCodec
      s
      ExileLink.codec
      (ExileLink.MkExileLink {ExileLink.source = ObjectId.MkObjectId 7, ExileLink.ability = Nothing, ExileLink.acquisition = Acquisition.Own, ExileLink.chosen = False, ExileLink.controller = Nothing, ExileLink.tokens = Set.empty, ExileLink.copies = Set.empty})
      " {\"source\":7} "

  Spec.it s "MkExileLink, a named ability" $
    CommonSpec.assertCodec
      s
      ExileLink.codec
      (ExileLink.MkExileLink {ExileLink.source = ObjectId.MkObjectId 7, ExileLink.ability = Just (AbilityName.MkAbilityName (Text.pack "warden")), ExileLink.acquisition = Acquisition.Own, ExileLink.chosen = False, ExileLink.controller = Nothing, ExileLink.tokens = Set.empty, ExileLink.copies = Set.empty})
      " {\"source\":7,\"ability\":\"warden\"} "

  Spec.it s "MkExileLink, an ability a copy effect gave it" $
    CommonSpec.assertCodec
      s
      ExileLink.codec
      (ExileLink.MkExileLink {ExileLink.source = ObjectId.MkObjectId 7, ExileLink.ability = Nothing, ExileLink.acquisition = Acquisition.Copied (Timestamp.MkTimestamp 3), ExileLink.chosen = False, ExileLink.controller = Nothing, ExileLink.tokens = Set.empty, ExileLink.copies = Set.empty})
      " {\"source\":7,\"acquisition\":{\"type\":\"Copied\",\"value\":3}} "

  Spec.it s "MkExileLink, the last chosen card" $
    CommonSpec.assertCodec
      s
      ExileLink.codec
      (ExileLink.MkExileLink {ExileLink.source = ObjectId.MkObjectId 7, ExileLink.ability = Nothing, ExileLink.acquisition = Acquisition.Own, ExileLink.chosen = True, ExileLink.controller = Nothing, ExileLink.tokens = Set.empty, ExileLink.copies = Set.empty})
      " {\"source\":7,\"chosen\":true} "

  Spec.it s "MkExileLink, its exiling ability's controller" $
    CommonSpec.assertCodec
      s
      ExileLink.codec
      (ExileLink.MkExileLink {ExileLink.source = ObjectId.MkObjectId 7, ExileLink.ability = Nothing, ExileLink.acquisition = Acquisition.Own, ExileLink.chosen = False, ExileLink.controller = Just (PlayerId.MkPlayerId 1), ExileLink.tokens = Set.empty, ExileLink.copies = Set.empty})
      " {\"source\":7,\"controller\":1} "

  Spec.it s "MkExileLink, the tokens linked to it" $
    CommonSpec.assertCodec
      s
      ExileLink.codec
      (ExileLink.MkExileLink {ExileLink.source = ObjectId.MkObjectId 7, ExileLink.ability = Nothing, ExileLink.acquisition = Acquisition.Own, ExileLink.chosen = False, ExileLink.controller = Nothing, ExileLink.tokens = Set.fromList [ObjectId.MkObjectId 8, ObjectId.MkObjectId 9], ExileLink.copies = Set.empty})
      " {\"source\":7,\"tokens\":[8,9]} "

  Spec.it s "MkExileLink, the copies of the spell its card paid for" $
    CommonSpec.assertCodec
      s
      ExileLink.codec
      (ExileLink.MkExileLink {ExileLink.source = ObjectId.MkObjectId 7, ExileLink.ability = Nothing, ExileLink.acquisition = Acquisition.Own, ExileLink.chosen = False, ExileLink.controller = Nothing, ExileLink.tokens = Set.empty, ExileLink.copies = Set.singleton (ObjectId.MkObjectId 8)})
      " {\"source\":7,\"copies\":[8]} "

  Spec.it s "has a schema" $
    CommonSpec.assertHasSchema s ExileLink.codec
