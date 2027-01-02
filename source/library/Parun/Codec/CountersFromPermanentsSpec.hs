{-# LANGUAGE Safe #-}

module Parun.Codec.CountersFromPermanentsSpec where

import qualified Data.Either as Either
import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.CountersFromPermanents as CountersFromPermanents
import qualified Parun.Codec.Keyword as Keyword
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.CostAmount as CostAmount
import qualified Parun.Types.CounterKind as CounterKind
import qualified Parun.Types.CounterName as CounterName
import qualified Parun.Types.CounterSpread as CounterSpread
import qualified Parun.Types.CountersFromPermanents as CountersFromPermanents
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.ObjectCount as ObjectCount
import qualified Parun.Types.PermanentPartner as PermanentPartner
import qualified Parun.Types.WhichCounters as WhichCounters

-- | Instantiated at 'Keyword.Keyword', the only concrete instantiation anywhere
-- in the pool.
codec :: Codec.Codec (CountersFromPermanents.CountersFromPermanents Keyword.Keyword)
codec = CountersFromPermanents.codec Keyword.codec

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.CountersFromPermanents" $ do
  -- Zameck Guildmage's one counter. The count is COUNTERS, and the key name is
  -- SINGULAR -- where TapPermanents' `whichPermanents` narrows a set of objects,
  -- this narrows the one permanent they come off.
  Spec.it s "MkCountersFromPermanents" $
    CommonSpec.assertCodec
      s
      codec
      ( CountersFromPermanents.MkCountersFromPermanents
          { CountersFromPermanents.count = ObjectCount.Exactly (CostAmount.Fixed 1),
            CountersFromPermanents.kind = WhichCounters.OfKind CounterKind.PlusOnePlusOne,
            CountersFromPermanents.whichPermanent = Filter.HasCardType CardType.Creature,
            CountersFromPermanents.spread = CounterSpread.FromOne,
            CountersFromPermanents.partner = Nothing
          }
      )
      " {\"count\":{\"type\":\"Fixed\",\"value\":1},\"kind\":{\"type\":\"OfKind\",\"value\":{\"type\":\"PlusOnePlusOne\"}},\"whichPermanent\":{\"type\":\"HasCardType\",\"value\":\"Creature\"}} "
  -- Tayam, Luminous Enigma's three counters of any kind, divided among
  -- creatures: the spread is written only where it is not the one-permanent
  -- default.
  Spec.it s "FromAmong" $
    CommonSpec.assertCodec
      s
      codec
      ( CountersFromPermanents.MkCountersFromPermanents
          { CountersFromPermanents.count = ObjectCount.Exactly (CostAmount.Fixed 3),
            CountersFromPermanents.kind = WhichCounters.OfAnyKind,
            CountersFromPermanents.whichPermanent = Filter.HasCardType CardType.Creature,
            CountersFromPermanents.spread = CounterSpread.FromAmong,
            CountersFromPermanents.partner = Nothing
          }
      )
      " {\"count\":{\"type\":\"Fixed\",\"value\":3},\"kind\":{\"type\":\"OfAnyKind\"},\"whichPermanent\":{\"type\":\"HasCardType\",\"value\":\"Creature\"},\"spread\":\"FromAmong\"} "
  -- Hankyu's "Remove all aim counters".
  Spec.it s "Every" $
    CommonSpec.assertCodec
      s
      codec
      ( CountersFromPermanents.MkCountersFromPermanents
          { CountersFromPermanents.count = ObjectCount.Every,
            CountersFromPermanents.kind = WhichCounters.OfKind (CounterKind.Named (CounterName.UnsafeMkCounterName (Text.pack "aim"))),
            CountersFromPermanents.whichPermanent = Filter.IsSource,
            CountersFromPermanents.spread = CounterSpread.FromAmong,
            CountersFromPermanents.partner = Nothing
          }
      )
      " {\"count\":{\"type\":\"Every\"},\"kind\":{\"type\":\"OfKind\",\"value\":{\"type\":\"Named\",\"value\":\"aim\"}},\"whichPermanent\":{\"type\":\"IsSource\"},\"spread\":\"FromAmong\"} "
  -- Rift Elemental's "a permanent you control or suspended card you own":
  -- exile's cards beside the permanents, written only where there is a partner.
  Spec.it s "partner" $
    CommonSpec.assertCodec
      s
      codec
      ( CountersFromPermanents.MkCountersFromPermanents
          { CountersFromPermanents.count = ObjectCount.Exactly (CostAmount.Fixed 1),
            CountersFromPermanents.kind = WhichCounters.OfKind CounterKind.Time,
            CountersFromPermanents.whichPermanent = Filter.IsSource,
            CountersFromPermanents.spread = CounterSpread.FromOne,
            CountersFromPermanents.partner = Just PermanentPartner.ExiledCards
          }
      )
      " {\"count\":{\"type\":\"Fixed\",\"value\":1},\"kind\":{\"type\":\"OfKind\",\"value\":{\"type\":\"Time\"}},\"whichPermanent\":{\"type\":\"IsSource\"},\"partner\":\"ExiledCards\"} "
  Spec.it s "rejects players" $
    Spec.assertBool
      s
      (Either.isLeft (Codec.decode codec =<< Common.parse (Text.pack "{\"count\":{\"type\":\"Fixed\",\"value\":1},\"kind\":{\"type\":\"OfKind\",\"value\":{\"type\":\"Time\"}},\"whichPermanent\":{\"type\":\"IsSource\"},\"partner\":\"Players\"}")))
      "expected a decode failure"
  Spec.it s "rejects commanders" $
    Spec.assertBool
      s
      (Either.isLeft (Codec.decode codec =<< Common.parse (Text.pack "{\"count\":{\"type\":\"Fixed\",\"value\":1},\"kind\":{\"type\":\"OfKind\",\"value\":{\"type\":\"Time\"}},\"whichPermanent\":{\"type\":\"IsSource\"},\"partner\":\"Commanders\"}")))
      "expected a decode failure"
  Spec.it s "rejects trackers" $
    Spec.assertBool
      s
      (Either.isLeft (Codec.decode codec =<< Common.parse (Text.pack "{\"count\":{\"type\":\"Fixed\",\"value\":1},\"kind\":{\"type\":\"OfKind\",\"value\":{\"type\":\"Time\"}},\"whichPermanent\":{\"type\":\"IsSource\"},\"partner\":\"Trackers\"}")))
      "expected a decode failure"
  Spec.it s "rejects every counter off one permanent" $
    Spec.assertBool
      s
      (Either.isLeft (Codec.decode codec =<< Common.parse (Text.pack "{\"count\":{\"type\":\"Every\"},\"kind\":{\"type\":\"OfKind\",\"value\":{\"type\":\"Stun\"}},\"whichPermanent\":{\"type\":\"IsSource\"}}")))
      "expected a decode failure"
  Spec.it s "rejects counters of any kind at a floor" $
    Spec.assertBool
      s
      (Either.isLeft (Codec.decode codec =<< Common.parse (Text.pack "{\"count\":{\"type\":\"Fixed\",\"value\":1},\"kind\":{\"type\":\"OfAnyKind\"},\"whichPermanent\":{\"type\":\"IsSource\"},\"spread\":\"FromAmongAtLeast\"}")))
      "expected a decode failure"
  Spec.it s "rejects a ceiling" $
    Spec.assertBool
      s
      (Either.isLeft (Codec.decode codec =<< Common.parse (Text.pack "{\"count\":{\"type\":\"Fixed\",\"value\":3},\"kind\":{\"type\":\"OfKind\",\"value\":{\"type\":\"Stun\"}},\"whichPermanent\":{\"type\":\"IsSource\"},\"spread\":\"FromAmongAtMost\"}")))
      "expected a decode failure"
