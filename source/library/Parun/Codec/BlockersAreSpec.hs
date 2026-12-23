{-# LANGUAGE Safe #-}

module Parun.Codec.BlockersAreSpec where

import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.BlockersAre as BlockersAre
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.BlockersAre as BlockersAre.Type
import qualified Parun.Types.Label as Label.Type
import qualified Parun.Types.Reference as Reference.Type

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.BlockersAre" $ do
  Spec.it s "blocked" $
    CommonSpec.assertCodec
      s
      BlockersAre.codec
      (BlockersAre.Type.MkBlockersAre (labelled "bear") (Just (Set.fromList [labelled "wall", labelled "guard"])))
      " {\"attacker\":\"$bear\",\"blockers\":[\"$guard\",\"$wall\"]} "
  Spec.it s "blocked by nothing" $
    CommonSpec.assertCodec s BlockersAre.codec (BlockersAre.Type.MkBlockersAre (labelled "bear") (Just Set.empty)) " {\"attacker\":\"$bear\",\"blockers\":[]} "
  Spec.it s "unblocked is null" $
    CommonSpec.assertCodec s BlockersAre.codec (BlockersAre.Type.MkBlockersAre (labelled "bear") Nothing) " {\"attacker\":\"$bear\",\"blockers\":null} "
  Spec.it s "has a schema" $
    CommonSpec.assertHasSchema s BlockersAre.codec

labelled :: String -> Reference.Type.Reference
labelled = Reference.Type.Labelled . Label.Type.MkLabel . Text.pack
