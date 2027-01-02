{-# LANGUAGE Safe #-}

module Parun.Codec.TriggeredAbilitySourceSpec where

import qualified Data.Map.Strict as Map
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.TriggeredAbilitySource as TriggeredAbilitySource
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.AbilityName as AbilityName
import qualified Parun.Types.Acquisition as Acquisition
import qualified Parun.Types.Card as Card
import qualified Parun.Types.CardName as CardName
import qualified Parun.Types.EntersTrigger as EntersTrigger
import qualified Parun.Types.EntryR as EntryR
import qualified Parun.Types.EntryRewrite as EntryRewrite
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.GrantedAbility as GrantedAbility
import qualified Parun.Types.InterveningCheck as InterveningCheck
import qualified Parun.Types.Modal as Modal
import qualified Parun.Types.Mode as Mode
import qualified Parun.Types.ModeListing as ModeListing
import qualified Parun.Types.ModeMemory as ModeMemory
import qualified Parun.Types.ModeSelection as ModeSelection
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.PrintedReplacement as PrintedReplacement
import qualified Parun.Types.ReplacementEffect as ReplacementEffect
import qualified Parun.Types.TapState as TapState
import qualified Parun.Types.Timestamp as Timestamp
import qualified Parun.Types.TriggerAudience as TriggerAudience
import qualified Parun.Types.TriggerCondition as TriggerCondition
import qualified Parun.Types.TriggerLimit as TriggerLimit
import qualified Parun.Types.TriggeredAbility as TriggeredAbility
import qualified Parun.Types.TriggeredAbilitySource as TriggeredAbilitySource

-- | What the ability itself encodes to is Parun.Codec.TriggeredAbility's own
-- case; a bare enters trigger is enough to show the two keys this record adds
-- around it.
ability :: TriggeredAbility.TriggeredAbility Card.Card (GrantedAbility.GrantedAbility Card.Card)
ability =
  TriggeredAbility.MkTriggeredAbility
    { TriggeredAbility.condition = TriggerCondition.Enters EntersTrigger.defaultValue,
      TriggeredAbility.modal =
        Modal.MkModal
          (Seq.singleton (Mode.MkMode Seq.empty Map.empty))
          (ModeSelection.ChooseExactly 1)
          ModeMemory.NoMemory
          ModeListing.Bulleted
          Seq.empty,
      TriggeredAbility.intervening = Nothing,
      TriggeredAbility.checked = InterveningCheck.OnTriggerAndResolution,
      TriggeredAbility.name = Nothing,
      TriggeredAbility.limit = TriggerLimit.Unlimited,
      TriggeredAbility.functionsFrom = Set.empty,
      TriggeredAbility.keyword = Nothing,
      TriggeredAbility.fixed = []
    }

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.TriggeredAbilitySource" $ do
  -- CR 603.3: the source permanent's id travels with the ability, which is why
  -- the ability resolves after the source has left (CR 113.7a).
  Spec.it s "a triggered ability and the id of what it came from" $
    CommonSpec.assertCodec
      s
      TriggeredAbilitySource.codec
      TriggeredAbilitySource.MkTriggeredAbilitySource
        { TriggeredAbilitySource.source = ObjectId.MkObjectId 6,
          TriggeredAbilitySource.ability = ability,
          TriggeredAbilitySource.createdAt = Nothing,
          TriggeredAbilitySource.delayed = Map.empty,
          TriggeredAbilitySource.acquisition = Acquisition.Own,
          TriggeredAbilitySource.printed = Nothing,
          TriggeredAbilitySource.audience = Nothing,
          TriggeredAbilitySource.asEnters = Nothing
        }
      " {\"source\":6,\"ability\":{\"condition\":{\"type\":\"Enters\",\"value\":{}},\"modal\":{\"modes\":[{}]}}} "
  -- CR 603.7a: the same record for an ability that fired from a delayed entry,
  -- which is the one case the key is present for.
  Spec.it s "a delayed triggered ability, which carries when it was created" $
    CommonSpec.assertCodec
      s
      TriggeredAbilitySource.codec
      TriggeredAbilitySource.MkTriggeredAbilitySource
        { TriggeredAbilitySource.source = ObjectId.MkObjectId 6,
          TriggeredAbilitySource.ability = ability,
          TriggeredAbilitySource.createdAt = Just (Timestamp.MkTimestamp 3),
          TriggeredAbilitySource.delayed = Map.empty,
          TriggeredAbilitySource.acquisition = Acquisition.Own,
          TriggeredAbilitySource.printed = Nothing,
          TriggeredAbilitySource.audience = Nothing,
          TriggeredAbilitySource.asEnters = Nothing
        }
      " {\"source\":6,\"ability\":{\"condition\":{\"type\":\"Enters\",\"value\":{}},\"modal\":{\"modes\":[{}]}},\"createdAt\":3} "
  -- CR 113.7a: the delayed declarations frozen as the ability triggered.
  Spec.it s "a triggered ability carrying its source's delayed declarations" $
    CommonSpec.assertCodec
      s
      TriggeredAbilitySource.codec
      TriggeredAbilitySource.MkTriggeredAbilitySource
        { TriggeredAbilitySource.source = ObjectId.MkObjectId 6,
          TriggeredAbilitySource.ability = ability,
          TriggeredAbilitySource.createdAt = Nothing,
          TriggeredAbilitySource.delayed = Map.singleton (AbilityName.MkAbilityName (Text.pack "later")) ability,
          TriggeredAbilitySource.acquisition = Acquisition.Own,
          TriggeredAbilitySource.printed = Nothing,
          TriggeredAbilitySource.audience = Nothing,
          TriggeredAbilitySource.asEnters = Nothing
        }
      " {\"source\":6,\"ability\":{\"condition\":{\"type\":\"Enters\",\"value\":{}},\"modal\":{\"modes\":[{}]}},\"delayed\":{\"later\":{\"condition\":{\"type\":\"Enters\",\"value\":{}},\"modal\":{\"modes\":[{}]}}}} "
  -- CR 607.5: an ability a copy effect gave its source, which is the one case
  -- the key is present for.
  Spec.it s "a triggered ability a copy effect gave its source" $
    CommonSpec.assertCodec
      s
      TriggeredAbilitySource.codec
      TriggeredAbilitySource.MkTriggeredAbilitySource
        { TriggeredAbilitySource.source = ObjectId.MkObjectId 6,
          TriggeredAbilitySource.ability = ability,
          TriggeredAbilitySource.createdAt = Nothing,
          TriggeredAbilitySource.delayed = Map.empty,
          TriggeredAbilitySource.acquisition = Acquisition.Copied (Timestamp.MkTimestamp 4),
          TriggeredAbilitySource.printed = Nothing,
          TriggeredAbilitySource.audience = Nothing,
          TriggeredAbilitySource.asEnters = Nothing
        }
      " {\"source\":6,\"ability\":{\"condition\":{\"type\":\"Enters\",\"value\":{}},\"modal\":{\"modes\":[{}]}},\"acquisition\":{\"type\":\"Copied\",\"value\":4}} "
  -- CR 612.1: the ability as printed, present only where a text change rewrote it.
  Spec.it s "a triggered ability a text change rewrote" $
    CommonSpec.assertCodec
      s
      TriggeredAbilitySource.codec
      TriggeredAbilitySource.MkTriggeredAbilitySource
        { TriggeredAbilitySource.source = ObjectId.MkObjectId 6,
          TriggeredAbilitySource.ability = ability,
          TriggeredAbilitySource.createdAt = Nothing,
          TriggeredAbilitySource.delayed = Map.empty,
          TriggeredAbilitySource.acquisition = Acquisition.Own,
          TriggeredAbilitySource.printed = Just ability,
          TriggeredAbilitySource.audience = Nothing,
          TriggeredAbilitySource.asEnters = Nothing
        }
      " {\"source\":6,\"ability\":{\"condition\":{\"type\":\"Enters\",\"value\":{}},\"modal\":{\"modes\":[{}]}},\"printed\":{\"condition\":{\"type\":\"Enters\",\"value\":{}},\"modal\":{\"modes\":[{}]}}} "
  Spec.it s "a triggered ability its controller alone is shown" $
    CommonSpec.assertCodec
      s
      TriggeredAbilitySource.codec
      TriggeredAbilitySource.MkTriggeredAbilitySource
        { TriggeredAbilitySource.source = ObjectId.MkObjectId 6,
          TriggeredAbilitySource.ability = ability,
          TriggeredAbilitySource.createdAt = Nothing,
          TriggeredAbilitySource.delayed = Map.empty,
          TriggeredAbilitySource.acquisition = Acquisition.Own,
          TriggeredAbilitySource.printed = Nothing,
          TriggeredAbilitySource.audience = Just (TriggerAudience.MkTriggerAudience (Set.singleton (PlayerId.MkPlayerId 1)) (Just (CardName.MkCardName (Text.pack "Bear")))),
          TriggeredAbilitySource.asEnters = Nothing
        }
      " {\"source\":6,\"ability\":{\"condition\":{\"type\":\"Enters\",\"value\":{}},\"modal\":{\"modes\":[{}]}},\"audience\":{\"seats\":[1],\"name\":\"Bear\"}} "
  -- CR 113.2c: the other half of an "As ~ enters and at the beginning of your upkeep" ability.
  Spec.it s "a triggered ability with an \"as enters\" half" $
    CommonSpec.assertCodec
      s
      TriggeredAbilitySource.codec
      TriggeredAbilitySource.MkTriggeredAbilitySource
        { TriggeredAbilitySource.source = ObjectId.MkObjectId 6,
          TriggeredAbilitySource.ability = ability,
          TriggeredAbilitySource.createdAt = Nothing,
          TriggeredAbilitySource.delayed = Map.empty,
          TriggeredAbilitySource.acquisition = Acquisition.Own,
          TriggeredAbilitySource.printed = Nothing,
          TriggeredAbilitySource.audience = Nothing,
          TriggeredAbilitySource.asEnters = Just (PrintedReplacement.MkPrintedReplacement Nothing (ReplacementEffect.EntryR (EntryR.MkEntryR Filter.IsSource (EntryRewrite.EntersTapState TapState.Tapped))) Set.empty (Just (AbilityName.MkAbilityName (Text.pack "both"))))
        }
      " {\"source\":6,\"ability\":{\"condition\":{\"type\":\"Enters\",\"value\":{}},\"modal\":{\"modes\":[{}]}},\"asEnters\":{\"effect\":{\"type\":\"EntryR\",\"value\":{\"matching\":{\"type\":\"IsSource\"},\"rewrite\":{\"type\":\"Tapped\"}}},\"name\":\"both\"}} "
