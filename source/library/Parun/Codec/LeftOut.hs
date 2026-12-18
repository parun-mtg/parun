{-# LANGUAGE ApplicativeDo #-}
{-# LANGUAGE Safe #-}

module Parun.Codec.LeftOut where

import qualified Parun.Codec.CombatDeclaration as CombatDeclaration
import qualified Parun.Codec.ObjectId as ObjectId
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.LeftOut as LeftOut

codec :: Codec.Codec LeftOut.LeftOut
codec = Fields.object $ do
  declaration <- Fields.required "declaration" CombatDeclaration.codec LeftOut.declaration
  creatures <- Fields.required "creatures" (Common.set ObjectId.codec) LeftOut.creatures
  pure LeftOut.MkLeftOut {LeftOut.declaration = declaration, LeftOut.creatures = creatures}
