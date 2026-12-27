{-# LANGUAGE Safe #-}

-- | A change to who plays or sees a game under way (#13303): what the host
-- tells every other page of it (Parun.Web.Link.MkChanged), and each page's
-- log keeps (Parun.Web.Log.MkChanged).
module Parun.Web.Change where

import qualified Data.Text as Text
import qualified Parun.Codec.PlayerId as Codec.PlayerId
import qualified Parun.Codec.Viewpoint as Codec.Viewpoint
import qualified Parun.JsonCodec.Arm as Arm
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.Play.Wording as Wording
import qualified Parun.Types.Naming as Naming
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.Viewpoint as Viewpoint
import qualified Parun.Web.Level as Level

data Change
  = -- | A bot plays this seat from now on, its player gone.
    MkBotSeated PlayerId.PlayerId
  | -- | The host, watching from no seat, sees the game at this level from now
    -- on (Parun.Web.Level).
    MkHostSees Viewpoint.Viewpoint
  deriving (Eq, Show)

codec :: Codec.Codec Change
codec =
  Arm.keyed
    ( \change -> case change of
        MkBotSeated _ -> "MkBotSeated"
        MkHostSees _ -> "MkHostSees"
    )
    [ Arm.payload "MkBotSeated" Codec.PlayerId.codec MkBotSeated (\change -> case change of MkBotSeated seat -> Just seat; _ -> Nothing),
      Arm.payload "MkHostSees" Codec.Viewpoint.codec MkHostSees (\change -> case change of MkHostSees level -> Just level; _ -> Nothing)
    ]

-- | What a page says of it, its seats called as `naming` names them.
sentence :: Naming.Naming -> Change -> Text.Text
sentence naming change = case change of
  MkBotSeated seat -> Text.pack "A bot now plays " <> Wording.player naming seat <> Text.pack "'s seat."
  MkHostSees level -> Text.pack "The host is watching and sees: " <> Level.name level <> Text.pack "."
