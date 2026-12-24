{-# LANGUAGE Safe #-}

module Parun.Codec.AbilityTriggeredSpec where

import qualified Data.Map.Strict as Map
import qualified Data.Set as Set
import qualified GHC.Stack as Stack
import qualified Parun.Codec.AbilityTriggered as AbilityTriggered
import qualified Parun.Codec.TriggeredAbilitySourceSpec as TriggeredAbilitySourceSpec
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.AbilityTriggered as AbilityTriggered
import qualified Parun.Types.Acquisition as Acquisition
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.Timestamp as Timestamp
import qualified Parun.Types.TriggerSource as TriggerSource
import qualified Parun.Types.TriggeringMove as TriggeringMove

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.AbilityTriggered" $ do
  -- CR 603.2.
  Spec.it s "MkAbilityTriggered, every key" $
    CommonSpec.assertCodec
      s
      AbilityTriggered.codec
      ( AbilityTriggered.MkAbilityTriggered
          { AbilityTriggered.source = TriggerSource.OfObject (ObjectId.MkObjectId 1),
            AbilityTriggered.controller = PlayerId.MkPlayerId 0,
            AbilityTriggered.ability = TriggeredAbilitySourceSpec.ability,
            AbilityTriggered.stackObject = Just (ObjectId.MkObjectId 4),
            AbilityTriggered.causers = Map.singleton TriggeringMove.Entering (Set.singleton (ObjectId.MkObjectId 1)),
            AbilityTriggered.printed = Just TriggeredAbilitySourceSpec.ability,
            AbilityTriggered.acquisition = Acquisition.Copied (Timestamp.MkTimestamp 6)
          }
      )
      " {\"source\":{\"type\":\"OfObject\",\"value\":1},\"controller\":0,\"ability\":{\"condition\":{\"type\":\"Enters\",\"value\":{}},\"modal\":{\"modes\":[{}]}},\"stackObject\":4,\"causers\":[{\"key\":\"Entering\",\"value\":[1]}],\"printed\":{\"condition\":{\"type\":\"Enters\",\"value\":{}},\"modal\":{\"modes\":[{}]}},\"acquisition\":{\"type\":\"Copied\",\"value\":6}} "
  -- CR 726.2 / CR 702.179d: the same record for an inherent ability with no
  -- object behind it, where the controller is what tells two players' instances
  -- of the one ability apart.
  Spec.it s "a sourceless ability names its controller and nothing else" $
    CommonSpec.assertCodec
      s
      AbilityTriggered.codec
      ( AbilityTriggered.MkAbilityTriggered
          { AbilityTriggered.source = TriggerSource.Sourceless,
            AbilityTriggered.controller = PlayerId.MkPlayerId 1,
            AbilityTriggered.ability = TriggeredAbilitySourceSpec.ability,
            AbilityTriggered.stackObject = Nothing,
            AbilityTriggered.causers = Map.empty,
            AbilityTriggered.printed = Nothing,
            AbilityTriggered.acquisition = Acquisition.Own
          }
      )
      " {\"source\":{\"type\":\"Sourceless\"},\"controller\":1,\"ability\":{\"condition\":{\"type\":\"Enters\",\"value\":{}},\"modal\":{\"modes\":[{}]}}} "
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s AbilityTriggered.codec
