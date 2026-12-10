{-# LANGUAGE ApplicativeDo #-}
{-# LANGUAGE Safe #-}

module Parun.Codec.CountersFromPermanents where

import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified Data.Typeable as Typeable
import qualified Parun.Codec.CounterSpread as CounterSpread
import qualified Parun.Codec.Filter as Filter
import qualified Parun.Codec.ObjectCount as ObjectCount
import qualified Parun.Codec.WhichCounters as WhichCounters
import qualified Parun.Codec.Zone as Zone
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.CounterSpread as CounterSpread.Type
import qualified Parun.Types.CountersFromPermanents as CountersFromPermanents
import qualified Parun.Types.ObjectCount as ObjectCount.Type
import qualified Parun.Types.WhichCounters as WhichCounters.Type
import qualified Parun.Types.Zone as Zone.Type

-- | A bare object keyed by the record's field names, Parun.Codec.TapPermanents'
-- shape. The keyword codec is a PARAMETER; see Parun.Codec.Filter's header.
-- The spread is omitted at FromOne, the one-permanent form.
--
-- Counters of any kind are accepted only at a count the payer does not settle
-- (Tayam, Luminous Enigma; Soul Diviner): no printing removes "one or more
-- counters" of any kind ('Fields.objectWith''s check). A ceiling (FromAmongAtMost)
-- is refused outright: no cost removes "up to" a count. Every is accepted only
-- spread FromAmong, every admitted permanent giving up its counters.
--
-- @zones@ defaults to the battlefield alone.
--
-- Unprinted: @zones@ other than the battlefield, alone or with Rift
-- Elemental's exile. They are refused, and
-- Parun.Codec.CountersFromPermanentsSpec's "rejects zones" proves the refusal.
codec :: (Typeable.Typeable keyword, Eq keyword) => Codec.Codec keyword -> Codec.Codec (CountersFromPermanents.CountersFromPermanents keyword)
codec keywordCodec =
  let check removal = case (CountersFromPermanents.kind removal, CountersFromPermanents.spread removal) of
        _ | CountersFromPermanents.count removal == ObjectCount.Type.Every && CountersFromPermanents.spread removal /= CounterSpread.Type.FromAmong -> Left (Text.pack "RemoveCounters: every counter is removed only from among the permanents")
        (_, CounterSpread.Type.FromAmongAtMost) -> Left (Text.pack "RemoveCounters: no cost removes up to a count")
        (WhichCounters.Type.OfAnyKind, CounterSpread.Type.FromAmongAtLeast) -> Left (Text.pack "RemoveCounters: counters of any kind are removed only at a fixed count")
        _
          | notElem (CountersFromPermanents.zones removal) [Set.singleton Zone.Type.Battlefield, Set.fromList [Zone.Type.Battlefield, Zone.Type.Exile]] -> Left (Text.pack "RemoveCounters: zones other than the battlefield, alone or with exile, are unprinted and not supported")
        _ -> Right removal
   in Fields.objectWith check $ do
        count <- Fields.required "count" ObjectCount.codec CountersFromPermanents.count
        kind <- Fields.required "kind" (WhichCounters.codec keywordCodec) CountersFromPermanents.kind
        whichPermanent <- Fields.required "whichPermanent" (Filter.codec keywordCodec) CountersFromPermanents.whichPermanent
        spread <- Fields.defaulted "spread" CounterSpread.Type.FromOne CounterSpread.codec CountersFromPermanents.spread
        zones <- Fields.defaulted "zones" (Set.singleton Zone.Type.Battlefield) (Common.set Zone.codec) CountersFromPermanents.zones
        pure CountersFromPermanents.MkCountersFromPermanents {CountersFromPermanents.count = count, CountersFromPermanents.kind = kind, CountersFromPermanents.whichPermanent = whichPermanent, CountersFromPermanents.spread = spread, CountersFromPermanents.zones = zones}
