{-# LANGUAGE Safe #-}

module Parun.Codec.TypeLine where

import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified Parun.Codec.CardType as CardType
import qualified Parun.Codec.Subtype as Subtype
import qualified Parun.Codec.Supertype as Supertype
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.TypeLine as TypeLine

-- | CR 205.1 gives a card at least one card type unconditionally, unlike its
-- subtypes and supertypes, so an empty set is a malformed file rather than a
-- card with no types.
hasTypes :: TypeLine.TypeLine -> Either Text.Text TypeLine.TypeLine
hasTypes tl =
  if Set.null (TypeLine.types tl)
    then Left (Text.pack "typeLine has no types")
    else Right tl

codec :: Codec.Codec TypeLine.TypeLine
codec =
  Fields.objectWith hasTypes $
    TypeLine.MkTypeLine
      <$> Fields.defaulted "supertypes" Set.empty (Common.set Supertype.codec) TypeLine.supertypes
      <*> Fields.required "types" (Common.set CardType.codec) TypeLine.types
      <*> Fields.defaulted "subtypes" [] (Common.distinctList Subtype.codec) TypeLine.subtypes
