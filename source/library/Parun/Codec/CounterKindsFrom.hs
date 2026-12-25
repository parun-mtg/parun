{-# LANGUAGE Safe #-}

module Parun.Codec.CounterKindsFrom where

import qualified Parun.Codec.Keyword as Keyword
import qualified Parun.Codec.KeywordDesignator as KeywordDesignator
import qualified Parun.Codec.ObjectRef as ObjectRef
import qualified Parun.Codec.SlotName as SlotName
import qualified Parun.JsonCodec.Arm as Arm
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.CounterKindsFrom as CounterKindsFrom

codec :: Codec.Codec CounterKindsFrom.CounterKindsFrom
codec =
  let keywordsOn =
        Fields.object $
          (,)
            <$> Fields.required "keyword" (KeywordDesignator.codec Keyword.codec) fst
            <*> Fields.required "ref" ObjectRef.codec snd
   in Arm.tagged
        tagOf
        [ Arm.payload "KindsOn" ObjectRef.codec CounterKindsFrom.KindsOn (\x -> case x of CounterKindsFrom.KindsOn y -> Just y; _ -> Nothing),
          Arm.payload "KindsBound" SlotName.codec CounterKindsFrom.KindsBound (\x -> case x of CounterKindsFrom.KindsBound y -> Just y; _ -> Nothing),
          Arm.payload "KeywordsOn" keywordsOn (uncurry CounterKindsFrom.KeywordsOn) (\x -> case x of CounterKindsFrom.KeywordsOn d y -> Just (d, y); _ -> Nothing)
        ]

tagOf :: CounterKindsFrom.CounterKindsFrom -> String
tagOf x = case x of
  CounterKindsFrom.KindsOn {} -> "KindsOn"
  CounterKindsFrom.KindsBound {} -> "KindsBound"
  CounterKindsFrom.KeywordsOn {} -> "KeywordsOn"
