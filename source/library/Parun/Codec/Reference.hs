{-# LANGUAGE Safe #-}

module Parun.Codec.Reference where

import Control.Monad ((>=>))
import qualified Data.Char as Char
import qualified Data.Text as Text
import qualified Numeric.Natural as Natural
import qualified Parun.Extra.Text as Text.Extra
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.Types.CardName as CardName
import qualified Parun.Types.Existence as Existence
import qualified Parun.Types.Label as Label
import qualified Parun.Types.Reference as Reference
import qualified Text.Read as Read

-- | One string: @"$bear"@ for a label, @"Grizzly Bears"@ for the first object
-- with that name, @"Grizzly Bears#2"@ for the second, @"#1"@ for the first with
-- no name (Animate Object's token), @"trigger of $bear"@ and
-- @"ability of $bear"@ for the bear's newest ability on the stack,
-- @"spell of $bolt"@ for the spell the bolt became when it was cast,
-- @"stack 2"@ for the object second from the top of the stack, and
-- @"departed Grizzly Bears#2"@ for the second object with that name whose id
-- no longer names one (CR 400.7). A string because a reference is also a map
-- key ('Parun.Codec.Move'\'s blocks and assignments).
codec :: Codec.Codec Reference.Reference
codec =
  Common.text
    { Codec.encode = Codec.encode Common.text . toText,
      Codec.decode = Codec.decode Common.text >=> fromText
    }

toText :: Reference.Reference -> Text.Text
toText reference = case reference of
  Reference.Labelled label -> Text.cons '$' (Label.unwrap label)
  Reference.TriggerOf source -> Text.pack "trigger of " <> toText source
  Reference.AbilityOf source -> Text.pack "ability of " <> toText source
  Reference.SpellOf source -> Text.pack "spell of " <> toText source
  Reference.OnStack position -> Text.pack ("stack " <> show position)
  Reference.Printed existence name occurrence ->
    let prefix = case existence of
          Existence.Live -> Text.empty
          Existence.Departed -> Text.pack "departed "
     in prefix <> case occurrence of
          1 | not (Text.null (CardName.unwrap name)) -> CardName.unwrap name
          _ -> CardName.unwrap name <> Text.pack ("#" <> show occurrence)

fromText :: Text.Text -> Either Text.Text Reference.Reference
fromText text
  | Just source <- Text.stripPrefix (Text.pack "trigger of ") text = fmap Reference.TriggerOf (fromText source)
  | Just source <- Text.stripPrefix (Text.pack "ability of ") text = fmap Reference.AbilityOf (fromText source)
  | Just source <- Text.stripPrefix (Text.pack "spell of ") text = fmap Reference.SpellOf (fromText source)
  | Just digits <- Text.stripPrefix (Text.pack "stack ") text = case Read.readMaybe (Text.unpack digits) of
      Just position | Text.all Char.isDigit digits -> Right (Reference.OnStack position)
      _ -> Left (Text.pack "expected a number after stack but got " <> digits)
  | Just name <- Text.stripPrefix (Text.pack "departed ") text = printed Existence.Departed name
  | otherwise = case Text.uncons text of
      Nothing -> Left (Text.pack "expected a reference but got an empty string")
      Just ('$', rest)
        | Text.null rest -> Left (Text.pack "expected a label after $")
        | otherwise -> Right (Reference.Labelled (Label.MkLabel rest))
      Just _ -> printed Existence.Live text

printed :: Existence.Existence -> Text.Text -> Either Text.Text Reference.Reference
printed existence named = case Text.Extra.breakOnEnd (Text.pack "#") named of
  (before, after)
    | Text.null named -> Left (Text.pack "expected a card name but got an empty string")
    | Text.null before -> Right (Reference.Printed existence (CardName.MkCardName named) 1)
    | Text.null after || not (Text.all Char.isDigit after) -> Left (Text.pack "expected a number after # but got " <> after)
    | otherwise -> case Read.readMaybe (Text.unpack after) :: Maybe Natural.Natural of
        Nothing -> Left (Text.pack "expected a number after # but got " <> after)
        Just occurrence -> Right (Reference.Printed existence (CardName.MkCardName (Text.dropEnd 1 before)) occurrence)
