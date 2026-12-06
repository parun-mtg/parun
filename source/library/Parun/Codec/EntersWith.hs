{-# LANGUAGE ApplicativeDo #-}
{-# LANGUAGE Safe #-}

module Parun.Codec.EntersWith where

import qualified Data.Maybe as Maybe
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified Data.Typeable as Typeable
import qualified Parun.Codec.Keyword as Keyword
import qualified Parun.Codec.Subtype as Subtype
import qualified Parun.Codec.WithCounters as WithCounters
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.EntersWith as EntersWith
import qualified Parun.Types.Subtype as Subtype.Type

-- | A bare object keyed by the record's field names, Parun.Codec.AsCopy's shape,
-- carrying that module's @Maybe WithCounters@ wire form for the same payload.
-- Every field is defaulted: a clause omits the half it does not print.
--
-- That the clause grants SOMETHING is 'Fields.objectWith''s check rather than a
-- field's, Parun.Codec.Modal's posture: it is a rule about which arm a card must
-- write -- a clause granting nothing is EntryRewrite.WithCounters -- and has no
-- schema representation.
--
-- The ability codec is a PARAMETER for Parun.Codec.CopyException's reason.
codec :: (Typeable.Typeable ability, Eq ability) => Codec.Codec ability -> Codec.Codec (EntersWith.EntersWith ability)
codec abilityCodec =
  let check e
        | Set.null (EntersWith.keywords e) && Seq.null (EntersWith.abilities e) && Set.null (EntersWith.creatureTypes e) =
            Left (Text.pack "enters-with clause grants no keyword, ability or creature type")
        | all (Maybe.isJust . Subtype.Type.creatureTypeWord) (EntersWith.creatureTypes e) = Right e
        | otherwise = Left (Text.pack "enters-with clause names a subtype that is not a creature type")
   in Fields.objectWith check $ do
        counters <- Fields.defaulted "counters" Nothing (Common.maybe WithCounters.codec) EntersWith.counters
        keywords <- Fields.defaulted "keywords" Set.empty (Common.set Keyword.codec) EntersWith.keywords
        abilities <- Fields.defaulted "abilities" Seq.empty (Common.seq abilityCodec) EntersWith.abilities
        creatureTypes <- Fields.defaulted "creatureTypes" Set.empty (Common.set Subtype.codec) EntersWith.creatureTypes
        pure EntersWith.MkEntersWith {EntersWith.counters = counters, EntersWith.keywords = keywords, EntersWith.abilities = abilities, EntersWith.creatureTypes = creatureTypes}
