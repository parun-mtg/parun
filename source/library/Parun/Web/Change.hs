{-# LANGUAGE Safe #-}

-- | A change of who plays a seat of a game under way (#13303): what the host
-- tells every other page of it (Parun.Web.Link.MkChanged), and each page's
-- log keeps (Parun.Web.Log.MkChanged).
module Parun.Web.Change where

import qualified Data.Text as Text
import qualified Parun.Codec.PlayerId as Codec.PlayerId
import qualified Parun.JsonCodec.Arm as Arm
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.Play.Wording as Wording
import qualified Parun.Types.Naming as Naming
import qualified Parun.Types.PlayerId as PlayerId

newtype Change
  = -- | A bot plays this seat from now on, its player gone.
    MkBotSeated PlayerId.PlayerId
  deriving (Eq, Show)

codec :: Codec.Codec Change
codec =
  Arm.keyed
    (\(MkBotSeated _) -> "MkBotSeated")
    [Arm.payload "MkBotSeated" Codec.PlayerId.codec MkBotSeated (\(MkBotSeated seat) -> Just seat)]

-- | What a page says of it, its seats called as `naming` names them.
sentence :: Naming.Naming -> Change -> Text.Text
sentence naming (MkBotSeated seat) = Text.pack "A bot now plays " <> Wording.player naming seat <> Text.pack "'s seat."
