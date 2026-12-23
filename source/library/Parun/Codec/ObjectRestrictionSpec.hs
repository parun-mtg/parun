{-# LANGUAGE Safe #-}

module Parun.Codec.ObjectRestrictionSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.ObjectRestriction as ObjectRestriction
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.Affected as Affected
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.ControllerRelation as ControllerRelation
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.Holder as Holder
import qualified Parun.Types.ObjectRestriction as ObjectRestriction
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.RestrictedAction as RestrictedAction

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.ObjectRestriction" $ do
  -- Garland, Royal Kidnapper's third clause (CR 701.21a / CR 101.2), which is
  -- also the one Affected in the pool that conjoins CR 109.5's controller with
  -- CR 108.3's owner -- so this round-trips the HeldBy Owner atom in the position a
  -- card actually writes it, not only as a bare filter.
  Spec.it s "MkObjectRestriction" $
    CommonSpec.assertCodec
      s
      ObjectRestriction.codec
      ( ObjectRestriction.MkObjectRestriction
          RestrictedAction.Sacrifice
          ( Affected.Matching
              ( Filter.And
                  [ Filter.HasCardType CardType.Creature,
                    Filter.HeldBy Holder.Controller (ControllerRelation.Related PlayerRelation.You),
                    Filter.Not (Filter.HeldBy Holder.Owner (ControllerRelation.Related PlayerRelation.You))
                  ]
              )
          )
          Nothing
      )
      " {\"action\":{\"type\":\"Sacrifice\"},\"affected\":{\"type\":\"Matching\",\"value\":{\"type\":\"And\",\"value\":[{\"type\":\"HasCardType\",\"value\":\"Creature\"},{\"type\":\"HeldBy\",\"value\":{\"holder\":\"Controller\",\"relation\":\"You\"}},{\"type\":\"Not\",\"value\":{\"type\":\"HeldBy\",\"value\":{\"holder\":\"Owner\",\"relation\":\"You\"}}}]}}} "
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s ObjectRestriction.codec
