{-# LANGUAGE Safe #-}

-- | A line protocol request as a page: the seat's board, what it is asked,
-- and an answer built from taps. Each kind of question the scenarios reach has
-- its own form (Parun.WebQuestionSpec's corpus case is the proof); any other
-- shows its offer and takes a reply typed as JSON.
module Parun.Web.Question where

import qualified Control.Monad as Monad
import qualified Data.Bifunctor as Bifunctor
import qualified Data.Char as Char
import qualified Data.Containers.ListUtils as ListUtils
import qualified Data.Foldable as Foldable
import Data.List ((\\))
import qualified Data.List as List
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Ord as Ord
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified Data.Traversable as Traversable
import qualified Numeric.Natural as Natural.Type
import qualified Parun.Codec.CombatDamageOption as Codec.CombatDamageOption
import qualified Parun.Codec.Keyword as Codec.Keyword
import qualified Parun.Codec.ManaCost as Codec.ManaCost
import qualified Parun.Codec.ManaType as Codec.ManaType
import qualified Parun.Codec.ManaUnit as Codec.ManaUnit
import qualified Parun.Codec.Phase as Codec.Phase
import qualified Parun.Codec.Reply as Codec.Reply
import qualified Parun.Engine.MadeUpName as MadeUpName
import qualified Parun.Extra.Int as Int
import qualified Parun.Extra.Integer as Integer
import qualified Parun.Extra.Natural as Natural
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.Oracle.Keyword as Oracle.Keyword
import qualified Parun.Oracle.Normalise as Normalise
import qualified Parun.Play.Offer as Offer
import qualified Parun.Play.Protocol as Protocol
import qualified Parun.Play.Series as Series
import qualified Parun.Play.Wording as Wording
import qualified Parun.Types.AttackTarget as AttackTarget
import qualified Parun.Types.CardName as CardName
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.CombatDamageOption as CombatDamageOption
import qualified Parun.Types.CombatDeclaration as CombatDeclaration
import qualified Parun.Types.CombatStep as CombatStep
import qualified Parun.Types.EndingStep as EndingStep
import qualified Parun.Types.GameEvent as GameEvent
import qualified Parun.Types.LoggedEvent as LoggedEvent
import qualified Parun.Types.Looked as Looked
import qualified Parun.Types.Mana as Mana.Type
import qualified Parun.Types.ManaCost as ManaCost
import qualified Parun.Types.ManaSymbol as ManaSymbol
import qualified Parun.Types.ManaType as ManaType
import qualified Parun.Types.Naming as Naming
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.ObjectView as ObjectView
import qualified Parun.Types.Phase as Phase
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.PlayerView as PlayerView
import qualified Parun.Types.ProjectedCharacteristics as ProjectedCharacteristics
import qualified Parun.Types.Question as Question
import qualified Parun.Types.Recipient as Recipient
import qualified Parun.Types.Reply as R
import qualified Parun.Types.Request as Request
import qualified Parun.Types.SeatView as SeatView
import qualified Parun.Types.Status as Status
import qualified Parun.Types.Zone as Zone
import qualified Parun.Web.Attribute as Attribute
import qualified Parun.Web.Bar as Bar
import qualified Parun.Web.Board as Board
import qualified Parun.Web.Card as Card
import qualified Parun.Web.Clock as Clock
import qualified Parun.Web.Element as Element
import qualified Parun.Web.Html as Html
import qualified Parun.Web.Icon as Icon
import qualified Parun.Web.Log as Log
import qualified Parun.Web.Mana as Mana
import qualified Parun.Web.Side as Side
import qualified Parun.Web.Stops as Stops
import qualified Parun.Web.StopsMenu as StopsMenu
import qualified Parun.Web.Yields as Yields
import qualified Text.Read as Read

-- | What a tap or a typed line does to the answer under way.
data Event
  = -- | Answers with this reply.
    MkAnswer R.Reply
  | -- | Picks this option of this group, or drops it if picked.
    MkToggle Natural.Type.Natural Natural.Type.Natural
  | -- | Answers with the options picked.
    MkSubmit
  | -- | Answers with the reply typed as JSON into the element.
    MkTyped
  | -- | The seat has the screen, after a hand-off.
    MkReady
  | -- | Pays the rest of the cost as auto chooses (Offer.autoSource).
    MkAuto
  | -- | Drops every pick.
    MkClear
  | -- | Shows a card's text (Wording.details).
    MkRead ObjectId.ObjectId
  | -- | Hides the card shown.
    MkClose
  | -- | Shows the card's text in this view (Card.choice).
    MkSwitch Side.View
  | -- | The printed texts asked for came, or failed to (Parun.Web.Printed).
    MkPrintedTexts
  | -- | Concedes the game at once (CR 104.3a).
    MkConcede
  | -- | Leaves the game for this screen, to come back to it later.
    MkAway Away
  | -- | Lets the page answer this much for the seat.
    MkLevel Stops.Stops
  | -- | Makes these what this seat always passes for, passing now where they
    -- pass this priority (yielded).
    MkYielding PlayerId.PlayerId Yields.Yields
  | -- | Previews a card's text under a resting pointer.
    MkPeek ObjectId.ObjectId
  | -- | Ends the preview.
    MkUnpeek
  | -- | Makes this blocker the one the next attacker tapped is for.
    MkFocus Natural.Type.Natural
  | -- | Passes now, and the priorities after it until this stop (passesFor).
    MkSkip Until
  | -- | Narrows a long choice to the options matching the text typed (combo).
    MkFilter
  deriving (Eq, Show)

-- | A screen the game's menu leads to, the game set aside meanwhile.
data Away
  = MkHome
  | -- | Who plays and who watches (Parun.Web.Table), on the host's page.
    MkTable
  deriving (Eq, Show)

-- | Where an answer stands after an event.
data Outcome
  = -- | Still picking, these options so far, each a group's and its index.
    MkPicking (Set.Set (Natural.Type.Natural, Natural.Type.Natural))
  | -- | Answered.
    MkReplied R.Reply
  | -- | Not answered, and why.
    MkRefused Text.Text
  | -- | Not answered: the seat asked conceded, leaving at once (leavable).
    MkConceded
  deriving (Eq, Show)

-- | A question answered by picking among groups of options: its groups, the
-- reply the picks make, each group's picks in its options' order, and the
-- label of the button that sends it, given how many options are picked.
data Picker = MkPicker
  { groups :: [Group],
    finish :: [[R.Reply]] -> Either Text.Text R.Reply,
    send :: Natural.Type.Natural -> Text.Text
  }

-- | Options to pick from, how many at least, how many at most, whether a
-- pick replaces the group's last, and what the list says of its options'
-- order (arranged).
data Group = MkGroup
  { title :: Text.Text,
    options :: [(R.Reply, Text.Text)],
    least :: Natural.Type.Natural,
    most :: Natural.Type.Natural,
    exclusive :: Bool,
    sorting :: Maybe Text.Text
  }

-- | How far the seat asked the page to pass for it (MkSkip), its own choice
-- and binding no other player, so no shortcut is proposed (CR 733.2b's
-- second example, as one seat's setting).
data Until
  = -- | Turns, up to the end the bound picks: passes while the stack is
    -- empty, and declares no attackers.
    MkTurns Through
  | -- | The seat's priority in this step of this turn.
    MkStep Natural.Type.Natural Phase.Phase
  | -- | Something on the stack.
    MkStacked
  deriving (Eq, Show)

-- | Where a stop passing turns ends.
data Through
  = -- | The end of this turn.
    MkThisTurn Natural.Type.Natural
  | -- | The seat's own next turn, through every other player's.
    MkOwnTurn
  deriving (Eq, Show)

-- | The reply a seat's stop makes for it, and the stop it keeps. Short of a
-- stop the seat passes a priority with an empty stack; MkTurns keeps
-- through a response and ends where its bound does; any other ends where it is
-- reached, at something on the stack, or at any question but priority (an
-- attack's blockers, say), so the seat is never answered for a real decision.
-- The concession asked before each priority (CR 104.3a), which `automatic`
-- answers, keeps every stop.
passesFor :: Until -> Request.Request -> (Maybe R.Reply, Maybe Until)
passesFor stop request =
  let kind = Text.unpack (Question.kind (Request.question request))
      pass = R.Number <$> passIndex request
      reached shown = case stop of
        MkStep turn phase -> PlayerView.turn shown /= turn || PlayerView.phase shown >= phase
        _ -> False
      ended through shown = case through of
        MkThisTurn turn -> PlayerView.turn shown /= turn
        MkOwnTurn -> Stops.ownTurn request shown
   in case (stop, Request.view request) of
        (_, Nothing) -> (Nothing, Nothing)
        (MkTurns through, Just shown)
          | ended through shown -> (Nothing, Nothing)
          | not (Foldable.null (PlayerView.stack shown)) -> (Nothing, Just stop)
          | kind == "ChooseAction" -> (pass, Just stop)
          | kind == "DeclareAttackers" -> (Just (R.Array []), Just stop)
          | otherwise -> (Nothing, Just stop)
        (_, Just shown)
          | kind == "Concede" -> (Nothing, Just stop)
          | reached shown || not (Foldable.null (PlayerView.stack shown)) || kind /= "ChooseAction" -> (Nothing, Nothing)
          | otherwise -> (pass, Just stop)

-- | The reply that finishes a payment auto is making, given the source
-- question auto last answered for the seat: auto's next source, the mana
-- that source makes (CR 605.3b) of the colors it was tapped for, the most
-- of those and the fewest others, the type of mana a triggered mana ability
-- adds (Offer.owedType), the half of a hybrid symbol
-- (Offer.hybridHalf), a monocolored hybrid or Phyrexian symbol's mana route
-- (Offer.manaRoute), or paying once the cost is covered.
paying :: Maybe Request.Request -> Request.Request -> Maybe R.Reply
paying tapped request =
  let question = Request.question request
      offer = Question.offer question
   in case Text.unpack (Question.kind question) of
        "ChooseExtraManaSource" -> Just R.Null
        "ChooseManaYield" -> do
          asked <- tapped
          shown <- Request.view asked
          (source, wanted) <- Offer.autoSource shown (Question.offer (Request.question asked))
          oid <- Offer.objectOf source
          Monad.guard (Just oid == (Protocol.field "source" offer >>= Offer.objectOf))
          yields <- Protocol.field "yields" offer >>= Offer.decoded (Common.list (Common.list Codec.ManaType.codec))
          let counted units = let (towards, others) = List.partition (\x -> Set.member x wanted) units in (Foldable.length towards, negate (Foldable.length others))
          (i, _) <- Maybe.listToMaybe (List.sortOn (Ord.Down . counted . snd) (zip [0 :: Integer ..] yields))
          Just (R.Number i)
        "ChooseManaType" -> do
          asked <- tapped
          shown <- Request.view request
          Offer.owedType shown (Question.offer (Request.question asked)) offer
        "AnnounceHybridHalf" -> do
          shown <- Request.view request
          Offer.hybridHalf shown (fmap (Question.offer . Request.question) tapped) offer
        "AnnounceHybridPayment" -> Offer.manaRoute offer
        "AnnouncePhyrexianPayment" -> Offer.manaRoute offer
        _ -> auto request

-- | The pass at a priority the seat always passes (Yields.passes).
yielded :: Yields.Yields -> Request.Request -> Maybe R.Reply
yielded kept request = Monad.guard (Yields.passes kept request) *> (R.Number <$> passIndex request)

-- | A reply the seat is never asked for: the hotseat never concedes unasked
-- (CR 104.3a), the seat plays first when it chooses unless its stops ask, a
-- priority its stops pass is passed (Stops.asks), and a choice between
-- indistinguishable options is made: identical mana to spend, and all of a
-- creature's combat damage to its one recipient (CR 510.1c).
automatic :: Stops.Stops -> Request.Request -> Maybe R.Reply
automatic setting request =
  let question = Request.question request
      offer = Question.offer question
   in case Text.unpack (Question.kind question) of
        "Concede" -> Just . R.Text $ Text.pack "Continues"
        -- The player is taken to want to play first (CR 103.1), a default of this
        -- client's rather than the engine's, which Stops.asksFirst asks.
        "PlayOrDraw" | not (Stops.asksFirst setting) -> Just . R.Text $ Text.pack "Play"
        "ChooseStarter" | not (Stops.asksFirst setting) -> Just . R.Text . Text.pack . show . PlayerId.unwrap $ Question.seat question
        "ChooseAction" | not (Stops.asks setting request) -> R.Number <$> passIndex request
        "ChooseManaToSpend" | Just (unit : rest) <- Protocol.arrayOf offer, Foldable.all (== unit) rest -> Just unit
        "AssignCombatDamage"
          | Just [recipient] <- Protocol.field "lethal" offer >>= Protocol.arrayOf >>= traverse Protocol.entryOf,
            Just total <- Protocol.field "total" offer >>= Protocol.naturalOf ->
              Just $
                R.Array
                  (Monad.guard (total > 0) *> [R.Array [fst recipient, R.Number $ toInteger total]])
        _ -> Nothing

-- | The picks a request's form starts with: combat damage divided lethal to
-- each recipient in turn and the rest to the last, a split a trampler's
-- excess allows (CR 510.1c, 702.19b), for the seat to change or confirm;
-- nothing picked for any other.
initial :: Request.Request -> Set.Set (Natural.Type.Natural, Natural.Type.Natural)
initial request =
  let question = Request.question request
      offer = Question.offer question
      -- Each recipient's lethal damage from the source, 0 where absent.
      hint = case damageOf request of
        Just (lethal, _) ->
          let hinted = Maybe.fromMaybe [] (Protocol.field "hint" offer >>= Protocol.arrayOf >>= traverse Protocol.entryOf)
           in fmap (\(r, _) -> Maybe.fromMaybe 0 (lookup r hinted)) lethal
        Nothing -> []
   in case (Text.unpack (Question.kind question), damageOf request) of
        -- The pass just tried, as often as it goes; else the newest, once.
        ("ProposeShortcut", _) ->
          let tried :: [(Natural.Type.Natural, R.Reply)]
              tried = zip [0 ..] (Foldable.fold (Protocol.field "passes" offer >>= Protocol.arrayOf))
              short pass = Protocol.field "exhausted" pass == Just (R.Boolean True)
           in case Foldable.find (short . snd) tried of
                Just (i, pass) -> Set.fromList [(0, i), (1, Maybe.fromMaybe 1 (Protocol.field "most" pass >>= Protocol.naturalOf))]
                Nothing -> Set.fromList [(0, 0), (1, 1)]
        ("AssignCombatDamage", Just (lethal, total))
          -- A trampler's, or an offer sending no hint: lethal to each in turn, the rest to the last.
          | Foldable.any ((> 0) . snd) lethal || Foldable.all (== 0) hint ->
              let lastIndex = Foldable.length lethal - 1
                  go remaining thresholds = case thresholds of
                    [] -> []
                    (g, threshold) : rest ->
                      let given = if g == lastIndex then remaining else min threshold remaining
                       in (Int.toNaturalSaturating g, given) : go (Natural.minusSaturating remaining given) rest
               in Set.fromList (go total (zip [0 :: Int ..] (fmap snd lethal)))
          -- No trample (CR 510.1c-d): lethal to as many recipients as the damage kills, the cheapest first
          -- and offer order breaking ties, then what is left to the first not killed, else the last.
          | otherwise ->
              let cheapest = List.sortOn snd (zip [0 :: Int ..] hint)
                  kill remaining killed costs = case costs of
                    [] -> (remaining, killed)
                    (g, cost) : rest
                      | cost <= remaining -> kill (remaining - cost) (Map.insert g cost killed) rest
                      | otherwise -> (remaining, killed)
                  (left, killedAt) = kill total Map.empty cheapest
                  survivors = filter (\x -> Map.notMember x killedAt) (zipWith const [0 ..] hint)
                  extra = case survivors of
                    g : _ -> g
                    [] -> Foldable.length hint - 1
               in Set.fromList (fmap (\g -> (Int.toNaturalSaturating g, Map.findWithDefault 0 g killedAt + (if g == extra then left else 0))) [0 .. Foldable.length hint - 1])
        -- One to each target, the rest to the first (option n is n + 1).
        ("ChooseDivision", _)
          | Just targets <- Protocol.field "targets" offer >>= Protocol.arrayOf,
            Just total <- Foldable.asum (fmap (\key -> Protocol.field key offer >>= Protocol.naturalOf) ["total", "most"] <> [fmap Foldable.sum (Protocol.field "parts" offer >>= Protocol.arrayOf >>= traverse Protocol.naturalOf)]) ->
              Set.fromList (fmap (\g -> (g, if g == 0 then Natural.minusSaturating total (Natural.length targets) else 0)) [0 .. Natural.length targets - 1])
        -- Each player keeps their own life total.
        ("ChooseRedistribution", _) -> Set.fromList (fmap (\g -> (g, g)) [0 .. maybe 0 Natural.length (Protocol.field "totals" offer >>= Protocol.arrayOf) - 1])
        -- Every creature in the first pile.
        ("DividePiles", _) -> Set.fromList (fmap (\g -> (g, 0)) [0 .. maybe 0 Natural.length (Protocol.field "from" offer >>= Protocol.arrayOf) - 1])
        -- Each amount at its floor; a slot's number of targets at its most.
        (kind, _)
          | Just caps <- Protocol.field "amounts" offer ->
              let floors = foldMap Protocol.amountLeaves (Protocol.field "floors" offer)
               in Set.fromList
                    ( do
                        (g, (path, cap)) <- zip [0 ..] (Protocol.amountLeaves caps)
                        pure (g, if kind == "AnnounceTargets" then cap else Maybe.fromMaybe 0 (lookup path floors))
                    )
        _ -> Set.empty

-- | A damage assignment's recipients with their lethal damage, and its total.
damageOf :: Request.Request -> Maybe ([(R.Reply, Natural.Type.Natural)], Natural.Type.Natural)
damageOf request = do
  let offer = Question.offer (Request.question request)
  lethal <- Protocol.field "lethal" offer >>= Protocol.arrayOf >>= traverse Protocol.entryOf
  total <- Protocol.field "total" offer >>= Protocol.naturalOf
  pure (lethal, total)

-- | Where a ChooseAction offer's pass sits.
passIndex :: Request.Request -> Maybe Integer
passIndex request = do
  Monad.guard $ Question.kind (Request.question request) == Text.pack "ChooseAction"
  options' <- Protocol.arrayOf (Question.offer (Request.question request))
  fmap toInteger (List.findIndex isPass options')

isManaAbility :: R.Reply -> Bool
isManaAbility option = actionOf option == Just (Text.pack "ActivateManaAbility")

-- | A ChooseAction option's kind of action: "Pass", "Cast" and so on.
actionOf :: R.Reply -> Maybe Text.Text
actionOf option = Protocol.field "action" option >>= Offer.textOf

-- | What a ChooseAction option's button says while the engine works on it
-- (pendingAs).
pendingFor :: R.Reply -> Text.Text
pendingFor option = case fmap Text.unpack (actionOf option) of
  Just "Pass" -> Text.pack "Passing\x2026"
  Just "Cast" -> Text.pack "Casting\x2026"
  Just "PlayLand" -> Text.pack "Playing\x2026"
  Just "Activate" -> Text.pack "Activating\x2026"
  Just "ActivateManaAbility" -> Text.pack "Activating\x2026"
  _ -> working

-- | Whether passing priority may give the offered action up.
lapses :: R.Reply -> Bool
lapses option = Protocol.field "lapses" option == Just (R.Boolean True)

isPass :: R.Reply -> Bool
isPass option = actionOf option == Just (Text.pack "Pass")

-- | The source auto pays a payment's next part with (Offer.autoSource).
auto :: Request.Request -> Maybe R.Reply
auto request = do
  Monad.guard $ Question.kind (Request.question request) == Text.pack "ChooseManaSource"
  shown <- Request.view request
  fst <$> Offer.autoSource shown (Question.offer $ Request.question request)

-- | Whether a payment offers one source and any tap of it pays what the pool
-- leaves owed, so that paying automatically is that tap. One source offered
-- can still be several taps: the engine offers one of each class of
-- interchangeable sources (Parun.Engine.Cost's chooseSource).
oneTap :: PlayerView.PlayerView -> R.Reply -> [(R.Reply, [[ManaType.ManaType]])] -> Bool
oneTap shown offer sources =
  let pays colored generic yield = Foldable.null (colored \\ yield) && Natural.length yield >= Natural.length colored + generic
   in case (sources, Offer.owing shown offer) of
        ([(_, yields)], Just (colored, generic)) -> Foldable.all (pays colored generic) yields
        _ -> False

-- | What the question screen shows besides the request: the options picked
-- so far, the card the seat is reading, and the game log.
data Screen = MkScreen
  { selected :: Set.Set (Natural.Type.Natural, Natural.Type.Natural),
    reading :: Maybe (Card.Reading ObjectId.ObjectId),
    -- | Everything the seat has seen happen, oldest first.
    logged :: Seq.Seq Log.Entry,
    -- | How many of the newest entries arrived since the seat last decided.
    fresh :: Natural.Type.Natural,
    -- | The blocker an attacker's tile assigns to when tapped (MkFocus).
    -- Strict, as `query` is: each screen's comes from the one before
    -- ('replaced'), which most questions never read.
    focus :: !(Maybe Natural.Type.Natural),
    level :: Stops.Stops,
    -- | The Oracle text of each object the seat sees (Card.written).
    written :: Map.Map ObjectId.ObjectId [Text.Text],
    -- | Whether the screen names the seat it shows, on the turn bar and
    -- in the prompt: the person at it plays several seats, or it is handed
    -- between people (handsOver).
    seatNamed :: Bool,
    -- | Every timed seat's clock, on the turn bar (Parun.Web.Clock).
    clocks :: [Clock.Face],
    -- | What is typed into a long choice's filter (MkFilter).
    query :: !Text.Text,
    -- | Whether this page hosts the game, so its menu leads to the table's
    -- screen (MkTable).
    hosts :: Bool,
    -- | A puzzle's goal in words (Parun.Web.Puzzle.goal); empty outside one.
    goal :: Text.Text,
    -- | The match the game is one of, if any (Parun.Play.Series).
    series :: Maybe Series.Series,
    -- | What the seat always passes for.
    alwaysPassed :: Yields.Yields
  }
  deriving (Eq, Show)

-- | A screen with nothing picked, read or logged.
blank :: Screen
blank = MkScreen Set.empty Nothing Seq.empty 0 Nothing Stops.standard Map.empty False [] Text.empty False Text.empty Nothing Map.empty

-- | A screen carried onto request `new`, which replaces it: the card read
-- kept while `new`'s board still shows that object (Wording.recalled), and
-- what was picked, focused and typed kept where `new` asks again the
-- question of `old`, the request it was drawn for and left unanswered, in
-- the same game, else `new`'s first picks (initial).
replaced :: Maybe Request.Request -> Request.Request -> Screen -> Screen
replaced old new screen =
  let again = Foldable.any (\o -> Request.question o == Request.question new && Request.depth o == Request.depth new) old
   in screen
        { selected = if again then selected screen else initial new,
          focus = Monad.guard again >> focus screen,
          query = if again then query screen else Text.empty,
          reading = Monad.mfilter (\r -> Maybe.isJust (Request.view new >>= \v -> Wording.recalled v (Card.object r))) (reading screen)
        }

-- | The page for a request: the turn bar, the table with each tile marked
-- for what tapping it does, and beside it the question with its answers,
-- the card being read and the log.
view :: Naming.Naming -> Request.Request -> Screen -> Html.Html Event
view naming request screen =
  table naming request screen (waysToPass request) (barControls (hosts screen) (MkConcede <$ Monad.guard (leavable request))) (cues naming request (selected screen) (focus screen)) $
    -- At its priority the board and the turn bar say it; a screen reader hears it.
    (if Maybe.isJust (waysToPass request) then List.singleton . Element.el "div" ["sr-only"] [] else id) (foldMap (pure . eyebrow naming) (Request.view request) <> turnBegun naming (viewerOf request) screen)
      <> changed screen
      <> fmap (Element.el "p" ["problem"] [Element.attr "role" (Text.pack "alert")] . Mana.rich) (Maybe.maybeToList (Request.problem request))
      -- CR 734.1: why the seat's last action was reversed, until it next decides.
      <> foldMap (\shown -> fmap (Element.el "p" ["problem"] [Element.attr "role" (Text.pack "alert")] . Mana.rich . Wording.undoing naming shown) (Maybe.maybeToList (PlayerView.undone shown))) (Request.view request)
      <> ( do
             Monad.guard (seatNamed screen)
             [Element.el "p" ["playing"] [Element.attr "role" (Text.pack "note")] [Html.text (Text.pack "You're playing " <> Wording.player naming (Question.seat (Request.question request)) <> Text.pack ".")]]
         )
      <> fmap (\p -> Element.el "p" ["controlling"] [Element.attr "role" (Text.pack "note")] [Html.text (Text.pack "You're deciding for " <> Wording.player naming p <> Text.pack ", whom you control.")]) (Maybe.maybeToList (Question.for (Request.question request)))
      <> foldMap (\shown -> fmap nudge (Offer.memberNotes naming shown (Question.offer (Request.question request)) <> Offer.besideNotes naming shown (Question.offer (Request.question request)))) (Request.view request)
      <> form naming request (written screen) (selected screen) (focus screen) (query screen)

-- | The newest turn begun since the seat last decided, unless it never has:
-- passing for the seat can carry it into the next turn, which this says
-- before its next tap.
turnBegun :: Naming.Naming -> Maybe PlayerId.PlayerId -> Screen -> [Html.Html msg]
turnBegun naming viewer screen =
  let total = Seq.length (logged screen)
      newest = Natural.toIntSaturating (fresh screen)
   in do
        Monad.guard (total > newest)
        Log.MkTurn n active : _ <- [reverse (filter Log.isTurn (Foldable.toList (Seq.drop (total - newest) (logged screen))))]
        pure (Element.el "p" ["nudge", "turned"] [Element.attr "role" (Text.pack "status")] [Element.text (Text.pack ("Turn " <> show n <> " began. It's ") <> (if Just active == viewer then Text.pack "your" else Wording.player naming active <> Text.pack "'s") <> Text.pack " turn.")])

-- | Each change of who plays a seat since the seat last decided.
changed :: Screen -> [Html.Html msg]
changed screen = do
  Log.MkChanged said <- Foldable.toList (Seq.drop (Seq.length (logged screen) - Natural.toIntSaturating (fresh screen)) (logged screen))
  pure (Element.el "p" ["nudge", "changed"] [Element.attr "role" (Text.pack "status")] [Element.text said])

-- | CR 702.22c: each attacking band, a line each.
bandLines :: PlayerView.PlayerView -> [Html.Html msg]
bandLines shown = fmap (\band -> nudge (Wording.listing (fmap (Wording.named shown) (Set.toList band)) <> Text.pack " attack as a band.")) (PlayerView.bands shown)

-- | Once blocks are declared, each attacker and the creatures blocking it,
-- or that it is unblocked (CR 509.1h), a line each.
combatPairs :: Naming.Naming -> PlayerView.PlayerView -> [Html.Html msg]
combatPairs naming shown =
  let -- CR 509.1h: still blocked once every blocker is removed from combat.
      blockedBy bs
        | Set.null bs = Text.pack " is blocked."
        | otherwise = Text.pack " is blocked by " <> Wording.listing (fmap (lowered . Wording.choosable naming shown) (Set.toList bs)) <> Text.pack "."
      lowered t = maybe t (Text.pack "your " <>) (Text.stripPrefix (Text.pack "Your ") t)
   in fmap (\attacker -> nudge (Wording.choosable naming shown attacker <> maybe (Text.pack " is unblocked.") blockedBy (Map.lookup attacker (PlayerView.blockers shown)))) (filter (\_ -> (PlayerView.phase shown > Phase.Combat CombatStep.DeclareAttackers) && (PlayerView.phase shown <= Phase.Combat CombatStep.EndOfCombat)) (Map.keys (PlayerView.attackers shown)))

-- | Above a prompt, whose turn it is and its step, in the turn's colour
-- while it is the seat's.
eyebrow :: Naming.Naming -> PlayerView.PlayerView -> Html.Html msg
eyebrow naming board =
  Element.el
    "p"
    (["eyebrow", "moment"] <> (Monad.guard (Board.yours board) *> ["yours"]))
    []
    [Element.text (Board.moment naming board)]

-- | The page while the game goes on without the seat: a request it was not
-- asked (Hotseat answers it), or the last it was while another browser's seat
-- decides. Its board is shown less whose priority it is, since the board is
-- not redrawn as priority passes, and less what it offered, so a card's sheet
-- carries no action of the game's; in place of a question is what the game is waiting on,
-- the seats of `deciding` if any, and the auto-pass level and what the seat
-- always passes for, which Hotseat keeps for the seat's next request. The menu leaves for the home screen and,
-- unless the seat has conceded (`conceded`) or left the game, concedes at once
-- (CR 104.3a). Nothing unless the screen faces (the first) the seat asked, since
-- the board shows that seat's hidden cards.
watching :: Naming.Naming -> Maybe PlayerId.PlayerId -> [PlayerId.PlayerId] -> Bool -> Request.Request -> Screen -> Maybe (Html.Html Event)
watching naming facing deciding conceded request screen = do
  Monad.guard $ facing == Just (Question.seat (Request.question request))
  let -- CR 800.4a: a seat that left the game has nothing left to concede.
      left = Foldable.any (\b -> Foldable.any (\seat -> Just (SeatView.player seat) == PlayerView.viewer b && SeatView.status seat /= Status.Playing) (PlayerView.seats b)) (Request.view request)
      moving = case (deciding, Request.view request) of
        (_ : _, _) -> waitingOn naming deciding
        (_, Just b)
          | not (PlayerView.begun b) -> "Waiting for the game to begin\x2026"
          | not (Foldable.null (PlayerView.stack b)) -> "Resolving\x2026"
          | Just (PlayerView.active b) /= PlayerView.viewer b -> Text.unpack (Wording.player naming (PlayerView.active b)) <> " is taking their turn\x2026"
        _ -> "Moving on\x2026"
      shown = request {Request.view = fmap (\b -> b {PlayerView.priority = Nothing}) (Request.view request), Request.question = (Request.question request) {Question.offer = R.Null}}
  pure . table naming shown screen Nothing (barControls (hosts screen) (if conceded || left then Nothing else Just MkConcede)) (Board.MkMarks (reader [] . ObjectView.object) (const Nothing) (const Nothing)) $
    foldMap (pure . eyebrow naming) (Request.view request) <> changed screen <> [Element.el "p" ["waiting"] [] [Icon.loading ["small"], Element.string moving]]

-- | What the game waits on while these seats decide, or the other
-- players if none is named.
waitingOn :: Naming.Naming -> [PlayerId.PlayerId] -> String
waitingOn naming deciding = case deciding of
  [] -> "Waiting for the other players\x2026"
  _ -> "Waiting for " <> List.intercalate " or " (fmap (Text.unpack . Wording.player naming) deciding) <> " to decide\x2026"

-- | The seat the board shows, on the turn bar, where the screen names it.
seatChip :: Naming.Naming -> Bool -> PlayerView.PlayerView -> [Html.Html msg]
seatChip naming named board = do
  Monad.guard named
  pid <- Maybe.maybeToList (PlayerView.viewer board)
  [Element.el "span" ["seat-chip", "seat-" <> show (mod (PlayerId.unwrap pid) 6)] [Element.attr "title" (Text.pack "The seat this screen shows")] [Html.text (Wording.player naming pid)]]

-- | A subgame's mark on the turn bar (CR 730.1a), and how deep it is.
subgameChip :: Natural.Type.Natural -> [Html.Html msg]
subgameChip depth =
  Monad.guard (depth > 0) *> [Element.el "span" ["subgame"] [Element.attr "title" (Text.pack "A subgame: the main game waits until it ends (CR 730)")] [Element.string (if depth == 1 then "Subgame" else "Subgame, " <> show depth <> " deep")]]

-- | The game of the match and the score on the turn bar (Series.heading),
-- said to this seat, if any; nothing in a single game.
seriesChip :: Naming.Naming -> Maybe PlayerId.PlayerId -> Maybe Series.Series -> [Html.Html msg]
seriesChip naming told =
  foldMap (\series' -> [Element.el "span" ["series-chip"] [Element.attr "title" (Text.pack "A best-of-three match: two wins take it")] [Element.text (Series.heading naming told series')]])

-- | A puzzle's goal on the turn bar; nothing where it is empty.
goalChip :: Text.Text -> [Html.Html msg]
goalChip said =
  Monad.guard (not (Text.null said)) *> [Element.el "span" ["goal-chip"] [Element.attr "title" (Text.pack "The puzzle's goal")] [Element.text said]]

-- | The turn bar's controls: the menu button, whose menu (page.js) leaves
-- the game for the home screen, or for the table's where the page `hosting`
-- it asks, and concedes (CR 104.3a) by the event given where the seat may.
barControls :: Bool -> Maybe Event -> [Html.Html Event]
barControls hosting concede = [Bar.settingsButton Icon.MkMenu "Menu" (Just (MkAway MkHome)) (MkAway MkTable <$ Monad.guard hosting) concede]

-- | Every tile opens its sheet, by this event, and no seat may be tapped.
readOnly :: (Event -> msg) -> Board.Marks msg
readOnly event = Board.MkMarks (\o -> Card.MkCue [] (event (MkRead (ObjectView.object o))) Nothing Nothing []) (const Nothing) (const Nothing)

-- | The links a log entry's names make: to the sheet of each object the
-- view shows.
linksOf :: Maybe PlayerView.PlayerView -> Maybe (Map.Map Text.Text ObjectId.ObjectId, ObjectId.ObjectId -> Event)
linksOf = fmap (\b -> (Log.linkable b, MkRead))

-- | The seat the request asks, as its view names it.
viewerOf :: Request.Request -> Maybe PlayerId.PlayerId
viewerOf request = maybe (Just (Question.seat (Request.question request))) PlayerView.viewer (Request.view request)

-- | The game screen around a prompt's contents: the turn bar carrying the
-- clocks and the controls given, the table, the hand, and the side column
-- (side); the objects linked to the card read marked on the table
-- (Board.linking). The prompt's answers (.passes) and the menu of the other
-- ways to pass and the stops (StopsMenu.view) are its foot, which stays put
-- while the rest scrolls (style.css).
table :: Naming.Naming -> Request.Request -> Screen -> Maybe [Html.Html Event] -> [Html.Html Event] -> Board.Marks Event -> [Html.Html Event] -> Html.Html Event
table naming request screen ways controls given prompt =
  let board = Request.view request
      marks = case (board, reading screen) of
        (Just b, Just r) -> Board.linking b (Card.object r) given
        _ -> given
      (answers, question) = List.partition isAnswers prompt
      isAnswers html = case html of
        Html.MkElement node -> Html.propertyOf (Text.pack "class") node == Just (Text.pack "passes")
        Html.MkText _ -> False
   in Element.el "main" ["game"] [] $
        foldMap (\b -> [Board.turnBar naming (logPanel naming board (viewerOf request) screen) (seatChip naming (seatNamed screen) b <> goalChip (goal screen) <> seriesChip naming (if seatNamed screen then Nothing else viewerOf request) (series screen) <> subgameChip (Request.depth request) <> Clock.view naming (viewerOf request) (seatNamed screen) (clocks screen) <> controls) b]) board
          <> [Element.el "div" ["play-area"] [] (foldMap (\b -> [Board.view naming marks (written screen) b]) board)]
          <> foldMap (Board.hand naming marks) board
          <> side (Text.pack "Your decision") [Element.el "div" ["question"] [] question, Element.el "div" ["foot"] [] (answers <> [StopsMenu.view MkLevel (MkYielding (Question.seat (Request.question request))) ways (alwaysPassed screen) (level screen)])] (reading screen) (\r -> board >>= \b -> sheetFor naming request screen b marks r) (logNews naming (viewerOf request) screen)

-- | The side column: the prompt, labelled, which a wide screen shows last
-- (style.css), and the log's news (logNews). Then the sheet open, if any:
-- page.js puts one tapped open beside its card, or on a phone over the table,
-- and one previewed by the pointer.
side :: Text.Text -> [Html.Html msg] -> Maybe (Card.Reading object) -> (Card.Reading object -> Maybe (Html.Html msg)) -> [Html.Html msg] -> [Html.Html msg]
side label prompt opened sheetOf news =
  [Element.el "aside" ["side"] [] (Element.el "section" ["prompt"] [Element.attr "aria-label" label] prompt : news)]
    <> Maybe.maybeToList (opened >>= sheetOf)

-- | Whether an event may show a printed text, which the page fetches only
-- once asked for (Printed.Texts): a sheet opened, whose control offers the
-- printed text only where it differs (Card.views), or switched to it.
showsPrinted :: Event -> Bool
showsPrinted event = case event of
  MkRead _ -> True
  MkSwitch v -> v == Side.MkPrinted
  _ -> False

-- | The log the turn bar opens (Board.turnBar): each turn under its own
-- heading, newest first, the entries since the seat last decided lit, the
-- newest linking their cards; nothing while the log is empty.
logPanel :: Naming.Naming -> Maybe PlayerView.PlayerView -> Maybe PlayerId.PlayerId -> Screen -> [Html.Html Event]
logPanel naming board viewer screen = do
  Monad.guard (not (Seq.null (logged screen)))
  [ Element.el
      "div"
      ["log-panel"]
      [Element.attr "role" (Text.pack "region"), Element.attr "aria-labelledby" (Text.pack "log-panel-heading")]
      [ Element.el "h2" ["log-panel-heading"] [Element.attr "id" (Text.pack "log-panel-heading")] [Element.string "Log"],
        logEntries (Just (linksOf board)) 300 naming viewer screen
      ]
    ]

-- | The log's newest few entries, read out as they come and never seen: no
-- links, which the keyboard would stop at unseen.
logNews :: Naming.Naming -> Maybe PlayerId.PlayerId -> Screen -> [Html.Html Event]
logNews naming viewer screen =
  [Element.el "div" ["log-news", "sr-only"] [Element.attr "aria-live" (Text.pack "polite")] [logEntries Nothing 12 naming viewer screen]]

-- | The log's newest entries, this many at most, newest first and by turn
-- (Log.grouped), the newest 60 linked as given; Nothing for a list only read
-- out, with nothing in it to tap or open.
logEntries :: Maybe (Maybe (Map.Map Text.Text ObjectId.ObjectId, ObjectId.ObjectId -> msg)) -> Int -> Naming.Naming -> Maybe PlayerId.PlayerId -> Screen -> Html.Html msg
logEntries links shownMost naming viewer screen =
  let total = Seq.length (logged screen)
      newest = Natural.toIntSaturating (fresh screen)
   in Log.grouped naming viewer (Maybe.isJust links) (\j -> if j < 60 then Monad.join links else Nothing) (>= total - newest) (Seq.take shownMost (Log.newestFirst (Seq.mapWithIndex (,) (logged screen))))

-- | The sheet for the card being read, with what the seat may do with it
-- now: its actions, or picking it, and always passing for an ability on the
-- stack or no longer (Yields.yieldOf).
sheetFor :: Naming.Naming -> Request.Request -> Screen -> PlayerView.PlayerView -> Board.Marks Event -> Card.Reading ObjectId.ObjectId -> Maybe (Html.Html Event)
sheetFor naming request screen board marks r =
  let texts = written screen
      yielding o = do
        yield <- Maybe.maybeToList (Yields.yieldOf board o)
        let (label, left)
              | Map.member yield (alwaysPassed screen) = ("Stop always passing for this", Map.delete yield (alwaysPassed screen))
              | otherwise = ("Always pass for this", Map.insert yield (Yields.said texts board o) (alwaysPassed screen))
        -- page.js doesn't focus it as the sheet opens.
        [control ["yielding"] [] (MkYielding (Question.seat (Request.question request)) left) [Element.string label]]
      optionAt i = Protocol.arrayOf (Question.offer (Request.question request)) >>= lookup i . zip [0 ..]
   in do
        o <- Wording.recalled board (Card.object r)
        let cue = Board.object marks o
            actions = case Card.tap cue of
              MkRead _ -> fmap (\(i, label) -> pendingAs (maybe working pendingFor (optionAt i)) (maybe (primary (MkAnswer (R.Number i)) label) (\option -> actionButton ["primary"] naming board option (MkAnswer (R.Number i)) label) (optionAt i))) (Map.findWithDefault [] (Card.object r) (actionsByObject naming texts request))
              MkToggle g i -> [primary (MkToggle g i) (Text.pack (if Foldable.elem "chosen" (Card.marks cue) then "Unselect" else "Select"))]
              MkAnswer reply -> [primary (MkAnswer reply) (Text.pack "Use")]
              MkFocus g -> [primary (MkFocus g) (Text.pack "Block with this")]
              _ -> []
        pure (Card.sheet naming texts board (Just o) r (actions <> yielding o) MkSwitch MkClose)

-- | Each object's actions in a ChooseAction offer, by index and label;
-- every copy of a card in hand its own, though the prompt lists one
-- (Offer.distinct).
actionsByObject :: Naming.Naming -> Map.Map ObjectId.ObjectId [Text.Text] -> Request.Request -> Map.Map ObjectId.ObjectId [(Integer, Text.Text)]
actionsByObject naming texts request = case (Text.unpack (Question.kind (Request.question request)), Request.view request, Protocol.arrayOf (Question.offer (Request.question request))) of
  ("ChooseAction", Just shown, Just options') ->
    Map.fromListWith
      (flip (<>))
      ( do
          (i, option) <- zip [0 ..] options'
          Just oid <- [Protocol.field "object" option >>= Offer.objectOf]
          pure (oid, [(i, actionLabel naming texts shown option)])
      )
  _ -> Map.empty

-- | An action's button, labelled (actionLabel): a card played from a zone
-- of the seat's own, or one no seat owns in words, draws the zone's icon
-- (Icon.zoneIcon) in place of Offer.playedFrom's words, which stay its
-- accessible name and its title. Another seat's zone keeps its words, which
-- say whose.
actionButton :: [String] -> Naming.Naming -> PlayerView.PlayerView -> R.Reply -> Event -> Text.Text -> Html.Html Event
actionButton classes naming shown option event label =
  let from = Offer.playedFrom (Just naming) shown option
      viewer = PlayerView.viewer shown
      (upTo, after) = Text.breakOnEnd from label
   in case Protocol.field "object" option >>= Offer.objectOf >>= Wording.located shown of
        Just (z, _)
          | Just glyph <- Icon.zoneIcon z,
            from == Text.pack " from " <> Wording.ownedZone naming viewer viewer z,
            not (Text.null upTo) ->
              control
                classes
                [Element.attr "title" (Text.strip from)]
                event
                (Mana.rich (Text.dropEnd (Text.length from) upTo) <> [Icon.icon ["from"] glyph, Element.el "span" ["sr-only"] [] [Element.text from]] <> Mana.rich after)
        _ -> control classes [] event (Mana.rich label)

-- | An action as its button names it (Offer.actionName), an activation's
-- text as the sheet of its source words the ability (Card.asShown), less its
-- reminder text (CR 207.2a): "Cycling {2}".
actionLabel :: Naming.Naming -> Map.Map ObjectId.ObjectId [Text.Text] -> PlayerView.PlayerView -> R.Reply -> Text.Text
actionLabel naming texts shown option = Offer.actionName (Just naming) shown $ case (option, Protocol.field "object" option >>= Offer.objectOf) of
  (R.Object pairs, Just oid)
    | (Protocol.field "action" option >>= Offer.textOf) == Just (Text.pack "Activate") ->
        R.Object (fmap (\(k, v) -> (k, if k == Text.pack "text" then maybe v (R.Text . Text.strip . Normalise.withoutReminders . Card.asShown texts shown oid) (Offer.textOf v) else v)) pairs)
  _ -> option

-- | How each tile and seat looks and what tapping it does for this request:
-- a card the seat may act with is lit and opens its sheet; a payment's
-- sources pay when tapped; an option of a picker toggles when tapped, where
-- it is offered once; every other tile opens its sheet.
cues :: Naming.Naming -> Request.Request -> Set.Set (Natural.Type.Natural, Natural.Type.Natural) -> Maybe Natural.Type.Natural -> Board.Marks Event
cues naming request chosen focused =
  let question = Request.question request
      offer = Question.offer question
      -- Lit: a card with an action besides a mana ability, which every
      -- untapped land has.
      acting =
        Set.fromList
          ( do
              Monad.guard (Question.kind question == Text.pack "ChooseAction")
              Just options' <- [Protocol.arrayOf offer]
              option <- options'
              Monad.guard (not (isManaAbility option))
              Just oid <- [Protocol.field "object" option >>= Offer.objectOf]
              pure oid
          )
      sources = case Text.unpack (Question.kind question) of
        kind
          | Foldable.elem kind ["ChooseManaSource", "ChooseExtraManaSource"] ->
              Map.fromList
                ( do
                    (source, _) <- foldMap (Maybe.mapMaybe Offer.manaSource) (Protocol.field "sources" offer >>= Protocol.arrayOf)
                    Just oid <- [Offer.objectOf source]
                    pure (oid, source)
                )
        _ -> Map.empty
      offered :: [(Natural.Type.Natural, Natural.Type.Natural, R.Reply)]
      offered = case picker naming request of
        Just chooser
          | Maybe.isNothing (ordering naming request),
            Maybe.isNothing (piles request) -> do
              (g, group) <- zip [0 ..] (groups chooser)
              (i, (option, _)) <- zip [0 ..] (options group)
              pure (g, i, option)
        _ -> []
      once f =
        Map.mapMaybe
          (\xs -> case xs of [x] -> Just x; _ -> Nothing)
          ( Map.fromListWith
              (<>)
              ( do
                  (g, i, option) <- offered
                  Just k <- [f option]
                  pure (k, [(g, i)])
              )
          )
      objects = once Offer.objectNamed
      -- The cards in a hand the question offers, though a tap on the table
      -- picks none of them: one its own tiles pick, or one several groups
      -- offer.
      inHand =
        Set.fromList
          ( do
              option <- fmap (\(_, _, x) -> x) offered <> Maybe.fromMaybe [] (Protocol.field "options" offer >>= Protocol.arrayOf)
              Just oid <- [Offer.objectNamed option]
              Just (Zone.Hand, _) <- [Request.view request >>= \shown -> Wording.located shown oid]
              pure oid
          )
      players = once Offer.recipientPlayer
      toggled (g, i) = Card.MkCue [if Set.member (g, i) chosen then "chosen" else "choosable"] (MkToggle g i) Nothing Nothing []
      -- Blocks are made on the table: a blocker's tile, then the tile of the
      -- attacker it blocks.
      (blockers, attackers) = Maybe.fromMaybe ([], []) (blocks request)
      blockerCue oid = do
        g <- List.elemIndex oid (fmap fst blockers)
        let gn = Int.toNaturalSaturating g
            assigned = Foldable.any ((== gn) . fst) (Set.toList chosen)
        pure
          ( withMark
              (Card.MkCue [if focused == Just gn then "focused" else "choosable"] (MkFocus gn) Nothing Nothing [])
              ( do
                  Monad.guard assigned
                  ["blocking"]
              )
          )
      -- CR 509.1b: only the attackers the focused blocker may block are
      -- choosable, a group's options being that blocker's. One another
      -- blocker blocks is marked "blocked", so the pairing shows.
      blockable g = foldMap snd (Maybe.listToMaybe (List.genericDrop g blockers))
      attackerCue oid = do
        Monad.guard (Foldable.elem oid attackers)
        let pick = do
              g <- focused
              i <- List.elemIndex oid (blockable g)
              pure (g, Int.toNaturalSaturating i)
            blocked = Foldable.any (\(g, i) -> Just g /= focused && Maybe.listToMaybe (List.genericDrop i (blockable g)) == Just oid) chosen
            attacking = ["attacking"] <> (Monad.guard blocked *> ["blocked"])
        pure $ case pick of
          Just (g, i) -> Card.MkCue (attacking <> [if Set.member (g, i) chosen then "chosen" else "choosable"]) (MkToggle g i) Nothing Nothing []
          Nothing -> reader attacking oid
      objectCue o =
        let oid = ObjectView.object o
         in case (blockerCue oid, attackerCue oid, Map.lookup oid objects, Map.lookup oid sources) of
              (Just cue, _, _, _) -> cue
              (_, Just cue, _, _) -> cue
              (_, _, Just gi, _) -> toggled gi
              (_, _, _, Just source) ->
                Card.MkCue
                  (["choosable"] <> (Monad.guard (auto request == Just source) *> ["auto-next"]))
                  (MkAnswer source)
                  Nothing
                  Nothing
                  []
              _ ->
                reader
                  ((Monad.guard (Set.member oid acting) *> ["playable"]) <> (Monad.guard (Set.member oid inHand) *> ["offered"]))
                  oid
      plays = maybe Map.empty (playsInHand request) (Request.view request)
      -- Every tile previews its sheet under a resting pointer, and opens it
      -- on a long press, which leaves a pick it toggles unmade.
      previewing o = (objectCue o) {Card.peek = Just (previews (ObjectView.object o)), Card.cast = fmap (MkAnswer . R.Number) (Map.lookup (ObjectView.object o) plays), Card.proposed = Map.findWithDefault [] (ObjectView.object o) (proposals request chosen)}
   in Board.MkMarks previewing (\pid -> fmap toggled (Map.lookup pid players)) (const Nothing)

-- | The cards of the hand at the foot that can be played in one way alone, by
-- the option playing each: one with two (either face of a card, say) is asked
-- on its sheet, as is what a card in hand does besides, cycling say.
playsInHand :: Request.Request -> PlayerView.PlayerView -> Map.Map ObjectId.ObjectId Integer
playsInHand request shown =
  Map.mapMaybe (\xs -> case xs of [x] -> Just x; _ -> Nothing) . Map.fromListWith (<>) $ do
    Monad.guard (Question.kind (Request.question request) == Text.pack "ChooseAction")
    (i, option) <- zip [0 ..] (Maybe.fromMaybe [] (Protocol.arrayOf (Question.offer (Request.question request))))
    Monad.guard (Foldable.elem (actionOf option) (fmap (Just . Text.pack) ["Cast", "PlayLand"]))
    Just oid <- [Protocol.field "object" option >>= Offer.objectOf]
    Monad.guard (Set.member oid (inFootHand shown))
    pure (oid, [i])

-- | The cards in the hand the table draws open (Board.hand).
inFootHand :: PlayerView.PlayerView -> Set.Set ObjectId.ObjectId
inFootHand shown = Set.fromList (foldMap (fmap ObjectView.object . SeatView.hand) (filter ((== Board.foot shown) . Just . SeatView.player) (PlayerView.seats shown)))

-- | Whether the table draws the option's object as a tile in reach, a
-- permanent or a card in the hand at the foot, whose sheet offers the action
-- (sheetFor); a pile's cards are folded away.
onTable :: PlayerView.PlayerView -> R.Reply -> Bool
onTable shown option =
  let seen oid = Set.member oid (inFootHand shown) || Foldable.any ((== oid) . ObjectView.object) (PlayerView.battlefield shown)
   in maybe False seen (Protocol.field "object" option >>= Offer.objectOf)

-- | What the picks so far would have each tile attack (CR 508.1), block
-- (CR 509.1) or target (CR 601.2c), drawn dashed until the answer is sent.
proposals :: Request.Request -> Set.Set (Natural.Type.Natural, Natural.Type.Natural) -> Map.Map ObjectId.ObjectId [Card.Pointer]
proposals request chosen =
  let question = Request.question request
      offer = Question.offer question
      at :: Natural.Type.Natural -> [a] -> Maybe a
      at n = Maybe.listToMaybe . List.genericDrop n
      picks = Set.toList chosen
   in Map.fromListWith (flip (<>)) $ case Text.unpack (Question.kind question) of
        "DeclareAttackers" -> do
          shown <- Foldable.toList (Request.view request)
          attackers <- Foldable.toList (Protocol.field "attackers" offer >>= Protocol.arrayOf)
          (_, i) <- picks
          Just oid <- [at i attackers >>= Offer.objectOf]
          Just defender <- [soleDefender shown oid]
          pure (oid, [Card.MkAttacks (AttackTarget.OfPlayer defender)])
        "DeclareBlockers" -> do
          (blockers, _) <- Foldable.toList (blocks request)
          (g, i) <- picks
          Just (blocker, blockable) <- [at g blockers]
          Just attacker <- [at i blockable]
          pure (blocker, [Card.MkBlocks attacker])
        "ChooseTargets" -> do
          shown <- Foldable.toList (Request.view request)
          (source, slots) <- Foldable.toList (Offer.slotsOf question)
          Just oid <- [Offer.objectOf source]
          (g, i) <- picks
          -- The picker's order (Offer.bySeat), which a pick's index counts in.
          Just option <- [at g slots >>= \(_, _, offered) -> at i (Offer.bySeat shown offered)]
          Just recipient <- [Monad.mplus (fmap Recipient.ToPlayer (Offer.recipientPlayer option)) (fmap Recipient.ToObject (Offer.recipientObject option))]
          pure (oid, [Card.MkTargets recipient])
        _ -> []

-- | The one player an attacker could attack, where CR 508.1b announces
-- nothing: one opposing seat still playing, and no planeswalker or battle
-- on the battlefield.
soleDefender :: PlayerView.PlayerView -> ObjectId.ObjectId -> Maybe PlayerId.PlayerId
soleDefender shown attacker = do
  controller <- Foldable.find ((== attacker) . ObjectView.object) (PlayerView.battlefield shown) >>= ObjectView.controller
  let team p = Foldable.find ((== p) . SeatView.player) (PlayerView.seats shown) >>= SeatView.team
      opposed seat = SeatView.status seat == Status.Playing && SeatView.player seat /= controller && (Maybe.isNothing (team controller) || SeatView.team seat /= team controller)
      defensible o = Foldable.any (\c -> not (Set.null (Set.intersection (ProjectedCharacteristics.cardTypes c) (Set.fromList [CardType.Planeswalker, CardType.Battle])))) (ObjectView.characteristics o)
  Monad.guard (not (Foldable.any defensible (PlayerView.battlefield shown)))
  case filter opposed (PlayerView.seats shown) of
    [seat] -> Just (SeatView.player seat)
    _ -> Nothing

-- | A tile with these marks whose tap only reads its card, marked so
-- ("reads") for style.css to take it while the page is busy.
reader :: [String] -> ObjectId.ObjectId -> Card.Cue Event
reader extra oid = Card.MkCue (extra <> ["reads"]) (MkRead oid) Nothing Nothing []

withMark :: Card.Cue msg -> [String] -> Card.Cue msg
withMark cue extra = cue {Card.marks = Card.marks cue <> extra}

-- | A block declaration's blockers, each with the attackers it may block
-- (CR 509.1b), and the attackers, by id (CR 509.1a).
blocks :: Request.Request -> Maybe ([(ObjectId.ObjectId, [ObjectId.ObjectId])], [ObjectId.ObjectId])
blocks request = do
  Monad.guard $ Question.kind (Request.question request) == Text.pack "DeclareBlockers"
  let offer = Question.offer (Request.question request)
  blockers <- blockOffer offer >>= traverse (\(blocker, blockable) -> (,) <$> Offer.objectOf blocker <*> traverse Offer.objectOf blockable)
  attackers <- Protocol.field "attackers" offer >>= Protocol.arrayOf >>= traverse Offer.objectOf
  pure (blockers, attackers)

-- | CR 508.1d / 509.1c: the creatures the offer says every legal declaration
-- holds (its "required") that the picks so far leave out, warned of before the
-- declaration is sent.
leftOut :: Naming.Naming -> Request.Request -> Set.Set (Natural.Type.Natural, Natural.Type.Natural) -> [Html.Html Event]
leftOut naming request chosen = do
  shown <- Foldable.toList (Request.view request)
  let offer = Question.offer (Request.question request)
      at :: Natural.Type.Natural -> [a] -> Maybe a
      at n = Maybe.listToMaybe . List.genericDrop n
  required <- Foldable.toList (Protocol.field "required" offer >>= Protocol.arrayOf >>= traverse Offer.objectOf)
  (declaration, picked) <- case Text.unpack (Question.kind (Request.question request)) of
    "DeclareAttackers" -> do
      attackers <- Foldable.toList (Protocol.field "attackers" offer >>= Protocol.arrayOf >>= traverse Offer.objectOf)
      pure (CombatDeclaration.Attackers, Maybe.mapMaybe (\(_, i) -> at i attackers) (Set.toList chosen))
    "DeclareBlockers" -> do
      (blockers, _) <- Foldable.toList (blocks request)
      pure (CombatDeclaration.Blockers, Maybe.mapMaybe (\(g, _) -> fmap fst (at g blockers)) (Set.toList chosen))
    _ -> []
  Just warning <- [Wording.mustJoin naming shown declaration (filter (\oid -> Foldable.notElem oid picked) required)]
  pure (Element.el "p" ["problem"] [Element.attr "role" (Text.pack "alert")] (Mana.rich warning))

-- | A DeclareBlockers offer's blockers, each beside the attackers it may block.
blockOffer :: R.Reply -> Maybe [(R.Reply, [R.Reply])]
blockOffer offer = do
  blockers <- Protocol.field "blockers" offer >>= Protocol.arrayOf
  Traversable.for blockers $ \entry -> case Protocol.arrayOf entry of
    Just [blocker, blockable] -> (,) blocker <$> Protocol.arrayOf blockable
    _ -> Nothing

-- | Before a seat's question when the screen last showed another seat's,
-- saying what the seat is asked (asking) and whom it decides for while it
-- controls them (CR 724.1); the settings at the top right, as every other
-- screen has them.
handOff :: Naming.Naming -> Request.Request -> Html.Html Event
handOff naming request =
  passScreen naming (Question.seat (Request.question request)) (asking (Question.kind (Request.question request)) <> foldMap (\p -> Text.pack ", deciding for " <> Wording.player naming p) (Question.for (Request.question request))) MkReady

-- | The screen passed to this seat, to do this.
passScreen :: Naming.Naming -> PlayerId.PlayerId -> Text.Text -> msg -> Html.Html msg
passScreen naming seat what ready =
  Element.el
    "main"
    ["handoff"]
    []
    [ Element.el "div" ["handoff-bar"] [] [Bar.settingsButton Icon.MkGear "Settings" Nothing Nothing Nothing],
      Element.el "p" [] [] [Html.text $ Text.pack "Pass the screen to " <> Wording.player naming seat <> Text.pack " to " <> what <> Text.pack "."],
      Element.button ["primary"] ready [Element.string "Ready"]
    ]

-- | What a seat is asked, as a verb phrase, said where every player sees
-- it (handOff): "decide" for a question asked only of a hidden card, which
-- its asking alone would reveal.
asking :: Text.Text -> Text.Text
asking kind
  | Foldable.elem (Text.unpack kind) ["ChooseCompanion", "MulliganAction", "OpeningHandAction", "DeckAction", "OfferedMiracleReveal"] = Text.pack "decide"
  | otherwise = verbOf kind

-- | A question's kind as what its seat does: "ChooseTargets" as
-- "choose targets".
verbOf :: Text.Text -> Text.Text
verbOf kind = case Text.unpack kind of
  "ChooseAction" -> Text.pack "take an action"
  "DeclareMulligan" -> Text.pack "decide whether to mulligan"
  "MulliganAction" -> Text.pack "use a card before a mulligan"
  "OpeningHandAction" -> Text.pack "use a card in the opening hand"
  "DeckAction" -> Text.pack "use a card in the deck"
  "OfferedCast" -> Text.pack "decide whether to cast"
  "OfferedTokenCopy" -> Text.pack "decide whether to create a token copy"
  "OfferedMiracleReveal" -> Text.pack "decide whether to reveal a miracle"
  "OfferedExtra" -> Text.pack "decide whether to take an offer"
  "ChooseToPay" -> Text.pack "decide whether to pay"
  "ChooseVote" -> Text.pack "vote"
  "ProposeShortcut" -> Text.pack "propose a shortcut"
  "ReviewShortcut" -> Text.pack "accept or stop a shortcut"
  "Bottom" -> Text.pack "put cards on the bottom"
  _ -> Wording.spaced kind

-- | Whether the screen is handed to the seat asked before its question
-- (handOff): it last faced another seat, unless the one person at the
-- screen plays both, and so hides neither's hand (`yours`).
handsOver :: Set.Set PlayerId.PlayerId -> Maybe PlayerId.PlayerId -> PlayerId.PlayerId -> Bool
handsOver yours facing seat = facing /= Just seat && not (Set.member seat yours && Foldable.any (\x -> Set.member x yours) facing)

-- | Whether conceding while this request is pending decides the game, so
-- it ends at once, whoever is asked: a main game seated with two, which
-- the other wins (CR 104.3a, 104.2a). The game stands still while a
-- request is pending, so leaving then is leaving as it was asked.
--
-- Any other seat leaving leaves the rest playing on (leavable). A subgame is
-- never decided so, since the main game outlasts its end (CR 730.1a).
decisive :: Request.Request -> Bool
decisive request = Request.depth request == 0 && maybe False ((== 2) . Foldable.length . PlayerView.seats) (Request.view request)

-- | Whether a seat can leave the game while this request is pending (CR
-- 104.3a): once it has begun, which who plays first is asked before, at
-- any question but a concession's own.
leavable :: Request.Request -> Bool
leavable request = Maybe.isJust (Request.view request) && Question.kind (Request.question request) /= Text.pack "Concede"

-- | What an event does, the options picked so far being `picked`.
step :: Naming.Naming -> Request.Request -> Set.Set (Natural.Type.Natural, Natural.Type.Natural) -> Event -> Text.Text -> Outcome
step naming request picked event typed =
  let kind = Question.kind (Request.question request)
      repeating = Request.view request >>= \shown -> repeatables naming shown request
      review = Request.view request >>= \shown -> reviewing naming shown request
      within offered top = case Read.readMaybe (Text.unpack (Text.strip typed)) of
        Just n | offered n -> MkPicking (Set.insert (1, n) (Set.filter ((/= 1) . fst) picked))
        _ -> MkRefused (Text.pack ("Type a number from 1 to " <> show top <> "."))
   in case event of
        MkAnswer reply -> MkReplied reply
        MkToggle g i
          -- One pass stays picked, its count within its own most.
          | Just passes <- repeating ->
              let next = Set.insert (g, i) (Set.filter ((/= g) . fst) picked)
               in MkPicking (maybe next (\(which, _, times) -> Set.fromList [(0, which), (1, times)]) (proposed passes next))
          | kind == Text.pack "ReviewShortcut" -> MkPicking (if Set.member (g, i) picked then Set.delete (g, i) picked else Set.insert (g, i) (Set.filter ((/= g) . fst) picked))
          -- An item placed is taken out again, those after it moving up.
          | Just _ <- ordering naming request ->
              let placed = fmap snd (Set.toAscList picked)
               in MkPicking . Set.fromList . zip [0 ..] $ if Foldable.elem i placed then filter (/= i) placed else placed <> [i]
          -- A card put where it is taken out again; put in the other pile, it
          -- moves there, last.
          | Just _ <- piles request ->
              let placed = fmap (\(k, j) -> (mod k 2, j)) (Set.toAscList picked)
                  others = filter ((/= i) . snd) placed
                  kept = if Foldable.elem (g, i) placed then others else others <> [(g, i)]
               in MkPicking $
                    Set.fromList
                      ( do
                          (n, (p, j)) <- zip [0 ..] kept
                          pure (n * 2 + p, j)
                      )
          | Set.member (g, i) picked -> MkPicking $ Set.delete (g, i) picked
          | Just True <- exclusive <$> (picker naming request >>= \chooser -> Maybe.listToMaybe (List.genericDrop g (groups chooser))) -> MkPicking . Set.insert (g, i) $ Set.filter ((/= g) . fst) picked
          | otherwise -> MkPicking $ Set.insert (g, i) picked
        -- What is not placed follows what is, in the order offered: an ordering's
        -- items last, a pile's cards on top below those placed there.
        MkSubmit
          | Just passes <- repeating -> maybe (MkPicking picked) (\(which, _, times) -> MkReplied (R.Array [R.Number (toInteger which), R.Number (toInteger times)])) (proposed passes picked)
          | Just (_, items) <- ordering naming request ->
              let placed = fmap snd (Set.toAscList picked)
               in MkReplied . R.Array . fmap (R.Number . toInteger) $ placed <> filter (\x -> Foldable.notElem x placed) [0 .. Natural.length items - 1]
          | Just (_, from) <- piles request ->
              let placed = Set.toAscList picked
                  rest = filter (\j -> Foldable.notElem j (fmap snd placed)) [0 .. Natural.length from - 1]
                  pile js = R.Array (fmap (List.genericIndex from) js)
               in MkReplied $
                    R.Array
                      [ pile
                          (fmap snd (filter (\(k, _) -> odd k) placed)),
                        pile
                          ( ( do
                                (k, j) <- placed
                                Monad.guard (even k)
                                pure j
                            )
                              <> rest
                          )
                      ]
        MkSubmit -> case picker naming request of
          Just chooser ->
            let chosen = do
                  (g, group) <- zip [0 ..] (groups chooser)
                  pure
                    ( do
                        (i, (reply, _)) <- zip [0 ..] (options group)
                        Monad.guard (Set.member (g, i) picked)
                        pure reply
                    )
                wrong = fmap (Bifunctor.second Natural.length) (filter (\(group, picks) -> Natural.length picks < least group || Natural.length picks > most group) (zip (groups chooser) chosen))
             in case wrong of
                  -- The heading states the question; a lone group's refusal says
                  -- only what is wrong with the picks.
                  (group, count) : _
                    | [_] <- groups chooser -> MkRefused (Text.pack (misPicked group count))
                    | otherwise -> MkRefused $ title group <> Text.pack (": pick " <> bounds group <> ".")
                  [] -> either MkRefused MkReplied $ finish chooser chosen
          Nothing -> MkPicking picked
        MkTyped
          | Just (_, pass, _) <- repeating >>= \passes -> proposed passes picked -> within (\n -> 1 <= n && n <= limit pass) (limit pass)
          | Just asked <- review -> within (\n -> Map.member n (stops asked)) (maybe 0 fst (Map.lookupMax (stops asked)))
          | Question.kind (Request.question request) == Text.pack "ChooseCardName" ->
              if Text.null (Text.strip typed) then MkRefused (Text.pack "Type the name of a card.") else MkReplied . R.Text $ Text.strip typed
          | Question.kind (Request.question request) == Text.pack "NameToken" ->
              let letters = lettersOf request
               in maybe
                    (MkRefused (maybe (Text.pack ("Type a name of 1 to " <> show MadeUpName.longest <> " characters.")) (\n -> Text.pack ("Type a name of 1 to " <> show n <> " letters, and nothing else.")) letters))
                    (MkReplied . R.Text . CardName.unwrap)
                    (MadeUpName.accepted letters (CardName.MkCardName typed))
        MkTyped -> either (MkRefused . (Text.pack "That reply does not read: " <>)) MkReplied $ Common.parse typed >>= Codec.Reply.fromValue
        MkReady -> MkPicking picked
        -- The page leaves the game before the step (Parun.Browser.Hotseat).
        MkAway _ -> MkPicking picked
        MkClear -> MkPicking Set.empty
        MkRead _ -> MkPicking picked
        MkClose -> MkPicking picked
        MkSwitch _ -> MkPicking picked
        MkPrintedTexts -> MkPicking picked
        MkFocus _ -> MkPicking picked
        MkPeek _ -> MkPicking picked
        MkUnpeek -> MkPicking picked
        MkLevel _ -> MkPicking picked
        -- The page keeps them, as it does the level (Parun.Browser.Hotseat).
        MkYielding _ kept -> maybe (MkPicking picked) MkReplied (yielded kept request)
        MkConcede
          | leavable request -> MkConceded
          | otherwise -> MkRefused (Text.pack "Concede once the game has begun.")
        -- The seat keeps what is typed (query).
        MkFilter -> MkPicking picked
        MkSkip _ -> maybe (MkRefused $ Text.pack "There is no pass to make.") (MkReplied . R.Number) $ passIndex request
        MkAuto -> maybe (MkRefused $ Text.pack "Auto can't pay the rest of this cost. Choose a source.") MkReplied $ auto request

-- | What is wrong with a group's count of picks, outside its bounds: too
-- few ("Pick 1 first.", "Pick at least 2 first.") or too many ("Pick only
-- 1.", "Pick at most 2.").
misPicked :: Group -> Natural.Type.Natural -> String
misPicked group count
  | count < least group = "Pick " <> (if least group == most group then "" else "at least ") <> show (least group) <> " first."
  | otherwise = "Pick " <> (if least group == most group then "only " else "at most ") <> show (most group) <> "."

bounds :: Group -> String
bounds group
  | least group == most group = show (least group)
  | otherwise = "from " <> show (least group) <> " to " <> show (most group)

-- | The groups a question is answered by picking among, for the questions that
-- are: cards to put on the bottom or discard, attackers, blocks, targets, a
-- division, piles, bands, counters, a set from an offer's "among" that picks
-- no option twice, an amount per item of an offer's "amounts", mana to spend,
-- combat damage divided, and the like.
picker :: Naming.Naming -> Request.Request -> Maybe Picker
picker naming request =
  let question = Request.question request
      offer = Question.offer question
      damage = do
        source <- Protocol.field "source" offer
        lethal <- Protocol.field "lethal" offer >>= Protocol.arrayOf >>= traverse Protocol.entryOf
        total <- Protocol.field "total" offer >>= Protocol.naturalOf
        pure (source, lethal, total)
   in do
        shown <- Request.view request
        let named :: [R.Reply] -> [(R.Reply, Text.Text)]
            named = fmap (\option -> (option, Offer.listedName naming shown option))
            every items = (0, Natural.length items)
            -- Cards to pick from, in a stated order (arranged).
            cards heading' labelled least' most' = let (sorted, note) = arranged shown labelled in MkGroup heading' sorted least' most' False note
        case Text.unpack (Question.kind question) of
          kind | Foldable.elem kind ["Bottom", "ChooseDiscard"] -> do
            from <- Protocol.field "from" offer >>= Protocol.arrayOf
            wanted <- min (Natural.length from) <$> (Protocol.field "count" offer >>= Protocol.naturalOf)
            let purpose = if kind == "Bottom" then " to put on the bottom of your library" else " to discard"
            pure $ MkPicker [cards (Text.pack "Choose " <> Wording.count wanted "card" <> Text.pack purpose) (named from) wanted wanted] (Right . R.Array . Foldable.concat) (const (Text.pack "Done"))
          "DeclareAttackers" -> do
            attackers <- Protocol.field "attackers" offer >>= Protocol.arrayOf
            pure $ MkPicker [uncurry (MkGroup (Text.pack "Choose attackers") (named attackers)) (every attackers) False Nothing] (Right . R.Array . Foldable.concat) (\n -> Text.pack (if n == 0 then "No attack" else "Attack with " <> show n))
          "DeclareBlockers" -> do
            blockers <- blockOffer offer
            pure $
              MkPicker
                (fmap (\(blocker, blockable) -> uncurry (MkGroup (Offer.listedName naming shown blocker <> Text.pack " blocks") (named blockable)) (every blockable) False Nothing) blockers)
                ( \chosen ->
                    Right $
                      R.Array
                        ( do
                            ((blocker, _), blocked) <- zip blockers chosen
                            Monad.guard (not (Foldable.null blocked))
                            pure (R.Array [blocker, R.Array blocked])
                        )
                )
                (\n -> Text.pack (if n == 0 then "No blocks" else "Block"))
          "ChooseTargets" -> do
            (source, slots) <- Offer.slotsOf question
            -- CR 603.5: a slot only a "may" reads is acted on, or not, later.
            let optional = Maybe.fromMaybe [] (Protocol.field "optional" offer >>= Protocol.arrayOf)
            pure $
              MkPicker
                ( do
                    (slot, wanted, offered) <- slots
                    pure
                      ( let legal = Offer.bySeat shown offered
                            n = min wanted (Natural.length legal)
                         in MkGroup (Text.pack "Choose " <> Wording.count n "target" <> Text.pack " for " <> Offer.objectName shown source <> foldMap (\t -> Text.pack " (" <> Wording.spaced t <> Text.pack ")") (Monad.mfilter (/= Text.pack "target") (Offer.textOf slot)) <> (if Foldable.elem slot optional then Text.pack ", whether to do it chosen as it resolves" else Text.empty)) (fmap (\option -> (option, asSeat naming shown (Offer.recipientPlayer option) (Offer.targetName naming shown offer option))) legal) n n False Nothing
                      )
                )
                ( \chosen ->
                    Right $
                      R.Array
                        ( do
                            ((slot, _, _), picks) <- zip slots chosen
                            pure (R.Array [slot, R.Array picks])
                        )
                )
                (const (Text.pack "Done"))
          "Search" -> do
            from <- Protocol.field "from" offer >>= Protocol.arrayOf
            names <- Protocol.field "names" offer >>= Protocol.arrayOf >>= traverse Offer.textOf
            wanted <- min (Natural.length from) <$> (Protocol.field "count" offer >>= Protocol.naturalOf)
            pure $ MkPicker [cards (Text.pack "Choose up to " <> Wording.count wanted "card" <> Text.pack " to find") (zip from names) 0 wanted] (Right . R.Array . Foldable.concat) (\n -> Text.pack (if n == 0 then "Find nothing" else "Find"))
          -- CR 601.2d: an amount of at least one per target, adding up to the
          -- total, or to no more than the most, or using exactly the parts
          -- given.
          "ChooseDivision" -> do
            targets <- Protocol.field "targets" offer >>= Protocol.arrayOf
            let parts = Protocol.field "parts" offer >>= Protocol.arrayOf >>= traverse Protocol.naturalOf
                most' = Protocol.field "most" offer >>= Protocol.naturalOf
                fits given = maybe (given ==) (const (given <=)) most'
            total <- Foldable.asum [fmap Foldable.sum parts, most', Protocol.field "total" offer >>= Protocol.naturalOf]
            let self = foldMap (Offer.objectName shown) (Protocol.field "source" offer)
            pure $
              MkPicker
                (fmap (\target -> MkGroup (asSeat naming shown (Offer.recipientPlayer target) (Offer.recipientName naming shown target)) (fmap (\n -> (R.Number (toInteger n), Text.pack (show n))) [1 .. total]) 1 1 True Nothing) targets)
                ( \chosen ->
                    let given = do
                          [R.Number n] <- chosen
                          pure n
                     in if fits (Foldable.sum given) (toInteger total) && Foldable.all (\ps -> List.sort given == List.sort (fmap toInteger ps)) parts
                          then Right (R.Array (fmap (\(target, n) -> R.Array [target, R.Number n]) (zip targets given)))
                          else Left (Text.pack (if Maybe.isJust most' then "Divide at most " else "Divide ") <> self <> Text.pack ("'s " <> show total <> (if Maybe.isJust most' then "" else " so it adds up") <> maybe "" (\ps -> ", using exactly " <> unwords (fmap show ps)) parts <> "."))
                )
                (const (Text.pack "Divide"))
          -- Reverse the Sands: for each player, the player whose life total they take.
          "ChooseRedistribution" -> do
            totals <- Protocol.field "totals" offer >>= Protocol.arrayOf >>= traverse (\total -> case total of R.Array [p, R.Number life] -> Just (p, life); _ -> Nothing)
            let players = fmap fst totals
            pure $
              MkPicker
                (fmap (\p -> MkGroup (if Foldable.any (\pid -> Offer.playerOf p == Just pid) (PlayerView.viewer shown) then Text.pack "You take the life total of" else Offer.playerName naming p <> Text.pack " takes the life total of") (fmap (\(giver, life) -> (giver, asSeat naming shown (Offer.playerOf giver) (Offer.playerName naming giver) <> Text.pack (" (" <> show life <> ")"))) totals) 1 1 True Nothing) players)
                ( \chosen ->
                    let givers = Foldable.concat chosen
                     in if Foldable.length givers == Foldable.length players && Foldable.all (\x -> Foldable.elem x givers) players
                          then
                            Right
                              ( R.Array
                                  (fmap (\(p, giver) -> R.Array [p, giver]) (filter (\(p, giver) -> giver /= p) (zip players givers)))
                              )
                          else Left (Text.pack "Give each life total to exactly one player.")
                )
                (const (Text.pack "Redistribute"))
          -- CR 612.2: the word to change, and the word it becomes.
          "ChooseWordSwap" -> do
            (from, to) <- Offer.wordSwap offer
            pure $
              MkPicker
                [MkGroup (Text.pack "Change the word") from 1 1 True Nothing, MkGroup (Text.pack "to") to 1 1 True Nothing]
                ( \chosen -> case chosen of
                    [[a], [b]]
                      | Offer.swapAllowed offer a b -> Right (R.Array [a, b])
                      | a == b -> Left (Text.pack "Choose two different words.")
                    _ -> Left (Text.pack "Choose two words of the same kind, the new one allowed.")
                )
                (const (Text.pack "Change"))
          -- CR 700.3: each creature into one of the piles, any of them empty.
          "DividePiles" -> do
            from <- Protocol.field "from" offer >>= Protocol.arrayOf
            count <- Protocol.field "count" offer >>= Protocol.naturalOf
            pure $
              MkPicker
                (fmap (\creature -> MkGroup (Offer.listedName naming shown creature) (fmap (\k -> (R.Number (toInteger k), Text.pack ("Pile " <> show k))) [1 .. count]) 1 1 True Nothing) from)
                ( \chosen ->
                    Right
                      ( R.Array
                          ( do
                              k <- [1 .. count]
                              pure
                                ( R.Array
                                    ( do
                                        (creature, [R.Number k']) <- zip from chosen
                                        Monad.guard (k' == toInteger k)
                                        pure creature
                                    )
                                )
                          )
                      )
                )
                (const (Text.pack "Done"))
          -- CR 702.22c: each attacker into one band at most, no band of one.
          "DeclareBands" -> do
            among <- Protocol.field "among" offer >>= Protocol.arrayOf
            let bands = fmap (\k -> (R.Number k, Text.pack ("Band " <> show k))) [1 .. toInteger (div (Foldable.length among) 2)]
            pure $
              MkPicker
                (fmap (\attacker -> MkGroup (Offer.listedName naming shown attacker) bands 0 1 True Nothing) among)
                ( \chosen ->
                    let membersOf band = do
                          (attacker, picks) <- zip among chosen
                          Monad.guard (picks == [band])
                          pure attacker
                        declared = filter (not . Foldable.null) (fmap (membersOf . fst) bands)
                     in if Foldable.any ((== 1) . Foldable.length) declared then Left (Text.pack "Put at least 2 creatures in each band.") else Right (R.Array (fmap R.Array declared))
                )
                (const (Text.pack "Done"))
          -- CR 701.56a: a counter put on or removed, for each object chosen.
          "ChooseTimeTravel" -> do
            among <- Protocol.field "among" offer >>= Protocol.arrayOf
            pure $
              MkPicker
                (fmap (\object -> MkGroup (Offer.listedName naming shown object) (fmap (\way -> (R.Text (Text.pack way), Text.pack way)) ["Add", "Remove"]) 0 1 True Nothing) among)
                ( \chosen ->
                    Right $
                      R.Array
                        ( do
                            (object, [way]) <- zip among chosen
                            pure (R.Array [object, way])
                        )
                )
                (const (Text.pack "Done"))
          kind
            | Just among <- Protocol.field "among" offer >>= Protocol.arrayOf,
              Protocol.field "repeats" offer /= Just (R.Boolean True) -> do
                let least' = Maybe.fromMaybe 0 $ Protocol.field "least" offer >>= Protocol.naturalOf
                    most' = Maybe.fromMaybe (Natural.length among) $ Protocol.field "most" offer >>= Protocol.naturalOf
                    -- An option the offer names under "names" (a mode's text, a card
                    -- outside the game) by that name.
                    -- CR 706.2b: a die to reroll by what it shows.
                    names
                      | kind == "RerollDice" = foldMap (fmap (Just . (Text.pack "The die showing " <>) . Offer.landedName)) (Protocol.field "results" offer >>= Protocol.arrayOf) <> repeat Nothing
                      | otherwise = foldMap (fmap Offer.textOf) (Protocol.field "names" offer >>= Protocol.arrayOf) <> repeat Nothing
                    -- CR 701.34a: the permanents, then the players by their bare ids.
                    sent picks
                      | kind == "ChooseProliferate" = R.Array [R.Array (filter (Maybe.isJust . Offer.objectOf) picks), R.Array (do R.Array [_, player] <- picks; pure player)]
                      | otherwise = R.Array picks
                pure $ MkPicker [cards (Maybe.fromMaybe (capitalized (Question.kind question)) (headingOf naming shown request)) (fmap (\(option, name) -> (option, Maybe.fromMaybe (Offer.optionName naming shown option) name)) (zip among names)) least' most'] (Right . sent . Foldable.concat) (const (Text.pack "Done"))
          -- An amount per item the offer lists, each within its range and in all
          -- within the offer's bounds (Protocol.amountsFit).
          _
            | Just caps <- Protocol.field "amounts" offer -> do
                let leaves = Protocol.amountLeaves caps
                    entries = foldMap (fmap Just) (Protocol.field "entries" offer >>= Protocol.arrayOf) <> repeat Nothing
                    stepName key = case key of
                      Left i -> maybe (Text.pack ("Item " <> show (i + 1))) (Offer.optionName naming shown) (Monad.join (Maybe.listToMaybe (List.genericDrop i entries)))
                      Right k -> Offer.amountKeyName naming shown k
                pure $
                  MkPicker
                    (fmap (\(path, cap) -> MkGroup (maybe Text.empty stepName (Maybe.listToMaybe (reverse path))) (fmap (\n -> (R.Number (toInteger n), Text.pack (show n))) [0 .. cap]) 0 1 True Nothing) leaves)
                    ( \chosen ->
                        let typed :: [Natural.Type.Natural]
                            typed = do
                              picks <- chosen
                              pure
                                ( maybe
                                    0
                                    Integer.toNaturalSaturating
                                    ( Maybe.listToMaybe
                                        ( do
                                            R.Number n <- picks
                                            pure n
                                        )
                                    )
                                )
                         in if Protocol.amountsFit offer typed then Right (Offer.fillAmounts caps typed) else Left (Text.pack "Choose amounts" <> totalBounds offer <> Text.pack ".")
                    )
                    (const (Text.pack "Done"))
          "ChooseManaToSpend" -> do
            units <- Protocol.arrayOf offer
            shownUnits <- traverse (Offer.decoded Codec.ManaUnit.codec) units
            pure $ MkPicker [MkGroup (Text.pack "Choose the mana to spend") (zip units $ fmap Offer.unitName shownUnits) 1 1 True Nothing] (Right . Maybe.fromMaybe R.Null . Maybe.listToMaybe . Foldable.concat) (const (Text.pack "Spend"))
          "AssignCombatDamage" -> do
            (source, lethal, total) <- damage
            let amounts = fmap (\n -> (R.Number $ toInteger n, Text.pack $ show n)) [0 .. total]
            pure $
              MkPicker
                (fmap (\(recipient, threshold) -> MkGroup (asSeat naming shown (Offer.recipientPlayer recipient) (Offer.recipientName naming shown recipient) <> (if threshold > 0 then Text.pack (" (lethal " <> show threshold <> ")") else Text.empty)) amounts 1 1 True Nothing) lethal)
                ( \chosen ->
                    let given = do
                          [R.Number n] <- chosen
                          pure n
                     in if Foldable.sum given == toInteger total
                          then
                            Right $
                              R.Array
                                ( do
                                    ((recipient, _), n) <- zip lethal given
                                    Monad.guard (n > 0)
                                    pure (R.Array [recipient, R.Number n])
                                )
                          else Left . Text.pack $ "Divide " <> Text.unpack (Offer.objectName shown source) <> "'s damage so it adds up to " <> show total <> "."
                )
                (const (Text.pack "Assign"))
          _ -> Nothing

-- | What an amount-per-item offer's amounts must add up to.
totalBounds :: R.Reply -> Text.Text
totalBounds offer = Text.pack . (<> (if Protocol.field "orNone" offer == Just (R.Boolean True) then ", or none" else "")) $ case (Protocol.field "least" offer >>= Protocol.naturalOf, Protocol.field "most" offer >>= Protocol.naturalOf) of
  (Just l, Just m) | l == m -> " adding up to exactly " <> show m
  (Just l, Just m) -> " adding up to from " <> show l <> " to " <> show m
  (Just l, Nothing) -> " adding up to at least " <> show l
  (Nothing, Just m) -> " adding up to at most " <> show m
  (Nothing, Nothing) -> ""

-- | Whether a question is answered with an amount per row.
amounted :: Request.Request -> Bool
amounted request =
  let question = Request.question request
   in Foldable.elem (Text.unpack (Question.kind question)) ["AssignCombatDamage", "ChooseDivision"] || Maybe.isJust (Protocol.field "amounts" (Question.offer question))

-- | What a question orders, first to last, answered as a permutation of its
-- items' indices (Parun.Engine.Game.permute): triggered abilities put on the
-- stack at once (CR 603.3b), and any offer listing an "order".
ordering :: Naming.Naming -> Request.Request -> Maybe (Text.Text, [(Maybe ObjectId.ObjectId, Text.Text)])
ordering naming request =
  let question = Request.question request
      offer = Question.offer question
   in do
        shown <- Request.view request
        case Text.unpack (Question.kind question) of
          "OrderTriggers" -> (,) (Text.pack "Order your triggered abilities, first to last. The last resolves first.") . fmap (\trigger -> (Offer.entryObject trigger, Offer.triggerName shown trigger)) <$> Protocol.arrayOf offer
          -- CR 404.3: the cards going to the graveyard together, from the new top down.
          "ArrangeGraveyardCards" -> (,) (Text.pack "Order these cards in your graveyard from the top down.") . fmap (\card -> (Offer.objectOf card, Offer.listedName naming shown card)) <$> (Protocol.field "from" offer >>= Protocol.arrayOf)
          _ -> do
            items <- Protocol.field "order" offer >>= Protocol.arrayOf
            let self = foldMap (Offer.objectName shown) (Protocol.field "source" offer)
                -- CR 601.2h: a cost's components as Oracle text prints each,
                -- a combat toll's (CR 508.1j) naming the permanent each is for.
                taxed item payee = Offer.componentName (Offer.objectName shown payee) item <> Text.pack " (" <> Offer.objectName shown payee <> Text.pack ")"
                named = case Protocol.field "paidFor" offer >>= Protocol.arrayOf of
                  Just payees -> zipWith taxed items payees
                  Nothing -> fmap (if Question.kind question == Text.pack "OrderCostComponents" then Offer.componentName self else Offer.optionName naming shown) items
            pure (capitalized (Question.kind question) <> foldMap (\source -> Text.pack " for " <> Offer.objectName shown source) (Protocol.field "source" offer) <> Text.pack ", first to last: " <> Offer.orderNote (Question.kind question) offer <> Text.pack ".", zip (fmap Offer.objectNamed items) named)

-- | A scry, surveil or fateseal: its heading, the other pile's name, and the
-- cards, each placed on top or in the other pile in the order chosen, sent
-- as (other, top) (CR 701.22a, 701.25a, 701.29a).
piles :: Request.Request -> Maybe ((Text.Text, Text.Text), [R.Reply])
piles request =
  let question = Request.question request
   in do
        (what, other, whither) <- case Text.unpack (Question.kind question) of
          "ChooseScry" -> Just ("Scry", "Bottom", "on the top or the bottom of your library")
          "ChooseSurveil" -> Just ("Surveil", "Graveyard", "on top of your library or into your graveyard")
          "ChooseFateseal" -> Just ("Fateseal", "Bottom", "on the top or the bottom of the library")
          _ -> Nothing
        from <- Protocol.field "from" (Question.offer question) >>= Protocol.arrayOf
        pure ((Text.pack (what <> " " <> show (Foldable.length from) <> ": put each card " <> whither <> "."), Text.pack other), from)

-- | A kind's words, the first capitalized: ArrangeLibraryCards as "Arrange library cards".
capitalized :: Text.Text -> Text.Text
capitalized kind = case Text.uncons (Wording.spaced kind) of
  Just (c, rest) -> Text.cons (Char.toUpper c) rest
  Nothing -> Text.empty

-- | Whether the request has no form of its own, and is answered by a reply
-- typed as JSON.
answersTyped :: Naming.Naming -> Request.Request -> Bool
answersTyped naming request = fmap Html.toText (form naming request Map.empty Set.empty Nothing Text.empty) == fmap Html.toText (typedReply request)

-- | The offer shown as it is sent, and a field for a reply typed as JSON.
typedReply :: Request.Request -> [Html.Html Event]
typedReply request =
  let question = Request.question request
   in [ Html.element (Text.pack "h2") [] [Html.text (Wording.spaced (Question.kind question) <> Text.pack ":")],
        Html.element (Text.pack "pre") [] [Html.text . Common.render $ Codec.Reply.toValue (Question.offer question)],
        Html.element (Text.pack "input") [Attribute.MkProperty (Text.pack "placeholder") (Text.pack "Reply as JSON"), Attribute.MkProperty (Text.pack "data-clear") Text.empty, Attribute.MkOn (Text.pack "change") MkTyped] []
      ]

form :: Naming.Naming -> Request.Request -> Map.Map ObjectId.ObjectId [Text.Text] -> Set.Set (Natural.Type.Natural, Natural.Type.Natural) -> Maybe Natural.Type.Natural -> Text.Text -> [Html.Html Event]
form naming request texts picked focused typed =
  let question = Request.question request
      offer = Question.offer question
      -- CR 734.1: takes back the spell or ability being announced.
      cancel withdrawal = button (MkAnswer withdrawal) (Text.pack "Cancel")
      -- CR 701.23a / 701.20e: options that are cards in a library, or seen
      -- there only, as tiles cued as the table would cue them, so each the
      -- seat has seen can be read.
      unseen options' = do
        Just shown <- [Request.view request]
        Just among <- [amongCards shown options']
        Monad.guard (Foldable.all (maybe True ((== Zone.Library) . fst) . Wording.located shown) among)
        Monad.guard (Foldable.any (Maybe.isJust . Wording.recalled shown) among)
        pure (looking naming shown among (Board.object (cues naming request picked focused)))
      -- An option standing for an object, if any, with the way to read it.
      offering object option = Maybe.fromMaybe option $ do
        shown <- Request.view request
        o <- object >>= readable shown
        pure (withReader shown o option)
      -- A heading about an object, if any, with the button reading it.
      about object asked = Maybe.fromMaybe asked $ do
        shown <- Request.view request
        o <- object >>= readable shown
        pure (Element.el "div" ["heading-row"] [] [asked, readButton shown o])
      -- What a picked option starts with, drawn only: aria-pressed, or a
      -- shared row's count, says it.
      tick on = do
        Monad.guard on
        [Element.el "span" [] [Element.attr "aria-hidden" (Text.pack "true")] [Element.string "\x2713 "]]
      toggle attrs g i label =
        let on = Set.member (g, i) picked
         in pressable
              []
              attrs
              (pressedIf on)
              (MkToggle g i)
              (tick on <> Mana.rich label)
      -- Options the seat can't tell apart share a row: their label and a
      -- stepper, whose plus picks the first unpicked while the group has
      -- room and whose minus drops the last picked, so every count from none
      -- to the most is reachable. The first option takes the id given, if
      -- any: a lone option's button, a shared row's plus. Each option comes
      -- with its reply, and a shared row reads its first.
      toggles marked g room labelled =
        Foldable.concat
          ( do
              (k, (alike, label, _)) <- zip [0 :: Int ..] (collapsed (const True) labelled)
              pure
                ( let indices = fmap fst alike
                      first = Maybe.listToMaybe alike >>= Offer.objectNamed . snd
                      attrs = do
                        Monad.guard (k == 0)
                        Just mark <- [marked]
                        pure (Element.attr "id" mark)
                   in fmap (offering first) $ case indices of
                        [] -> []
                        [i] -> [toggle attrs g i label]
                        _ ->
                          let chosen = filter (\i -> Set.member (g, i) picked) indices
                              full = Natural.length (filter ((== g) . fst) (Set.toList picked)) >= room
                              named = label <> many (Foldable.length indices)
                              spokenName = foldMap Html.spoken (Mana.rich named)
                           in [ Element.el
                                  "div"
                                  ["amount-row", "shared"]
                                  [Element.attr "role" (Text.pack "group"), Element.attr "aria-label" spokenName]
                                  [ Element.el "span" ["amount-label"] [] (tick (not (Foldable.null chosen)) <> Mana.rich named),
                                    stepper
                                      g
                                      spokenName
                                      attrs
                                      [Element.string (show (Foldable.length chosen))]
                                      (snd <$> List.unsnoc chosen)
                                      (if full then Nothing else Foldable.find (\i -> Foldable.notElem i chosen) indices)
                                  ]
                              ]
                )
          )
      -- A long group as a combo box (combo): its buttons holding a pick always
      -- shown, the rest only where they match what is typed.
      comboToggles g room labelled =
        let entries = collapsed (const True) labelled
            (on, off) = List.partition (\(alike, _, _) -> Foldable.any (\(i, _) -> Set.member (g, i) picked) alike) entries
            matching = matches typed (fmap (\(alike, label, _) -> (alike, label)) off)
            shown = take comboPast matching
            spread es = do
              (alike, label) <- es
              one <- alike
              pure (one, label)
         in comboFilter typed (Foldable.length entries) (not (Foldable.null shown))
              : Element.el "div" ["actions"] [Element.attr "id" (Text.pack "combo-options")] (toggles Nothing g room (spread (fmap (\(alike, label, _) -> (alike, label)) on)) <> toggles (Just comboFirst) g room (spread shown))
              : comboNudges (Foldable.length matching) (Foldable.length shown)
      attacking = Text.pack "Attacking\x2026"
      fits (g, group) = let n = Natural.length (filter ((== g) . fst) (Set.toList picked)) in least group <= n && n <= most group
      makes yields = if Foldable.null yields then Text.empty else Text.pack " (makes " <> Text.intercalate (Text.pack " or ") (fmap (foldMap (\m -> Text.pack "{" <> Wording.manaType m <> Text.pack "}")) yields) <> Text.pack ")"
      heading t = Html.element (Text.pack "h2") [] (Mana.rich $ Text.pack t)
      -- A heading scrolled into view as it arrives (page.js's data-reveal):
      -- on a phone the sheet may stand scrolled to the last question's buttons.
      revealed t = Element.keyed "div" [] [] [(t, Html.element (Text.pack "h2") [Element.attr "data-reveal" Text.empty] (Mana.rich t))]
      -- The steps of a pass, numbered.
      stepList = Element.el "ol" ["pass-steps"] [] . fmap (Element.el "li" [] [] . Mana.rich)
      -- A number from 1 to `greatest`, group 1's pick, stepped or, past a
      -- segmented bar's length, typed.
      numbered label spoken n greatest previous next =
        Element.el "div" ["amount-row"] [Element.attr "role" (Text.pack "group"), Element.attr "aria-label" (Text.pack label)] [Element.el "span" ["amount-label"] [] [Element.string label], stepper 1 spoken [] [Element.string (show n)] previous next]
          : (Monad.guard (greatest > Int.toNaturalSaturating segmentedPast) *> [numberInput])
   in case Text.unpack (Question.kind question) of
        "PlayOrDraw" ->
          heading "Play first or draw?" : do
            option@(R.Text word) <- Foldable.fold (Protocol.arrayOf offer)
            pure (button (MkAnswer option) (Offer.tagName word))
        -- CR 103.1: among three or more seats, the seat to take the first turn.
        "ChooseStarter" -> heading "Who takes the first turn?" : fmap (\option -> button (MkAnswer option) (if option == R.Text (Text.pack (show (PlayerId.unwrap (Question.seat question)))) then Text.pack "You" else Offer.playerName naming option)) (Foldable.fold (Protocol.arrayOf offer))
        "DeclareMulligan" ->
          heading ("Keep this hand, or mulligan?" <> foldMap (\n -> " A mulligan puts " <> Text.unpack (Wording.count n "card") <> " on the bottom.") (Protocol.field "bottom" offer >>= Protocol.naturalOf))
            : [Element.el "div" ["passes"] [] [primary (MkAnswer . R.Text $ Text.pack "Keep") (Text.pack "Keep"), button (MkAnswer . R.Text $ Text.pack "Mulligan") (Text.pack "Mulligan")]]
        "ProposeShortcut"
          | Just shown <- Request.view request,
            Just passes <- repeatables naming shown request,
            Just (which, pass, times) <- proposed passes picked ->
              revealed (if bare pass then Text.pack "Propose that everyone passes" <> reaching pass <> Text.pack "?" else Text.pack "Repeat what you just did?")
                : (Monad.guard (Foldable.length passes > 1) *> [Element.el "div" ["actions"] [] (fmap (\(i, one) -> pressable [] [] (pressedIf (i == which)) (MkToggle 0 i) (Mana.rich (called one))) (zip [0 ..] passes))])
                  <> [stepList (taking pass)]
                  <> (Monad.guard (exhausted pass) *> [nudge (onlySo pass)])
                  <> (Monad.guard (not (bare pass)) *> numbered "Times" (Text.pack "times") times (limit pass) (Monad.guard (times > 1) *> Just (times - 1)) (Monad.guard (times < limit pass) *> Just (times + 1)))
                  <> [Element.el "div" ["passes"] [] [primary MkSubmit (Text.pack "Propose"), button (MkAnswer R.Null) (Text.pack "Never mind")]]
        "ReviewShortcut"
          | Just shown <- Request.view request,
            Just review <- reviewing naming shown request ->
              let accept = primary (MkAnswer (R.Number 0)) (Text.pack "Accept")
               in case stopping review picked of
                    Just (lap, places)
                      | Set.member (0, 0) picked ->
                          revealed (Text.pack "Stop it where?")
                            : (Monad.guard (not (onlyPasses review)) *> numbered "Repeat" (Text.pack "repeat") lap (repeats review) (fst <$> Map.lookupLT lap (stops review)) (fst <$> Map.lookupGT lap (stops review)))
                              <> [ Element.el "div" ["actions"] [] (fmap (\(reply, label) -> button (MkAnswer reply) (Offer.capitalised label)) places),
                                   Element.el "div" ["passes"] [] [button (MkToggle 0 0) (Text.pack "Back")]
                                 ]
                    found ->
                      revealed (proposal review)
                        : stepList (along review)
                        : [Element.el "div" ["passes"] [] (accept : (Monad.guard (Maybe.isJust found) *> [button (MkToggle 0 0) (Text.pack "Stop it\x2026")]))]
        "ChooseManaToSpend"
          | Just units <- Protocol.arrayOf offer,
            Just shownUnits <- traverse (Offer.decoded Codec.ManaUnit.codec) units ->
              heading "Choose the mana to spend." : fmap (\(unit, shown) -> button (MkAnswer unit) (Offer.unitName shown)) (zip units shownUnits)
        "ChooseAction"
          | Just shown <- Request.view request,
            Just options' <- Protocol.arrayOf offer ->
              let (passes, proposing, rest) = parted shown options'
                  settled = Foldable.null (PlayerView.stack shown)
                  yours = Stops.ownTurn request shown
                  -- Hidden where the seat may pass: the board, its rings and Pass say it.
                  prompt
                    -- CR 733.2c.
                    | Foldable.null passes = heading "You stopped the shortcut, so do something other than pass."
                    | not settled = unsaid "Respond, or pass to let the top of the stack resolve."
                    -- CR 509: a stop here shows the blocks (Stops.blocksShown).
                    | PlayerView.phase shown == Phase.Combat CombatStep.DeclareBlockers, not (Map.null (PlayerView.blockers shown)) = unsaid "Blocks are declared. Respond, or pass to go on to combat damage."
                    | Just p <- Question.for question, yours = unsaid (Text.unpack (Wording.player naming p) <> "'s turn, which you control. Play something for them, or pass to move on.")
                    | yours = unsaid "Your turn. Play something, or pass to move on."
                    | otherwise = unsaid "Their turn. Respond, or pass."
                  unsaid = Element.el "h2" ["sr-only"] [] . List.singleton . Element.string
                  -- CR 106.4 / 500.5: the mana lost if the step ends now.
                  floating = do
                    seat <- PlayerView.seats shown
                    Monad.guard (Just (SeatView.player seat) == PlayerView.viewer shown)
                    Mana.Type.unwrap (SeatView.emptying seat)
                  -- CR 505.2: a main phase has no steps.
                  ending = if Foldable.elem (PlayerView.phase shown) [Phase.PrecombatMain, Phase.PostcombatMain] then "phase" else "step"
                  nudges =
                    Monad.guard (not (Foldable.null floating)) *> [nudging [Element.string "You have ", Mana.pool (Mana.Type.MkMana floating), Element.string (" unspent. It empties when this " <> ending <> " ends.")]]
                  -- What passing gives up, the offer's `lapses`, comes first.
                  -- The board and its ringed cards offer theirs (onTable).
                  (lapsing, kept) = List.partition (lapses . snd) (filter (not . onTable shown . snd) rest)
                  actions = fmap (\(i, option) -> pendingAs (pendingFor option) (actionButton [] naming shown option (MkAnswer $ R.Number i) (actionLabel naming texts shown option))) (lapsing <> kept)
                  -- Pass last, by the menu holding the other ways to (waysToPass).
                  answers
                    | Foldable.null passes = proposalButtons proposing
                    | otherwise =
                        (Monad.guard settled *> [shortcut ["turn"] "E" (MkSkip (MkTurns (if yours then MkThisTurn (PlayerView.turn shown) else MkOwnTurn))) (Text.pack (if yours then "End turn" else "Pass to my turn"))])
                          <> fmap (\(i, option) -> pendingAs (pendingFor option) (primary (MkAnswer $ R.Number i) (Text.pack (if settled then "Pass" else "Let it resolve")))) passes
               in prompt
                    : bandLines shown
                      <> combatPairs naming shown
                      <> nudges
                      <> (Monad.guard (not (Foldable.null actions)) *> [Element.el "div" ["actions"] [] actions])
                      <> (Monad.guard (not (Foldable.null answers)) *> [Element.el "div" ["passes"] [] answers])
        kind
          | Foldable.elem kind ["ChooseManaSource", "ChooseExtraManaSource"],
            Just shown <- Request.view request,
            Just sources <- Protocol.field "sources" offer >>= Protocol.arrayOf >>= traverse Offer.manaSource ->
              -- What the pool leaves owed, beside the whole cost once some is paid
              -- (Offer.owing, which reads the pool the seat bar shows); none for a
              -- cost holding a symbol Offer.owing does not read, a hybrid one say.
              let cost = Protocol.field "cost" offer >>= Offer.decoded Codec.ManaCost.codec
                  owed = do
                    (colored, generic) <- Offer.owing shown offer
                    let symbols =
                          (Monad.guard (generic > 0) *> [ManaSymbol.Generic generic])
                            <> fmap ManaSymbol.OfType colored
                    Monad.guard (not (Foldable.null symbols))
                    pure (ManaCost.MkManaCost symbols)
                  need = foldMap (\left -> Text.pack " (need " <> Wording.manaCost left <> Text.pack ")") (Monad.mfilter ((/= cost) . Just) owed)
               in Html.element (Text.pack "h2") [] (Mana.rich $ foldMap (\whole -> Text.pack "Paying " <> Wording.manaCost whole <> need <> Text.pack ". ") cost <> Text.pack (if kind == "ChooseManaSource" then "Choose a source." else "The cost is covered. Activate another source, or pay now."))
                    : do
                      -- Sources the seat can't tell apart are one button, for the first.
                      (source : _, label, count) <- collapsed (const True) (fmap (\(source, yields) -> (source, Offer.listedName naming shown source <> makes yields)) sources)
                      pure (button (MkAnswer source) (label <> many count))
                      <> [ Element.el "div" ["passes"] [] $
                             (Monad.guard (Maybe.isJust (auto request) && not (oneTap shown offer sources)) *> [primary MkAuto (Text.pack "Pay automatically")])
                               -- CR 734.1: where stopping takes the cast back, it is its Cancel.
                               <> [ if kind /= "ChooseManaSource"
                                      then primary (MkAnswer R.Null) (Text.pack "Pay now")
                                      else maybe (button (MkAnswer R.Null) (Text.pack "Stop paying")) cancel (Question.withdraw question)
                                  ]
                         ]
        _
          | Just shown <- Request.view request,
            Just asked <- headingOf naming shown request,
            Just (draw, cards) <- dredges shown request ->
              Html.element (Text.pack "h2") [] (Mana.rich asked)
                : fmap (\(option, label) -> offering (Protocol.arrayOf option >>= Maybe.listToMaybe >>= Offer.objectOf) (button (MkAnswer option) label)) cards
                  <> [Element.el "div" ["passes"] [] [uncurry (primary . MkAnswer) draw]]
        kind
          | Foldable.elem kind ["ChooseOptional", "ReverseManaAbilities"],
            Just shown <- Request.view request ->
              about
                (Monad.guard (kind == "ChooseOptional") *> Protocol.field "source" offer >>= Offer.objectOf)
                ( heading
                    ( Text.unpack $
                        if kind == "ChooseOptional"
                          then foldMap (Offer.objectName shown) (Protocol.field "source" offer) <> Text.pack ": use its optional effect?"
                          else Text.pack "That action was reversed. Reverse the mana ability of " <> Text.intercalate (Text.pack " and ") (foldMap (fmap (Offer.listedName naming shown)) (Protocol.field "sources" offer >>= Protocol.arrayOf)) <> Text.pack " too?"
                    )
                )
                -- The cards an optional effect asked right after a look is about.
                : ( do
                      Monad.guard (kind == "ChooseOptional")
                      Just (looked, True) <- [latestLook shown]
                      pure (looking naming shown looked (answering (const Nothing)))
                  )
                  <> fmap (\(tag, label) -> button (MkAnswer . R.Text $ Text.pack tag) (Text.pack label)) [("Exercises", "Yes"), ("Declines", "No")]
        kind
          | Just shown <- Request.view request,
            Nothing <- Protocol.field "among" offer,
            Nothing <- Protocol.field "amounts" offer,
            Just least' <- Protocol.field "least" offer >>= Protocol.naturalOf,
            Maybe.isNothing (Protocol.field "options" offer),
            Foldable.notElem kind ["ChooseDistribution", "ChooseExilesTotalling"] ->
              let greatest = Protocol.field "greatest" offer >>= Protocol.naturalOf
                  self = foldMap (Offer.objectName shown) (Protocol.field "source" offer)
                  what
                    | kind == "ChooseX" = Text.pack "Choose " <> Foldable.fold (Protocol.field "variable" offer >>= Offer.textOf) <> Text.pack " for " <> self
                    -- CR 601.2b: how many times the keyword's or printed optional cost is paid.
                    | kind == "ChooseKicker" = Text.pack "How many times do you pay " <> Maybe.fromMaybe (Text.pack "its cost") (Monad.mplus (Protocol.field "keyword" offer >>= Offer.decoded Codec.Keyword.codec >>= Maybe.listToMaybe . Oracle.Keyword.printed self) (fmap optionalCost (Protocol.field "printed" offer >>= Protocol.naturalOf))) <> Text.pack " for " <> self <> Text.pack "?"
                    | kind == "ChooseNumber", Protocol.field "floor" offer == Just (R.Text (Text.pack "FromTop")) = Text.pack "Draw which card, counting down from the top of your library"
                    | kind == "ChooseNumber" = Text.pack "Choose a number" <> (if Text.null self then Text.empty else Text.pack " for " <> self)
                    | otherwise = capitalized (Question.kind question) <> (if Text.null self then Text.empty else Text.pack " for " <> self)
                  -- By its place on the card, which may print several alike (Cleaver Blow).
                  optionalCost index = Text.pack ("optional cost " <> show (index + 1))
                  range = maybe (" (at least " <> show least' <> ")") (\g -> " (" <> show least' <> " to " <> show g <> ")") greatest
                  -- The numbers chosen before, which are not on offer.
                  except = Maybe.mapMaybe Protocol.naturalOf (Foldable.fold (Protocol.field "except" offer >>= Protocol.arrayOf))
                  -- With no greatest, the first few numbers, and any other typed.
                  shownTo = Maybe.fromMaybe (least' + 9) greatest
               in heading (Text.unpack what <> range)
                    : ( if shownTo - least' <= 20
                          then
                            [Element.el "div" ["actions", "numbers"] [] (fmap (\n -> button (MkAnswer . R.Number $ toInteger n) (Text.pack $ show n)) (filter (\n -> Foldable.notElem n except) [least' .. shownTo]))] <> (Monad.guard (Maybe.isNothing greatest) *> [numberInput])
                          else [numberInput]
                      )
                      <> do
                        Just withdrawal <- [Question.withdraw question]
                        pure (Element.el "div" ["passes"] [] [cancel withdrawal])
        _
          | Just (title', items) <- ordering naming request ->
              Html.element (Text.pack "h2") [] (Mana.rich title')
                : unseen (Maybe.fromMaybe [] (Monad.mplus (Protocol.field "order" offer) (Protocol.field "from" offer) >>= Protocol.arrayOf))
                  <> ( do
                         (i, (object, label)) <- zip [0 ..] items
                         pure
                           ( let place = Foldable.find ((== i) . snd) (Set.toList picked)
                              in offering object (pressable [] [] (pressedIf (Maybe.isJust place)) (MkToggle 0 i) (Mana.rich (foldMap (\(k, _) -> Text.pack (show (k + 1) <> ". ")) place <> label)))
                           )
                     )
                  <> [ Element.el "div" ["passes"] [] $
                         primary MkSubmit (Text.pack (if Set.null picked then "Keep this order" else "Done")) : (Monad.guard (not (Set.null picked)) *> [button MkClear (Text.pack "Start over")])
                     ]
        _
          | Just ((title', other), from) <- piles request,
            Just shown <- Request.view request ->
              let placed = fmap (\(k, j) -> (mod k 2, j)) (Set.toAscList picked)
                  -- The card's place in its pile, counted from 1 in the order chosen.
                  at j =
                    lookup
                      j
                      ( do
                          p <- [0, 1]
                          (n, j') <-
                            zip
                              [1 :: Int ..]
                              (fmap snd (filter (\(p', _) -> p' == p) placed))
                          pure (j', (p, n))
                      )
                  choice j p label =
                    let on = fmap fst (at j) == Just p
                     in pressable
                          (Monad.guard on *> ["on"])
                          []
                          (pressedIf on)
                          (MkToggle p j)
                          [Element.text (label <> (if on then foldMap (\(_, n) -> Text.pack (" " <> show n)) (at j) else Text.empty))]
                  row j card =
                    let name = Offer.listedName naming shown card
                     in Element.el
                          "div"
                          ["amount-row"]
                          [Element.attr "role" (Text.pack "group"), Element.attr "aria-label" name]
                          [Element.el "span" ["amount-label"] [] (Mana.rich name), Element.el "div" ["segmented"] [] [choice j 0 (Text.pack "Top"), choice j 1 other]]
                  order = Text.pack "Each pile takes the cards in the order you choose them: the first on top is the top card" <> (if other == Text.pack "Bottom" then Text.pack ", the last on the bottom the bottom card" else Text.empty) <> Text.pack ". Any you leave stay on top, below those."
               in Html.element (Text.pack "h2") [] [Html.text title']
                    : unseen from
                      <> ( do
                             Monad.guard (Foldable.length from > 1)
                             [nudge order]
                         )
                      <> zipWith row [0 ..] from
                      <> [ Element.el "div" ["passes"] [] $
                             primary MkSubmit (Text.pack (if Set.null picked then "Keep all on top" else "Done")) : (Monad.guard (not (Set.null picked)) *> [button MkClear (Text.pack "Start over")])
                         ]
        "ChooseCardName" -> [heading "Name a card.", Html.element (Text.pack "input") [Attribute.MkProperty (Text.pack "placeholder") (Text.pack "A card's name"), Attribute.MkProperty (Text.pack "data-clear") Text.empty, Attribute.MkOn (Text.pack "change") MkTyped] []]
        -- A name made up for a token, or its own type at a tap.
        "NameToken" ->
          foldMap (pure . Html.element (Text.pack "h2") [] . Mana.rich) (Request.view request >>= \shown -> headingOf naming shown request)
            <> [ Html.element (Text.pack "input") [Attribute.MkProperty (Text.pack "placeholder") (Text.pack "A name"), Attribute.MkProperty (Text.pack "aria-label") (Text.pack "The token's name"), Attribute.MkProperty (Text.pack "data-clear") Text.empty, Attribute.MkOn (Text.pack "change") MkTyped] [],
                 Element.el "div" ["passes"] [] (foldMap (\name -> [button (MkAnswer (R.Text name)) (Text.pack "Name it " <> name)]) (Protocol.field "suggested" offer >>= Offer.textOf))
               ]
        -- A yes or no about paying a cost (CR 118.12), Channel's life for mana
        -- (CR 116.2c), where combat damage goes (CR 510.1b-c), a guess (CR
        -- 608.2c), or a commander's move to the command zone (CR 903.9a-b).
        kind
          | Just shown <- Request.view request,
            Just (asked, yes, no) <- yesOrNo naming shown request ->
              about (Protocol.field "source" offer >>= Offer.objectOf) (Html.element (Text.pack "h2") [] (Mana.rich asked))
                : fmap nudge (if kind == "ChooseToPay" then filter (not . Text.isPrefixOf (Text.pack "Cost:")) (Offer.told naming shown Text.empty offer) else answeredBefore naming shown (Request.question request))
                  <> [Element.el "div" ["passes"] [] [primary (MkAnswer (R.Text (Text.pack (fst yes)))) (Text.pack (snd yes)), button (MkAnswer (R.Text (Text.pack (fst no)))) (Text.pack (snd no))]]
        kind
          | Just shown <- Request.view request,
            Just (options', name) <- Monad.mplus (fmap (\o -> (o, Offer.optionNameOf (Question.kind (Request.question request)) naming shown)) (Protocol.field "options" offer >>= Protocol.arrayOf)) (fmap (\o -> (o, \option -> asSeat naming shown (Offer.playerOf option) (Offer.playerName naming option))) (Protocol.field "players" offer >>= Protocol.arrayOf)) ->
              let entries = foldMap (fmap Just) (Protocol.field "entries" offer >>= Protocol.arrayOf) <> repeat Nothing
                  -- The object each option stands for, its own or its entry's.
                  objects = do
                    (option, entry) <- zip options' entries
                    Just oid <- [Monad.mplus (Offer.objectNamed option) (entry >>= Offer.entryObject)]
                    pure (option, oid)
                  -- A yes or no is about its source.
                  asked = do
                    Monad.guard (Foldable.elem (R.Text (Text.pack "Declines")) options')
                    Protocol.field "source" offer >>= Offer.objectOf
                  -- CR 706.4: what each result carries, in the options' order.
                  carries = foldMap (fmap Just) (Protocol.field "carries" offer >>= Protocol.arrayOf) <> repeat Nothing
                  -- CR 309.4: a room by its place in the dungeon, topmost first.
                  label option (entry, carry)
                    | kind == "ChooseRoom", Just n <- Protocol.naturalOf option = Text.pack ("Room " <> show (n + 1))
                    -- CR 706.2b.
                    | kind == "ChooseRerolledDie" = Offer.rerolledName naming shown offer option
                    | Just carried <- carry = Offer.resultName naming shown (Maybe.fromMaybe option entry) carried
                    | otherwise = maybe (name option) (Offer.entryName naming shown) entry
                  (labelled, sorting') = arranged shown (fmap (\(option, entry) -> (option, label option entry)) (zip options' (zip entries carries)))
               in about asked (Html.element (Text.pack "h2") [] (Mana.rich $ Maybe.fromMaybe (capitalized (Question.kind question) <> foldMap (\source -> Text.pack " for " <> Offer.objectName shown source) (Protocol.field "source" offer) <> Text.pack ".") (headingOf naming shown request)))
                    : foldMap
                      ( \among ->
                          [ looking
                              naming
                              shown
                              among
                              ( answering
                                  ( \x ->
                                      lookup
                                        x
                                        ( do
                                            option <- options'
                                            Just oid <- [Offer.objectOf option]
                                            pure (oid, option)
                                        )
                                  )
                              )
                          ]
                      )
                      (amongCards shown (fmap fst labelled))
                      <> fmap nudge (answeredBefore naming shown (Request.question request) <> Maybe.maybeToList sorting')
                      -- Cards the seat can't tell apart share a button, for the first.
                      <> let choices = do
                               (option : _, named', count) <- collapsed (Maybe.isJust . Offer.objectOf) labelled
                               pure ((MkAnswer option, offering (lookup option objects)), named' <> many count)
                          in if Foldable.length choices > comboPast then combo typed choices else fmap (\((event, reads'), label') -> reads' (button event label')) choices
        "DeclareAttackers"
          | Just attackers <- Protocol.field "attackers" offer >>= Protocol.arrayOf,
            Just shown <- Request.view request,
            Just chooser <- picker naming request ->
              let count = Set.size picked
               in [heading "Declare attackers: choose the creatures to attack with."]
                    <> leftOut naming request picked
                    <> [ Element.el "div" ["actions"] [] (toggles Nothing 0 (Natural.length attackers) (fmap (\(i, attacker) -> ((i, attacker), Offer.listedName naming shown attacker)) (zip [0 ..] attackers))),
                         Element.el "div" ["passes"] [] $
                           [(if count == 0 then id else pendingAs attacking) (primary MkSubmit (send chooser (Int.toNaturalSaturating count)))]
                             <> (Monad.guard (count < Foldable.length attackers) *> [pendingAs attacking (shortcut [] "A" (MkAnswer (R.Array attackers)) (Text.pack "Attack with all"))])
                       ]
        kind
          | amounted request || Foldable.elem kind ["ChooseRedistribution", "ChooseTimeTravel", "DeclareBands", "DividePiles"] || (kind == "ChooseWordSwap" && maybe False (Foldable.all ((<= 12) . Foldable.length . options) . groups) (picker naming request)),
            Just shown <- Request.view request,
            Just chooser <- picker naming request ->
              let self = foldMap (Offer.objectName shown) (Protocol.field "source" offer)
                  named key = foldMap (Offer.objectName shown) (Protocol.field key offer)
                  with = if Text.null self then Text.empty else Text.pack " with " <> self
                  for' = if Text.null self then Text.empty else Text.pack " for " <> self
                  title' = case kind of
                    "AssignCombatDamage" -> Text.pack "Divide the combat damage."
                    "ChooseDivision" -> Text.pack "Divide among the targets of " <> self <> Text.pack ", at least 1 each" <> foldMap (\n -> Text.pack (" (" <> show n <> " in all)")) (Protocol.field "total" offer >>= Protocol.naturalOf) <> foldMap (\n -> Text.pack (" (up to " <> show n <> " in all)")) (Protocol.field "most" offer >>= Protocol.naturalOf) <> Text.pack "."
                    "ChooseRedistribution" -> Text.pack "Redistribute the life totals."
                    "DividePiles" -> Text.pack "Divide the creatures into piles."
                    "DeclareBands" -> Text.pack "Choose which attackers band together, if any."
                    "ChooseTimeTravel" -> Text.pack "Time travel: add a time counter to any of these, or remove one."
                    "ChooseWordSwap" -> Text.pack "Choose the words " <> self <> Text.pack " swaps."
                    "AllocateDamage" -> Text.pack "Choose how much of each damage to prevent" <> with <> inAll <> Text.pack "."
                    "AnnounceTargets" -> Text.pack "How many targets for " <> self <> Text.pack "?"
                    "ChooseStoredRerolls" -> Text.pack "Choose the stored results to reroll" <> for' <> Text.pack "."
                    "ChooseDistribution" -> Text.pack "Divide" <> for' <> inAll <> Text.pack "."
                    _
                      | Maybe.isJust (Protocol.field "off" offer) -> Text.pack "Move counters from " <> named "off" <> foldMap (\_ -> Text.pack " onto " <> named "onto") (Protocol.field "onto" offer) <> inAll <> Text.pack "."
                      | Text.isInfixOf (Text.pack "CounterRemoval") (Question.kind question) -> Text.pack "Choose counters to remove" <> for' <> inAll <> Text.pack "."
                      | otherwise -> capitalized (Question.kind question) <> for' <> inAll <> Text.pack "."
                  inAll = case totalBounds offer of
                    b | Text.null b -> Text.empty
                    b -> Text.pack "," <> b
                  context = if Maybe.isJust (Protocol.field "amounts" offer) then filter (\line -> not (Foldable.any ((\x -> Text.isPrefixOf x line) . Text.pack) ["Off:", "Onto:"])) (Offer.told naming shown self offer) else []
                  -- Nested amounts (a kind of counter on each permanent) under a
                  -- heading per permanent.
                  sections = case Protocol.field "amounts" offer of
                    Just caps -> fmap (\(path, _) -> case path of Right k : _ : _ -> Just (Offer.amountKeyName naming shown k); _ -> Nothing) (Protocol.amountLeaves caps)
                    Nothing -> []
                  sectionOf g = Monad.join (Maybe.listToMaybe (drop g sections))
                  row g group =
                    let on i = Set.member (Int.toNaturalSaturating g, i) picked
                        labelled = zip [0 :: Natural.Type.Natural ..] (fmap snd (options group))
                        spokenTitle = foldMap Html.spoken (Mana.rich (title group))
                     in Element.el
                          "div"
                          ["amount-row"]
                          [Element.attr "role" (Text.pack "group"), Element.attr "aria-label" spokenTitle]
                          [ Element.el "span" ["amount-label"] [] (Mana.rich (title group)),
                            -- Only a row of numbers keeps to one line: a word
                            -- swap's, a redistribution's, a pile's, a band's or a
                            -- time travel's labels are words, which wrap.
                            if not (amounted request) || Foldable.length labelled <= segmentedPast
                              then
                                Element.el
                                  "div"
                                  (["segmented"] <> (Monad.guard (amounted request) *> ["amounts"]))
                                  []
                                  ( do
                                      (i, label) <- labelled
                                      pure
                                        ( pressable
                                            (Monad.guard (on i) *> ["on"])
                                            []
                                            (pressedIf (on i))
                                            (MkToggle (Int.toNaturalSaturating g) i)
                                            (Mana.rich label)
                                        )
                                  )
                              else
                                let current = Foldable.find (on . fst) labelled
                                    at i = fst <$> Foldable.find ((== i) . fst) labelled
                                 in stepper
                                      (Int.toNaturalSaturating g)
                                      (Text.pack "for " <> spokenTitle)
                                      []
                                      (Mana.rich (maybe (Text.pack "\x2014") snd current))
                                      (current >>= \(i, _) -> if i == 0 then Nothing else at (i - 1))
                                      (maybe (fst <$> Maybe.listToMaybe labelled) (\(i, _) -> at (i + 1)) current)
                          ]
                  rows =
                    Foldable.concat
                      ( do
                          (g, group) <- zip [0 ..] (groups chooser)
                          pure
                            ( ( do
                                  Just t <- [sectionOf g]
                                  Monad.guard (g == 0 || sectionOf (g - 1) /= Just t)
                                  pure (Element.el "h3" ["subhead"] [] (Mana.rich t))
                              )
                                <> [row g group]
                            )
                      )
               in Html.element (Text.pack "h2") [] (Mana.rich title')
                    : fmap nudge context
                      <> rows
                      <> [primary MkSubmit (send chooser (Int.toNaturalSaturating (Set.size picked)))]
                      <> do
                        Just withdrawal <- [Question.withdraw question]
                        pure (cancel withdrawal)
        -- One of several yields, shares, costs or places, answered by its index.
        kind
          | Just shown <- Request.view request,
            Just (asked, labels) <- indexed naming shown request ->
              Html.element (Text.pack "h2") [] (Mana.rich asked)
                : fmap nudge (if kind == "ChooseCost" then Offer.told naming shown (foldMap (Offer.objectName shown) (Protocol.field "source" offer)) offer else [])
                  <> [Element.el "div" ["actions"] [] (fmap (\(i, label) -> button (MkAnswer (R.Number i)) label) (zip [0 ..] labels))]
                  <> do
                    Just withdrawal <- [Question.withdraw question]
                    pure (Element.el "div" ["passes"] [] [cancel withdrawal])
        "DeclareBlockers"
          | Just chooser <- picker naming request ->
              heading "Declare blockers: choose a creature of yours, then the attacker it blocks."
                : foldMap bandLines (Request.view request)
                  <> leftOut naming request picked
                  <> Foldable.concat
                    ( do
                        (g, group) <- zip [0 ..] (groups chooser)
                        pure
                          ( ( if focused == Just g
                                then Element.el "h3" ["subhead", "focused"] [Element.attr "aria-current" (Text.pack "true")] (Mana.rich (title group <> Text.pack ": choose the attacker it blocks"))
                                else Element.el "h3" ["subhead"] [] (Mana.rich (title group))
                            )
                              : toggles
                                Nothing
                                g
                                (most group)
                                ( do
                                    (i, (option, label)) <- zip [0 ..] (options group)
                                    pure ((i, option), label)
                                )
                          )
                    )
                  <> [(if Set.null picked then id else pendingAs (Text.pack "Blocking\x2026")) (primary MkSubmit (send chooser (Int.toNaturalSaturating (Set.size picked))))]
        _
          | Just chooser <- picker naming request ->
              -- One box per screen: the first group too long for a button each
              -- filters through it, any later one shows them all.
              let boxed =
                    Maybe.listToMaybe
                      (fmap fst (filter (\(_, group) -> Foldable.length (collapsed (const True) (options group)) > comboPast) (zip [0 :: Natural.Type.Natural ..] (groups chooser))))
               in Foldable.concat
                    ( do
                        (g, group) <- zip [0 ..] (groups chooser)
                        pure
                          ( Html.element (Text.pack "h2") [] (Mana.rich $ title group <> (if Text.any Char.isDigit (title group) then Text.empty else Text.pack (" (choose " <> bounds group <> ")")))
                              : unseen (fmap fst (options group))
                                <> fmap nudge (Maybe.maybeToList (sorting group))
                                <> (if boxed == Just g then comboToggles else toggles Nothing)
                                  g
                                  (most group)
                                  ( do
                                      (i, (option, label)) <- zip [0 ..] (options group)
                                      pure ((i, option), label)
                                  )
                          )
                    )
                    -- Answering waits on picks within every group's bounds, the refusal
                    -- in `step` a fence behind it.
                    <> [ Element.el "div" ["passes"] [] $
                           control
                             ["primary"]
                             (Monad.guard (not (Foldable.all fits (zip [0 ..] (groups chooser)))) *> [Element.attr "disabled" Text.empty])
                             MkSubmit
                             (Mana.rich (send chooser (Int.toNaturalSaturating (Set.size picked))))
                             : ( do
                                   Monad.guard (not (Set.null picked))
                                   [button MkClear (Text.pack "Start over")]
                               )
                               <> do
                                 Just withdrawal <- [Question.withdraw question]
                                 pure (cancel withdrawal)
                       ]
        _ -> typedReply request

-- | How many options a choice shows as a button each; past it, a combo box
-- (combo).
comboPast :: Int
comboPast = 24

-- | How many amounts a row shows as a segmented bar, on one line; past it,
-- a stepper. Seven, the buttons narrowed to their 40px floor, fill the line
-- under the row's label in a 320px viewport's prompt (style.css's
-- .segmented.amounts).
segmentedPast :: Int
segmentedPast = 7

-- | A minus and a plus, between them what they step, announced as it
-- changes: a long amount row's option picked, stepping between its options
-- (so a gap or a floor, ChooseDivision's 1, is kept, and the row's exclusive
-- pick is never cleared), or how many of a shared group's options are
-- picked. Each toggles the option given, disabled where none is; the plus
-- takes the attributes given. Neither is numbered (page.js).
stepper :: Natural.Type.Natural -> Text.Text -> [Attribute.Attribute Event] -> [Html.Html Event] -> Maybe Natural.Type.Natural -> Maybe Natural.Type.Natural -> Html.Html Event
stepper g named attrs shown previous next =
  let stepTo said glyph extra target =
        Element.el
          "button"
          []
          ( [Element.attr "type" (Text.pack "button"), Element.attr "aria-label" (Text.pack said <> named)]
              <> extra
              <> maybe [Element.attr "disabled" Text.empty] (\i -> [Element.on "click" (MkToggle g i)]) target
          )
          [Element.string glyph]
   in Element.el
        "div"
        ["stepper"]
        []
        [ stepTo "One fewer " "\x2212" [] previous,
          Element.el "output" ["stepper-amount"] [Element.attr "aria-live" (Text.pack "polite")] shown,
          stepTo "One more " "+" attrs next
        ]

-- | A long choice as a combo box: a box filtering the options (matches); at
-- most comboPast show, each button passed through its function, and Enter
-- takes the first.
combo :: Text.Text -> [((Event, Html.Html Event -> Html.Html Event), Text.Text)] -> [Html.Html Event]
combo typed choices =
  let matching = matches typed choices
      shown = take comboPast matching
   in [ comboFilter typed (Foldable.length choices) (not (Foldable.null shown)),
        Element.el
          "div"
          ["actions"]
          [Element.attr "id" (Text.pack "combo-options")]
          ( do
              (i, ((event, reads'), label)) <- zip [0 :: Int ..] shown
              pure
                ( reads' $
                    Element.el
                      "button"
                      []
                      ( [Element.attr "type" (Text.pack "button")]
                          <> ( do
                                 Monad.guard (i == 0)
                                 [Element.attr "id" comboFirst]
                             )
                          <> [Element.on "click" event]
                      )
                      (Mana.rich label)
                )
          )
      ]
        <> comboNudges (Foldable.length matching) (Foldable.length shown)

-- | The options whose label holds what is typed, case blind, an exact match
-- first, then those it begins.
matches :: Text.Text -> [(a, Text.Text)] -> [(a, Text.Text)]
matches typed choices =
  let needle = Text.toCaseFold (Text.strip typed)
      rank (_, label) = let folded = Text.toCaseFold label in (folded /= needle, not (Text.isPrefixOf needle folded))
   in List.sortOn rank (filter (Text.isInfixOf needle . Text.toCaseFold . snd) choices)

-- | The id of the button Enter in a combo box presses.
comboFirst :: Text.Text
comboFirst = Text.pack "combo-first"

-- | A combo box's filter, holding what is typed, over this many options,
-- Enter pressing comboFirst where one shows.
comboFilter :: Text.Text -> Int -> Bool -> Html.Html Event
comboFilter typed total entered =
  Element.el
    "input"
    ["combo"]
    ( [ Element.attr "id" (Text.pack "combo-filter"),
        Element.attr "type" (Text.pack "search"),
        Element.attr "aria-controls" (Text.pack "combo-options"),
        Element.attr "aria-label" (Text.pack "Filter the options"),
        Element.attr "placeholder" (Text.pack ("Type to find one of " <> show total)),
        Element.attr "autocomplete" (Text.pack "off"),
        Element.attr "spellcheck" (Text.pack "false"),
        Element.attr "value" typed,
        Element.attr "data-focus" Text.empty,
        Element.on "input" MkFilter
      ]
        <> (Monad.guard entered *> [Element.attr "data-enter" comboFirst])
    )
    []

-- | What a combo box says of this many matches, this many shown.
comboNudges :: Int -> Int -> [Html.Html msg]
comboNudges matching shown =
  (Monad.guard (matching == 0) *> [nudge (Text.pack "Nothing matches.")])
    <> (Monad.guard (matching > shown) *> [nudge (Text.pack (show (matching - shown) <> " more match. Keep typing to narrow them."))])

-- | A field to type a number into, answering with it.
numberInput :: Html.Html Event
numberInput = Html.element (Text.pack "input") [Attribute.MkProperty (Text.pack "placeholder") (Text.pack "Another number"), Attribute.MkProperty (Text.pack "inputmode") (Text.pack "numeric"), Attribute.MkProperty (Text.pack "data-clear") Text.empty, Attribute.MkOn (Text.pack "change") MkTyped] []

-- | CR 101.4b: what the same state-based action check's earlier questions were
-- answered, for a question of one.
answeredBefore :: Naming.Naming -> PlayerView.PlayerView -> Question.Question -> [Text.Text]
answeredBefore naming shown question =
  if Foldable.elem (Text.unpack (Question.kind question)) ["ChooseLegend", "ChooseProtector", "ReturnCommander"]
    then Offer.told naming shown Text.empty (Question.offer question)
    else []

-- | A yes-or-no question's heading and its answers' tags and labels, yes
-- first.
yesOrNo :: Naming.Naming -> PlayerView.PlayerView -> Request.Request -> Maybe (Text.Text, (String, String), (String, String))
yesOrNo naming shown request =
  let offer = Question.offer (Request.question request)
      self = foldMap (Offer.objectName shown) (Protocol.field "source" offer)
   in case Text.unpack (Question.kind (Request.question request)) of
        "ChooseToPay" -> Just (self <> Text.pack ": pay " <> foldMap (Offer.candidateName self) (Protocol.field "cost" offer) <> Text.pack "?", ("Pays", "Pay"), ("Declines", "Don't pay"))
        "PayLifeForMana" -> do
          life <- Protocol.field "life" offer >>= Protocol.naturalOf
          mana <- Protocol.field "mana" offer >>= Offer.decoded Codec.ManaType.codec
          Just (Text.pack ("Pay " <> show life <> " life to add {") <> Wording.manaType mana <> Text.pack "}?", ("Exercises", "Pay life"), ("Declines", "Don't"))
        "ChooseCombatDamageOption" -> do
          option <- Protocol.field "option" offer >>= Offer.decoded Codec.CombatDamageOption.codec
          let wording = Text.pack $ case option of
                CombatDamageOption.AsThoughUnblocked -> ": assign its combat damage as though it weren't blocked?"
                CombatDamageOption.ToDefendingCreature -> ": assign its combat damage to a creature the defending player controls?"
                CombatDamageOption.DividedAmongDefender -> ": divide its combat damage among the defending player and creatures they control?"
          Just (self <> wording, ("Exercises", "Yes"), ("Declines", "No"))
        "ChooseGuess" -> Just (self <> Text.pack ": guess whether it is as its text says.", ("Holds", "It is"), ("DoesNotHold", "It isn't"))
        "ChooseSide" -> Just (Text.pack "Put " <> self <> Text.pack " to the left or right of " <> foldMap (Offer.objectName shown) (Protocol.field "onto" offer) <> Text.pack "?", ("Leftward", "Left"), ("Rightward", "Right"))
        "ReturnCommander" -> Just (Text.pack "Put " <> self <> Text.pack " into the command zone?", ("Returns", "Command zone"), ("Leaves", "Don't"))
        "Rethrow" -> fmap (\asked -> (asked, ("Exercises", if Maybe.isJust (Protocol.field "face" offer) then "Reflip" else "Reroll"), ("Declines", "Keep it"))) (Offer.rerollQuestion naming shown self offer)
        _ -> Nothing

-- | A question's heading in words, where its kind's name says too little.
-- | How many letters a token's name may have, where its card says.
lettersOf :: Request.Request -> Maybe Natural.Type.Natural
lettersOf request = Protocol.field "letters" (Question.offer (Request.question request)) >>= Protocol.naturalOf

headingOf :: Naming.Naming -> PlayerView.PlayerView -> Request.Request -> Maybe Text.Text
headingOf naming shown request =
  let question = Request.question request
      offer = Question.offer question
      named key = foldMap (Offer.objectName shown) (Protocol.field key offer)
      self = named "source"
   in case Text.unpack (Question.kind question) of
        "NameToken" -> Just (self <> Text.pack ": name the token" <> foldMap (\n -> Text.pack (", in up to " <> show n <> " letters")) (lettersOf request) <> Text.pack ".")
        "ChooseLegend" -> Just $ case Protocol.field "source" offer of
          Nothing -> Text.pack "Legend rule: choose the legend to keep. The rest go to the graveyard."
          Just _ -> self <> Text.pack ": choose the commander to keep in the command zone. The rest go to the graveyard."
        "ChooseRingBearer" -> Just (Text.pack "The Ring tempts you: choose your Ring-bearer.")
        "ChooseCombatDamageMeasure" -> Just (self <> Text.pack ": choose what its combat damage is equal to.")
        "ChooseRoom" -> Just (Text.pack "Venture into " <> self <> Text.pack ": choose the next room.")
        "ChooseDungeon" -> Just (Text.pack "Choose a dungeon to venture into.")
        "ChooseAttackTarget" -> Just (Text.pack "Choose what " <> self <> Text.pack " attacks.")
        "ChooseMutateSide" -> Just (Text.pack "Put " <> self <> Text.pack " over or under " <> named "onto" <> Text.pack "?")
        "ChooseModes" -> Just (Text.pack "Choose modes for " <> self)
        "ChooseVote" -> Just $ case Protocol.field "voter" offer of
          Just voter | Offer.playerOf voter /= Just (Question.seat question) -> Text.pack "Choose " <> Offer.playerName naming voter <> Text.pack "'s vote for " <> self <> Text.pack "."
          _ -> Text.pack "Vote for " <> self <> Text.pack "."
        "ChooseReplacement" -> Just (Text.pack "Choose the replacement effect that applies first.")
        "ChooseTurnEffect" -> Just (self <> Text.pack ": choose the effect that doesn\8217t end.")
        "ChooseTriggeredAbility" -> Just (self <> Text.pack ": choose the ability that triggers.")
        "ChooseActivatedAbility" -> Just (self <> Text.pack ": choose the ability to activate.")
        "ChooseDredge" -> Just (Text.pack "Draw a card, or dredge instead?")
        -- CR 706.2b.
        "ChooseRollModifier" -> Just (Text.pack "Choose the modifier to apply to the roll next.")
        "SwapDieRoll" -> Just (Text.pack "Put another number in place of a die's result with " <> self <> Text.pack "?")
        "ChooseRerolledDie" -> Just (Text.pack "Choose the die or coin to throw again.")
        -- CR 705.1, Krark's Thumb.
        "ChooseCoinResult" -> Just (Text.pack "Choose the coin to keep." <> Offer.flipsNote naming shown offer)
        -- CR 706.4, 706.6.
        "ChooseDieResult" -> Just (Text.pack (if Maybe.isJust (Protocol.field "ignored" offer) then "Choose the result to ignore." else "Choose the result to use."))
        "ChooseHalf" -> Just (Text.pack "Choose a door for " <> self <> Text.pack ".")
        "ChooseProliferate" -> Just (Text.pack "Proliferate: choose permanents and players to get another counter of each kind they have")
        "ChooseClash" -> Just (Text.pack "Clash: keep the revealed card on top of your library, or put it on the bottom?")
        "ChooseFromOutsideTheGame" -> Just (Text.pack "Choose cards from outside the game")
        "ChooseCardFromAmong" -> Just (Text.pack "Choose a card for " <> self <> Text.pack ".")
        "ChooseExert" -> Just (Text.pack "Exert " <> self <> Text.pack " as it attacks?" <> foldMap (Text.pack " " <>) (Protocol.field "text" offer >>= Offer.textOf))
        "ChooseHostAbility" -> Just (Text.pack "Choose which ability of " <> self <> Text.pack " to replace." <> foldMap (Text.pack " " <>) (Protocol.field "text" offer >>= Offer.textOf))
        "OfferedCast" -> Just (Text.pack "Cast " <> Maybe.fromMaybe self (Protocol.field "name" offer >>= Offer.textOf) <> Offer.castFacing offer <> Text.pack "?")
        "OfferedTokenCopy" -> Just (Text.pack "Create a token copy of " <> Maybe.fromMaybe self (Protocol.field "name" offer >>= Offer.textOf) <> Text.pack "?")
        "ChoosePlayPermission" -> Just (Text.pack "Choose the permission to play " <> self <> Text.pack " by.")
        "ChooseCompanion" -> Just (Text.pack "Reveal a companion? It waits outside the game until you use its companion ability.")
        "OpeningHandAction" -> Just (Text.pack "Before the game begins: use a card in your opening hand?")
        "DeckAction" -> Just (Text.pack "Before you shuffle your deck: use a card in it?")
        "MulliganAction" -> Just (Text.pack "Before you take a mulligan: use a card in your hand?")
        "KeepHand" -> Just (Text.pack "Choose the hand to keep.")
        "ChooseForage" -> Just (Text.pack "Forage for " <> self <> Text.pack ": exile three cards from your graveyard, or sacrifice a Food?")
        _ -> Nothing

-- | A priority's options by index: the passes, those proposing a shortcut (CR
-- 733.2a), which belong to no object, and the rest, less the mana abilities,
-- which are in their permanents' sheets.
parted :: PlayerView.PlayerView -> [R.Reply] -> ([(Integer, R.Reply)], [(Integer, R.Reply)], [(Integer, R.Reply)])
parted shown options' =
  let (passes, others) = List.partition (isPass . snd) (Offer.distinct shown options')
      (proposing, rest) = List.partition (Maybe.isJust . proposalLabel . snd) (filter (not . isManaAbility . snd) others)
   in (passes, proposing, rest)

-- | The buttons proposing a shortcut.
proposalButtons :: [(Integer, R.Reply)] -> [Html.Html Event]
proposalButtons = foldMap (\(i, option) -> fmap (button (MkAnswer $ R.Number i)) (Maybe.maybeToList (proposalLabel option)))

-- | Where the seat may pass, the ways to besides Pass and ending the turn, for
-- the menu beside Pass (StopsMenu.view): how far to pass, with the stack empty,
-- and the shortcuts it may propose.
waysToPass :: Request.Request -> Maybe [Html.Html Event]
waysToPass request = do
  Monad.guard (Question.kind (Request.question request) == Text.pack "ChooseAction")
  shown <- Request.view request
  (passes, proposing, _) <- parted shown <$> Protocol.arrayOf (Question.offer (Request.question request))
  Monad.guard (not (Foldable.null passes))
  let -- Where in this turn the seat may ask to pass to; its own combat starts
      -- with its declaration, which ends a skip anyway.
      yours = Stops.ownTurn request shown
      steps =
        (Monad.guard (not yours) *> [(Phase.Combat CombatStep.BeginningOfCombat, "Pass to their combat")])
          <> [(Phase.Ending EndingStep.EndStep, if yours then "Pass to end step" else "Pass to their end step")]
      far =
        fmap (Bifunctor.first (MkStep (PlayerView.turn shown))) (filter ((PlayerView.phase shown <) . fst) steps)
          <> [(MkStacked, "Pass until a spell or ability")]
  pure $
    (Monad.guard (Foldable.null (PlayerView.stack shown)) *> fmap (\(target, label) -> button (MkSkip target) (Text.pack label)) far)
      <> proposalButtons proposing

-- | The button of an action proposing a shortcut (CR 733.2a).
proposalLabel :: R.Reply -> Maybe Text.Text
proposalLabel option = case fmap Text.unpack (actionOf option) of
  Just "RepeatPass" -> Just (Text.pack "Repeat\x2026")
  Just "PassAhead" -> Just (Text.pack "Everyone passes\x2026")
  _ -> Nothing

-- | Whether a shortcut's steps are every player passing.
allPass :: [R.Reply] -> Bool
allPass = Foldable.all isPass

-- | What is on the stack at a step of a shortcut.
stackAt :: PlayerView.PlayerView -> Maybe R.Reply -> Text.Text
stackAt shown taken = case taken >>= Protocol.field "top" of
  Nothing -> Text.pack "with nothing on the stack"
  Just top ->
    let named key = fmap (\object -> Maybe.fromMaybe (Offer.objectName shown object) (Protocol.field "name" top >>= Offer.textOf)) (Protocol.field key top)
     in Text.pack "with " <> Maybe.fromMaybe (maybe (Text.pack "an ability") (<> Text.pack "'s ability") (named "source")) (named "spell") <> Text.pack " on the stack"

-- | A step the offer names (Parun.Scenario.PromptOffer.during), and whose:
-- "your end step".
stepNamed :: Naming.Naming -> PlayerView.PlayerView -> R.Reply -> Maybe Text.Text
stepNamed naming shown at = do
  pid <- Protocol.field "player" at >>= Offer.playerOf
  phase <- Protocol.field "phase" at >>= Offer.decoded Codec.Phase.codec
  pure (Wording.possessive naming (PlayerView.viewer shown) pid <> Text.pack " " <> Wording.phase phase)

-- | " to your end step", where a shortcut's offer has it end in a later step.
-- One that ends where passing can go no further says so.
passingTo :: Naming.Naming -> PlayerView.PlayerView -> R.Reply -> Text.Text
passingTo naming shown offer =
  let farthest = Protocol.field "exhausted" offer == Just (R.Boolean True)
   in foldMap (Text.pack (if farthest then " as far as possible, to " else " to ") <>) (Protocol.field "upTo" offer >>= stepNamed naming shown)

-- | Whether a shortcut goes through more than one step of the turn: every
-- player passing to a later one, or a pass that leaves the one it begins in.
spans :: R.Reply -> Bool
spans offer =
  let durings = fmap (Protocol.field "during") (Foldable.fold (Protocol.field "steps" offer >>= Protocol.arrayOf))
   in Maybe.isJust (Protocol.field "upTo" offer) || Foldable.any (/= take 1 durings) (fmap List.singleton durings)

-- | The place a step of a shortcut is at: what is on the stack, or where it
-- goes through more than one step, the step it is in and what is on the stack,
-- if anything.
passedAt :: Naming.Naming -> PlayerView.PlayerView -> R.Reply -> Maybe R.Reply -> Text.Text
passedAt naming shown offer taken = case taken >>= Protocol.field "during" >>= stepNamed naming shown of
  Just at | spans offer -> Text.pack "in " <> at <> foldMap (const (Text.pack " " <> stackAt shown taken)) (taken >>= Protocol.field "top")
  _ -> stackAt shown taken

-- | The steps of a pass a shortcut repeats (CR 733.2a), each in words with
-- what is chosen before the next; where all are passes, with where each is
-- (`passedAt`), which is all that tells them apart, those at one place in
-- passing to a later step together. A pass that goes through more than one step
-- says each as it comes to it.
shortcutSteps :: Naming.Naming -> PlayerView.PlayerView -> R.Reply -> [Text.Text]
shortcutSteps naming shown offer =
  let seated pid phrase =
        let seat = Wording.subject naming (PlayerView.viewer shown) pid
         in (if seat == Text.pack "You" then (,) (Text.pack "you") phrase else (,) seat (Wording.thirdPerson phrase))
      acting taken = fmap (\pid -> seated pid (stepPhrase (Just naming) shown taken)) (Protocol.field "player" taken >>= Offer.playerOf)
      worded taken =
        let actor = Protocol.field "player" taken >>= Offer.playerOf
            acts = foldMap (\(seat, does) -> Offer.capitalised seat <> Text.pack " " <> does) (acting taken) <> (if allPass steps then Text.pack " " <> place taken else Text.empty)
            next (pid, phrase) = let (seat, does) = seated pid phrase in Text.pack ", then " <> (if Just pid == actor then Text.empty else seat <> Text.pack " ") <> does
         in acts <> foldMap next (stepChoices (Just naming) shown taken)
      steps = Foldable.fold (Protocol.field "steps" offer >>= Protocol.arrayOf)
      place = passedAt naming shown offer . Just
      together taken = foldMap (Offer.capitalised . place) (take 1 taken) <> Text.pack ", " <> Text.intercalate (Text.pack ", then ") (fmap (foldMap (\(seat, does) -> seat <> Text.pack " " <> does) . acting) taken)
   in case Protocol.field "upTo" offer of
        Just _ | allPass steps -> fmap together (List.groupBy (\one other -> place one == place other) steps)
        _
          | spans offer && not (allPass steps) ->
              let durings = fmap (Protocol.field "during") steps
                  opening was taken = Monad.guard (was /= Protocol.field "during" taken) *> (Protocol.field "during" taken >>= stepNamed naming shown)
                  said was taken = maybe (worded taken) (\at -> Text.pack "In " <> at <> Text.pack ": " <> worded taken) (opening was taken)
               in zipWith said (Nothing : durings) steps
          | otherwise -> fmap worded steps

-- | What a step of a pass does, as a verb phrase.
stepPhrase :: Maybe Naming.Naming -> PlayerView.PlayerView -> R.Reply -> Text.Text
stepPhrase naming shown taken = if isPass taken then Text.pack "pass" else Offer.actionPhrase naming shown taken

-- | Who chose what in a step besides what its player did with priority, as
-- verb phrases: an optional effect by whose ability resolved.
stepChoices :: Maybe Naming.Naming -> PlayerView.PlayerView -> R.Reply -> [(PlayerId.PlayerId, Text.Text)]
stepChoices naming shown taken =
  let resolving = do
        Monad.guard (isPass taken)
        top <- Protocol.field "top" taken
        Monad.mplus (Protocol.field "name" top >>= Offer.textOf) (fmap (Offer.objectName shown) (Monad.mplus (Protocol.field "spell" top) (Protocol.field "source" top)))
      effect = maybe (Text.pack "an optional effect") (<> Text.pack "'s optional effect") resolving
      phrase kind answer = case (Text.unpack kind, fmap Text.unpack (answer >>= Offer.textOf)) of
        ("ChooseOptional", Just "Exercises") -> Text.pack "use " <> effect
        ("ChooseOptional", Just "Declines") -> Text.pack "decline " <> effect
        ("ChooseToPay", Just "Pays") -> Text.pack "pay"
        ("ChooseToPay", Just "Declines") -> Text.pack "decline to pay"
        ("ChooseRoom", _) | Just n <- answer >>= Protocol.naturalOf -> Text.pack ("choose room " <> show (n + 1))
        ("ChooseWord", Just word) -> verbOf kind <> Text.pack (": " <> word)
        _ -> verbOf kind <> foldMap (\x -> Text.pack ": " <> Offer.chosenName naming shown x) answer
   in do
        choice <- Foldable.fold (Protocol.field "choices" taken >>= Protocol.arrayOf)
        pid <- Foldable.toList (Protocol.field "player" choice >>= Offer.playerOf)
        kind <- Foldable.toList (Protocol.field "kind" choice >>= Offer.textOf)
        pure (pid, phrase kind (Protocol.field "answer" choice))

-- | "once", "3 times".
timesOver :: Natural.Type.Natural -> Text.Text
timesOver n = if n == 1 then Text.pack "once" else Wording.count n "time"

-- | A pass of a loop its player may repeat (CR 733.2a).
data Repeatable = MkRepeatable
  { -- | What tells it from the others: its first step, and how many it has; of
    -- every player passing, where it ends.
    called :: Text.Text,
    -- | " to your end step", where it ends in a later step (`passingTo`).
    reaching :: Text.Text,
    -- | Each step in words.
    taking :: [Text.Text],
    -- | The most times it may be repeated.
    limit :: Natural.Type.Natural,
    -- | Whether it was tried, and stops repeating there.
    exhausted :: Bool,
    -- | Whether it is every player passing, which is done once.
    bare :: Bool
  }

-- | The passes a proposal's player may repeat, newest first.
repeatables :: Naming.Naming -> PlayerView.PlayerView -> Request.Request -> Maybe [Repeatable]
repeatables naming shown request = do
  Monad.guard (Question.kind (Request.question request) == Text.pack "ProposeShortcut")
  passes <- Protocol.field "passes" (Question.offer (Request.question request)) >>= Protocol.arrayOf
  Traversable.for passes $ \pass -> do
    first : rest <- Protocol.field "steps" pass >>= Protocol.arrayOf
    bound <- Protocol.field "most" pass >>= Protocol.naturalOf
    pure
      MkRepeatable
        { called = case passingTo naming shown pass of
            reached
              | not (Text.null reached) -> Offer.capitalised (Text.strip reached)
              | allPass (first : rest) -> Text.pack "Until the stack is empty"
              | otherwise -> Offer.capitalised (stepPhrase (Just naming) shown first) <> Text.pack " (" <> Wording.count (Natural.length rest + 1) "step" <> Text.pack ")",
          reaching = passingTo naming shown pass,
          taking = shortcutSteps naming shown pass,
          limit = bound,
          exhausted = Protocol.field "exhausted" pass == Just (R.Boolean True),
          bare = allPass (first : rest)
        }

-- | Why a pass can't be repeated more often, once tried, or that passing
-- stops short.
onlySo :: Repeatable -> Text.Text
onlySo pass
  | bare pass = Text.pack (if Text.null (reaching pass) then "This stops before the stack is empty." else "This is as far as one proposal can go.")
  | otherwise = Text.pack "This can only be repeated " <> timesOver (limit pass) <> Text.pack "."

-- | The pass of a proposal picked, by its place, and how many times: picks
-- of groups 0 and 1, the newest and once where nothing is.
proposed :: [Repeatable] -> Set.Set (Natural.Type.Natural, Natural.Type.Natural) -> Maybe (Natural.Type.Natural, Repeatable, Natural.Type.Natural)
proposed passes picked = do
  let pickOf g = fmap snd (Foldable.find ((== g) . fst) picked)
      which = Maybe.fromMaybe 0 (pickOf 0)
  pass <- Maybe.listToMaybe (List.genericDrop which passes)
  pure (which, pass, max 1 (min (limit pass) (Maybe.fromMaybe 1 (pickOf 1))))

-- | Where a shortcut may be stopped (CR 733.2b): each repeat, counted from
-- one, with the answers that stop it there, by what is on the stack then.
data Review = MkReview
  { -- | Who proposes what, and who has stopped it already.
    proposal :: Text.Text,
    -- | Each step of the pass in words.
    along :: [Text.Text],
    repeats :: Natural.Type.Natural,
    -- | Whether it is every player passing, which is done once.
    onlyPasses :: Bool,
    stops :: Map.Map Natural.Type.Natural [(R.Reply, Text.Text)]
  }

reviewing :: Naming.Naming -> PlayerView.PlayerView -> Request.Request -> Maybe Review
reviewing naming shown request = do
  let offer = Question.offer (Request.question request)
  Monad.guard (Question.kind (Request.question request) == Text.pack "ReviewShortcut")
  times <- Protocol.field "times" offer >>= Protocol.naturalOf
  steps <- Protocol.field "steps" offer >>= Protocol.arrayOf
  entries <- Protocol.field "entries" offer >>= Protocol.arrayOf
  let placeOf entry = (,) <$> (Protocol.field "repeat" entry >>= Protocol.naturalOf) <*> (Protocol.field "step" entry >>= Protocol.naturalOf)
      onStack n = passedAt naming shown offer (Maybe.listToMaybe (List.genericDrop n steps))
      -- Two chances with the same on the stack, told apart by their steps.
      worded places (i, n) =
        let label = onStack n
            alike = Foldable.length (filter ((== label) . onStack . snd) places) > 1
         in (R.Number i, label <> (if alike then Text.pack (", after step " <> show n) else Text.empty))
      proposer = foldMap (Offer.playerName naming) (Protocol.field "proposer" offer)
      already at = do
        (lap, n) <- placeOf at
        pure (Text.pack " " <> foldMap (Offer.playerName naming) (Protocol.field "player" at) <> Text.pack (if allPass steps then " would stop it " else " would stop it in repeat " <> show lap <> ", ") <> onStack n <> Text.pack ".")
  placed <- traverse (\(i, entry) -> fmap (\(lap, n) -> (lap, [(i, n)])) (placeOf entry)) (filter ((/= R.Null) . snd) (zip [0 ..] entries))
  pure
    MkReview
      { proposal = proposer <> (if allPass steps then Text.pack " wants everyone to pass" <> passingTo naming shown offer <> Text.pack "." else Text.pack " wants to repeat this " <> timesOver times <> Text.pack ".") <> Foldable.fold (Protocol.field "stopped" offer >>= already),
        along = shortcutSteps naming shown offer,
        repeats = times,
        onlyPasses = allPass steps,
        stops = fmap (\places -> fmap (worded places) places) (Map.fromListWith (flip (<>)) placed)
      }

-- | The repeat to stop picked, of those offered: group 1's pick, the first
-- where nothing is.
stopping :: Review -> Set.Set (Natural.Type.Natural, Natural.Type.Natural) -> Maybe (Natural.Type.Natural, [(R.Reply, Text.Text)])
stopping review picked = Monad.mplus (Foldable.find ((== 1) . fst) picked >>= \(_, lap) -> fmap ((,) lap) (Map.lookup lap (stops review))) (Map.lookupMin (stops review))

-- | A question answered by the index of one of its options: the mana a
-- source makes (CR 106.3), the mana spent on X (CR 107.3), or how to pay a
-- cost (CR 601.2b), or where to stop a shortcut (CR 733.2b); its heading and each option's label.
indexed :: Naming.Naming -> PlayerView.PlayerView -> Request.Request -> Maybe (Text.Text, [Text.Text])
indexed naming shown request =
  let offer = Question.offer (Request.question request)
      self = foldMap (Offer.objectName shown) (Protocol.field "source" offer)
      symbols :: [ManaType.ManaType] -> Text.Text
      symbols = foldMap (\t -> Text.pack "{" <> Wording.manaType t <> Text.pack "}")
   in case Text.unpack (Question.kind (Request.question request)) of
        "ChooseManaYield" -> do
          yields <- Protocol.field "yields" offer >>= Offer.decoded (Common.list (Common.list Codec.ManaType.codec))
          Just (Text.pack "Choose the mana " <> self <> Text.pack " makes.", fmap symbols yields)
        "ChooseManaSpentOnX" -> do
          shares <- Protocol.field "shares" offer >>= Offer.decoded (Common.list (Common.list Codec.ManaType.codec))
          Just (Text.pack "Choose the mana you spent on X for " <> self <> Text.pack ".", fmap symbols shares)
        "ChooseCost" -> do
          costs <- Protocol.field "costs" offer >>= Protocol.arrayOf
          let keywords = foldMap (fmap (Offer.decoded Codec.Keyword.codec)) (Protocol.field "keywords" offer >>= Protocol.arrayOf) <> repeat Nothing
              -- CR 702.152b: whose effect granted the instance, where the offer says.
              granters = foldMap (fmap (\granter -> Text.pack " from " <> Offer.objectName shown granter <$ Offer.objectOf granter)) (Protocol.field "granters" offer >>= Protocol.arrayOf) <> repeat Nothing
              -- CR 719.3: a prototyped cast another keyword offers, where the offer says.
              prototyped = foldMap (fmap (\told -> if told == R.Boolean True then Text.pack ", prototyped" else Text.empty)) (Protocol.field "prototyped" offer >>= Protocol.arrayOf) <> repeat Text.empty
              named cost keyword granter framed = Offer.candidateName self cost <> foldMap (\k -> Text.pack " (" <> Wording.spaced (Text.pack (Codec.Keyword.tagOf k)) <> Foldable.fold granter <> framed <> Text.pack ")") keyword
          Just (Text.pack "Choose how to pay for " <> self <> Text.pack ".", List.zipWith4 named costs keywords granters prototyped)
        "ReviewShortcut" -> do
          review <- reviewing naming shown request
          let labelled (lap, places) = fmap (\(_, label) -> Text.pack (if onlyPasses review then "Stop it " else "Stop it in repeat " <> show lap <> ", ") <> label) places
          Just (proposal review <> Text.pack " " <> Text.intercalate (Text.pack ", ") (along review) <> Text.pack ".", Text.pack "Accept" : Foldable.concatMap labelled (Map.toAscList (stops review)))
        _ -> Nothing

-- | How many options a label shared by some stands for (collapsed).
many :: Int -> Text.Text
many n = if n > 1 then Text.pack (" \x00d7" <> show n) else Text.empty

-- | CR 702.52a: a draw that may be a dredge instead: the draw, then each card
-- with how many it mills, those the seat can't tell apart once, for the first.
dredges :: PlayerView.PlayerView -> Request.Request -> Maybe ((R.Reply, Text.Text), [(R.Reply, Text.Text)])
dredges shown request = do
  Monad.guard (Question.kind (Request.question request) == Text.pack "ChooseDredge")
  offered <- Protocol.field "options" (Question.offer (Request.question request)) >>= Protocol.arrayOf
  pure
    ( (R.Null, Text.pack "Draw"),
      do
        (option : _, label, count) <-
          collapsed
            (const True)
            ( do
                option@(R.Array [card, R.Number n]) <- offered
                pure (option, Text.pack "Dredge " <> Offer.objectName shown card <> Text.pack (" (mill " <> show n <> ")"))
            )
        pure (option, label <> many count)
    )

-- | Card options in a stated order and the line saying it: as the seat's
-- latest look showed them where they are all among it, since there the order
-- is what was seen (CR 701.20e), else by name; options not all cards, or
-- fewer than two, as offered, saying nothing.
arranged :: PlayerView.PlayerView -> [(R.Reply, Text.Text)] -> ([(R.Reply, Text.Text)], Maybe Text.Text)
arranged shown labelled = case traverse (Offer.objectOf . fst) labelled of
  Just oids@(_ : _ : _) -> case latestLook shown of
    Just (looked, _)
      | Foldable.all (\x -> Foldable.elem x looked) oids ->
          (List.sortOn (\(option, _) -> Offer.objectOf option >>= (\x -> List.elemIndex x looked)) labelled, Just (Text.pack "In the order you looked at them."))
    _ -> (List.sortOn (Text.toCaseFold . snd) labelled, Just (Text.pack "Sorted by name."))
  _ -> (labelled, Nothing)

-- | Options by label, each shareable label once with every shareable option
-- bearing it, in the order labels first appear, and every other option
-- alone; the label's count is the third part.
collapsed :: (a -> Bool) -> [(a, Text.Text)] -> [([a], Text.Text, Int)]
collapsed shareable labelled =
  let keyed = do
        (i, (x, label)) <- zip [0 :: Int ..] labelled
        pure (if shareable x then Left label else Right i, (x, label))
   in do
        key <- ListUtils.nubOrd (fmap fst keyed)
        let xs = fmap snd (filter (\(k, _) -> k == key) keyed)
        (_, label) : _ <- [xs]
        pure (fmap fst xs, label, Foldable.length xs)

-- | CR 701.20e: the cards the seat's latest look showed it, in the order
-- looked at, and whether that look is the last thing the seat saw happen;
-- Nothing where the seat saw no look.
latestLook :: PlayerView.PlayerView -> Maybe ([ObjectId.ObjectId], Bool)
latestLook shown =
  let card entry = case LoggedEvent.event entry of
        GameEvent.Looked l -> Just (Looked.card l)
        _ -> Nothing
      newest = reverse (Wording.witnessed shown)
      run = takeWhile (Maybe.isJust . card) (dropWhile (Maybe.isNothing . card) newest)
   in if Foldable.null run then Nothing else Just (ListUtils.nubOrd (reverse (Maybe.mapMaybe card run)), Maybe.isJust (card =<< Maybe.listToMaybe newest))

-- | The cards a choice among cards is among, where none is on the
-- battlefield or the stack, whose tiles the table already shows: every card
-- the latest look showed, where the options are among them, else the
-- options.
amongCards :: PlayerView.PlayerView -> [R.Reply] -> Maybe [ObjectId.ObjectId]
amongCards shown options' = do
  oids <- traverse Offer.objectOf options'
  Monad.guard (not (Foldable.null oids) && Foldable.all (maybe True ((\x -> Foldable.notElem x [Zone.Battlefield, Zone.Stack]) . fst) . Wording.located shown) oids)
  pure $ case latestLook shown of
    Just (looked, _) | Foldable.all (\x -> Foldable.elem x looked) oids -> looked
    _ -> oids

-- | Cards as tiles beside a question, each cued so.
looking :: Naming.Naming -> PlayerView.PlayerView -> [ObjectId.ObjectId] -> (ObjectView.ObjectView -> Card.Cue Event) -> Html.Html Event
looking naming shown oids cue =
  Element.el
    "div"
    ["seen", "among"]
    []
    ( do
        oid <- oids
        Just o <- [Wording.recalled shown oid]
        pure (Card.tile naming shown (cue o) o)
    )

-- | A tile answering with the reply given for its object, if any, else
-- opening its sheet; previewing its sheet either way.
answering :: (ObjectId.ObjectId -> Maybe R.Reply) -> ObjectView.ObjectView -> Card.Cue Event
answering answer o =
  let oid = ObjectView.object o
   in (maybe (reader [] oid) (\reply -> Card.MkCue ["choosable"] (MkAnswer reply) Nothing Nothing []) (answer oid)) {Card.peek = Just (previews oid)}

-- | What a resting pointer, its leaving, and a long press or right click send
-- for an object (Card.peek).
previews :: ObjectId.ObjectId -> (Event, Event, Event)
previews oid = (MkPeek oid, MkUnpeek, MkRead oid)

-- | An object with a sheet to read, as the view shows or last showed it: none
-- for one the seat never saw, or a back (Card.hidden).
readable :: PlayerView.PlayerView -> ObjectId.ObjectId -> Maybe ObjectView.ObjectView
readable shown = Monad.mfilter (not . Card.hidden) . Wording.recalled shown

-- | An option standing for an object: read from it as from a tile
-- (Card.peeking), and by the button at the row's end.
withReader :: PlayerView.PlayerView -> ObjectView.ObjectView -> Html.Html Event -> Html.Html Event
withReader shown o option =
  let oid = ObjectView.object o
      peeked = case option of
        Html.MkElement node -> Html.MkElement node {Html.attributes = Html.attributes node <> Seq.fromList (Card.peeking (reader [] oid) {Card.peek = Just (previews oid)})}
        Html.MkText _ -> option
   in Element.el "div" ["readable"] [] [peeked, readButton shown o]

-- | The button opening an object's sheet, which page.js does not number.
readButton :: PlayerView.PlayerView -> ObjectView.ObjectView -> Html.Html Event
readButton shown o =
  Element.el
    "button"
    ["read", "reads"]
    [Element.attr "type" (Text.pack "button"), Element.attr "aria-label" (Text.pack "Read " <> Wording.nameOf shown o), Element.on "click" (MkRead (ObjectView.object o))]
    [Icon.icon [] Icon.MkSeen]

-- | A label naming a player, the seat itself named as its table names it
-- (Parun.Web.Board's seats): "You (20 life)", not "Player 1 (20 life)".
asSeat :: Naming.Naming -> PlayerView.PlayerView -> Maybe PlayerId.PlayerId -> Text.Text -> Text.Text
asSeat naming shown who label = case who of
  Just p | Just p == PlayerView.viewer shown, Just rest <- Text.stripPrefix (Wording.player naming p) label -> Text.pack "You" <> rest
  _ -> label

-- | A word of information beside a question, which answers nothing.
nudge :: Text.Text -> Html.Html msg
nudge = nudging . Mana.rich

-- | 'nudge', its words already drawn.
nudging :: [Html.Html msg] -> Html.Html msg
nudging = Element.el "p" ["nudge"] [Element.attr "role" (Text.pack "note")]

-- | A button that is on or off, its state read aloud as aria-pressed (a
-- string, "mixed" where it stands for several options, some on), its
-- classes and attributes besides.
pressable :: [String] -> [Attribute.Attribute Event] -> String -> Event -> [Html.Html Event] -> Html.Html Event
pressable classes attrs state event = Element.el "button" classes ([Element.attr "type" (Text.pack "button")] <> attrs <> [Element.attr "aria-pressed" (Text.pack state), Element.on "click" event])

-- | A two-state button's aria-pressed.
pressedIf :: Bool -> String
pressedIf on = if on then "true" else "false"

button :: Event -> Text.Text -> Html.Html Event
button event label = control [] [] event (Mana.rich label)

-- | A button with these classes and attributes sending this event; one that
-- answers says what it is doing while the engine works on it (data-pending,
-- which style.css shows): `working` unless pendingAs or its event says more.
control :: [String] -> [Attribute.Attribute Event] -> Event -> [Html.Html Event] -> Html.Html Event
control classes attrs event =
  let pendingOf e = case e of
        MkAnswer _ -> Just working
        MkSubmit -> Just working
        MkTyped -> Just working
        MkAuto -> Just working
        MkSkip _ -> Just (Text.pack "Passing\x2026")
        _ -> Nothing
   in Element.el
        "button"
        classes
        ( [Element.attr "type" (Text.pack "button")]
            <> attrs
            <> ( do
                   Just label <- [pendingOf event]
                   pure (Element.attr "data-pending" label)
               )
            <> [Element.on "click" event]
        )

-- | What an answering button says while the engine works, wanting a word of
-- its own.
working :: Text.Text
working = Text.pack "Working\x2026"

-- | An answering button saying this while the engine works on it.
pendingAs :: Text.Text -> Html.Html Event -> Html.Html Event
pendingAs label html =
  let pending a = case a of
        Attribute.MkProperty name _ -> name == Text.pack "data-pending"
        Attribute.MkOn _ _ -> False
   in case html of
        Html.MkElement node -> Html.MkElement node {Html.attributes = fmap (\a -> if pending a then Element.attr "data-pending" label else a) (Html.attributes node)}
        Html.MkText _ -> html

-- | A button its key presses wherever it shows (page.js): a meaning's key,
-- the same from prompt to prompt, where page.js numbers the rest; "turn"
-- among its classes marks the one ending the turn, in the turn's colour.
shortcut :: [String] -> String -> Event -> Text.Text -> Html.Html Event
shortcut classes key event label = control classes [Element.attr "aria-keyshortcuts" (Text.pack key)] event (Mana.rich label)

-- | The button that answers, set apart from the rest.
primary :: Event -> Text.Text -> Html.Html Event
primary event label = control ["primary"] [] event (Mana.rich label)
