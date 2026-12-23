{-# LANGUAGE Safe #-}

module Parun.Codec.ManaUnit where

import qualified Data.Set as Set
import qualified Parun.Codec.ManaRestriction as ManaRestriction
import qualified Parun.Codec.ManaRetention as ManaRetention
import qualified Parun.Codec.ManaRider as ManaRider
import qualified Parun.Codec.ManaType as ManaType
import qualified Parun.Codec.ObjectId as ObjectId
import qualified Parun.Codec.ProductionTag as ProductionTag
import qualified Parun.Codec.SourceChoices as SourceChoices
import qualified Parun.Codec.SpendTrigger as SpendTrigger
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.ManaUnit as ManaUnit

-- | All nine axes, CR 106.6's three included: a restriction is a predicate over
-- the object being paid for and a rider is an effect on it, so both ride the
-- unit rather than being recoverable from the source that made it.
--
-- Every key REQUIRED, unlike Parun.Codec.ManaAddition's. This is game state
-- rather than card data, written and read back by the replay transcript, so a
-- defaulted key would let a dropped field round trip silently. The five
-- exceptions are `moreRestrictions`, `sourceLastExiled`, `spendTrigger`,
-- `producer` and `undecided`, empty on all but Cultivator Drone's under Piracy, Ice Cauldron's,
-- Pyromancer's Goggles' and Tecutlan's mana and mana being offered, and so
-- written only when set, which
-- keeps the pools every scenario renders unchanged; their round trip is still
-- exact.
--
-- `restrictions` is split across two keys for the same reason: "restriction"
-- holds the least (null for none), "moreRestrictions" the rest.
codec :: Codec.Codec ManaUnit.ManaUnit
codec =
  Fields.object $
    ( \manaType tags retention restriction moreRestrictions rider sourceChoices spendTrigger sourceLastExiled producer undecided ->
        ManaUnit.MkManaUnit
          { ManaUnit.manaType = manaType,
            ManaUnit.tags = tags,
            ManaUnit.retention = retention,
            ManaUnit.restrictions = maybe id Set.insert restriction moreRestrictions,
            ManaUnit.rider = rider,
            ManaUnit.spendTrigger = spendTrigger,
            ManaUnit.sourceChoices = sourceChoices,
            ManaUnit.sourceLastExiled = sourceLastExiled,
            ManaUnit.producer = producer,
            ManaUnit.undecided = undecided
          }
    )
      <$> Fields.required "manaType" ManaType.codec ManaUnit.manaType
      <*> Fields.required "tags" (Common.set ProductionTag.codec) ManaUnit.tags
      <*> Fields.required "retention" ManaRetention.codec ManaUnit.retention
      <*> Fields.required "restriction" (Common.maybe ManaRestriction.codec) (Set.lookupMin . ManaUnit.restrictions)
      <*> Fields.defaulted "moreRestrictions" Set.empty (Common.set ManaRestriction.codec) (Set.drop 1 . ManaUnit.restrictions)
      <*> Fields.required "rider" (Common.maybe ManaRider.codec) ManaUnit.rider
      <*> Fields.required "sourceChoices" (Common.maybe SourceChoices.codec) ManaUnit.sourceChoices
      <*> Fields.defaulted "spendTrigger" Nothing (Common.maybe SpendTrigger.codec) ManaUnit.spendTrigger
      <*> Fields.defaulted "sourceLastExiled" Nothing (Common.maybe ObjectId.codec) ManaUnit.sourceLastExiled
      <*> Fields.defaulted "producer" Nothing (Common.maybe ObjectId.codec) ManaUnit.producer
      <*> Fields.defaulted "undecided" False Common.boolean ManaUnit.undecided
