{-# LANGUAGE Safe #-}

module Parun.Codec.EntriesTriggerSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.EntriesTrigger as EntriesTrigger
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.EntriesTrigger as EntriesTrigger
import qualified Parun.Types.EntryTriggering as EntryTriggering
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.TriggeringMove as TriggeringMove

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.EntriesTrigger" $ do
  -- Torpor Orb's "creatures entering don't cause abilities to trigger".
  Spec.it s "MkEntriesTrigger" $
    CommonSpec.assertCodec
      s
      EntriesTrigger.codec
      ( EntriesTrigger.MkEntriesTrigger
          { EntriesTrigger.entrants = Filter.HasCardType CardType.Creature,
            EntriesTrigger.bearers = Filter.And [],
            EntriesTrigger.move = TriggeringMove.Entering,
            EntriesTrigger.triggering = EntryTriggering.NoTrigger
          }
      )
      " {\"entrants\":{\"type\":\"HasCardType\",\"value\":\"Creature\"},\"triggering\":\"NoTrigger\"} "
  -- Hushbringer's "creatures ... dying don't cause abilities to trigger".
  Spec.it s "MkEntriesTrigger dying" $
    CommonSpec.assertCodec
      s
      EntriesTrigger.codec
      ( EntriesTrigger.MkEntriesTrigger
          { EntriesTrigger.entrants = Filter.HasCardType CardType.Creature,
            EntriesTrigger.bearers = Filter.And [],
            EntriesTrigger.move = TriggeringMove.Dying,
            EntriesTrigger.triggering = EntryTriggering.NoTrigger
          }
      )
      " {\"entrants\":{\"type\":\"HasCardType\",\"value\":\"Creature\"},\"move\":\"Dying\",\"triggering\":\"NoTrigger\"} "
  -- The Masamune's "of this creature or an emblem you own".
  Spec.it s "MkEntriesTrigger bearers" $
    CommonSpec.assertCodec
      s
      EntriesTrigger.codec
      ( EntriesTrigger.MkEntriesTrigger
          { EntriesTrigger.entrants = Filter.HasCardType CardType.Creature,
            EntriesTrigger.bearers = Filter.Or [Filter.IsSource, Filter.IsEmblem],
            EntriesTrigger.move = TriggeringMove.Dying,
            EntriesTrigger.triggering = EntryTriggering.AnAdditionalTime
          }
      )
      " {\"bearers\":{\"type\":\"Or\",\"value\":[{\"type\":\"IsSource\"},{\"type\":\"IsEmblem\"}]},\"entrants\":{\"type\":\"HasCardType\",\"value\":\"Creature\"},\"move\":\"Dying\",\"triggering\":\"AnAdditionalTime\"} "
  -- Dr. Beverly Crusher's "you gaining life", with no entrant.
  Spec.it s "MkEntriesTrigger gaining life" $
    CommonSpec.assertCodec
      s
      EntriesTrigger.codec
      ( EntriesTrigger.MkEntriesTrigger
          { EntriesTrigger.entrants = Filter.And [],
            EntriesTrigger.bearers = Filter.IsSource,
            EntriesTrigger.move = TriggeringMove.GainingLife,
            EntriesTrigger.triggering = EntryTriggering.AnAdditionalTime
          }
      )
      " {\"bearers\":{\"type\":\"IsSource\"},\"move\":\"GainingLife\",\"triggering\":\"AnAdditionalTime\"} "
  Spec.it s "has a schema" $
    CommonSpec.assertHasSchema s EntriesTrigger.codec
