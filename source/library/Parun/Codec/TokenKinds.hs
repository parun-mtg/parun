{-# LANGUAGE Safe #-}

module Parun.Codec.TokenKinds where

import qualified Data.Typeable as Typeable
import qualified Parun.JsonCodec.Arm as Arm
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.Types.TokenKinds as TokenKinds

-- | The card codec is a PARAMETER for Parun.Codec.TokenR's reason.
codec :: (Typeable.Typeable card) => Codec.Codec card -> Codec.Codec (TokenKinds.TokenKinds card)
codec cardCodec =
  Arm.tagged
    tagOf
    [ Arm.payload "OneOf" (Common.nonEmpty cardCodec) TokenKinds.OneOf (\x -> case x of TokenKinds.OneOf y -> Just y; _ -> Nothing),
      Arm.payload "EachOf" (Common.nonEmpty cardCodec) TokenKinds.EachOf (\x -> case x of TokenKinds.EachOf y -> Just y; _ -> Nothing)
    ]

tagOf :: TokenKinds.TokenKinds card -> String
tagOf x = case x of
  TokenKinds.OneOf {} -> "OneOf"
  TokenKinds.EachOf {} -> "EachOf"
