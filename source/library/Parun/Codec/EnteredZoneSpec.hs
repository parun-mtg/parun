{-# LANGUAGE Safe #-}

module Parun.Codec.EnteredZoneSpec where

import qualified Data.Either as Either
import qualified Data.Foldable as Foldable
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.EnteredZone as EnteredZone
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.EnteredZone as EnteredZone
import qualified Parun.Types.EntryWindow as EntryWindow
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.Zone as Zone

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.EnteredZone" $ do
  Spec.it s "MkEnteredZone, from anywhere" $
    CommonSpec.assertCodec
      s
      EnteredZone.codec
      (EnteredZone.MkEnteredZone {EnteredZone.to = Zone.Battlefield, EnteredZone.from = Set.empty, EnteredZone.window = EntryWindow.ThisTurn, EnteredZone.under = Nothing, EnteredZone.discarded = False})
      " {\"to\":\"Battlefield\"} "
  -- Asymmetric on purpose, Parun.Codec.MovedBetweenSpec's reason: both keys
  -- carry a Zone.
  Spec.it s "MkEnteredZone, a named origin" $
    CommonSpec.assertCodec
      s
      EnteredZone.codec
      (EnteredZone.MkEnteredZone {EnteredZone.to = Zone.Graveyard, EnteredZone.from = Set.singleton Zone.Battlefield, EnteredZone.window = EntryWindow.ThisTurn, EnteredZone.under = Nothing, EnteredZone.discarded = False})
      " {\"from\":[\"Battlefield\"],\"to\":\"Graveyard\"} "
  Spec.it s "MkEnteredZone, since your last turn ended" $
    CommonSpec.assertCodec
      s
      EnteredZone.codec
      (EnteredZone.MkEnteredZone {EnteredZone.to = Zone.Battlefield, EnteredZone.from = Set.empty, EnteredZone.window = EntryWindow.SinceOwnLastTurn, EnteredZone.under = Nothing, EnteredZone.discarded = False})
      " {\"to\":\"Battlefield\",\"window\":\"SinceOwnLastTurn\"} "
  Spec.it s "MkEnteredZone, under your control" $
    CommonSpec.assertCodec
      s
      EnteredZone.codec
      (EnteredZone.MkEnteredZone {EnteredZone.to = Zone.Battlefield, EnteredZone.from = Set.empty, EnteredZone.window = EntryWindow.ThisTurn, EnteredZone.under = Just PlayerRelation.You, EnteredZone.discarded = False})
      " {\"to\":\"Battlefield\",\"under\":\"You\"} "
  Spec.it s "rejects under beside another zone" $
    Spec.assertBool
      s
      (Either.isLeft (Codec.decode EnteredZone.codec =<< Common.parse (Text.pack "{\"to\":\"Graveyard\",\"under\":\"You\"}")))
      "expected a decode failure"
  Spec.it s "rejects under beside another window" $
    Spec.assertBool
      s
      (Either.isLeft (Codec.decode EnteredZone.codec =<< Common.parse (Text.pack "{\"to\":\"Battlefield\",\"under\":\"You\",\"window\":\"SinceOwnLastTurn\"}")))
      "expected a decode failure"
  Spec.it s "MkEnteredZone, a discard" $
    CommonSpec.assertCodec
      s
      EnteredZone.codec
      (EnteredZone.MkEnteredZone {EnteredZone.to = Zone.Graveyard, EnteredZone.from = Set.empty, EnteredZone.window = EntryWindow.ThisTurn, EnteredZone.under = Nothing, EnteredZone.discarded = True})
      " {\"discarded\":true,\"to\":\"Graveyard\"} "
  Spec.it s "rejects discarded beside another zone" $
    Spec.assertBool
      s
      (Either.isLeft (Codec.decode EnteredZone.codec =<< Common.parse (Text.pack "{\"discarded\":true,\"to\":\"Exile\"}")))
      "expected a decode failure"
  Spec.it s "rejects discarded beside another window" $
    Spec.assertBool
      s
      (Either.isLeft (Codec.decode EnteredZone.codec =<< Common.parse (Text.pack "{\"discarded\":true,\"to\":\"Graveyard\",\"window\":\"SinceOwnLastTurn\"}")))
      "expected a decode failure"
  Spec.it s "MkEnteredZone, a hand" $
    CommonSpec.assertCodec
      s
      EnteredZone.codec
      (EnteredZone.MkEnteredZone {EnteredZone.to = Zone.Hand, EnteredZone.from = Set.empty, EnteredZone.window = EntryWindow.ThisTurn, EnteredZone.under = Nothing, EnteredZone.discarded = False})
      " {\"to\":\"Hand\"} "
  Spec.it s "rejects a hand beside another window"
    . Foldable.for_ ["SinceOwnLastTurn", "ThisCombat"]
    $ \window ->
      Spec.assertBool
        s
        (Either.isLeft (Codec.decode EnteredZone.codec =<< Common.parse (Text.pack ("{\"to\":\"Hand\",\"window\":\"" <> window <> "\"}"))))
        ("expected a decode failure: " <> window)
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s EnteredZone.codec
