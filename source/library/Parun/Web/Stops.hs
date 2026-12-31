{-# LANGUAGE Safe #-}

-- | How much a seat lets the page answer for it: where it stops at priority,
-- the presets of that, its stored form, and the decision. Client settings
-- only (#10202), so no other player is bound by them.
module Parun.Web.Stops where

import qualified Control.Monad as Monad
import qualified Data.Foldable as Foldable
import qualified Data.List as List
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Text as Text
import qualified Parun.Play.Offer as Offer
import qualified Parun.Types.AttackTarget as AttackTarget
import qualified Parun.Types.BeginningStep as BeginningStep
import qualified Parun.Types.CombatStep as CombatStep
import qualified Parun.Types.EndingStep as EndingStep
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.ObjectView as ObjectView
import qualified Parun.Types.Phase as Phase
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.PlayerView as PlayerView
import qualified Parun.Types.Question as Question
import qualified Parun.Types.Recipient as Recipient
import qualified Parun.Types.Request as Request

-- | A seat's settings.
data Stops = MkStops
  { -- | When to stop with an empty stack; a cell absent is MkNever.
    grid :: Map.Map (Whose, Row) Stop,
    -- | What to stop for when all the seat can do is pass.
    showing :: Showing,
    -- | Whether the seat is asked while its own object tops the stack.
    holds :: Bool,
    -- | Whether the page pays every cost for the seat (Question.paying).
    paysMana :: Bool,
    -- | Whether the seat is asked who plays first (CR 103.1).
    asksFirst :: Bool
  }
  deriving (Eq, Show)

-- | Whose turn a stop is on.
data Whose
  = -- | The seat's own, one it controls included (ownTurn).
    MkMine
  | MkOthers
  deriving (Bounded, Enum, Eq, Ord, Show)

-- | The steps and phases a stop can be on, in turn order.
data Row
  = MkUpkeep
  | MkDraw
  | MkPrecombatMain
  | MkBeginningOfCombat
  | MkDeclareAttackers
  | MkDeclareBlockers
  | -- | Both combat damage steps (CR 510.4).
    MkCombatDamage
  | MkEndOfCombat
  | MkPostcombatMain
  | -- | The end step, and the cleanup step where it gives priority (CR 514.3a).
    MkEndStep
  deriving (Bounded, Enum, Eq, Ord, Show)

data Stop
  = MkNever
  | -- | When the seat can act, in a combat it is in (inCombat).
    MkInCombat
  | -- | When the seat can do more than pass and tap for mana (Offer.onlyPass).
    MkCanAct
  | MkAlways
  deriving (Bounded, Enum, Eq, Ord, Show)

data Showing
  = MkNothing
  | -- | A block on the seat's side (blocksShown), or something aimed at it (aimedAt).
    MkAffecting
  | -- | Everything on the stack, and what affects the seat.
    MkEverything
  deriving (Bounded, Enum, Eq, Ord, Show)

-- | A named value: its name as stored (page.js), its label and its settings.
data Preset = MkPreset
  { name :: Text.Text,
    label :: Text.Text,
    stops :: Stops
  }

-- | The presets, the most asking first.
presets :: [Preset]
presets =
  [ MkPreset {name = Text.pack "full", label = Text.pack "Full control", stops = full},
    MkPreset {name = Text.pack "standard", label = Text.pack "Standard", stops = standard},
    MkPreset {name = Text.pack "auto", label = Text.pack "Auto", stops = auto}
  ]

full :: Stops
full =
  MkStops
    { grid =
        table
          [ (MkUpkeep, MkAlways, MkAlways),
            (MkDraw, MkAlways, MkAlways),
            (MkPrecombatMain, MkAlways, MkAlways),
            (MkBeginningOfCombat, MkAlways, MkAlways),
            (MkDeclareAttackers, MkAlways, MkAlways),
            (MkDeclareBlockers, MkAlways, MkAlways),
            (MkCombatDamage, MkAlways, MkAlways),
            (MkEndOfCombat, MkAlways, MkAlways),
            (MkPostcombatMain, MkAlways, MkAlways),
            (MkEndStep, MkAlways, MkAlways)
          ],
      showing = MkEverything,
      holds = True,
      paysMana = False,
      asksFirst = True
    }

standard :: Stops
standard =
  MkStops
    { grid =
        table
          [ (MkUpkeep, MkCanAct, MkCanAct),
            (MkDraw, MkCanAct, MkCanAct),
            (MkPrecombatMain, MkCanAct, MkCanAct),
            (MkBeginningOfCombat, MkCanAct, MkCanAct),
            (MkDeclareAttackers, MkCanAct, MkCanAct),
            (MkDeclareBlockers, MkCanAct, MkCanAct),
            (MkCombatDamage, MkCanAct, MkCanAct),
            (MkEndOfCombat, MkCanAct, MkCanAct),
            (MkPostcombatMain, MkCanAct, MkCanAct),
            (MkEndStep, MkCanAct, MkCanAct)
          ],
      showing = MkAffecting,
      holds = False,
      paysMana = False,
      asksFirst = False
    }

auto :: Stops
auto =
  MkStops
    { grid =
        table
          [ (MkUpkeep, MkNever, MkNever),
            (MkDraw, MkNever, MkNever),
            (MkPrecombatMain, MkCanAct, MkNever),
            (MkBeginningOfCombat, MkNever, MkNever),
            (MkDeclareAttackers, MkInCombat, MkInCombat),
            (MkDeclareBlockers, MkInCombat, MkInCombat),
            (MkCombatDamage, MkNever, MkNever),
            (MkEndOfCombat, MkNever, MkNever),
            (MkPostcombatMain, MkCanAct, MkNever),
            (MkEndStep, MkNever, MkNever)
          ],
      showing = MkNothing,
      holds = False,
      paysMana = True,
      asksFirst = False
    }

-- | A grid by row: its stop on the seat's turn, then on others'.
table :: [(Row, Stop, Stop)] -> Map.Map (Whose, Row) Stop
table = Map.fromList . foldMap (\(row, mine, others) -> [((MkMine, row), mine), ((MkOthers, row), others)])

-- | A grid's cells in stored order.
cells :: [(Whose, Row)]
cells = (,) <$> [minBound .. maxBound] <*> [minBound .. maxBound]

-- | A cell's stop.
stopAt :: Stops -> (Whose, Row) -> Stop
stopAt setting cell = Map.findWithDefault MkNever cell (grid setting)

-- | The stop a cell of this row takes next from this one, around to
-- MkNever: MkInCombat only once attackers are declared (CR 508, 511).
after :: Row -> Stop -> Stop
after row stop =
  let fights = row >= MkDeclareAttackers && row <= MkEndOfCombat
   in Maybe.fromMaybe MkNever (Foldable.find (\next -> next > stop && (fights || next /= MkInCombat)) [minBound .. maxBound])

-- | The preset the settings are, if any.
presetOf :: Stops -> Maybe Preset
presetOf setting = Foldable.find ((== setting) . stops) presets

-- | The settings as the page keeps them, safe in a URL: a preset's name, so a
-- later change to it reaches whoever uses it, else a version and a letter for
-- each cell (cells) and setting.
stored :: Stops -> Text.Text
stored setting = case presetOf setting of
  Just preset -> name preset
  Nothing ->
    version
      <> Text.pack
        ( fmap (stopLetters . stopAt setting) cells
            <> [showingLetters (showing setting)]
            <> fmap (switchLetters . ($ setting)) [holds, paysMana, asksFirst]
        )

-- | The settings a stored text reads as, if it reads ('stored').
readStored :: Text.Text -> Maybe Stops
readStored text = case Foldable.find ((== text) . name) presets of
  Just preset -> Just (stops preset)
  Nothing -> do
    letters <- Text.unpack <$> Text.stripPrefix version text
    let (row, rest) = List.splitAt (Foldable.length cells) letters
    Monad.guard (Foldable.length row == Foldable.length cells)
    chosen <- traverse (meaning stopLetters) row
    case rest of
      [s, h, p, f] -> do
        showing' <- meaning showingLetters s
        holds' <- meaning switchLetters h
        paysMana' <- meaning switchLetters p
        asksFirst' <- meaning switchLetters f
        pure MkStops {grid = Map.fromList (zip cells chosen), showing = showing', holds = holds', paysMana = paysMana', asksFirst = asksFirst'}
      _ -> Nothing

-- | The tag a stored custom value starts with; a changed form takes another.
version :: Text.Text
version = Text.pack "v1-"

stopLetters :: Stop -> Char
stopLetters stop = case stop of
  MkNever -> 'n'
  MkInCombat -> 'f'
  MkCanAct -> 'c'
  MkAlways -> 'a'

showingLetters :: Showing -> Char
showingLetters what = case what of
  MkNothing -> 'n'
  MkAffecting -> 'm'
  MkEverything -> 'e'

switchLetters :: Bool -> Char
switchLetters on = if on then 'y' else 'n'

-- | The value a letter stands for.
meaning :: (Bounded a, Enum a) => (a -> Char) -> Char -> Maybe a
meaning letters c = Foldable.find ((== c) . letters) [minBound .. maxBound]

-- | The row a phase reads.
rowOf :: Phase.Phase -> Row
rowOf phase = case phase of
  -- CR 502.4: no player gets priority in the untap step, so nothing reads it.
  Phase.Beginning BeginningStep.Untap -> MkUpkeep
  Phase.Beginning BeginningStep.Upkeep -> MkUpkeep
  Phase.Beginning BeginningStep.DrawStep -> MkDraw
  Phase.PrecombatMain -> MkPrecombatMain
  Phase.Combat CombatStep.BeginningOfCombat -> MkBeginningOfCombat
  Phase.Combat CombatStep.DeclareAttackers -> MkDeclareAttackers
  Phase.Combat CombatStep.DeclareBlockers -> MkDeclareBlockers
  Phase.Combat CombatStep.CombatDamage -> MkCombatDamage
  Phase.Combat CombatStep.EndOfCombat -> MkEndOfCombat
  Phase.PostcombatMain -> MkPostcombatMain
  Phase.Ending EndingStep.EndStep -> MkEndStep
  Phase.Ending EndingStep.Cleanup -> MkEndStep

-- | Whether the seat is asked at this priority. Its own object on top of the
-- stack passes unless it holds priority; then it is asked for what it is
-- shown, else where it can act with something on the stack, or where the
-- step's stop says so with nothing on it.
asks :: Stops -> Request.Request -> Bool
asks setting request =
  let question = Request.question request
      canAct = Maybe.isNothing (Offer.onlyPass (Question.offer question))
   in case Request.view request of
        Nothing -> canAct || showing setting == MkEverything
        Just shown ->
          let settled = Foldable.null (PlayerView.stack shown)
              chooser = chosenFor question shown
              own v = Foldable.any (\pid -> ObjectView.controller v == Just pid) chooser
              affected = blocksShown shown || Foldable.any (aimedAt shown) chooser
              covered = case showing setting of
                MkNothing -> False
                MkAffecting -> affected
                MkEverything -> affected || not settled
              stopped = case stopAt setting (if ownTurn request shown then MkMine else MkOthers, rowOf (PlayerView.phase shown)) of
                MkNever -> False
                MkInCombat -> canAct && Foldable.any (inCombat shown) chooser
                MkCanAct -> canAct
                MkAlways -> True
              ownOnTop = Foldable.any own (Maybe.listToMaybe (PlayerView.stack shown))
           in (holds setting || not ownOnTop) && (covered || (if settled then stopped else canAct))

-- | Whether the turn shown is the seat's own: CR 724.1, a turn the seat
-- controls is played as its own.
ownTurn :: Request.Request -> PlayerView.PlayerView -> Bool
ownTurn request shown = Just (PlayerView.active shown) == PlayerView.viewer shown || Question.for (Request.question request) == Just (PlayerView.active shown)

-- | Whether the seat is in the declare blockers step (CR 509) with a block
-- on its side of a combat: a creature of its blocking or blocked, shown so
-- the seat sees the blocks before damage.
blocksShown :: PlayerView.PlayerView -> Bool
blocksShown shown =
  let ours o = Foldable.any (\pid -> controlledBy (PlayerView.battlefield shown) pid o) (PlayerView.viewer shown)
   in PlayerView.phase shown == Phase.Combat CombatStep.DeclareBlockers
        && Foldable.any (\(attacker, blocking) -> ours attacker || Foldable.any ours blocking) (Map.toList (PlayerView.blockers shown))

-- | Whether the player is in the combat shown: a creature they control attacks
-- or blocks, or something attacks them, a planeswalker they control or a
-- battle they protect (CR 310.9b).
inCombat :: PlayerView.PlayerView -> PlayerId.PlayerId -> Bool
inCombat shown pid =
  let ours = controlledBy (PlayerView.battlefield shown) pid
      attacked target = case target of
        AttackTarget.OfPlayer p -> p == pid
        AttackTarget.OfPlaneswalker o -> ours o
        AttackTarget.OfBattle o -> Foldable.any (\v -> ObjectView.object v == o && ObjectView.protector v == Just pid) (PlayerView.battlefield shown)
   in Foldable.any (\(attacker, target) -> ours attacker || attacked target) (Map.toList (PlayerView.attackers shown))
        || Foldable.any (Foldable.any ours) (PlayerView.blockers shown)

-- | Whether something on the stack is aimed at the player (aims), shown so
-- the seat sees it before it resolves.
aimedAt :: PlayerView.PlayerView -> PlayerId.PlayerId -> Bool
aimedAt shown pid = Foldable.any (aims shown pid) (PlayerView.stack shown)

-- | Whether this spell or ability is another player's and targets (CR 115.1)
-- the player, a permanent they control, or a spell or ability of theirs on
-- the stack.
aims :: PlayerView.PlayerView -> PlayerId.PlayerId -> ObjectView.ObjectView -> Bool
aims shown pid v =
  let hits target =
        Recipient.playerOf target == Just pid
          || Foldable.any (\o -> controlledBy (PlayerView.battlefield shown) pid o || controlledBy (PlayerView.stack shown) pid o) (Recipient.objectOf target)
   in Foldable.any (/= pid) (ObjectView.controller v) && Foldable.any hits (ObjectView.targets v)

-- | Whether this is one of these objects and the player controls it.
controlledBy :: [ObjectView.ObjectView] -> PlayerId.PlayerId -> ObjectId.ObjectId -> Bool
controlledBy views pid o = Foldable.any (\v -> ObjectView.object v == o && ObjectView.controller v == Just pid) views

-- | The player a question's choice is for: the one the seat controls (CR
-- 724.1), else the seat viewing.
chosenFor :: Question.Question -> PlayerView.PlayerView -> Maybe PlayerId.PlayerId
chosenFor question shown = Monad.mplus (Question.for question) (PlayerView.viewer shown)
