{-# LANGUAGE Safe #-}

module Parun.Json.Object where

import qualified Data.ByteString.Builder as Builder
import qualified Data.Maybe as Maybe
import qualified Data.Text as Text
import qualified Parun.Extra.Monoid as Monoid
import qualified Parun.Extra.Semigroup as Semigroup
import qualified Parun.Json.Array as Array
import qualified Parun.Json.Pair as Pair
import qualified Parun.Json.String as String
import qualified Parun.Zepto as Zepto

newtype Object a = MkObject
  { unwrap :: [Pair.Pair a]
  }
  deriving (Eq, Ord, Show)

decode :: Zepto.Parser a -> Zepto.Parser (Object a)
decode p =
  MkObject <$> (Zepto.char '{' *> Array.decodeBlanks *> Array.decodeElements '}' (Pair.decode p))

-- | An object's members read by the parser their key picks, those it picks none
-- for passed over by the first parser and left out.
decodeKeyed :: Zepto.Parser () -> (Text.Text -> Maybe (Zepto.Parser a)) -> Zepto.Parser (Object a)
decodeKeyed skip pick =
  let member = do
        name <- Pair.decodeName
        case pick (String.unwrap name) of
          Nothing -> Nothing <$ skip
          Just p -> Just . Pair.MkPair name <$> p
   in MkObject . Maybe.catMaybes <$> (Zepto.char '{' *> Array.decodeBlanks *> Array.decodeElements '}' member)

encode :: (a -> Builder.Builder) -> Object a -> Builder.Builder
encode b =
  Semigroup.around (Builder.charUtf8 '{') (Builder.charUtf8 '}')
    . Monoid.sepBy (Builder.charUtf8 ',')
    . fmap (Pair.encode b)
    . unwrap
