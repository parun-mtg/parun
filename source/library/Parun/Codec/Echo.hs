{-# LANGUAGE ApplicativeDo #-}
{-# LANGUAGE Safe #-}

module Parun.Codec.Echo where

import qualified Data.Typeable as Typeable
import qualified Parun.Codec.Cost as Cost
import qualified Parun.Codec.KeywordCount as KeywordCount
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.Echo as Echo

-- | A bare object keyed by the record's field names; @definedX@ is defaulted,
-- so a printed echo cost writes only its @cost@. The keyword codec is a
-- PARAMETER; see Parun.Codec.Filter's header.
codec :: (Typeable.Typeable keyword, Ord keyword) => Codec.Codec keyword -> Codec.Codec (Echo.Echo keyword)
codec keywordCodec = Fields.object $ do
  cost <- Fields.required "cost" (Cost.codec keywordCodec) Echo.cost
  definedX <- Fields.defaulted "definedX" Nothing (Common.maybe (KeywordCount.codec keywordCodec)) Echo.definedX
  pure Echo.MkEcho {Echo.cost = cost, Echo.definedX = definedX}
