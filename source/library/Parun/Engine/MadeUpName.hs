{-# LANGUAGE Safe #-}

-- | The form of a name a player makes up for a token (Prompt.NameToken), which
-- no rule bounds: docs/decisions/what-a-name-a-player-makes-up-may-be.md. Pure
-- text, no game state.
module Parun.Engine.MadeUpName where

import qualified Control.Monad as Monad
import qualified Data.Char as Char
import qualified Data.Text as Text
import qualified Numeric.Natural as Natural.Type
import qualified Parun.Extra.Natural as Natural
import qualified Parun.Types.CardName as CardName
import qualified Parun.Types.Subtype as Subtype

-- | The name as the token has it, the space around it dropped, or Nothing for
-- one that may not be given.
accepted :: Maybe Natural.Type.Natural -> CardName.CardName -> Maybe CardName.CardName
accepted letters name = do
  let given = Text.strip (CardName.unwrap name)
      most = maybe longest Natural.toIntSaturating letters
  Monad.guard (not (Text.null given) && Text.compareLength given most /= GT)
  Monad.guard (maybe (not (Text.any Char.isControl given)) (const (Text.all Char.isLetter given)) letters)
  pure (CardName.MkCardName given)

-- | The most characters a name of no stated length has.
longest :: Int
longest = 60

-- | The name to fall back on: the first subtype's word, cut to the letters
-- allowed, and "Token" for a token with none.
suggested :: Maybe Natural.Type.Natural -> [Subtype.Subtype] -> CardName.CardName
suggested letters subtypes =
  let word = case subtypes of
        first : _ -> Subtype.subtypeWord first
        [] -> Text.pack "Token"
   in CardName.MkCardName (maybe word (\n -> Text.take (Natural.toIntSaturating n) (Text.filter Char.isLetter word)) letters)
