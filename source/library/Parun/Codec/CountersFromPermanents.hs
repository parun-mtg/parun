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

-- | A bare object keyed by the record's field names. The keyword codec is a
-- PARAMETER; see Parun.Codec.Filter's header. The spread is omitted at FromOne,
-- the one-permanent form, and @partner@ where the permanents are all the cost
-- ranges over.
--
-- Counters of any kind are accepted only at a count the payer does not settle
-- (Soul Diviner), a ceiling (FromAmongAtMost) never, and Every only spread
-- FromAmong ('Fields.objectWith''s check).
--
-- Unprinted: a removal whose partner is players (MTGJSON AtomicCards,
-- 2026-12-08). It is refused, and Parun.Codec.CountersFromPermanentsSpec's
-- "rejects players" proves the refusal. Likewise commanders in the command zone,
-- by its "rejects commanders", and gameplay trackers, by its "rejects trackers".
codec :: (Typeable.Typeable keyword, Eq keyword) => Codec.Codec keyword -> Codec.Codec (CountersFromPermanents.CountersFromPermanents keyword)
codec keywordCodec =
  let check removal = case (CountersFromPermanents.kind removal, CountersFromPermanents.spread removal) of
        _ | CountersFromPermanents.count removal == ObjectCount.Type.Every && CountersFromPermanents.spread removal /= CounterSpread.Type.FromAmong -> Left (Text.pack "RemoveCounters: every counter is removed only from among the permanents")
        (_, CounterSpread.Type.FromAmongAtMost) -> Left (Text.pack "RemoveCounters: no cost removes up to a count")
        (WhichCounters.Type.OfAnyKind, CounterSpread.Type.FromAmongAtLeast) -> Left (Text.pack "RemoveCounters: counters of any kind are removed only at a fixed count")
        _ | CountersFromPermanents.partner removal == Just PermanentPartner.Commanders -> Left (Text.pack "RemoveCounters: no cost removes a counter from a card in the command zone")
        _ | CountersFromPermanents.partner removal == Just PermanentPartner.Trackers -> Left (Text.pack "RemoveCounters: no cost removes a counter from a gameplay tracker")
        _ | CountersFromPermanents.partner removal == Just PermanentPartner.Players -> Left (Text.pack "RemoveCounters: no cost removes a counter from a player")
        _ -> Right removal
   in Fields.objectWith check $
        CountersFromPermanents.MkCountersFromPermanents
          <$> Fields.required "count" ObjectCount.codec CountersFromPermanents.count
          <*> Fields.required "kind" (WhichCounters.codec keywordCodec) CountersFromPermanents.kind
          <*> Fields.required "whichPermanent" (Filter.codec keywordCodec) CountersFromPermanents.whichPermanent
          <*> Fields.defaulted "spread" CounterSpread.Type.FromOne CounterSpread.codec CountersFromPermanents.spread
          <*> Fields.optional "partner" Arm.enum CountersFromPermanents.partner
