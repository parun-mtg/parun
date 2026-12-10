{-# LANGUAGE ApplicativeDo #-}
{-# LANGUAGE Safe #-}

module Parun.Codec.CountersFromPermanents where

import qualified Data.Text as Text
import qualified Data.Typeable as Typeable
import qualified Parun.Codec.CounterSpread as CounterSpread
import qualified Parun.Codec.Filter as Filter
import qualified Parun.Codec.ObjectCount as ObjectCount
import qualified Parun.Codec.WhichCounters as WhichCounters
import qualified Parun.JsonCodec.Arm as Arm
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.CounterSpread as CounterSpread.Type
import qualified Parun.Types.CountersFromPermanents as CountersFromPermanents
import qualified Parun.Types.ObjectCount as ObjectCount.Type
import qualified Parun.Types.PermanentPartner as PermanentPartner
import qualified Parun.Types.WhichCounters as WhichCounters.Type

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
-- @partner@ is omitted where the permanents are all the cost ranges over.
--
-- Unprinted: a removal whose partner is players (MTGJSON AtomicCards,
-- 2026-12-08: no cost removes counters "from" you, a player or an opponent;
-- such a card would refute this). It is refused, and
-- Parun.Codec.CountersFromPermanentsSpec's "rejects players" proves the refusal.
codec :: (Typeable.Typeable keyword, Eq keyword) => Codec.Codec keyword -> Codec.Codec (CountersFromPermanents.CountersFromPermanents keyword)
codec keywordCodec =
  let check removal = case (CountersFromPermanents.kind removal, CountersFromPermanents.spread removal) of
        _ | CountersFromPermanents.count removal == ObjectCount.Type.Every && CountersFromPermanents.spread removal /= CounterSpread.Type.FromAmong -> Left (Text.pack "RemoveCounters: every counter is removed only from among the permanents")
        (_, CounterSpread.Type.FromAmongAtMost) -> Left (Text.pack "RemoveCounters: no cost removes up to a count")
        (WhichCounters.Type.OfAnyKind, CounterSpread.Type.FromAmongAtLeast) -> Left (Text.pack "RemoveCounters: counters of any kind are removed only at a fixed count")
        _ | CountersFromPermanents.partner removal == Just PermanentPartner.Players -> Left (Text.pack "RemoveCounters: no cost removes a counter from a player")
        _ -> Right removal
   in Fields.objectWith check $ do
        count <- Fields.required "count" ObjectCount.codec CountersFromPermanents.count
        kind <- Fields.required "kind" (WhichCounters.codec keywordCodec) CountersFromPermanents.kind
        whichPermanent <- Fields.required "whichPermanent" (Filter.codec keywordCodec) CountersFromPermanents.whichPermanent
        spread <- Fields.defaulted "spread" CounterSpread.Type.FromOne CounterSpread.codec CountersFromPermanents.spread
        partner <- Fields.optional "partner" Arm.enum CountersFromPermanents.partner
        pure CountersFromPermanents.MkCountersFromPermanents {CountersFromPermanents.count = count, CountersFromPermanents.kind = kind, CountersFromPermanents.whichPermanent = whichPermanent, CountersFromPermanents.spread = spread, CountersFromPermanents.partner = partner}
