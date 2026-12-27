{-# LANGUAGE GADTs #-}
{-# LANGUAGE Safe #-}

-- | A change to who plays or sees a game under way (#13303), or a shortcut
-- taken in it (CR 733.2), which the game itself does not log: what the host
-- tells every other page of it (Parun.Web.Link.MkChanged), and each page's
-- log keeps (Parun.Web.Log.MkChanged).
module Parun.Web.Change where

import qualified Data.Foldable as Foldable
import qualified Data.List as List
import qualified Data.List.NonEmpty as NonEmpty
import qualified Data.Maybe as Maybe
import qualified Data.Text as Text
import qualified Numeric.Natural as Natural
import qualified Parun.Codec.PlayerId as Codec.PlayerId
import qualified Parun.Codec.Viewpoint as Codec.Viewpoint
import qualified Parun.Engine.PlayerView as PlayerView
import qualified Parun.JsonCodec.Arm as Arm
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.Play.Offer as Offer
import qualified Parun.Play.Protocol as Protocol
import qualified Parun.Play.Wording as Wording
import qualified Parun.Types.Action as Action
import qualified Parun.Types.Asked as Asked
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.Naming as Naming
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.Prompt as Prompt
import qualified Parun.Types.Question as Question
import qualified Parun.Types.Request as Request
import qualified Parun.Types.ShortcutPass as ShortcutPass
import qualified Parun.Types.ShortcutPoint as ShortcutPoint
import qualified Parun.Types.ShortcutRepeat as ShortcutRepeat
import qualified Parun.Types.ShortcutStep as ShortcutStep
import qualified Parun.Types.Viewpoint as Viewpoint
import qualified Parun.Web.Level as Level
import qualified Parun.Web.Name as Name
import qualified Parun.Web.Question as Web.Question

data Change
  = -- | A bot plays this seat from now on, its player gone.
    MkBotSeated PlayerId.PlayerId
  | -- | Someone new plays this seat from now on, a bot's until then, under
    -- this name where it is on the list (Parun.Web.Name.onList), else the one
    -- the seat had; the spectator of this number until then, if one.
    MkPlayerSeated PlayerId.PlayerId (Maybe Text.Text) (Maybe Natural.Natural)
  | -- | The host, watching from no seat, sees the game at this level from now
    -- on (Parun.Web.Level).
    MkHostSees Viewpoint.Viewpoint
  | -- | A spectator, by its number in the game and its name where that is on
    -- the list (Parun.Web.Name.onList), comes, goes or sees another level.
    MkSpectator Natural.Natural (Maybe Text.Text) Attending
  | -- | CR 733.2: this player repeated a pass, what each player did in it so
    -- worded, this many times, or had every player pass, with nothing worded;
    -- whoever stopped it, and in which repeat.
    MkRepeated PlayerId.PlayerId [(PlayerId.PlayerId, Text.Text)] Natural.Natural (Maybe (PlayerId.PlayerId, Natural.Natural))
  deriving (Eq, Show)

-- | How a spectator watches from now on.
data Attending
  = -- | It watches, and sees the game at this level.
    MkWatches Viewpoint.Viewpoint
  | -- | It sees the game at this level instead.
    MkSees Viewpoint.Viewpoint
  | -- | It watches no more.
    MkLeft
  deriving (Eq, Show)

codec :: Codec.Codec Change
codec =
  Arm.keyed
    ( \change -> case change of
        MkBotSeated _ -> "MkBotSeated"
        MkPlayerSeated {} -> "MkPlayerSeated"
        MkHostSees _ -> "MkHostSees"
        MkSpectator {} -> "MkSpectator"
        MkRepeated {} -> "MkRepeated"
    )
    [ Arm.payload "MkBotSeated" Codec.PlayerId.codec MkBotSeated (\change -> case change of MkBotSeated seat -> Just seat; _ -> Nothing),
      Arm.payload "MkPlayerSeated" (Common.tuple Codec.PlayerId.codec (Common.tuple listed (Common.maybe Common.natural))) (\(seat, (name, was)) -> MkPlayerSeated seat name was) (\change -> case change of MkPlayerSeated seat name was -> Just (seat, (name, was)); _ -> Nothing),
      Arm.payload "MkHostSees" Codec.Viewpoint.codec MkHostSees (\change -> case change of MkHostSees level -> Just level; _ -> Nothing),
      Arm.payload "MkSpectator" (Common.tuple Common.natural (Common.tuple listed attending)) (\(n, (name, how)) -> MkSpectator n name how) (\change -> case change of MkSpectator n name how -> Just (n, (name, how)); _ -> Nothing),
      Arm.payload "MkRepeated" (Common.tuple (Common.tuple Codec.PlayerId.codec (Common.list (Common.tuple Codec.PlayerId.codec Common.text))) (Common.tuple Common.natural (Common.maybe (Common.tuple Codec.PlayerId.codec Common.natural)))) (\((seat, did), (times, stopped)) -> MkRepeated seat did times stopped) (\change -> case change of MkRepeated seat did times stopped -> Just ((seat, did), (times, stopped)); _ -> Nothing)
    ]

attending :: Codec.Codec Attending
attending =
  Arm.keyed
    ( \how -> case how of
        MkWatches _ -> "MkWatches"
        MkSees _ -> "MkSees"
        MkLeft -> "MkLeft"
    )
    [ Arm.payload "MkWatches" Codec.Viewpoint.codec MkWatches (\how -> case how of MkWatches level -> Just level; _ -> Nothing),
      Arm.payload "MkSees" Codec.Viewpoint.codec MkSees (\how -> case how of MkSees level -> Just level; _ -> Nothing),
      Arm.nullary "MkLeft" MkLeft
    ]

-- | A name on the wire: none where it is not on the list, either way.
listed :: Codec.Codec (Maybe Text.Text)
listed =
  let names = Common.maybe Common.text
   in names {Codec.encode = Codec.encode names . (>>= Name.onList), Codec.decode = fmap (>>= Name.onList) . Codec.decode names}

-- | What a page calls the spectator of this number and name: both, since a
-- player or another spectator may have the name.
spectator :: Natural.Natural -> Maybe Text.Text -> Text.Text
spectator n name =
  let numbered = Text.pack ("Spectator " <> show n)
   in maybe numbered (\t -> t <> Text.pack " (" <> numbered <> Text.pack ")") name

-- | What a page says of it, its seats called as `naming` names them until
-- then.
sentence :: Naming.Naming -> Change -> Text.Text
sentence naming change = case change of
  MkBotSeated seat -> Text.pack "A bot now plays " <> Wording.player naming seat <> Text.pack "'s seat."
  MkPlayerSeated seat name was -> maybe (Maybe.fromMaybe (Text.pack "Someone new") name) (\n -> spectator n name) was <> Text.pack " now plays " <> Wording.player naming seat <> Text.pack "'s seat."
  MkHostSees level -> Text.pack "The host is watching and sees: " <> Level.name level <> Text.pack "."
  MkSpectator n name how ->
    spectator n name <> case how of
      MkWatches level -> Text.pack " is watching and sees: " <> Level.name level <> Text.pack "."
      MkSees level -> Text.pack " now sees: " <> Level.name level <> Text.pack "."
      MkLeft -> Text.pack " stopped watching."
  MkRepeated seat [] _ stopped -> case stopped of
    Nothing -> Wording.player naming seat <> Text.pack " had everyone pass."
    Just (by, _) -> Wording.player naming seat <> Text.pack " set out to have everyone pass. " <> Wording.player naming by <> Text.pack " stopped it."
  MkRepeated seat did times stopped ->
    let said verb = Wording.player naming seat <> Text.pack verb <> (if times == 1 then Text.pack "once" else Wording.count times "time") <> Text.pack ": " <> Text.intercalate (Text.pack ", ") (fmap deed did) <> Text.pack "."
        deed (by, phrase) = if by == seat then phrase else Wording.player naming by <> Text.pack " " <> Wording.thirdPerson phrase
     in case stopped of
          Nothing -> said " repeated this "
          Just (by, lap) -> said " set out to repeat this " <> Text.pack " " <> Wording.player naming by <> Text.pack (" stopped it in repeat " <> show lap <> ".")

-- | The shortcut under way once this prompt was answered so (CR 733.2), the
-- one before it `held`: as proposed, then as each review leaves it. Worded
-- from what every player sees, since each is told of it.
repeating :: Asked.Asked GameState.GameState r -> r -> Maybe Change -> Maybe Change
repeating asked answer held = case Asked.prompt asked of
  Prompt.ProposeShortcut _ seat passes -> do
    ShortcutRepeat.MkShortcutRepeat which times <- answer
    pass <- Maybe.listToMaybe (List.genericDrop which (NonEmpty.toList passes))
    let shown = PlayerView.viewFor Viewpoint.Public (Asked.game asked)
        did = do
          offered <- foldMap pure (Protocol.requestFor asked)
          one <- take 1 (List.genericDrop which (Foldable.fold (Protocol.field "passes" (Question.offer (Request.question offered)) >>= Protocol.arrayOf)))
          (step, taken) <- zip (NonEmpty.toList (ShortcutPass.steps pass)) (Foldable.fold (Protocol.field "steps" one >>= Protocol.arrayOf))
          filter (const (ShortcutStep.action step /= Action.Pass)) [(ShortcutStep.player step, Offer.actionPhrase Nothing shown taken)] <> Web.Question.stepChoices Nothing shown taken
    pure (MkRepeated seat did times Nothing)
  Prompt.ReviewShortcut _ by _ _ -> case (held, answer) of
    (Just (MkRepeated seat did times _), Just point) -> Just (MkRepeated seat did times (Just (by, ShortcutPoint.lap point)))
    _ -> held
  _ -> held

-- | Whether a prompt is still about a shortcut's terms, none of it taken.
settling :: Asked.Asked GameState.GameState r -> Bool
settling asked = case Asked.prompt asked of
  Prompt.ProposeShortcut {} -> True
  Prompt.ReviewShortcut {} -> True
  _ -> False
