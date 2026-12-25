{-# LANGUAGE Safe #-}

module Parun.Codec.CardTypeOffer where

import qualified Parun.Codec.CardType as CardType
import qualified Parun.Codec.ExiledPile as ExiledPile
import qualified Parun.JsonCodec.Arm as Arm
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.CardTypeOffer as CardTypeOffer

codec :: Codec.Codec CardTypeOffer.CardTypeOffer
codec =
  let sharedIn =
        Fields.object $
          (,)
            <$> Fields.required "count" Common.natural fst
            <*> Fields.required "pile" ExiledPile.codec snd
   in Arm.tagged
        tagOf
        [ Arm.nullary "Every" CardTypeOffer.Every,
          Arm.payload "Listed" (Common.nonEmpty CardType.codec) CardTypeOffer.Listed (\x -> case x of CardTypeOffer.Listed y -> Just y; _ -> Nothing),
          Arm.payload "SharedIn" sharedIn (uncurry CardTypeOffer.SharedIn) (\x -> case x of CardTypeOffer.SharedIn n pile -> Just (n, pile); _ -> Nothing)
        ]

tagOf :: CardTypeOffer.CardTypeOffer -> String
tagOf x = case x of
  CardTypeOffer.Every -> "Every"
  CardTypeOffer.Listed _ -> "Listed"
  CardTypeOffer.SharedIn _ _ -> "SharedIn"
