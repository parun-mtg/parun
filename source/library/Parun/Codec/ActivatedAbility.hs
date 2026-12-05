{-# LANGUAGE ApplicativeDo #-}
{-# LANGUAGE Safe #-}

module Parun.Codec.ActivatedAbility where

import qualified Data.Typeable as Typeable
import qualified Parun.Codec.AbilityName as AbilityName
import qualified Parun.Codec.ActivationRestriction as ActivationRestriction
import qualified Parun.Codec.Activator as Activator
import qualified Parun.Codec.Condition as Condition
import qualified Parun.Codec.Copyability as Copyability
import qualified Parun.Codec.Cost as Cost
import qualified Parun.Codec.CostChoice as CostChoice
import qualified Parun.Codec.DefinedX as DefinedX
import qualified Parun.Codec.Keyword as Keyword
import qualified Parun.Codec.Modal as Modal
import qualified Parun.Codec.PlayerSlot as PlayerSlot
import qualified Parun.Codec.Quantity as Quantity
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.ActivatedAbility as ActivatedAbility
import qualified Parun.Types.Activator as Activator.Type
import qualified Parun.Types.Copyability as Copyability.Type
import qualified Parun.Types.PlayerRelation as PlayerRelation

-- | The wire format is unchanged by the conversion to a bundle; what it adds is
-- the schema.
codec :: (Typeable.Typeable card, Eq card, Typeable.Typeable ability, Eq ability) => Codec.Codec card -> Codec.Codec ability -> Codec.Codec (ActivatedAbility.ActivatedAbility card ability)
codec cardCodec abilityCodec = Fields.object $ do
  cost <- Fields.required "cost" (Cost.codec Keyword.codec) ActivatedAbility.cost
  -- CR 602.2b: emitted only for a cost that prints a choice.
  costChoices <- Fields.defaulted "costChoices" [] (Common.list CostChoice.codec) ActivatedAbility.costChoices
  -- CR 101.1: the ceilings this ability's own words put on CR 602.2b's announced
  -- X (Parun.Types.ActivatedAbility), emitted only for an ability that states one.
  maximumX <- Fields.defaulted "maximumX" [] (Common.list Quantity.codec) ActivatedAbility.maximumX
  -- CR 101.1: the floor on that X, emitted only for an ability that states one.
  -- CR 107.3c: emitted only for an ability whose text defines its X.
  definedX <- Fields.defaulted "definedX" Nothing (Common.maybe DefinedX.codec) ActivatedAbility.definedX
  modal <- Fields.required "modal" (Modal.codec cardCodec abilityCodec) ActivatedAbility.modal
  -- CR 602.5: emitted only for a restricted ability, so the absence of the key
  -- is CR 117.1b's default -- no "activate only ..." rider at all.
  restrictions <- Fields.defaulted "restrictions" [] (Common.list ActivationRestriction.codec) ActivatedAbility.restrictions
  -- CR 602.1b: emitted only for an ability that names its activators, so the
  -- absence of the key is CR 602.2's default -- the controller alone.
  activator <- Fields.defaulted "activator" (Activator.Type.Related PlayerRelation.You) Activator.codec ActivatedAbility.activator
  -- CR 702.178a: emitted only for a GRANTED ability, so the absence of the key
  -- means the object simply has this ability.
  condition <- Fields.defaulted "condition" Nothing (Common.maybe Condition.codec) ActivatedAbility.condition
  -- CR 613.1f: emitted only for an ability another clause of the same card refers
  -- to, so the absence of the key means nothing names it.
  name <- Fields.defaulted "name" Nothing (Common.maybe AbilityName.codec) ActivatedAbility.name
  -- CR 702: the keyword whose rules the ability is under. A card may write it
  -- only for a keyword rule 702 does NOT state an ability for -- CR 702.177a's
  -- exhaust, which adds rules to the ability printed after it -- and
  -- Parun.CardSpec's "CR 702 no card claims a keyword minted an ability it
  -- printed" is the lint that keeps the minters' side theirs. It is also on the
  -- wire because Parun.Codec.GameState reaches this codec through
  -- Parun.Codec.Object: an ability already on the stack carries its stamp, and a
  -- state that round-tripped without the key would come back a printed ability.
  keyword <- Fields.defaulted "keyword" Nothing (Common.maybe Keyword.codec) ActivatedAbility.keyword
  -- CR 113.6g: emitted only for an ability that says it can't be copied.
  copyability <- Fields.defaulted "copyability" Copyability.Type.Copyable Copyability.codec ActivatedAbility.copyability
  -- CR 115.10a: emitted only for an ability that chooses a player as it is
  -- announced.
  chosenPlayer <- Fields.defaulted "chosenPlayer" Nothing (Common.maybe PlayerSlot.codec) ActivatedAbility.chosenPlayer
  pure
    ActivatedAbility.MkActivatedAbility
      { ActivatedAbility.cost = cost,
        ActivatedAbility.costChoices = costChoices,
        ActivatedAbility.maximumX = maximumX,
        ActivatedAbility.definedX = definedX,
        ActivatedAbility.modal = modal,
        ActivatedAbility.restrictions = restrictions,
        ActivatedAbility.activator = activator,
        ActivatedAbility.condition = condition,
        ActivatedAbility.name = name,
        ActivatedAbility.keyword = keyword,
        ActivatedAbility.copyability = copyability,
        ActivatedAbility.chosenPlayer = chosenPlayer
      }
