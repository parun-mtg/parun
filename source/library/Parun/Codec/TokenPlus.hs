{-# LANGUAGE Safe #-}

module Parun.Codec.TokenPlus where

import qualified Data.Sequence as Seq
import qualified Data.Typeable as Typeable
import qualified Numeric.Natural as Natural
import qualified Parun.Codec.Filter as Filter
import qualified Parun.Codec.Keyword as Keyword
import qualified Parun.Codec.TokenKinds as TokenKinds
import qualified Parun.JsonCodec.Arm as Arm
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.TokenPlus as TokenPlus

-- | The card and effect codecs are PARAMETERS for Parun.Codec.TokenR's reason.
codec :: (Typeable.Typeable card, Typeable.Typeable effect) => Codec.Codec card -> Codec.Codec effect -> Codec.Codec (TokenPlus.TokenPlus card effect)
codec cardCodec effectCodec =
  Arm.tagged
    tagOf
    [ Arm.payload "One" cardCodec TokenPlus.One (\x -> case x of TokenPlus.One y -> Just y; _ -> Nothing),
      Arm.payload "ThatMany" cardCodec TokenPlus.ThatMany (\x -> case x of TokenPlus.ThatMany y -> Just y; _ -> Nothing),
      Arm.payload "Instead" (TokenKinds.codec cardCodec) TokenPlus.Instead (\x -> case x of TokenPlus.Instead y -> Just y; _ -> Nothing),
      Arm.payload "InsteadCopies" (Filter.codec Keyword.codec) TokenPlus.InsteadCopies (\x -> case x of TokenPlus.InsteadCopies y -> Just y; _ -> Nothing),
      Arm.payload "RunEffects" (runEffects effectCodec) (uncurry TokenPlus.RunEffects) (\x -> case x of TokenPlus.RunEffects beyond effects -> Just (beyond, effects); _ -> Nothing)
    ]

runEffects :: (Typeable.Typeable effect) => Codec.Codec effect -> Codec.Codec (Natural.Natural, Seq.Seq effect)
runEffects effectCodec =
  Fields.object $
    (,)
      <$> Fields.defaulted "beyond" 0 Common.natural fst
      <*> Fields.required "effects" (Common.seq effectCodec) snd

tagOf :: TokenPlus.TokenPlus card effect -> String
tagOf x = case x of
  TokenPlus.One {} -> "One"
  TokenPlus.ThatMany {} -> "ThatMany"
  TokenPlus.Instead {} -> "Instead"
  TokenPlus.InsteadCopies {} -> "InsteadCopies"
  TokenPlus.RunEffects {} -> "RunEffects"
