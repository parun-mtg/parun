{-# LANGUAGE Safe #-}

module Parun.Codec.Guess where

import qualified Parun.Codec.GuessSubject as GuessSubject
import qualified Parun.Codec.PlayerRef as PlayerRef
import qualified Parun.Codec.SlotName as SlotName
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.Guess as Guess

-- | A bare object keyed by the record's field names, every one required: no
-- printed guess leaves any of them to a default.
codec :: Codec.Codec Guess.Guess
codec =
  Fields.object $
    Guess.MkGuess
      <$> Fields.required "subject" GuessSubject.codec Guess.subject
      <*> Fields.required "guesser" PlayerRef.codec Guess.guesser
      <*> Fields.required "right" SlotName.codec Guess.right
