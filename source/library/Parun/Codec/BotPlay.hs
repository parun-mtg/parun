{-# LANGUAGE Safe #-}

module Parun.Codec.BotPlay where

import qualified Data.Text as Text
import qualified Parun.Codec.Difficulty as Difficulty
import qualified Parun.Codec.Persona as Persona
import qualified Parun.Codec.SearchBudget as SearchBudget
import qualified Parun.Codec.Weights as Weights
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.BotPlay as BotPlay

-- | A named level under "level", any other under "budget"; a named style
-- under "style", any other under "weights".
codec :: Codec.Codec BotPlay.BotPlay
codec =
  Fields.object $
    BotPlay.MkBotPlay
      <$> eitherOf "budget" SearchBudget.codec "level" Difficulty.codec BotPlay.level
      <*> eitherOf "weights" Weights.codec "style" Persona.codec BotPlay.style

-- | Exactly one of two keys; the schema names both and requires neither, and
-- the decoder is the stricter.
eitherOf :: String -> Codec.Codec a -> String -> Codec.Codec b -> (o -> Either a b) -> Fields.Fields o (Either a b)
eitherOf left a right b get =
  let both =
        (,)
          <$> Fields.optional left a (either Just (const Nothing) . get)
          <*> Fields.optional right b (either (const Nothing) Just . get)
   in both
        { Fields.decode = \members -> do
            found <- Fields.decode both members
            case found of
              (Just x, Nothing) -> Right (Left x)
              (Nothing, Just y) -> Right (Right y)
              _ -> Left (Text.pack ("expected exactly one of " <> left <> " and " <> right))
        }
