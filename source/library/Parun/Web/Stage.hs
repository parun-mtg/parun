{-# LANGUAGE Safe #-}

-- | The stage, the web client that draws a game in 3D
-- (@source/web/stage@): a game of two as scenes, each what one seat sees in
-- the Manabrew protocol's shape (Parun.Web.Manabrew.View) with what happened
-- since the last, which the page plays as animation; and that seat's answers.
module Parun.Web.Stage where

import qualified Control.Monad as Monad
import qualified Data.List as List
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Text as Text
import qualified Numeric.Natural as Natural
import qualified Parun.Json.Value as Value
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.Play.Offer as Offer
import qualified Parun.Play.Opponent as Opponent
import qualified Parun.Play.Protocol as Protocol
import qualified Parun.Types.Countering as Countering
import qualified Parun.Types.DamageEvent as DamageEvent
import qualified Parun.Types.DamageKind as DamageKind
import qualified Parun.Types.Difficulty as Difficulty
import qualified Parun.Types.GameEvent as GameEvent
import qualified Parun.Types.LifeChange as LifeChange
import qualified Parun.Types.LoggedEvent as LoggedEvent
import qualified Parun.Types.Moved as Moved
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.PlayerView as PlayerView
import qualified Parun.Types.Recipient as Recipient
import qualified Parun.Types.Zone as Zone
import qualified Parun.Types.ZoneChange as ZoneChange
import qualified Parun.Web.Log as Log
import qualified Parun.Web.Manabrew.Ask as Ask
import qualified Parun.Web.Manabrew.View as View
import qualified Parun.Web.Manabrew.Wire as Wire
import qualified Parun.Web.Stops as Stops

-- | How far the seat has read each game's log (Log.unseen).
type Marks = Map.Map (Maybe PlayerId.PlayerId, Natural.Natural) Log.Mark

-- | What a match is played with: what each player is called and their deck's
-- list, the seat on the page first; the lists the search bot takes an unseen
-- deck to be one of; and how well it plays.
data Config = MkConfig
  { names :: (Text.Text, Text.Text),
    decks :: (Text.Text, Text.Text),
    known :: [Text.Text],
    level :: Difficulty.Difficulty,
    setting :: Stops.Stops
  }
  deriving (Eq, Show)

-- | A match's config as the page sends it.
configOf :: Value.Value -> Either Text.Text Config
configOf value = do
  pairs <- Common.asObject value
  let two key = do
        given <- Common.field key pairs >>= Wire.list Common.asText
        case given of
          [one, other] -> Right (one, other)
          _ -> Left (Text.pack (key <> ": expected two"))
  called <- two "names"
  lists <- two "decks"
  others <- Common.field "known" pairs >>= Wire.list Common.asText
  skill <- Common.field "level" pairs >>= Common.asText
  played <- maybe (Left (Text.pack "no such level: " <> skill)) Right (Opponent.named Opponent.difficultyName (Text.unpack skill))
  control <- Common.field "control" pairs >>= Common.asBoolean
  pure MkConfig {names = called, decks = lists, known = others, level = played, setting = stops control}

-- | Where the seat is asked at priority: everywhere under full control, but
-- never who plays first, asked before there is a game to show.
--
-- Otherwise on its own main phases, the first always, so that no turn of its
-- own goes by unseen; in a combat it is in; as another player's turn ends; and
-- where something is aimed at it. Every cost is paid for it.
stops :: Bool -> Stops.Stops
stops control
  | control = Stops.full {Stops.asksFirst = False}
  | otherwise =
      Stops.auto
        { Stops.grid =
            Map.union
              ( Map.fromList
                  [ ((Stops.MkMine, Stops.MkPrecombatMain), Stops.MkAlways),
                    ((Stops.MkOthers, Stops.MkEndStep), Stops.MkCanAct)
                  ]
              )
              (Stops.grid Stops.auto),
          Stops.showing = Stops.MkAffecting
        }

-- | What the page says to a question.
data Said
  = -- | A PromptOutput, and the setting from then on.
    MkSaid Stops.Stops Value.Value
  | -- | CR 104.3a.
    MkConcede
  deriving (Eq, Show)

saidOf :: Value.Value -> Either Text.Text Said
saidOf value = do
  pairs <- Common.asObject value
  case Common.optionalField "concede" pairs of
    Just (Value.Boolean _) -> Right MkConcede
    _ -> MkSaid . stops <$> (Common.field "control" pairs >>= Common.asBoolean) <*> Common.field "output" pairs

-- | A question as the page is asked it: its PromptInput, what asks it, and why
-- the last answer was refused.
asking :: Ask.Context -> Ask.Ask -> Maybe Text.Text -> Value.Value
asking context asked refused =
  let source = Protocol.field "source" (Ask.offerOf context) >>= Offer.objectOf
   in Wire.fields
        [ ("input", Just (Ask.input asked)),
          ("source", source >>= Ask.cardOf context),
          ("sourceId", fmap (Value.text . Wire.card) source),
          ("refused", fmap Value.text refused)
        ]

-- | The game as the board's viewer sees it, with what they saw happen since
-- `marks`, and the marks after it.
scene :: Marks -> Maybe PlayerId.PlayerId -> View.Board -> (Marks, Value.Value)
scene marks deciding board =
  let shown = View.shown board
      viewer = PlayerView.viewer shown
      naming = View.naming (View.table board)
      (read', entries) = Log.unseen naming marks shown
      telling entry = case entry of
        Log.MkMana _ _ -> False
        Log.MkEvent weight _ -> weight == Log.MkMajor
        _ -> True
      line entry = Value.object [Value.pair "turn" (Value.boolean (Log.isTurn entry)), Value.pair "text" (Value.text (Log.sentence naming viewer entry))]
   in ( read',
        Wire.fields
          [ ("view", Just (View.gameView (Text.pack "stage") deciding board)),
            ("events", Just (Value.array (Maybe.mapMaybe (happened . LoggedEvent.event) (unread marks shown)))),
            ("log", Just (Value.array (fmap line (filter telling entries))))
          ]
      )

-- | How a match ended: whoever won it, if anyone did, or why it stopped.
ending :: Either Text.Text (Maybe PlayerId.PlayerId) -> Value.Value
ending ended = case ended of
  Right winner -> Wire.fields [("winner", Just (maybe Value.null (Value.text . Wire.player) winner))]
  Left reason -> Wire.fields [("stopped", Just (Value.text reason))]

-- | Why a match can't start.
refusing :: [Text.Text] -> Value.Value
refusing problems = Value.object [Value.pair "problems" (Value.array (fmap Value.text problems))]

-- | The logged events Log.unseen words.
unread :: Marks -> PlayerView.PlayerView -> [LoggedEvent.LoggedEvent]
unread marks shown =
  let now = PlayerView.witnessed shown
      before = PlayerView.witnessedLastTurn shown
      since mark logged = List.genericDrop (Log.readOf mark logged) logged
   in case Map.lookup (PlayerView.viewer shown, PlayerView.game shown) marks of
        Just (turn, mark)
          | turn == PlayerView.turn shown -> since mark now
          | turn + 1 == PlayerView.turn shown -> since mark before <> now
        _ -> now

-- | An event the page plays; Nothing for one the board or log is left to show.
happened :: GameEvent.GameEvent -> Maybe Value.Value
happened event =
  let told kind pairs = Value.object (Value.pair "type" (Value.string kind) : fmap (uncurry Value.pair) pairs)
      struck = View.recipient :: Recipient.Recipient -> Text.Text
      movement change =
        told
          "move"
          [ ("from", Value.text (Wire.card (ZoneChange.departed change))),
            ("to", Value.text (Wire.card (ZoneChange.object change))),
            ("fromZone", Value.string (zone (ZoneChange.from change))),
            ("toZone", Value.string (zone (ZoneChange.to change)))
          ]
      life sign change = told "life" [("player", Value.text (Wire.player (LifeChange.player change))), ("amount", Value.integer (sign (toInteger (LifeChange.amount change))))]
      countered countering = told "countered" [("id", Value.text (Wire.card (Countering.countered countering)))]
   in case event of
        GameEvent.Moved m -> Just (movement (Moved.change m))
        GameEvent.CardArrived change -> Just (movement change)
        GameEvent.DamageDealt d -> do
          Monad.guard (DamageEvent.amount d > 0)
          Just $
            told
              "damage"
              [ ("source", Value.text (Wire.card (DamageEvent.source d))),
                ("target", Value.text (struck (DamageEvent.target d))),
                ("amount", Wire.natural (DamageEvent.amount d)),
                ("combat", Value.boolean (DamageEvent.kind d == DamageKind.Combat))
              ]
        GameEvent.LifeLost change -> Just (life negate change)
        GameEvent.LifeGained change -> Just (life id change)
        GameEvent.SpellCountered countering -> Just (countered countering)
        GameEvent.AbilityCountered countering -> Just (countered countering)
        _ -> Nothing

-- | A zone as ZoneDto names it, the stack beside them.
zone :: Zone.Zone -> String
zone z = case z of
  Zone.Library -> "library"
  Zone.Hand -> "hand"
  Zone.Graveyard -> "graveyard"
  Zone.Battlefield -> "battlefield"
  Zone.Stack -> "stack"
  Zone.Exile -> "exile"
  Zone.Command -> "command"
  Zone.Ante -> "ante"
