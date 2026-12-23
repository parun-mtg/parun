{-# LANGUAGE Safe #-}

module Parun.Codec.PermanentBecomesDesignatedSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.PermanentBecomesDesignated as PermanentBecomesDesignated
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.ControllerRelation as ControllerRelation
import qualified Parun.Types.Designation as Designation
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.Holder as Holder
import qualified Parun.Types.PermanentBecomesDesignated as PermanentBecomesDesignated
import qualified Parun.Types.PlayerRelation as PlayerRelation

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.PermanentBecomesDesignated" $ do
  Spec.it s "MkPermanentBecomesDesignated, Renowned over a controlled set" $
    CommonSpec.assertCodec
      s
      PermanentBecomesDesignated.codec
      ( PermanentBecomesDesignated.MkPermanentBecomesDesignated
          { PermanentBecomesDesignated.designation = Designation.Renowned,
            PermanentBecomesDesignated.filter = Filter.HeldBy Holder.Controller (ControllerRelation.Related PlayerRelation.You)
          }
      )
      " {\"designation\":\"Renowned\",\"filter\":{\"type\":\"HeldBy\",\"value\":{\"holder\":\"Controller\",\"relation\":\"You\"}}} "
  -- The other designation, over the source itself.
  Spec.it s "MkPermanentBecomesDesignated, Monstrous over the source" $
    CommonSpec.assertCodec
      s
      PermanentBecomesDesignated.codec
      ( PermanentBecomesDesignated.MkPermanentBecomesDesignated
          { PermanentBecomesDesignated.designation = Designation.Monstrous,
            PermanentBecomesDesignated.filter = Filter.IsSource
          }
      )
      " {\"designation\":\"Monstrous\",\"filter\":{\"type\":\"IsSource\"}} "
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s PermanentBecomesDesignated.codec
