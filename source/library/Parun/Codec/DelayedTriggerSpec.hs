{-# LANGUAGE Safe #-}

module Parun.Codec.DelayedTriggerSpec where

import qualified Data.List.NonEmpty as NonEmpty
import qualified Data.Map.Strict as Map
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.DelayedTrigger as DelayedTrigger
import qualified Parun.Codec.FaceSpec as FaceSpec
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.AbilityName as AbilityName
import qualified Parun.Types.Acquisition as Acquisition
import qualified Parun.Types.Binding as Binding
import qualified Parun.Types.ChosenSubtype as ChosenSubtype
import qualified Parun.Types.DelayedKind as DelayedKind
import qualified Parun.Types.DelayedTrigger as DelayedTrigger
import qualified Parun.Types.EventGroup as EventGroup
import qualified Parun.Types.Expiry as Expiry
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.SourceChoices as SourceChoices
import qualified Parun.Types.Subtype as Subtype
import qualified Parun.Types.Timestamp as Timestamp
import qualified Parun.Types.TurnWindow as TurnWindow

-- | MkDelayedTrigger at CR 603.7a/603.7b's default (an unrestricted window and
-- no expiry), plus the case each of those two fields takes when the card does
-- restrict it.
entry :: DelayedTrigger.DelayedTrigger
entry =
  DelayedTrigger.MkDelayedTrigger
    { DelayedTrigger.ability = FaceSpec.minimalTriggeredAbility,
      DelayedTrigger.source = ObjectId.MkObjectId 4,
      DelayedTrigger.controller = PlayerId.MkPlayerId 0,
      DelayedTrigger.bindings = Map.singleton (SlotName.MkSlotName (Text.pack "token")) (Binding.empty {Binding.amount = Just 9}),
      DelayedTrigger.choices = noChoices {SourceChoices.subtype = Just (NonEmpty.singleton (ChosenSubtype.MkChosenSubtype (PlayerId.MkPlayerId 3) Subtype.Goblin))},
      DelayedTrigger.delayed = Map.empty,
      DelayedTrigger.window = TurnWindow.AnyTurn,
      DelayedTrigger.expiry = Nothing,
      DelayedTrigger.createdAt = Timestamp.MkTimestamp 7,
      DelayedTrigger.armedIn = EventGroup.MkEventGroup 3,
      DelayedTrigger.kind = DelayedKind.Ordinary
    }

-- | A source that had chosen nothing (CR 607.2d).
noChoices :: SourceChoices.SourceChoices
noChoices = SourceChoices.MkSourceChoices Map.empty Set.empty Nothing Nothing Nothing Acquisition.Own Nothing

entryJson :: String
entryJson =
  "{\"ability\":{\"condition\":{\"type\":\"Enters\",\"value\":{}},\"modal\":{\"modes\":[{}]}},\"source\":4,\"controller\":0,"
    <> "\"bindings\":{\"token\":{\"amount\":9}},\"choices\":{\"subtype\":[{\"chooser\":3,\"subtype\":\"Goblin\"}]},"
    <> "\"window\":{\"type\":\"AnyTurn\"},\"createdAt\":7,\"armedIn\":3}"

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.DelayedTrigger" $ do
  Spec.it s "MkDelayedTrigger, CR 603.7a/603.7b's default (armed with no onset gate, no stated duration)" $
    CommonSpec.assertJsonCodec s (Codec.encode DelayedTrigger.codec) (Codec.decode DelayedTrigger.codec) entry entryJson
  -- CR 603.7b: a stated duration as the game remembers it
  -- (Parun.Engine.Expiry.arm's output, not the printed Duration).
  Spec.it s "MkDelayedTrigger, a stated expiry (CR 603.7b)" $
    CommonSpec.assertCodec
      s
      DelayedTrigger.codec
      entry {DelayedTrigger.expiry = Just Expiry.AtCleanup}
      ( "{\"ability\":{\"condition\":{\"type\":\"Enters\",\"value\":{}},\"modal\":{\"modes\":[{}]}},\"source\":4,\"controller\":0,"
          <> "\"bindings\":{\"token\":{\"amount\":9}},\"choices\":{\"subtype\":[{\"chooser\":3,\"subtype\":\"Goblin\"}]},"
          <> "\"window\":{\"type\":\"AnyTurn\"},\"expiry\":{\"type\":\"AtCleanup\"},\"createdAt\":7,\"armedIn\":3}"
      )
  -- CR 113.7a: the declarations the entry can arm by name.
  Spec.it s "MkDelayedTrigger, frozen declarations (CR 113.7a)" $
    CommonSpec.assertCodec
      s
      DelayedTrigger.codec
      entry {DelayedTrigger.delayed = Map.singleton (AbilityName.MkAbilityName (Text.pack "sacrifice it")) FaceSpec.minimalTriggeredAbility}
      ( "{\"ability\":{\"condition\":{\"type\":\"Enters\",\"value\":{}},\"modal\":{\"modes\":[{}]}},\"source\":4,\"controller\":0,"
          <> "\"bindings\":{\"token\":{\"amount\":9}},\"choices\":{\"subtype\":[{\"chooser\":3,\"subtype\":\"Goblin\"}]},"
          <> "\"delayed\":{\"sacrifice it\":{\"condition\":{\"type\":\"Enters\",\"value\":{}},\"modal\":{\"modes\":[{}]}}},"
          <> "\"window\":{\"type\":\"AnyTurn\"},\"createdAt\":7,\"armedIn\":3}"
      )
  -- CR 603.7a: an onset gate. Parun.Codec.TurnWindowSpec covers the other arms.
  Spec.it s "MkDelayedTrigger, an onset gate (CR 603.7a)" $
    CommonSpec.assertCodec
      s
      DelayedTrigger.codec
      entry {DelayedTrigger.window = TurnWindow.NextTurnOf (Just (PlayerId.MkPlayerId 2))}
      ( "{\"ability\":{\"condition\":{\"type\":\"Enters\",\"value\":{}},\"modal\":{\"modes\":[{}]}},\"source\":4,\"controller\":0,"
          <> "\"bindings\":{\"token\":{\"amount\":9}},\"choices\":{\"subtype\":[{\"chooser\":3,\"subtype\":\"Goblin\"}]},"
          <> "\"window\":{\"type\":\"NextTurnOf\",\"value\":2},\"createdAt\":7,\"armedIn\":3}"
      )
  -- Underbridge Warlock's "if you have a boon" counts this mark.
  Spec.it s "MkDelayedTrigger, a one-time boon" $
    CommonSpec.assertCodec
      s
      DelayedTrigger.codec
      entry {DelayedTrigger.kind = DelayedKind.OneTimeBoon}
      ( "{\"ability\":{\"condition\":{\"type\":\"Enters\",\"value\":{}},\"modal\":{\"modes\":[{}]}},\"source\":4,\"controller\":0,"
          <> "\"bindings\":{\"token\":{\"amount\":9}},\"choices\":{\"subtype\":[{\"chooser\":3,\"subtype\":\"Goblin\"}]},"
          <> "\"window\":{\"type\":\"AnyTurn\"},\"createdAt\":7,\"armedIn\":3,\"kind\":\"OneTimeBoon\"}"
      )
  -- 'bindings' at its default and no stated 'expiry'. 'window' stays a required
  -- key regardless: CR 603.7a's "no restriction" is one of TurnWindow's arms,
  -- not the absence of one.
  Spec.it s "an all-default value omits every optional key" $
    CommonSpec.assertCodec
      s
      DelayedTrigger.codec
      DelayedTrigger.MkDelayedTrigger
        { DelayedTrigger.ability = FaceSpec.minimalTriggeredAbility,
          DelayedTrigger.source = ObjectId.MkObjectId 4,
          DelayedTrigger.controller = PlayerId.MkPlayerId 0,
          DelayedTrigger.bindings = Map.empty,
          DelayedTrigger.choices = noChoices,
          DelayedTrigger.delayed = Map.empty,
          DelayedTrigger.window = TurnWindow.AnyTurn,
          DelayedTrigger.expiry = Nothing,
          DelayedTrigger.createdAt = Timestamp.MkTimestamp 7,
          DelayedTrigger.armedIn = EventGroup.MkEventGroup 3,
          DelayedTrigger.kind = DelayedKind.Ordinary
        }
      "{\"ability\":{\"condition\":{\"type\":\"Enters\",\"value\":{}},\"modal\":{\"modes\":[{}]}},\"source\":4,\"controller\":0,\"choices\":{},\"window\":{\"type\":\"AnyTurn\"},\"createdAt\":7,\"armedIn\":3}"
