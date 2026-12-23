{-# LANGUAGE Safe #-}

module Parun.Codec.AttackersAreSpec where

import qualified Data.Map.Strict as Map
import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.AttackersAre as AttackersAre
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.AttackersAre as AttackersAre.Type
import qualified Parun.Types.CardName as CardName.Type
import qualified Parun.Types.Existence as Existence
import qualified Parun.Types.Label as Label.Type
import qualified Parun.Types.Reference as Reference.Type

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.AttackersAre" $ do
  Spec.it s "keyed by attacker" $
    CommonSpec.assertCodec
      s
      AttackersAre.codec
      ( AttackersAre.Type.MkAttackersAre
          ( Map.fromList
              [ (labelled "bear", labelled "bob"),
                (Reference.Type.Printed Existence.Live (CardName.Type.MkCardName (Text.pack "Goblin Piker")) 2, Reference.Type.Printed Existence.Live (CardName.Type.MkCardName (Text.pack "Jace Beleren")) 1)
              ]
          )
      )
      " {\"attackers\":{\"$bear\":\"$bob\",\"Goblin Piker#2\":\"Jace Beleren\"}} "
  Spec.it s "nothing attacking" $
    CommonSpec.assertCodec s AttackersAre.codec (AttackersAre.Type.MkAttackersAre Map.empty) " {\"attackers\":{}} "
  Spec.it s "has a schema" $
    CommonSpec.assertHasSchema s AttackersAre.codec

labelled :: String -> Reference.Type.Reference
labelled = Reference.Type.Labelled . Label.Type.MkLabel . Text.pack
