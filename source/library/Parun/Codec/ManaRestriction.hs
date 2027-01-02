{-# LANGUAGE Safe #-}

module Parun.Codec.ManaRestriction where

import qualified Data.Set as Set
import qualified Parun.Codec.Filter as Filter
import qualified Parun.Codec.Keyword as Keyword
import qualified Parun.Codec.KeywordDesignator as KeywordDesignator
import qualified Parun.Codec.ManaSymbolKind as ManaSymbolKind
import qualified Parun.Codec.TurnUpProcedure as TurnUpProcedure
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.ManaRestriction as ManaRestriction

-- | Every one of CR 106.6's payment kinds, each DEFAULTED to Nothing. The
-- default is a refusal rather than a permission, so an omitted key never widens
-- what the printing allows; under "prohibits" an omitted key is a payment left
-- open, which is what "can't be spent to cast a nonartifact spell" says of
-- every payment it does not name.
codec :: Codec.Codec ManaRestriction.ManaRestriction
codec =
  Fields.object $
    ManaRestriction.MkManaRestriction
      <$> Fields.defaulted "casts" Nothing (Common.maybe (Filter.codec Keyword.codec)) ManaRestriction.casts
      <*> Fields.defaulted "activations" Nothing (Common.maybe (Filter.codec Keyword.codec)) ManaRestriction.activations
      <*> Fields.defaulted "keywordAbilities" Nothing (Common.maybe (KeywordDesignator.codec Keyword.codec)) ManaRestriction.keywordAbilities
      <*> Fields.defaulted "unlocks" Nothing (Common.maybe (Filter.codec Keyword.codec)) ManaRestriction.unlocks
      <*> Fields.defaulted "turnsFaceUp" Nothing (Common.maybe (Filter.codec Keyword.codec)) ManaRestriction.turnsFaceUp
      <*> Fields.defaulted "turnUpProcedures" Set.empty (Common.set TurnUpProcedure.codec) ManaRestriction.turnUpProcedures
      <*> Fields.defaulted "foretells" Nothing (Common.maybe (Filter.codec Keyword.codec)) ManaRestriction.foretells
      <*> Fields.defaulted "prohibits" False Common.boolean ManaRestriction.prohibits
      <*> Fields.defaulted "paysGeneric" True Common.boolean ManaRestriction.paysGeneric
      <*> Fields.defaulted "paysCostsContaining" Set.empty (Common.set ManaSymbolKind.codec) ManaRestriction.paysCostsContaining
      <*> Fields.defaulted "nthCast" Nothing (Common.maybe Common.natural) ManaRestriction.nthCast
      <*> Fields.defaulted "makesTokens" False Common.boolean ManaRestriction.makesTokens
      <*> Fields.defaulted "resolutions" Nothing (Common.maybe (Filter.codec Keyword.codec)) ManaRestriction.resolutions
