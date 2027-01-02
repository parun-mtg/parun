{-# LANGUAGE Safe #-}

-- | The Manabrew protocol's vocabulary (https://docs.manabrew.app/protocol/,
-- CC-BY-4.0): how it spells an id, and a request it refuses.
module Parun.Web.Manabrew.Wire where

import qualified Control.Monad as Monad
import qualified Data.Bifunctor as Bifunctor
import qualified Data.Text as Text
import qualified Numeric.Natural as Natural
import qualified Parun.Json.Pair as Pair
import qualified Parun.Json.Value as Value
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.Types.Color as Color
import qualified Parun.Types.ManaType as ManaType
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.PlayerId as PlayerId

-- | Why a message was refused, as the protocol's ProtocolErrorCode.
data Code
  = MkStalePrompt
  | MkWrongPlayer
  | MkWrongPromptType
  | MkUnknownActionId
  | MkCancelNotAllowed
  | MkInvalidShape
  deriving (Bounded, Enum, Eq, Show)

-- | A refused message, the prompt it answered still open.
data Problem = MkProblem
  { code :: Code,
    message :: Text.Text
  }
  deriving (Eq, Show)

codeName :: Code -> String
codeName c = case c of
  MkStalePrompt -> "stalePrompt"
  MkWrongPlayer -> "wrongPlayer"
  MkWrongPromptType -> "wrongPromptType"
  MkUnknownActionId -> "unknownActionId"
  MkCancelNotAllowed -> "cancelNotAllowed"
  MkInvalidShape -> "invalidShape"

-- | A ProtocolError, beside the prompt it is about.
problem :: Natural.Natural -> Problem -> Value.Value
problem promptId p =
  Value.object
    [ Value.pair "code" (Value.string (codeName (code p))),
      Value.pair "message" (Value.text (message p)),
      Value.pair "promptId" (natural promptId)
    ]

-- | A refusal of a message that does not read as what was asked for.
invalid :: String -> Either Problem a
invalid = Left . MkProblem MkInvalidShape . Text.pack

-- | A codec reader's failure as a refusal.
reading :: Either Text.Text a -> Either Problem a
reading = Bifunctor.first (MkProblem MkInvalidShape)

natural :: Natural.Natural -> Value.Value
natural = Value.integer . toInteger

-- | An object's fields, those with nothing to say left out.
fields :: [(String, Maybe Value.Value)] -> Value.Value
fields pairs = Value.object $ do
  (key, Just value) <- pairs
  pure (Value.pair key value)

player :: PlayerId.PlayerId -> Text.Text
player pid = Text.pack ("player-" <> show (PlayerId.unwrap pid))

-- | An object's id. CR 400.7: a card that changes zones is a new object, so it
-- has a new id there.
card :: ObjectId.ObjectId -> Text.Text
card oid = Text.pack ("card-" <> show (ObjectId.unwrap oid))

-- | A colour's letter, which its protocol has for CR 105.1's five alone.
color :: Color.Color -> Text.Text
color c = Text.pack $ case c of
  Color.White -> "W"
  Color.Blue -> "U"
  Color.Black -> "B"
  Color.Red -> "R"
  Color.Green -> "G"
  Color.Gold -> ""
  Color.Pink -> ""

manaType :: ManaType.ManaType -> Text.Text
manaType t = case t of
  ManaType.Colored c -> color c
  ManaType.Colorless -> Text.pack "C"

-- | An object's field, read.
at :: String -> (Value.Value -> Either Text.Text a) -> Value.Value -> Either Problem a
at key reader value = reading (Common.asObject value >>= Common.field key >>= reader)

-- | A field that may be missing or null.
optional :: String -> (Value.Value -> Either Text.Text a) -> Value.Value -> Either Problem (Maybe a)
optional key reader value = do
  pairs <- reading (Common.asObject value)
  case Common.optionalField key pairs of
    Just found | found /= Value.null -> fmap Just (reading (reader found))
    _ -> Right Nothing

-- | A prompt output, whose @type@ must be this one.
typed :: String -> Value.Value -> Either Problem ()
typed expected output = do
  got <- tag output
  Monad.when (got /= Text.pack expected) (Left (MkProblem MkWrongPromptType (Text.pack ("expected " <> expected <> " but got ") <> got)))

tag :: Value.Value -> Either Problem Text.Text
tag = at "type" Common.asText

list :: (Value.Value -> Either Text.Text a) -> Value.Value -> Either Text.Text [a]
list reader value = Common.asArray value >>= traverse reader

-- | An object's member names and values.
members :: Value.Value -> Either Text.Text [Pair.Pair Value.Value]
members = Common.asObject
