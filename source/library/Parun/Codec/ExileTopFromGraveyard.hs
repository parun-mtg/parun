{-# LANGUAGE ApplicativeDo #-}
{-# LANGUAGE Safe #-}

module Parun.Codec.ExileTopFromGraveyard where

import qualified Data.Text as Text
import qualified Data.Typeable as Typeable
import qualified Parun.Codec.Filter as Filter
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.ExileTopFromGraveyard as ExileTopFromGraveyard

-- | A bare object keyed by the record's field names. The keyword codec is a
-- PARAMETER; see Parun.Codec.Filter's header.
codec :: (Typeable.Typeable keyword, Eq keyword) => Codec.Codec keyword -> Codec.Codec (ExileTopFromGraveyard.ExileTopFromGraveyard keyword)
codec keywordCodec = Fields.objectWith printed $ do
  count <- Fields.required "count" Common.natural ExileTopFromGraveyard.count
  whichCards <- Fields.required "whichCards" (Filter.codec keywordCodec) ExileTopFromGraveyard.whichCards
  pure ExileTopFromGraveyard.MkExileTopFromGraveyard {ExileTopFromGraveyard.count = count, ExileTopFromGraveyard.whichCards = whichCards}

-- Unprinted: a cost exiling none of a graveyard's top cards, which
-- Parun.Engine.Cost would pay by moving nothing.
printed :: ExileTopFromGraveyard.ExileTopFromGraveyard keyword -> Either Text.Text (ExileTopFromGraveyard.ExileTopFromGraveyard keyword)
printed exile =
  if ExileTopFromGraveyard.count exile == 0
    then Left (Text.pack "ExileTopFromGraveyard: a count of 0 is unprinted and not supported")
    else Right exile
