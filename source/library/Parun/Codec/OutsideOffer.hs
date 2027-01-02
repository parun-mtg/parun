{-# LANGUAGE Safe #-}

module Parun.Codec.OutsideOffer where

import qualified Parun.Codec.Filter as Filter
import qualified Parun.Codec.Keyword as Keyword
import qualified Parun.Codec.PlayerRef as PlayerRef
import qualified Parun.JsonCodec.Arm as Arm
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.Filter as Filter.Type
import qualified Parun.Types.Keyword as Keyword.Type
import qualified Parun.Types.OutsideOffer as OutsideOffer
import qualified Parun.Types.PlayerRef as PlayerRef.Type

codec :: Codec.Codec OutsideOffer.OutsideOffer
codec =
  Arm.tagged
    tagOf
    [ Arm.nullary "Owned" OutsideOffer.Owned,
      Arm.payload "Sideboard" sideboardCodec (uncurry OutsideOffer.Sideboard) (\x -> case x of OutsideOffer.Sideboard player until_ -> Just (player, until_); _ -> Nothing)
    ]

-- Sideboard's payload: whose, and what its random reveal stops at.
sideboardCodec :: Codec.Codec (PlayerRef.Type.PlayerRef, Maybe (Filter.Type.Filter Keyword.Type.Keyword))
sideboardCodec =
  Fields.object $
    (,)
      <$> Fields.required "player" PlayerRef.codec fst
      <*> Fields.optional "until" (Filter.codec Keyword.codec) snd

tagOf :: OutsideOffer.OutsideOffer -> String
tagOf x = case x of
  OutsideOffer.Owned {} -> "Owned"
  OutsideOffer.Sideboard {} -> "Sideboard"
