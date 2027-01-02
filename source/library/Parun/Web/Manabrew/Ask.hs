{-# LANGUAGE Safe #-}

-- | Each question the engine puts to a seat as a prompt of the Manabrew
-- protocol, and each response to it as the engine's answer. A question the
-- protocol has no one prompt for is asked as several.
module Parun.Web.Manabrew.Ask where

import qualified Control.Monad as Monad
import qualified Data.Containers.ListUtils as ListUtils
import qualified Data.Foldable as Foldable
import qualified Data.List as List
import qualified Data.List.NonEmpty as NonEmpty
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified Numeric.Natural as Natural.Type
import qualified Parun.Codec.Color as Codec.Color
import qualified Parun.Codec.ManaCost as Codec.ManaCost
import qualified Parun.Engine.Combat as Combat
import qualified Parun.Extra.Integer as Integer
import qualified Parun.Extra.Natural as Natural
import qualified Parun.Json.Pair as Pair
import qualified Parun.Json.String as String
import qualified Parun.Json.Value as Value
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.Play.Offer as Offer
import qualified Parun.Play.Protocol as Protocol
import qualified Parun.Play.Wording as Wording
import qualified Parun.Types.AbilityView as AbilityView
import qualified Parun.Types.AttackTarget as AttackTarget
import qualified Parun.Types.CardName as CardName
import qualified Parun.Types.Color as Color
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.ManaType as ManaType
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.ObjectView as ObjectView
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.PlayerView as PlayerView
import qualified Parun.Types.ProjectedCharacteristics as ProjectedCharacteristics
import qualified Parun.Types.Question as Question
import qualified Parun.Types.Reply as R
import qualified Parun.Types.Request as Request
import qualified Parun.Types.SeatView as SeatView
import qualified Parun.Web.Manabrew.View as View
import qualified Parun.Web.Manabrew.Wire as Wire
import qualified Parun.Web.Question as Question.Web

-- | One prompt: its PromptInput, and what a PromptOutput of its @type@ does.
data Ask = MkAsk
  { input :: Value.Value,
    respond :: Value.Value -> Either Wire.Problem Step
  }

-- | What a response leads to.
data Step
  = -- | The engine's answer, and what the seat said beyond it.
    MkAnswer Extra R.Reply
  | -- | Another prompt of the same question.
    MkNext Ask

-- | What a response says of questions the engine has yet to ask.
data Extra
  = MkPlain
  | -- | CR 508.1b: what each attacker declared attacks, by its id.
    MkAims (Map.Map ObjectId.ObjectId Text.Text)
  | -- | The rest of the cost is to be paid automatically.
    MkPayingOn
  | -- | Priority is to be passed again until this.
    MkPassing Until
  deriving (Eq, Show)

-- | How long a seat asked to pass for.
data Until
  = -- | Until this player's step of this name.
    MkStep PlayerId.PlayerId Text.Text
  | -- | Until these objects, the stack as it was, have left it.
    MkStack (Set.Set ObjectId.ObjectId)
  deriving (Eq, Show)

-- | A question to a seat whose board it is shown beside.
data Context = MkContext
  { board :: View.Board,
    -- | CR 201.4: the names it allows, where it is to name a card.
    nameable :: [CardName.CardName],
    request :: Request.Request
  }

offerOf :: Context -> R.Reply
offerOf = Question.offer . Request.question . request

kindOf :: Context -> String
kindOf = Text.unpack . Question.kind . Request.question . request

shownOf :: Context -> PlayerView.PlayerView
shownOf = View.shown . board

listAt :: String -> Context -> Maybe [R.Reply]
listAt key context = Protocol.field key (offerOf context) >>= Protocol.arrayOf

naturalAt :: String -> Context -> Maybe Natural.Type.Natural
naturalAt key context = Protocol.field key (offerOf context) >>= Protocol.naturalOf

-- | A question that is one answer away.
answer :: R.Reply -> Step
answer = MkAnswer MkPlain

-- | The prompt a question is asked as; Nothing for one the protocol cannot
-- ask.
ask :: Context -> Maybe Ask
ask context =
  let kind = kindOf context
      shown = shownOf context
   in case kind of
        _ | Foldable.elem kind ["PlayOrDraw", "ChooseStarter"] -> Just (startingPlayer context)
        "DeclareMulligan" -> Just (mulligan context)
        "Bottom" -> putBack context
        "ChooseAction" -> action context
        _ | Foldable.elem kind ["ChooseManaSource", "ChooseExtraManaSource"] -> payment context
        "DeclareAttackers" -> attack context
        "DeclareBlockers" -> block context
        "AssignCombatDamage" -> damage context
        "ChooseTargets" | Just asked <- targets context -> Just asked
        "ChooseProliferate" -> proliferate context
        "DeclareBands" -> bands context
        "ChooseTimeTravel" -> timeTravel context
        "ChooseCardName" -> cardName context
        -- The protocol has no free text, so the names a token may have are the
        -- one it falls back on and the reference's.
        "NameToken" -> cardName context
        "ChooseOptional" -> Just (boolean context (sourced context (Text.pack "use its optional effect?")) ("Exercises", "Yes") ("Declines", "No"))
        "ReverseManaAbilities" -> Just (boolean context (Text.pack "That action was reversed. Reverse the mana ability of " <> names context (Maybe.fromMaybe [] (listAt "sources" context)) <> Text.pack " too?") ("Exercises", "Yes") ("Declines", "No"))
        _
          | Just (asked, yes, no) <- Question.Web.yesOrNo (View.naming (View.table (board context))) shown (request context) -> Just (boolean context asked yes no)
          | Just (draw, cards) <- Question.Web.dredges shown (request context) -> Just (choosing context (heading context) (draw : cards) answer)
          | Just passes <- Question.Web.repeatables (View.naming (View.table (board context))) shown (request context) -> Just (proposal context passes)
          | Just (asked, labels) <- Question.Web.indexed (View.naming (View.table (board context))) shown (request context) -> Just (choosing context asked (zip (fmap R.Number [0 ..]) labels) answer)
          | Just asked <- triggers context -> Just asked
          | Just (asked, items) <- Question.Web.ordering (View.naming (View.table (board context))) (request context) -> Just (ordering context asked (fmap snd items))
          | Just ((asked, other), from) <- Question.Web.piles (request context) -> piles context asked other from
          | Just asked <- weighted context -> Just asked
          | Just chooser <- Question.Web.picker (View.naming (View.table (board context))) (request context) -> Just (picking context chooser)
          | Just asked <- options context -> Just asked
          | otherwise -> number context

-- Shapes ---------------------------------------------------------------------

-- | A PromptInput of this type.
prompting :: String -> [(String, Maybe Value.Value)] -> Value.Value
prompting kind fields = Wire.fields (("type", Just (Value.string kind)) : fields)

-- | A PromptPresentation; the description says why the last answer was
-- refused.
presentation :: Context -> Text.Text -> Maybe Value.Value
presentation context title =
  let naming = View.naming (View.table (board context))
      notes = Offer.memberNotes naming (shownOf context) (offerOf context) <> Offer.besideNotes naming (shownOf context) (offerOf context) <> foldMap pure (Request.problem (request context))
   in Just (titled title (Text.unwords notes <$ Monad.guard (not (Foldable.null notes))))

titled :: Text.Text -> Maybe Text.Text -> Value.Value
titled title description =
  Wire.fields
    [ ("title", Just (Value.text title)),
      ("description", fmap Value.text description),
      ("targets", Just (Value.array []))
    ]

texts :: [Text.Text] -> Maybe Value.Value
texts = Just . Value.array . fmap Value.text

-- | A question's source, then what is asked of it.
sourced :: Context -> Text.Text -> Text.Text
sourced context asked = foldMap (\source -> Offer.objectName (shownOf context) source <> Text.pack ": ") (Protocol.field "source" (offerOf context)) <> asked

names :: Context -> [R.Reply] -> Text.Text
names context = Text.intercalate (Text.pack " and ") . fmap (nameOf context)

nameOf :: Context -> R.Reply -> Text.Text
nameOf context = Offer.listedName (View.naming (View.table (board context))) (shownOf context)

-- | The CardDto of an object the seat sees, or has been shown: one it looked
-- at (Wording.recalled), or one the offer names to it as it looks.
cardOf :: Context -> ObjectId.ObjectId -> Maybe Value.Value
cardOf context oid =
  let told = Maybe.isJust (listAt "names" context) && Foldable.elem oid (foldMap (Maybe.mapMaybe Offer.objectOf) (listAt "from" context))
   in case View.cardOf (board context) oid of
        Just card -> Just card
        Nothing | told || Maybe.isJust (Wording.recalled (shownOf context) oid) -> View.shownCard (board context) oid
        Nothing -> Nothing

-- | What a question asks, in words.
heading :: Context -> Text.Text
heading context =
  let shown = shownOf context
      plain = Question.Web.capitalized (Question.kind (Request.question (request context)))
   in Maybe.fromMaybe
        (plain <> foldMap (\source -> Text.pack " for " <> Offer.objectName shown source) (Protocol.field "source" (offerOf context)))
        (Question.Web.headingOf (View.naming (View.table (board context))) shown (request context))

-- | Distinct ids of those offered, or why not.
among :: String -> [(Text.Text, a)] -> [Text.Text] -> Either Wire.Problem [a]
among what offered given
  | Natural.length (ListUtils.nubOrd given) /= Natural.length given = Wire.invalid ("the same " <> what <> " twice")
  | otherwise = maybe (Wire.invalid ("not a " <> what <> " on offer")) Right (traverse (\x -> lookup x offered) given)

-- | Refused unless so many are picked.
within :: Natural.Type.Natural -> Natural.Type.Natural -> Natural.Type.Natural -> Either Wire.Problem ()
within least most n =
  Monad.when (n < least || n > most) (Wire.invalid ("choose from " <> show least <> " to " <> show most <> ", not " <> show n))

boolean :: Context -> Text.Text -> (String, String) -> (String, String) -> Ask
boolean context asked yes no =
  MkAsk
    { input = prompting "chooseBoolean" [("presentation", presentation context asked), ("confirmLabel", Just (Value.string (snd yes))), ("denyLabel", Just (Value.string (snd no)))],
      respond = \output -> do
        Wire.typed "decision" output
        value <- Wire.at "value" Common.asBoolean output
        pure (answer (R.Text (Text.pack (fst (if value then yes else no)))))
    }

-- | Options to pick so many of, each once.
selection :: Value.Value -> [(a, Text.Text)] -> Natural.Type.Natural -> Natural.Type.Natural -> ([a] -> Either Wire.Problem Step) -> Ask
selection shownAs offered least most k =
  weighing shownAs (fmap (\(option, label) -> (option, label, 1, False)) offered) least most (k . fmap snd)

-- | Options with their weights and whether each may be picked again, to pick
-- from a least to a most total weight of, with each one's index.
weighing :: Value.Value -> [(a, Text.Text, Natural.Type.Natural, Bool)] -> Natural.Type.Natural -> Natural.Type.Natural -> ([(Natural.Type.Natural, a)] -> Either Wire.Problem Step) -> Ask
weighing shownAs offered least most k =
  MkAsk
    { input =
        prompting
          "chooseFromSelection"
          [ ("presentation", Just shownAs),
            ("options", Just (Value.array (fmap (\(_, label, weight, again) -> Value.object [Value.pair "label" (Value.text label), Value.pair "weight" (Wire.natural weight), Value.pair "canRepeat" (Value.boolean again)]) offered))),
            ("minTotal", Just (Wire.natural least)),
            ("maxTotal", Just (Wire.natural most))
          ],
      respond = \output -> do
        Wire.typed "selectionDecision" output
        given <- Wire.at "chosenIndices" (Wire.list Common.asInteger) output
        let at i = do
              n <- Integer.toNatural i
              option <- lookup n (zip [0 ..] offered)
              pure (n, option)
            repeatable (_, (_, _, _, again)) = again
        picked <- maybe (Wire.invalid "not an option on offer") Right (traverse at given)
        Monad.unless (Foldable.all (Foldable.any repeatable . at) (given List.\\ ListUtils.nubOrd given)) (Wire.invalid "the same option twice")
        within least most (Foldable.sum (fmap (\(_, (_, _, weight, _)) -> weight) picked))
        k (fmap (\(i, (option, _, _, _)) -> (i, option)) picked)
    }

-- | One option to pick: a color where every option is one, else cards where
-- the seat sees each, else by its label.
choosing :: Context -> Text.Text -> [(R.Reply, Text.Text)] -> (R.Reply -> Step) -> Ask
choosing context asked offered k =
  let shownAs = titled asked (Request.problem (request context))
      one picked = case picked of
        [option] -> Right (k option)
        _ -> Wire.invalid "choose one"
      (declining, cards) = List.partition ((== R.Null) . fst) offered
   in case traverse (Offer.decoded Codec.Color.codec . fst) offered of
        Just colors | not (Foldable.null colors) -> coloring shownAs (zip colors (fmap fst offered)) (Right . k)
        _
          | Foldable.length declining <= 1,
            Just asCards <- carding context shownAs (fmap fst cards) (if Foldable.null declining then 1 else 0) 1 (Right . k . Maybe.fromMaybe R.Null . Maybe.listToMaybe) ->
              asCards
          | otherwise -> selection shownAs offered 1 1 one

-- | CR 105.4: one color of these.
coloring :: Value.Value -> [(Color.Color, a)] -> (a -> Either Wire.Problem Step) -> Ask
coloring shownAs offered k =
  MkAsk
    { input = prompting "chooseColor" [("presentation", Just shownAs), ("validColors", texts (fmap (Wire.color . fst) offered)), ("amount", Just (Value.integer 1)), ("repeatAllowed", Just (Value.boolean False))],
      respond = \output -> do
        Wire.typed "colorDecision" output
        pairs <- Wire.at "chosenColors" Wire.members output
        counted <- Wire.reading (traverse (\p -> fmap ((,) (String.unwrap (Pair.name p))) (Common.asInteger (Pair.value p))) pairs)
        case filter ((/= 0) . snd) counted of
          [(color, 1)] | Just (_, option) <- Foldable.find ((== color) . Wire.color . fst) offered -> k option
          _ -> Wire.invalid "choose one color on offer"
    }

-- | Cards to pick so many of, where the seat sees every one.
carding :: Context -> Value.Value -> [R.Reply] -> Natural.Type.Natural -> Natural.Type.Natural -> ([R.Reply] -> Either Wire.Problem Step) -> Maybe Ask
carding context shownAs offered least most k = do
  oids <- traverse Offer.objectOf offered
  Monad.guard (not (Foldable.null oids))
  cards <- traverse (cardOf context) oids
  pure
    MkAsk
      { input = prompting "chooseCards" [("presentation", Just shownAs), ("cards", Just (Value.array cards)), ("min", Just (Wire.natural least)), ("max", Just (Wire.natural most))],
        respond = \output -> do
          Wire.typed "chooseCardsDecision" output
          given <- Wire.at "chosenCardIds" (Wire.list Common.asText) output
          picked <- among "card" (zip (fmap Wire.card oids) offered) given
          within least most (Natural.length picked)
          k picked
      }

-- | A number in a range.
numbering :: Value.Value -> Natural.Type.Natural -> Natural.Type.Natural -> Maybe Step -> (Natural.Type.Natural -> Either Wire.Problem Step) -> Ask
numbering shownAs least most cancelled k =
  MkAsk
    { input = prompting "chooseNumber" [("presentation", Just shownAs), ("min", Just (Wire.natural least)), ("max", Just (Wire.natural most))],
      respond = \output -> do
        Wire.typed "numberDecision" output
        given <- Wire.optional "chosenNumber" Common.asInteger output
        case (given, cancelled) of
          (Nothing, Just step) -> Right step
          (Nothing, Nothing) -> Left (Wire.MkProblem Wire.MkCancelNotAllowed (Text.pack "a number must be chosen"))
          (Just n, _) -> case Integer.toNatural n of
            Just chosen -> within least most chosen *> k chosen
            Nothing -> Wire.invalid "a number below zero"
    }

-- | Targets to pick so many of, `before` being picked already for the same
-- spell or ability.
--
-- What each target is for is not implemented: a choice offering anything of
-- another player's is sent as hostile, any other as friendly (#10207).
targeting :: Context -> Text.Text -> [(R.Reply, Value.Value)] -> Natural.Type.Natural -> Natural.Type.Natural -> Natural.Type.Natural -> ([R.Reply] -> Either Wire.Problem Step) -> Ask
targeting context asked offered least most before k =
  let shown = shownOf context
      others reply = Foldable.any ((/= PlayerView.viewer shown) . Just) (Foldable.asum [Offer.recipientPlayer reply, objectIn reply >>= Wording.seatOf shown])
      hostile = Foldable.any (others . fst) offered
      withdrawal = Question.withdraw (Request.question (request context))
   in MkAsk
        { input =
            prompting
              "chooseBoardTargets"
              [ ("presentation", presentation context asked),
                ("candidates", Just (Value.array (fmap snd offered))),
                ("hostile", Just (Value.boolean hostile)),
                ("intent", Just (Value.string (if hostile then "hostile" else "friendly"))),
                ("minTargets", Just (Wire.natural least)),
                ("maxTargets", Just (Wire.natural most)),
                ("chosenTargets", Just (Wire.natural before)),
                ("cancellable", Just (Value.boolean (Maybe.isJust withdrawal)))
              ],
          respond = \output -> do
            tag <- Wire.tag output
            if tag == Text.pack "cancel"
              then cancelling withdrawal
              else do
                Wire.typed "boardTargets" output
                given <- Wire.at "chosen" (Wire.list (\ref -> Common.asObject ref >>= Common.field "id" >>= Common.asText)) output
                picked <- among "target" (fmap (\(reply, _) -> (idOf reply, reply)) offered) given
                within least most (Natural.length picked)
                k picked
        }

-- | CR 734.1: taking back what is being announced, where the engine lets it.
cancelling :: Maybe R.Reply -> Either Wire.Problem Step
cancelling = maybe (Left (Wire.MkProblem Wire.MkCancelNotAllowed (Text.pack "this can't be cancelled"))) (Right . answer)

-- | The object an object's or a recipient's reply names.
objectIn :: R.Reply -> Maybe ObjectId.ObjectId
objectIn reply = Foldable.asum [Offer.objectOf reply, Offer.recipientObject reply]

-- | The id of what an object's or a recipient's reply names; empty for a pile
-- (CR 406.4) and a tracker.
idOf :: R.Reply -> Text.Text
idOf reply = Foldable.fold (Foldable.asum [fmap Wire.card (objectIn reply), fmap Wire.player (Offer.recipientPlayer reply)])

-- | A TargetRef to what a reply names; Nothing for a pile or a tracker, neither
-- having an id.
refTo :: Context -> R.Reply -> Maybe Value.Value
refTo context reply =
  let onStack oid = Foldable.any ((== oid) . ObjectView.object) (PlayerView.stack (shownOf context))
      ref kind name = Value.object [Value.pair "kind" (Value.string kind), Value.pair "id" (Value.text name)]
   in Foldable.asum
        [ fmap (\oid -> ref (if onStack oid then "spell" else "card") (Wire.card oid)) (objectIn reply),
          fmap (ref "player" . Wire.player) (Offer.recipientPlayer reply)
        ]

-- Before the game ------------------------------------------------------------

-- | CR 103.1.
startingPlayer :: Context -> Ask
startingPlayer context =
  let question = Request.question (request context)
      seats = NonEmpty.toList (View.seats (View.table (board context)))
      reply pid
        | kindOf context == "ChooseStarter" = R.Text (Text.pack (show (PlayerId.unwrap pid)))
        | otherwise = R.Text (Text.pack (if pid == Question.seat question then "Play" else "Draw"))
   in MkAsk
        { input = prompting "chooseStartingPlayer" [("playerIds", texts (fmap Wire.player seats))],
          respond = \output -> do
            Wire.typed "chooseStartingPlayerDecision" output
            given <- Wire.at "playerId" Common.asText output
            chosen <- among "player" (fmap (\pid -> (Wire.player pid, pid)) seats) [given]
            maybe (Wire.invalid "choose a player") (Right . answer . reply) (Maybe.listToMaybe chosen)
        }

-- | The deciding seat's hand.
hand :: Context -> [Text.Text]
hand context = do
  seat <- PlayerView.seats (shownOf context)
  Monad.guard (Just (SeatView.player seat) == PlayerView.viewer (shownOf context))
  fmap (Wire.card . ObjectView.object) (SeatView.hand seat)

-- | CR 103.5.
mulligan :: Context -> Ask
mulligan context =
  MkAsk
    { input = prompting "mulligan" [("handCardIds", texts (hand context)), ("mulliganCount", Just (Wire.natural (Maybe.fromMaybe 0 (naturalAt "taken" context))))],
      respond = \output -> do
        Wire.typed "mulliganDecision" output
        keep <- Wire.at "keep" Common.asBoolean output
        pure (answer (R.Text (Text.pack (if keep then "Keep" else "Mulligan"))))
    }

putBack :: Context -> Maybe Ask
putBack context = do
  from <- listAt "from" context
  count <- naturalAt "count" context
  oids <- traverse Offer.objectOf from
  cards <- traverse (cardOf context) oids
  pure
    MkAsk
      { input = prompting "mulliganPutBack" [("handCardIds", texts (fmap Wire.card oids)), ("cards", Just (Value.array cards)), ("count", Just (Wire.natural count))],
        respond = \output -> do
          Wire.typed "mulliganPutBackDecision" output
          given <- Wire.at "cardIds" (Wire.list Common.asText) output
          picked <- among "card" (zip (fmap Wire.card oids) from) given
          within count count (Natural.length picked)
          pure (answer (R.Array picked))
      }

-- Priority and mana ----------------------------------------------------------

-- | CR 117.1: what the seat may do with priority, each by its place in the
-- offer.
--
-- An action of no object's, paying life for mana (CR 116.2c) or putting a
-- companion into hand (CR 702.139c), or proposing a shortcut (CR 733.2a), is
-- not implemented: every action the protocol has names a card (#10207). Passing on through combat (@until@'s
-- throughCombat) is not implemented either: the seat is still asked to declare
-- attackers (#10207).
action :: Context -> Maybe Ask
action context = do
  offered <- Protocol.arrayOf (offerOf context)
  let entries = Maybe.mapMaybe (\(i, option) -> fmap ((,) (Text.pack ("act-" <> show i), i)) (available context (Text.pack ("act-" <> show i)) option)) (zip [0 :: Int ..] offered)
      stack = Set.fromList (fmap ObjectView.object (PlayerView.stack (shownOf context)))
  pure
    MkAsk
      { input = prompting "chooseAction" [("actions", Just (Value.array (fmap snd entries)))],
        respond = \output -> do
          tag <- Wire.tag output
          case Text.unpack tag of
            "act" -> acting (fmap (\((name, i), _) -> (name, answer (R.Number (toInteger i)))) entries) output
            _ -> do
              Wire.typed "pass" output
              -- CR 733.2c: whoever stopped a shortcut may not.
              pass <- maybe (Wire.invalid "you may not pass here") (Right . R.Number . toInteger) (List.findIndex Question.Web.isPass offered)
              exhausting <- Wire.optional "exhaustStack" Common.asBoolean output
              until' <- Wire.optional "until" Right output
              extra <- case until' of
                Just target -> do
                  player <- Wire.at "playerId" Common.asText target
                  step <- Wire.at "phase" Common.asText target
                  pid <- maybe (Wire.invalid "no such player") Right (Foldable.find ((== player) . Wire.player) (NonEmpty.toList (View.seats (View.table (board context)))))
                  Monad.when (Maybe.isNothing (View.phaseNamed step)) (Wire.invalid "no such phase")
                  pure (MkPassing (MkStep pid step))
                Nothing
                  | exhausting == Just True && not (Set.null stack) -> pure (MkPassing (MkStack stack))
                  | otherwise -> pure MkPlain
              pure (MkAnswer extra pass)
      }

-- | CR 733.2a: the pass to repeat, or none, then how many times.
proposal :: Context -> [Question.Web.Repeatable] -> Ask
proposal context passes =
  let whichever = fmap (\(i, pass) -> (Just (i, pass), Question.Web.called pass)) (zip [0 :: Integer ..] passes)
      counting (i, pass) = numbering (titled (Text.pack "Repeat it how many times?") (Question.Web.onlySo pass <$ Monad.guard (Question.Web.exhausted pass))) 1 (Question.Web.limit pass) Nothing (\n -> Right (answer (R.Array [R.Number i, R.Number (toInteger n)])))
   in selection (titled (Text.pack "Choose what to repeat.") (Request.problem (request context))) (whichever <> [(Nothing, Text.pack "Never mind")]) 1 1 $ \picked -> case picked of
        [option] -> Right (maybe (answer R.Null) (MkNext . counting) option)
        _ -> Wire.invalid "choose one"

-- | CR 201.4: a card's name, picked from every one allowed: the protocol has no
-- prompt for typed text. Nothing where none is allowed.
cardName :: Context -> Maybe Ask
cardName context = do
  Monad.guard (not (Foldable.null (nameable context)))
  pure . selection (titled (heading context) (Request.problem (request context))) (fmap (\name -> (R.Text (CardName.unwrap name), CardName.unwrap name)) (nameable context)) 1 1 $ \picked -> case picked of
    [name] -> Right (answer name)
    _ -> Wire.invalid "one name must be chosen"

-- | An action by its id.
acting :: [(Text.Text, Step)] -> Value.Value -> Either Wire.Problem Step
acting offered output = do
  given <- Wire.at "actionId" Common.asText output
  maybe (Left (Wire.MkProblem Wire.MkUnknownActionId (Text.pack "no such action: " <> given))) Right (lookup given offered)

-- | An AvailableAction; Nothing for passing, and for an action of no object's.
available :: Context -> Text.Text -> R.Reply -> Maybe Value.Value
available context name option = do
  oid <- Protocol.field "object" option >>= Offer.objectOf
  let kind = foldMap Text.unpack (Question.Web.actionOf option)
      label = Offer.actionName (Just (View.naming (View.table (board context)))) (shownOf context) option
      common = [("id", Just (Value.text name)), ("cardId", Just (Value.text (Wire.card oid)))]
  pure . Wire.fields $
    common
      <> if Foldable.elem kind ["Cast", "PlayLand"]
        then
          [ ("type", Just (Value.string "cast")),
            ("mode", Just (Value.object [Value.pair "type" (Value.string "normal")])),
            ("label", Just (Value.text label))
          ]
        else
          [ ("type", Just (Value.string "activateAbility")),
            ("abilityIndex", Just (Wire.natural (Maybe.fromMaybe 0 (Protocol.field "ability" option >>= Protocol.naturalOf)))),
            ("description", Just (Value.text label)),
            ("isManaAbility", Just (Value.boolean (Question.Web.isManaAbility option)))
          ]

-- | CR 601.2g-h: a source to tap for the cost, or paying with what the pool
-- holds once that covers it.
payment :: Context -> Maybe Ask
payment context = do
  sources <- listAt "sources" context >>= traverse Offer.manaSource
  let shown = shownOf context
      covered = kindOf context == "ChooseExtraManaSource"
      withdrawal = Question.withdraw (Request.question (request context))
      -- CR 118.3: stopping short leaves the cost unpaid.
      stopping = if covered then withdrawal else Just (Maybe.fromMaybe R.Null withdrawal)
      paid = fmap (\o -> maybe (ObjectView.object o) (Maybe.fromMaybe (ObjectView.object o) . AbilityView.source) (ObjectView.ability o)) (Maybe.listToMaybe (PlayerView.stack shown))
      actions = do
        (i, (source, makes)) <- zip [0 :: Int ..] sources
        Just oid <- [Offer.objectOf source]
        let name = Text.pack ("act-" <> show i)
        pure
          ( name,
            source,
            Wire.fields
              [ ("id", Just (Value.text name)),
                ("type", Just (Value.string "activateManaAbility")),
                ("cardId", Just (Value.text (Wire.card oid))),
                ("abilityIndex", Just (Value.integer 0)),
                ("description", Just (Value.text (Text.pack "Tap " <> nameOf context source <> Text.pack " for mana"))),
                ("isManaAbility", Just (Value.boolean True)),
                ("producedMana", fmap produced (alone makes))
              ]
          )
  pure
    MkAsk
      { input =
          prompting
            "payManaCost"
            [ ("presentation", presentation context (Text.pack "Pay a mana cost")),
              ("cardId", Just (Value.text (foldMap Wire.card paid))),
              ("cardName", Just (Value.text (foldMap (Wording.named shown) paid))),
              ("manaCost", Just (Value.text (foldMap Wording.manaCost (Protocol.field "cost" (offerOf context) >>= Offer.decoded Codec.ManaCost.codec)))),
              ("canConfirmFromPool", Just (Value.boolean covered)),
              ("cancellable", Just (Value.boolean (Maybe.isJust stopping))),
              ("actions", Just (Value.array (fmap (\(_, _, value) -> value) actions)))
            ],
        respond = \output -> do
          tag <- Wire.tag output
          case Text.unpack tag of
            "act" -> acting (fmap (\(name, source, _) -> (name, answer source)) actions) output
            "cancel" -> cancelling stopping
            _ -> do
              Wire.typed "pay" output
              automatic <- Wire.at "auto" Common.asBoolean output
              case Question.Web.auto (request context) of
                _ | covered -> Right (answer R.Null)
                Just source | automatic -> Right (MkAnswer MkPayingOn source)
                _ -> Wire.invalid (if automatic then "this can't be paid automatically: choose a source" else "the mana pool doesn't cover this cost")
      }

-- | A source's one yield, where every activation of it makes the same.
alone :: [[ManaType.ManaType]] -> Maybe [ManaType.ManaType]
alone makes = case ListUtils.nubOrd makes of
  [one] -> Just one
  _ -> Nothing

produced :: [ManaType.ManaType] -> Value.Value
produced makes =
  Value.array (fmap (\(color, n) -> Value.object [Value.pair "color" (Value.text color), Value.pair "amount" (Wire.natural n)]) (Map.toList (Map.fromListWith (+) (fmap (\t -> (Wire.manaType t, 1)) makes))))

-- Combat ---------------------------------------------------------------------

-- | CR 508.1a-b: the attackers and what each attacks, which the engine asks
-- one after the other (MkAims).
attack :: Context -> Maybe Ask
attack context = do
  offered <- listAt "attackers" context
  oids <- traverse Offer.objectOf offered
  let gs = View.game (board context)
      shown = shownOf context
      attackable = Combat.declarableTargets gs
      barred = Combat.barredAnnouncements oids gs
      required = foldMap (Maybe.mapMaybe Offer.objectOf) (listAt "required" context)
      validFor oid = filter (\target -> Set.notMember (oid, target) barred) attackable
      attacker oid =
        Value.object
          [ Value.pair "attackerId" (Value.text (Wire.card oid)),
            Value.pair "validTargetIds" (Value.array (fmap (Value.text . View.attackTarget) (validFor oid))),
            Value.pair "mustAttack" (Value.boolean (Foldable.elem oid required))
          ]
      described target = case target of
        AttackTarget.OfPlayer pid -> ("player", Wording.player (View.naming (View.table (board context))) pid)
        AttackTarget.OfPlaneswalker oid -> ("planeswalker", Wording.named shown oid)
        AttackTarget.OfBattle oid -> ("battle", Wording.named shown oid)
      targetOption target =
        let (kind, label) = described target
         in Value.object [Value.pair "id" (Value.text (View.attackTarget target)), Value.pair "label" (Value.text label), Value.pair "kind" (Value.string kind)]
  pure
    MkAsk
      { input = prompting "chooseAttackers" [("attackers", Just (Value.array (fmap attacker oids))), ("attackTargets", Just (Value.array (fmap targetOption attackable))), ("error", fmap Value.text (Request.problem (request context)))],
        respond = \output -> do
          Wire.typed "declareAttackers" output
          given <- Wire.at "assignments" (Wire.list (paired "attackerId" "targetId")) output
          attacking <- among "attacker" (zip (fmap Wire.card oids) (zip oids offered)) (fmap fst given)
          let aims = zip (fmap fst attacking) (fmap snd given)
          Monad.unless (Foldable.all (\(oid, target) -> Foldable.elem target (fmap View.attackTarget (validFor oid))) aims) (Wire.invalid "not something that creature can attack")
          pure (MkAnswer (MkAims (Map.fromList aims)) (R.Array (fmap snd attacking)))
      }

-- | An object's two ids.
paired :: String -> String -> Value.Value -> Either Text.Text (Text.Text, Text.Text)
paired one other value = do
  pairs <- Common.asObject value
  (,) <$> (Common.field one pairs >>= Common.asText) <*> (Common.field other pairs >>= Common.asText)

-- | CR 509.1a.
--
-- The bounds an effect puts on an attacker's blockers are not implemented bar
-- menace's (CR 702.111b), nor is one that must be blocked: the engine refuses
-- an illegal block with why (#10207).
block :: Context -> Maybe Ask
block context = do
  blockers <- Question.Web.blockOffer (offerOf context)
  attackers <- listAt "attackers" context >>= traverse Offer.objectOf
  let blockersOf oid = fmap fst (filter (Foldable.elem (Just oid) . fmap Offer.objectOf . snd) blockers)
      attacker oid =
        Value.object
          [ Value.pair "attackerId" (Value.text (Wire.card oid)),
            Value.pair "validBlockerIds" (Value.array (fmap (Value.text . idOf) (blockersOf oid))),
            Value.pair "minBlockers" (Value.integer (if has Keyword.Menace context oid then 2 else 1)),
            Value.pair "mustBeBlocked" (Value.boolean False)
          ]
  pure
    MkAsk
      { input = prompting "chooseBlockers" [("attackers", Just (Value.array (fmap attacker attackers))), ("availableBlockerIds", texts (fmap (idOf . fst) blockers)), ("error", fmap Value.text (Request.problem (request context)))],
        respond = \output -> do
          Wire.typed "declareBlockers" output
          given <- Wire.at "assignments" (Wire.list (paired "blockerId" "attackerId")) output
          let legal = do
                (blocker, blockable) <- blockers
                attacked <- blockable
                pure ((idOf blocker, idOf attacked), (blocker, attacked))
          Monad.when (Natural.length (ListUtils.nubOrd given) /= Natural.length given) (Wire.invalid "the same block twice")
          chosen <- maybe (Wire.invalid "not a block on offer") Right (traverse (\x -> lookup x legal) given)
          pure . answer . R.Array $ do
            (blocker, _) <- blockers
            let blocked = fmap snd (filter ((== blocker) . fst) chosen)
            Monad.guard (not (Foldable.null blocked))
            pure (R.Array [blocker, R.Array blocked])
      }

has :: Keyword.Keyword -> Context -> ObjectId.ObjectId -> Bool
has keyword context oid =
  Foldable.any (Map.member keyword . ProjectedCharacteristics.keywords) (Map.lookup oid (Wording.objects (shownOf context)) >>= ObjectView.characteristics)

-- | CR 510.1c-d: a creature's combat damage among what it may be assigned to:
-- what it attacks, if it may be, apart from the creatures.
damage :: Context -> Maybe Ask
damage context = do
  (lethal, total) <- Question.Web.damageOf (request context)
  source <- Protocol.field "source" (offerOf context) >>= Offer.objectOf
  let offered = fmap fst lethal
      attacked = fmap View.attackTarget (Map.lookup source (PlayerView.attackers (shownOf context)))
      (defenders, creatures) = List.partition (\r -> Maybe.isJust (Offer.recipientPlayer r) || Just (idOf r) == attacked) offered
      entry value = do
        pairs <- Common.asObject value
        (,) <$> (Common.field "assigneeId" pairs >>= Common.asText) <*> (Common.field "damage" pairs >>= Common.asInteger)
  pure
    MkAsk
      { input =
          prompting
            "chooseCombatDamageAssignment"
            [ ("attackerId", Just (Value.text (Wire.card source))),
              ("blockerIds", texts (fmap idOf creatures)),
              ("defenderId", fmap (Value.text . idOf) (Maybe.listToMaybe defenders)),
              ("totalDamage", Just (Wire.natural total)),
              ("attackerHasDeathtouch", Just (Value.boolean (has Keyword.Deathtouch context source)))
            ],
        respond = \output -> do
          Wire.typed "combatDamageAssignmentDecision" output
          given <- Wire.at "assignments" (Wire.list entry) output
          recipients <- among "recipient" (fmap (\r -> (idOf r, r)) offered) (fmap fst given)
          Monad.when (Foldable.any ((< 0) . snd) given || Foldable.sum (fmap snd given) /= toInteger total) (Wire.invalid ("the damage must add up to " <> show total))
          pure . answer . R.Array $ do
            (recipient, (_, n)) <- zip recipients given
            Monad.guard (n > 0)
            pure (R.Array [recipient, R.Number n])
      }

-- | CR 702.22c: a band at a time, until none is chosen.
bands :: Context -> Maybe Ask
bands context =
  let go :: [R.Reply] -> [R.Reply] -> Maybe Ask
      go banded left =
        carding context (titled (Text.pack "Choose attackers to band together, or none when done") (Request.problem (request context))) left 0 (Natural.length left) $ \picked -> case picked of
          [] -> Right (answer (R.Array banded))
          [_] -> Wire.invalid "a band is two or more creatures"
          _ ->
            let formed = banded <> [R.Array picked]
             in Right (maybe (answer (R.Array formed)) MkNext (go formed (left List.\\ picked)))
   in listAt "among" context >>= go []

-- Everything else ------------------------------------------------------------

-- | CR 601.2c: a prompt per slot; Nothing where a slot offers a pile, which
-- has no id.
targets :: Context -> Maybe Ask
targets context = do
  (source, slots) <- Offer.slotsOf (Request.question (request context))
  refs <- traverse (\(slot, wanted, legal) -> fmap (\shownAs -> (slot, wanted, zip legal shownAs)) (traverse (refTo context) legal)) slots
  let title wanted slot = Text.pack "Choose " <> Wording.count wanted "target" <> Text.pack " for " <> Offer.objectName (shownOf context) source <> foldMap (\t -> if t == Text.pack "target" then Text.empty else Text.pack " (" <> Wording.spaced t <> Text.pack ")") (Offer.textOf slot)
      go :: Natural.Type.Natural -> [R.Reply] -> [(R.Reply, Natural.Type.Natural, [(R.Reply, Value.Value)])] -> Step
      go before chosen left = case left of
        [] -> answer (R.Array chosen)
        (slot, wanted, legal) : rest ->
          let n = min wanted (Natural.length legal)
              filled picked = chosen <> [R.Array [slot, R.Array picked]]
           in if n == 0
                then go before (filled []) rest
                else MkNext (targeting context (title n slot) legal n n before (\picked -> Right (go (before + n) (filled picked) rest)))
  case go 0 [] refs of
    MkNext asked -> Just asked
    MkAnswer _ _ -> Nothing

-- | CR 701.34a: any number of permanents and players.
proliferate :: Context -> Maybe Ask
proliferate context = do
  offered <- listAt "among" context
  refs <- traverse (refTo context) offered
  let players picked = do
        R.Array [_, pid] <- picked
        pure pid
  pure (targeting context (heading context) (zip offered refs) 0 (Natural.length offered) 0 (\picked -> Right (answer (R.Array [R.Array (filter (Maybe.isJust . Offer.objectOf) picked), R.Array (players picked)]))))

-- | CR 701.56a: what each object gets, one at a time.
timeTravel :: Context -> Maybe Ask
timeTravel context =
  let go :: [R.Reply] -> [R.Reply] -> Step
      go chosen left = case left of
        [] -> answer (R.Array chosen)
        candidate : rest ->
          MkNext
            ( selection
                (titled (nameOf context candidate <> Text.pack ": add or remove a time counter?") (Request.problem (request context)))
                [(Nothing, Text.pack "Leave it"), (Just "Add", Text.pack "Add one"), (Just "Remove", Text.pack "Remove one")]
                1
                1
                (\picked -> Right (go (chosen <> (Maybe.catMaybes picked >>= \tag -> [R.Array [candidate, R.Text (Text.pack tag)]])) rest))
            )
   in do
        offered <- listAt "among" context
        case go [] offered of
          MkNext asked -> Just asked
          MkAnswer _ _ -> Nothing

-- | CR 603.3b: the triggered abilities, the first to resolve first, which is
-- the last put on the stack; Nothing where the seat does not see a source.
triggers :: Context -> Maybe Ask
triggers context = do
  Monad.guard (kindOf context == "OrderTriggers")
  entries <- Protocol.arrayOf (offerOf context)
  cards <- traverse (\entry -> Protocol.field "source" entry >>= Offer.objectOf >>= cardOf context) entries
  let ids = fmap (\i -> Text.pack ("item-" <> show i)) (zipWith const [0 :: Int ..] entries)
      item (name, (entry, card)) = Value.object [Value.pair "id" (Value.text name), Value.pair "card" card, Value.pair "oracle" (Value.text (Offer.triggerName (shownOf context) entry))]
  pure
    MkAsk
      { input = prompting "reorder" [("presentation", presentation context (Text.pack "Order your triggered abilities, the first to resolve first")), ("items", Just (Value.array (fmap item (zip ids (zip entries cards)))))],
        respond = \output -> do
          Wire.typed "reorderDecision" output
          given <- Wire.at "orderedIds" (Wire.list Common.asText) output
          places <- among "item" (zip ids [0 :: Integer ..]) given
          within (Natural.length ids) (Natural.length ids) (Natural.length places)
          pure (answer (R.Array (fmap R.Number (reverse places))))
      }

-- | An order of things that need not be cards, the next one at a time.
ordering :: Context -> Text.Text -> [Text.Text] -> Ask
ordering context title items =
  let go :: [Integer] -> [(Integer, Text.Text)] -> Step
      go placed left = case left of
        _ : _ : _ ->
          MkNext . selection (titled title (Request.problem (request context))) (fmap (\(i, label) -> (i, label)) left) 1 1 $ \picked ->
            Right (go (placed <> picked) (filter (\(i, _) -> Foldable.notElem i picked) left))
        _ -> answer (R.Array (fmap R.Number (placed <> fmap fst left)))
   in case go [] (zip [0 ..] items) of
        MkNext asked -> asked
        -- One thing to order, or none: an order the seat only confirms.
        step -> selection (titled title Nothing) [((), Text.pack "Done")] 1 1 (const (Right step))

-- | CR 701.22a, 701.25a, 701.29a: each card on top or in the other pile, each
-- in the order given; Nothing where the seat does not see a card.
piles :: Context -> Text.Text -> Text.Text -> [R.Reply] -> Maybe Ask
piles context title other from = do
  oids <- traverse Offer.objectOf from
  cards <- traverse (cardOf context) oids
  let zones = ["libraryTop", if other == Text.pack "Graveyard" then "graveyard" else "libraryBottom"]
  pure
    MkAsk
      { input = prompting "scry" [("presentation", presentation context title), ("cards", Just (Value.array cards)), ("zones", Just (Value.array (fmap Value.string zones)))],
        respond = \output -> do
          Wire.typed "scryDecision" output
          given <- Wire.at "zoneCardIds" (Wire.list (Wire.list Common.asText)) output
          case given of
            [top, rest] -> do
              placed <- among "card" (zip (fmap Wire.card oids) from) (top <> rest)
              within (Natural.length from) (Natural.length from) (Natural.length placed)
              let (above, below) = splitAt (Foldable.length top) placed
              pure (answer (R.Array [R.Array below, R.Array above]))
            _ -> Wire.invalid "expected a list of cards for each zone"
      }

-- | CR 700.2d, 700.2i: modes that may be chosen again, or cost pawprints.
weighted :: Context -> Maybe Ask
weighted context = do
  offered <- listAt "among" context
  let again = Protocol.field "repeats" (offerOf context) == Just (R.Boolean True)
      pawprints = listAt "pawprints" context >>= traverse Protocol.naturalOf
  Monad.guard (again || Maybe.isJust pawprints)
  let weights = Maybe.fromMaybe (1 <$ offered) pawprints
      labels = foldMap (fmap Offer.textOf) (listAt "names" context) <> repeat Nothing
      labelled option = Maybe.fromMaybe (Offer.optionName (View.naming (View.table (board context))) (shownOf context) option)
      entries = List.zipWith3 (\option label weight -> (option, labelled option label, weight, again)) offered labels weights
      least = Maybe.fromMaybe 0 (naturalAt "least" context)
      most = Maybe.fromMaybe (Foldable.sum weights) (naturalAt "most" context)
  -- CR 700.2a: chosen in printed order.
  pure (weighing (titled (heading context) (Request.problem (request context))) entries least most (Right . answer . R.Array . fmap snd . List.sortOn fst))

-- | A web client's picker, a prompt per group, offering only what the groups
-- left can still make an answer of (completing); an answer they refuse
-- together starts it over, saying why.
picking :: Context -> Question.Web.Picker -> Ask
picking context chooser =
  let start why = go why [] (Question.Web.groups chooser)
      go :: Maybe Text.Text -> [[R.Reply]] -> [Question.Web.Group] -> Step
      go why chosen left = case left of
        [] -> either (start . Just) answer (Question.Web.finish chooser chosen)
        group : rest -> MkNext (grouped context why (completing chooser chosen group rest) (\picked -> Right (go why (chosen <> [picked]) rest)))
   in case start (Request.problem (request context)) of
        MkNext asked -> asked
        -- No group to pick from: the seat only confirms.
        step -> selection (titled (heading context) Nothing) [((), Text.pack "Done")] 1 1 (const (Right step))

-- | A group's options that some pick from each group left completes to an
-- answer, where each group takes one option and there are few enough ways to
-- try them all; else the group as it is, the answer being checked at the end.
completing :: Question.Web.Picker -> [[R.Reply]] -> Question.Web.Group -> [Question.Web.Group] -> Question.Web.Group
completing chooser chosen group rest =
  let ways = Foldable.product (fmap (Natural.length . Question.Web.options) (group : rest))
      completes picked left = case left of
        [] -> either (const False) (const True) (Question.Web.finish chooser picked)
        next : others -> Foldable.any (\(option, _) -> completes (picked <> [[option]]) others) (Question.Web.options next)
      possible = filter (\(option, _) -> completes (chosen <> [[option]]) rest) (Question.Web.options group)
   in if Foldable.all Question.Web.exclusive (group : rest) && ways <= 4096 && not (Foldable.null possible)
        then group {Question.Web.options = possible}
        else group

-- | One group: a number where it is a range of them, cards where the seat
-- sees each, else by label.
grouped :: Context -> Maybe Text.Text -> Question.Web.Group -> ([R.Reply] -> Either Wire.Problem Step) -> Ask
grouped context why group k =
  let offered = Question.Web.options group
      least = Question.Web.least group
      most = min (Question.Web.most group) (Natural.length offered)
      shownAs = titled (Question.Web.title group) why
      numbers = traverse (Protocol.naturalOf . fst) offered
      ranged ns = Question.Web.exclusive group && Foldable.and (zipWith (==) ns [Foldable.minimum ns ..])
   in case numbers of
        Just ns@(_ : _)
          | ranged ns -> numbering shownAs (Foldable.minimum ns) (Foldable.maximum ns) Nothing (\n -> k [R.Number (toInteger n)])
        _ -> Maybe.fromMaybe (selection shownAs offered least most k) (carding context shownAs (fmap fst offered) least most k)

-- | One option or player of a list.
options :: Context -> Maybe Ask
options context =
  let shown = shownOf context
      naming = View.naming (View.table (board context))
      named = Foldable.asum [fmap (fmap (\o -> (o, Offer.optionNameOf (Text.pack (kindOf context)) naming shown o))) (listAt "options" context), fmap (fmap (\o -> (o, Offer.playerName naming o))) (listAt "players" context)]
      entries = foldMap (fmap Just) (listAt "entries" context) <> repeat Nothing
      -- CR 706.4: what each result carries.
      carries = foldMap (fmap Just) (listAt "carries" context) <> repeat Nothing
      label (option, name) entry carry
        -- CR 309.4: a room by its place in the dungeon.
        | kindOf context == "ChooseRoom", Just n <- Protocol.naturalOf option = Text.pack ("Room " <> show (n + 1))
        -- CR 706.2b.
        | kindOf context == "ChooseRerolledDie" = Offer.rerolledName naming shown (offerOf context) option
        | Just carried <- carry = Offer.resultName naming shown (Maybe.fromMaybe option entry) carried
        | otherwise = maybe name (Offer.entryName naming shown) entry
   in do
        offered <- named
        Monad.guard (not (Foldable.null offered))
        pure (choosing context (heading context) (List.zipWith3 (\option entry carry -> (fst option, label option entry carry)) offered entries carries) answer)

-- | A number from a least to a greatest, which may be none.
number :: Context -> Maybe Ask
number context = do
  least <- naturalAt "least" context
  let except = foldMap (Maybe.mapMaybe Protocol.naturalOf) (listAt "except" context)
      -- The most a signed 32-bit integer holds, which clients may read it as.
      most = Maybe.fromMaybe 2147483647 (naturalAt "greatest" context)
      variable = foldMap (\t -> Text.pack " (" <> t <> Text.pack ")") (Protocol.field "variable" (offerOf context) >>= Offer.textOf)
  pure . numbering (titled (heading context <> variable) (Request.problem (request context))) least most (fmap answer (Question.withdraw (Request.question (request context)))) $ \n ->
    if Foldable.elem n except then Wire.invalid "that number was chosen before" else Right (answer (R.Number (toInteger n)))
